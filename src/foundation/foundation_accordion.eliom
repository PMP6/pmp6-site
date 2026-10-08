module H = Eliom_content.Html.D

let create
    elements
    ?(a = [])
    ?(active_index = 0)
    ?(multi_expand = false)
    ?(allow_all_closed = false)
    ?(deep_link = false)
    () =
  (* Elements should be a list of (title, div content as a list) tuples *)
  let make_item index (title, content) =
    let item_class =
      List.filter_opt
        [ Some "accordion-item"; Option.some_if (index = active_index) "is-active" ]
    in
    H.li
      ~a:[ H.a_class item_class; H.a_user_data "accordion-item" "" ]
      [
        (* Accordion tab title *)
        H.Raw.a
          ~a:[ H.a_class [ "accordion-title" ]; H.a_href (H.uri_of_string @@ const "#") ]
          [ H.txt title ];
        (* Accordion tab content *)
        H.div
          ~a:[ H.a_class [ "accordion-content" ]; H.a_user_data "tab-content" "" ]
          content;
      ]
  in
  let a =
    List.filter_opt
      [
        Some (H.a_class [ "accordion" ]);
        Some (H.a_user_data "accordion" "");
        Option.some_if multi_expand (H.a_user_data "multi-expand" "true");
        Option.some_if allow_all_closed (H.a_user_data "allow-all-closed" "true");
        Option.some_if deep_link (H.a_user_data "deep-link" "true");
      ]
    @ a
  in
  H.ul ~a (List.mapi ~f:make_item elements)
