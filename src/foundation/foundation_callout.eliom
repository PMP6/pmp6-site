[%%shared.start]

module H = Eliom_content.Html.D

let create ?(a = []) ?color ?(closable = false) contents =
  let a =
    List.filter_opt
      [
        Some (H.a_class [ "callout" ]);
        Option.some_if closable (H.a_user_data "closable" "");
        Option.map color ~f:Foundation_color.to_class;
      ]
    @ a
  in
  H.div ~a contents

let primary = create ~color:Primary
let secondary = create ~color:Secondary
let success = create ~color:Success
let warning = create ~color:Warning
let alert = create ~color:Alert
