(** Site-level structural configuration and route topology. *)

let name = "pmp6"

module App = Eliom_registration.App (struct
  let application_name = name
  let global_data_path = Some [ "__global_data__" ]
end)

let settings_file () =
  match Sys.getenv "PMP6_CONFIG_FILE" with
  | Some file -> file
  | None ->
      let dirname = Filename.dirname (Ocsigen_config.get_config_file ()) in
      Filename.concat dirname (name ^ ".sexp")

let admin_path subpath = Eliom_service.Path (("admin" :: subpath) @ [ "" ])
