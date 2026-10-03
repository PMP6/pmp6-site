module Service = Service__admin
module H = Html
module F = Foundation

module Widget = struct
  let interface_icon () =
    let icon = Icon.solid ~a:[ H.a_class [ "icon"; "show-for-large" ] ] "cog" () in
    H.a
      ~service:Service.main
      [ icon; H.span ~a:[ H.a_class [ "hide-for-large" ] ] [ H.txt "Administration" ] ]
      ()
end

let main () =
  let make_li_elt module_ =
    let service = Admin_module.service module_ in
    let name = Admin_module.name module_ in
    Html.li [ Html.a ~service [ Html.txt name ] () ]
  in
  let%lwt all_modules = Admin_module.all_visible () in
  Content.page
    ~title:"Administration"
    [
      H.h1 [ H.txt "Interface d'administration" ];
      H.p [ H.txt "Cliquez sur un lien pour accéder à l'administration de ce module." ];
      Html.ul ~a:[ Html.a_class [ "menu" ] ] @@ List.map ~f:make_li_elt all_modules;
    ]

(** User administration views (creation, edition, listing, deletion) for
    {!Admin.Service.Auth_admin}. *)
module Auth_admin = struct
  module Model = Auth.Model

  module Toast = struct
    let user_created user =
      Toast.success
        [
          H.txt "L'utilisateur ";
          H.em [ H.txt @@ Model.User.username user ];
          H.txt " a bien été créé.";
        ]

    let user_updated user =
      Toast.success
        [
          H.txt "L'utilisateur ";
          H.em [ H.txt @@ Model.User.username user ];
          H.txt " a bien été mis à jour.";
        ]

    let user_deleted user =
      Toast.success
        [
          H.txt "L'utilisateur ";
          H.em [ H.txt @@ Model.User.Item.username user ];
          H.txt " a bien été supprimé.";
        ]
  end

  module Widget = struct
    let user_admin_form ?user () =
      let open H in
      let is_creation = Option.is_none user in
      let prefilled_with f = Option.value_map ~default:"" ~f user in
      let prechecked_with f = Option.value_map ~default:false ~f user in
      let form (username, (email, (password, (is_superuser, is_staff)))) =
        [
          F.Abide.abide_error [ H.txt "Le formulaire contient des erreurs." ];
          label
            [
              txt "Nom d'utilisateur";
              Form.input
                ~input_type:`Text
                ~name:username
                ~a:[ F.Abide.required () ]
                ~value:(prefilled_with Model.User.username)
                Form.string;
              F.Abide.form_error "Vous devez renseigner un nom d'utilisateur.";
            ];
          label
            [
              txt "Adresse email";
              Form.input
                ~input_type:`Email
                ~name:email
                ~a:[ F.Abide.required () ]
                ~value:(prefilled_with Model.User.email)
                Form.string;
              F.Abide.form_error "Vous devez renseigner une adresse email.";
            ];
          label
            [
              txt "Mot de passe";
              Form.input
                ~a:(if is_creation then [ F.Abide.required () ] else [])
                ~input_type:`Password
                ~name:password
                Form.string;
              F.Abide.form_error "Vous devez renseigner un mot de passe.";
            ];
        ]
        @ (if is_creation then []
           else [ F.Form.help_txt "Laissez vide pour ne pas changer le mot de passe." ])
        @ [
            fieldset
              ~legend:(legend [ txt "Permissions" ])
              [
                label
                  [
                    Form.bool_checkbox_one
                      ~checked:(prechecked_with Model.User.is_superuser)
                      ~name:is_superuser
                      ();
                    txt "Super-utilisateur";
                  ];
                F.Form.help_txt "Confère automatiquement toutes les permissions.";
                label
                  [
                    Form.bool_checkbox_one
                      ~checked:(prechecked_with Model.User.is_staff)
                      ~name:is_staff
                      ();
                    txt "Membre de l'équipe";
                  ];
                F.Form.help_txt "Donne accès à la plupart des fonctionnalités du site.";
              ];
            Form.button_no_value
              ~button_type:`Submit
              ~a:[ a_class [ "button"; "small-only-expanded" ] ]
              [ txt "Valider" ];
          ]
      in
      match user with
      | Some user ->
          F.Abide.post_form
            ~service:Service.Auth_admin.update_user
            form
            (Model.User.id user)
      | None -> F.Abide.post_form ~service:Service.Auth_admin.create_user form ()

    let button_to_creation ?(expanded = false) () =
      let open H in
      a
        ~service:Service.Auth_admin.user_creation
        ~a:[ a_class @@ Utils.cons_if expanded "expanded" @@ [ "button" ] ]
        [ txt "Ajouter un utilisateur" ]
        ()

    let deletion_icon_and_modal user =
      let open H in
      let modal_text =
        Fmt.str
          "Voulez-vous vraiment supprimer l'utilisateur %s ? Cette action est \
           définitive. Si vous avez un doute, il est préférable de désactiver ses \
           permissions."
          (Model.User.username user)
      in
      Confirmation_modal.with_modal
        ~service:Service.Auth_admin.delete_user
        modal_text
        (fun ~opens_modal modal ->
          [
            H.Raw.a
              ~a:[ opens_modal; H.a_class [ "dangerous" ] ]
              [ Icon.solid "trash" () ];
            modal;
          ])
        ()
        (Model.User.id user)
        Model.User.Id.form_param

    let edition_icon user =
      H.a
        ~service:Service.Auth_admin.user_edition
        [ Icon.solid "pen" () ]
        (Model.User.id user)

    let all_users_table users =
      let head =
        H.tr
          [
            H.th [ H.txt "Nom d'utilisateur" ];
            H.th [ H.txt "Adresse email" ];
            H.th [ H.txt "Équipe" ];
            H.th [ H.txt "Super-utilisateur" ];
            H.th [ H.txt "Actions" ];
          ]
      in
      let thead = H.thead [ head ] in
      let yes () = Icon.solid "check" () in
      let no () = Icon.solid "xmark" () in
      let one_user_row user =
        H.tr
          [
            H.td [ H.txt @@ Model.User.username user ];
            H.td [ H.email (Model.User.email user) () ];
            H.td [ (if Model.User.is_staff user then yes () else no ()) ];
            H.td [ (if Model.User.is_superuser user then yes () else no ()) ];
            H.td
              [
                F.Grid.x
                  [
                    F.Grid.cell ~small:6 [ edition_icon user ];
                    F.Grid.cell ~small:6 (deletion_icon_and_modal user);
                  ];
              ];
          ]
      in
      H.tablex ~thead [ H.tbody (List.map ~f:one_user_row users) ]
  end

  let main all_users =
    Content.page
      ~title:"Utilisateurs & permissions"
      [
        H.h1 [ H.txt "Utilisateurs" ];
        Widget.button_to_creation ();
        Widget.all_users_table all_users;
      ]

  let user_creation () =
    Content.page
      ~title:"Nouvel utilisateur"
      [ H.h1 [ H.txt "Nouvel utilisateur" ]; Widget.user_admin_form () ]

  let user_edition user =
    Content.page
      ~title:"Modifier un utilisateur"
      [ H.h1 [ H.txt "Modifier un utilisateur" ]; Widget.user_admin_form ~user () ]
end
