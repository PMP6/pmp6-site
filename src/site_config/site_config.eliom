(** Site-level structural configuration and route topology. *)

let name = "pmp6"

let settings_file () =
  let dirname =
    match Sys.getenv "PMP6_CONFIG_DIR" with
    | Some dir -> dir
    | None -> Filename.dirname (Ocsigen_config.get_config_file ())
  in
  Filename.concat dirname (name ^ ".sexp")

let admin_path subpath = Eliom_service.Path (("admin" :: subpath) @ [ "" ])
