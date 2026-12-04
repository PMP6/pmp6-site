module Smtp = struct
  type t = {
    host : string;
    port : int;
    username : string;
    password : string;
    use_starttls : bool;
    check_settings : bool; [@default true]
  }
  [@@deriving sexp]
end

module Database = struct
  type t = { uri : string } [@@deriving sexp]
end

module Email = struct
  module Default = struct
    let default_from_display_name = "PMP6"
    let default_from_email = "noreply@pmp6.fr"

    let default_subject_prefix =
      (* Don't forget to add a trailing space if desired *)
      "[Site web PMP6] "

    let default_signature = Some "L'équipe du site web PMP6\nhttps://pmp6.fr"
  end

  type t = {
    default_from_display_name : string; [@default Default.default_from_display_name]
    default_from_email : string; [@default Default.default_from_email]
    default_subject_prefix : string; [@default Default.default_subject_prefix]
    default_signature : string option; [@default Default.default_signature]
  }
  [@@deriving sexp]

  let default = t_of_sexp Sexp.unit
end

module Server = struct
  type log_level = Logs.level =
    | App
    | Error
    | Warning
    | Info
    | Debug
  [@@deriving sexp]

  module Default = struct
    let getenv_nonempty ~default var =
      match Sys.getenv var with Some s when not (String.is_empty s) -> s | _ -> default

    let port = 8080
    let public_url = "http://localhost:8080"

    let log_dir =
      getenv_nonempty
        "LOGS_DIRECTORY"
        ~default:(Printf.sprintf "local/var/log/%s" Site_config.name)

    let data_dir =
      getenv_nonempty
        "STATE_DIRECTORY"
        ~default:(Printf.sprintf "local/var/data/%s" Site_config.name)

    let static_dirs = [ "dist"; Printf.sprintf "local/var/www/%s/eliom" Site_config.name ]
    let debug = false
    let log_level = Logs.Warning
  end

  type t = {
    port : int; [@default Default.port]
    public_url : string; [@default Default.public_url]
    log_dir : string; [@default Default.log_dir]
    data_dir : string; [@default Default.data_dir]
    static_dirs : string list; [@default Default.static_dirs]
    debug : bool; [@default Default.debug]
    log_level : log_level; [@default Default.log_level]
  }
  [@@deriving sexp]

  let public_uri t = Uri.of_string t.public_url

  let public_is_https t =
    let u = public_uri t in
    match Uri.scheme u with
    | Some "https" -> true
    | Some "http" -> false
    | Some s ->
        failwith
          (Printf.sprintf
             "Invalid scheme %S in public_url %S: expected http or https"
             s
             t.public_url)
    | None ->
        failwith
          (Printf.sprintf
             "Missing scheme in public_url %S: expected http:// or https://"
             t.public_url)

  let public_hostname t =
    let u = public_uri t in
    match Uri.host u with
    | Some h -> h
    | None ->
        failwith
          (Printf.sprintf
             "Missing hostname in public_url %S: expected e.g. http://localhost:8080 or \
              https://pmp6.fr"
             t.public_url)

  let public_port t =
    let u = public_uri t in
    match Uri.port u with Some p -> p | None -> if public_is_https t then 443 else 80

  let public_http_port t = if public_is_https t then 80 else public_port t
  let public_https_port t = if public_is_https t then public_port t else 443
  let default = t_of_sexp Sexp.unit
end

type t = {
  smtp : Smtp.t;
  database : Database.t;
  email : Email.t; [@default Email.default]
  server : Server.t; [@default Server.default]
}
[@@deriving sexp]

let get_settings_file () = Site_config.settings_file ()
let load_settings () = t_of_sexp @@ Sexp.load_sexp @@ get_settings_file ()
let { smtp; database; email; server } = load_settings ()
