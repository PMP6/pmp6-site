module Smtp : sig
  type t = {
    host : string;
    port : int;
    username : string;
    password : string;
    use_starttls : bool;
    check_settings : bool;
  }
end

module Database : sig
  type t = { uri : string }
end

module Email : sig
  type t = {
    default_from_display_name : string;
    default_from_email : string;
    default_subject_prefix : string;
    default_signature : string option;
  }
end

module Server : sig
  type log_level = Logs.level =
    | App
    | Error
    | Warning
    | Info
    | Debug

  type t = {
    port : int;
    public_url : string;
    log_dir : string;
    data_dir : string;
    static_dirs : string list;
    debug : bool;
    log_level : log_level;
  }

  val public_uri : t -> Uri.t
  val public_hostname : t -> string
  val public_port : t -> int
  val public_is_https : t -> bool
  val public_http_port : t -> int
  val public_https_port : t -> int
end

val smtp : Smtp.t
val database : Database.t
val email : Email.t
val server : Server.t
