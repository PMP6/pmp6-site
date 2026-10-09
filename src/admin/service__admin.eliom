let path = Site_config.admin_path

let main =
  Eliom_service.create ~path:(path []) ~meth:(Eliom_service.Get Eliom_parameter.unit) ()

(** Administration endpoints for users and permissions.

    Although it manages the models defined in {!Auth}, it lives in {!Admin} rather than
    {!Auth} to prevent circular dependencies ([Admin] depends on [Auth] for permissions
    like {!Auth.Require.staff}, so [Auth] cannot depend on [Admin] or its URL routing). *)
module Auth_admin = struct
  module P = Eliom_parameter
  module S = Eliom_service

  let path subpath = path ("auth" :: subpath)
  let main = S.create ~path:(path []) ~meth:(S.Get P.unit) ()
  let user_creation = S.create ~path:(path [ "creation" ]) ~meth:(S.Get P.unit) ()

  let user_edition =
    S.create
      ~path:(path [ "edition" ])
      ~meth:(S.Get (P.suffix @@ Auth.Model.User.Id.param "id"))
      ()

  let create_user =
    S.create
      ~path:S.No_path
      ~csrf_safe:true
      ~meth:
        (S.Post
           ( P.unit,
             P.(
               string "username"
               ** string "email"
               ** string "password"
               ** bool "is_superuser"
               ** bool "is_staff") ))
      ()

  let update_user =
    S.create_attached_post
      ~fallback:user_edition
      ~csrf_safe:true
      ~post_params:
        P.(
          string "username"
          ** string "email"
          ** neopt (string "password")
          ** bool "is_superuser"
          ** bool "is_staff")
      ()

  let delete_user =
    S.create_attached_post
      ~fallback:main
      ~csrf_safe:true
      ~post_params:(Auth.Model.User.Id.param "id")
      ()
end
