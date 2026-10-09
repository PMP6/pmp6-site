module H = Eliom_content.Html.D

let toggler target =
  let class_, animate =
    match target with
    | `Class class_ -> (class_, None)
    | `Animate (in_, out) -> ("", Some (Foundation_motion_ui.animate in_ out))
  in
  List.filter_opt [ Some (H.a_user_data "toggler" class_); animate ]

let toggle ids = H.a_user_data "toggle" (String.concat ~sep:" " ids)
