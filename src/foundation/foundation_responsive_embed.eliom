[%%shared.start]

module H = Eliom_content.Html.D

let create ?(a = []) contents = H.div ~a:(H.a_class [ "responsive-embed" ] :: a) contents
