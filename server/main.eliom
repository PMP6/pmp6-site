[@@@warning "-unused-module"]

module%shared Pmp6 = Pmp6 (* Forcing linker inclusion *)

let ignored_get_params =
  let string = "utm_[a-z]*|[a-z]*clid|li_fat_id" in
  (string, Re.(compile @@ seq [ start; Pcre.re string; stop ]))

let%server _ =
  let server = Settings.server in
  let dirs_to_create = server.log_dir :: server.data_dir :: server.static_dirs in
  List.iter dirs_to_create ~f:(fun d -> try Core_unix.mkdir_p d with _ -> ());
  Ocsipersist_settings.set_db_file (Stdlib.Filename.concat server.data_dir "ocsidb");
  Ocsipersist.init ();
  Logs.set_level ~all:true (Some server.log_level);
  Log.init_server_reporter ~log_dir:server.log_dir;
  Config_check.run ();
  let log_root_uri () =
    Log.app (fun m ->
        m
          "Site will now be available on %s"
          (Eliom_uri.make_string_uri
             ~absolute:true
             ~service:Service_helpers.root_service
             ()))
  in
  let static_instructions =
    List.map server.static_dirs ~f:(fun dir -> Staticmod.run ~dir ())
  in
  (* Ocsigen_server.start reopens log files and resets Logs.reporter without exposing a
     post-init hook; ensure the idempotent wrapper is active before any request handler
     runs (and after any log reopen). *)
  let ensure_log_reporter _ _ _ _ =
    Log.wrap_reporter ();
    Lwt.return Ocsigen_extensions.Ext_do_nothing
  in
  (* Ocsigen Server defaults [command_pipe] to an internal OPAM path that may not exist,
     emitting a warning if missing. Since standalone executables managed by systemd do not
     use the pipe, we place it inside [server.data_dir] so each instance gets its own
     private pipe without colliding in /tmp or cluttering our config schema. *)
  let command_pipe = Stdlib.Filename.concat server.data_dir "cmd" in
  (* Ocsigen defaults [mimefile] to a compile-time path inside the builder's [_opam]
     switch, which dedicated system users cannot read. Prefer /etc/mime.types when
     present, set before [Ocsigen_server.host] loads the MIME table. *)
  let system_mimefile = "/etc/mime.types" in
  if Stdlib.Sys.file_exists system_mimefile then
    Ocsigen_config.set_mimefile system_mimefile;
  let verbose = match server.log_level with Logs.Warning -> Some () | _ -> None in
  let veryverbose = match server.log_level with Logs.Info -> Some () | _ -> None in
  let debug = match server.log_level with Logs.Debug -> Some () | _ -> None in
  Ocsigen_server.start
    ~ports:[ (`All, server.port) ]
    ?verbose
    ?veryverbose
    ?debug
    ~command_pipe
    ~debugmode:server.debug
    ~logdir:server.log_dir
    ~datadir:server.data_dir
    ~usedefaulthostname:true
    [
      Ocsigen_server.host
        ~default_hostname:(Settings.Server.public_hostname server)
        ~default_httpport:(Settings.Server.public_http_port server)
        ~default_httpsport:(Settings.Server.public_https_port server)
        ~default_protocol_is_https:(Settings.Server.public_is_https server)
        ~charset_assoc:(Ocsigen_charset_mime.empty_charset_assoc ~default:"utf-8" ())
        ((ensure_log_reporter :: static_instructions)
        @ [
            Eliom.run ~application_script:(false, true) ~ignored_get_params ();
            (* Startup hook: runs once after Eliom links the site, returning a passthrough
               handler *)
            (fun _ _ _ ->
              log_root_uri ();
              fun _ -> Lwt.return Ocsigen_extensions.Ext_do_nothing);
            Deflatemod.run ~mode:(`Only [ `Extension ".css"; `Extension ".js" ]) ();
          ]);
    ]
