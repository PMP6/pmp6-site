module View = View__admin
module Service = Service__admin
open Auth.Require.Syntax

let (_ : unit Lwt.t) =
  Admin_module.attach
    ~is_visible:(fun () -> Auth.Require.Permission.(session_check superuser))
    "Auth"
    Service.Auth_admin.main

let main =
  let$ _user = Auth.Require.staff in
  fun () () -> View.main ()

(** User administration handlers (creation, edition, listing, deletion) requiring
    superuser permissions.

    These live in {!Admin} rather than {!Auth} to prevent a circular dependency between
    {!Auth} and {!Admin}. *)
module Auth_admin = struct
  let main : unit -> unit -> Content.page =
    let$ _user = Auth.Require.superuser in
    fun () () ->
      let%lwt all_users = Auth.Model.User.all () in
      View.Auth_admin.main all_users

  let user_creation : unit -> unit -> Content.page =
    let$ _user = Auth.Require.superuser in
    fun () () -> View.Auth_admin.user_creation ()

  let user_edition : Auth.Model.User.Id.t -> unit -> Content.page =
    let$ _user = Auth.Require.superuser in
    fun id () ->
      let%lwt user = Auth.Model.User.find_or_404 id in
      View.Auth_admin.user_edition user

  let create_user : unit -> string * (string * (string * (bool * bool))) -> Content.action
      =
    let$ _user = Auth.Require.superuser in
    fun () (username, (email, (password, (is_superuser, is_staff)))) ->
      let username = String.strip username in
      let email = String.strip email in
      match%lwt
        Auth.Model.User.create ~username ~email ~password ~is_superuser ~is_staff
      with
      | Ok new_user ->
          let () =
            Usermail__auth.send_async
              ~user:new_user
              ~subject:"Création de votre compte"
              ~content:
                "Votre compte vient d'être créé sur notre site. Si vous pensez qu'il \
                 s'agit d'une erreur, veuillez contacter l'administrateur du site."
              ()
          in
          let%lwt () = Toast.push (View.Auth_admin.Toast.user_created new_user) in
          Content.redirection Service.Auth_admin.main
      | Error errors ->
          let%lwt () =
            Lwt_list.iter_p (fun e -> Toast.push @@ Auth.View.Toast.conflict e) errors
          in
          Content.reload ()

  let update_user :
      Auth.Model.User.Id.t ->
      string * (string * (string option * (bool * bool))) ->
      Content.action =
    let$ _user = Auth.Require.superuser in
    fun id (username, (email, (password, (is_superuser, is_staff)))) ->
      let username = String.strip username in
      let email = String.strip email in
      match%lwt
        Auth.Model.User.update id ~username ~email ?password ~is_superuser ~is_staff ()
      with
      | Ok model ->
          let%lwt () = Toast.push (View.Auth_admin.Toast.user_updated model) in
          Content.redirection Service.Auth_admin.main
      | Error errors ->
          let%lwt () =
            Lwt_list.iter_p (fun e -> Toast.push @@ Auth.View.Toast.conflict e) errors
          in
          Content.reload ()

  let delete_user : unit -> Auth.Model.User.Id.t -> Content.action =
    let$ _user = Auth.Require.superuser in
    fun () id ->
      let%lwt item = Auth.Model.User.find_and_delete id in
      let%lwt () = Toast.push (View.Auth_admin.Toast.user_deleted item) in
      Content.reload ()
end
