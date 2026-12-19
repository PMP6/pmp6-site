let section = Logs.Src.create Site_config.name

include (val Logs.src_log section)

(** Workaround for Ocsigen Server's logging reporter: 1. Early reporter initialization:
    Initializing Ocsigen's log files upfront avoids a reporter mismatch between
    pre-startup checks (Config_check) and runtime request serving. 2. Idempotent [~over]
    callback: Ocsigen's internal reporter broadcasts log messages across multiple
    reporters (access.log, warnings/errors.log, stdout/stderr) but forwards the identical
    [~over] callback to each branch. When asynchronous libraries like Caqti log via
    Logs_lwt, [~over] calls [Lwt.wakeup], raising [Invalid_argument "Lwt.wakeup"] on
    subsequent branches. Wrapping the reporter makes [over ()] idempotent.

    TODO: When migrating to a modern Ocsigen / Eliom version with decoupled logging, we
    hope to get rid of this workaround entirely. *)
let last_wrapped : Logs.reporter option ref = ref None

let wrap_reporter () =
  let r = Logs.reporter () in
  match !last_wrapped with
  | Some wrapped when phys_equal r wrapped -> ()
  | _ ->
      let safe_report : type a b.
          Logs.src ->
          Logs.level ->
          over:(unit -> unit) ->
          (unit -> b) ->
          (a, b) Logs.msgf ->
          b =
       fun src level ~over k msgf ->
        let called = Atomic.make false in
        let safe_over () = if Atomic.compare_and_set called false true then over () in
        r.report src level ~over:safe_over k msgf
      in
      let wrapped = { Logs.report = safe_report } in
      last_wrapped := Some wrapped;
      Logs.set_reporter wrapped

let init_server_reporter ~log_dir =
  Ocsigen_config.set_logdir log_dir;
  Lwt_main.run (Ocsigen_messages.open_files ());
  wrap_reporter ()
