let commands = [ ("fixtures", Fixtures.main); ("superuser", Superuser.main) ]

let help () =
  Fmt.pr
    "@[<v>@;@[Usage: ./manage.exe <command>@]@ @[Available commands:@ @[%a@].@]@]@."
    Fmt.(list ~sep:comma (pair text nop))
    commands;
  exit 1

let get_cmd name =
  Option.value ~default:help
  @@
  let%bind.Option name = name in
  List.Assoc.find ~equal:String.equal commands name

let cmd_name =
  let argv = Sys.get_argv () in
  if Array.length argv > 1 then Some argv.(1) else None

let () =
  Fmt.set_style_renderer Fmt.stdout `Ansi_tty;
  get_cmd cmd_name ()
