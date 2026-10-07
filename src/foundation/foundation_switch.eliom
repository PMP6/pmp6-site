module H = Html

let size_class = function `Tiny -> "tiny" | `Small -> "small" | `Large -> "large"

(* input_id can be predetermined so it can be used on external labels *)
let create ?(a = []) ?size ?(input_id = H.new_id ()) ?on ~show_for_sr () =
  let classes = List.filter_opt [ Some "switch"; Option.map size ~f:size_class ] in
  let input_a =
    List.filter_opt
      [
        Some (H.a_input_type `Checkbox);
        Some (H.a_class_ "switch-input");
        Some (H.a_id input_id);
        Option.map on ~f:H.a_checked;
      ]
  in
  H.div
    ~a:(H.a_class classes :: a)
    [
      H.input ~a:input_a ();
      H.label
        ~a:[ H.a_class_ "switch-paddle"; H.a_label_for input_id ]
        [ H.span ~a:[ H.a_class_ "show-for-sr" ] [ H.txt show_for_sr ] ];
    ]
