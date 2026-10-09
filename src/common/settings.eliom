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

type t = {
  smtp : Smtp.t;
  database : Database.t;
  email : Email.t; [@default Email.default]
}
[@@deriving sexp]

let get_settings_file () = Site_config.settings_file ()
let load_settings () = t_of_sexp @@ Sexp.load_sexp @@ get_settings_file ()
let { smtp; database; email } = load_settings ()
