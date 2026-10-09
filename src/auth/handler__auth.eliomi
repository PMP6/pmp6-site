module Model := Model__auth

val login : Service_helpers.Subpath.t option -> string * string -> Content.page
val logout : unit -> unit -> Content.action
val connection : Service_helpers.Subpath.t option -> unit -> Content.page
val forbidden : unit -> unit -> Content.page

module Settings : sig
  val main : unit -> unit -> Content.page
  val save_email : unit -> string -> Content.action
  val save_password : unit -> string -> Content.action
  val forgotten_password : unit -> unit -> Content.page
  val request_password_token : unit -> string -> Content.page
  val password_reset : Secret.Token.t -> unit -> Content.page
  val validate_password_reset : Secret.Token.t -> string -> Content.page
end
