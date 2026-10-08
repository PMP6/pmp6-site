(* Generates, for every .eliom/.eliomi under src, a dune rule that produces the
   client-side .ml/.mli by running the standalone client ppx. Rules are emitted for
   inclusion in client/dune via dynamic_include, so paths in deps/%{cmo:} are relative to
   client/, while the action chdirs to the project root to match the server compilation
   paths. *)

let root = "../../.." (* cwd is _build/default/gen; this is the repo root *)
let skip_dirs = [ "tools"; "gen"; "client"; "assets"; "static"; "local" ]
let skip_files = [ "pmp6_main.eliom" ]

let rec walk dir acc =
  Array.fold_left
    (fun acc entry ->
      let path = if dir = "" then entry else Filename.concat dir entry in
      if entry.[0] = '.' || entry.[0] = '_' || Filename.check_suffix entry "~" then acc
      else if Sys.is_directory (Filename.concat root path) then
        if List.mem entry skip_dirs then acc else walk path acc
      else if List.mem entry skip_files then acc
      else acc @ [ path ])
    acc
    (Sys.readdir (Filename.concat root dir))

let contains_sub s sub =
  let sub_len = String.length sub in
  let s_len = String.length s in
  let rec loop i =
    if i + sub_len > s_len then false
    else if String.sub s i sub_len = sub then true
    else loop (i + 1)
  in
  loop 0

let has_client_code path =
  try
    let ch = open_in (Filename.concat root path) in
    let len = in_channel_length ch in
    let s = really_input_string ch len in
    close_in ch;
    contains_sub s "client" || contains_sub s "shared"
  with _ -> false

let () =
  let all_files = walk "src" [] |> List.sort compare in
  let client_modules =
    all_files
    |> List.filter (fun p ->
        Filename.check_suffix p ".eliom"
        && Filename.basename p <> "pmp6.eliom"
        && has_client_code p)
    |> List.map (fun p ->
        String.capitalize_ascii (Filename.chop_suffix (Filename.basename p) ".eliom"))
    |> List.sort_uniq compare
  in
  let emit path =
    let emit_impl mod_path =
      let base = Filename.basename mod_path in
      if base = "pmp6" then (
        Printf.printf
          "(rule (target %s.ml) (deps ../%s.eliom ../tools/eliom_ppx_client.exe)\n\
          \  (action (with-stdout-to %%{target}\n\
          \    (progn\n\
          \      (chdir .. (run tools/eliom_ppx_client.exe -server-cmo %%{cmo:../%s} \
           --impl %s.eliom))\n"
          base
          mod_path
          mod_path
          mod_path;
        List.iter
          (fun m -> Printf.printf "      (echo \"module _ = %s\\n\")\n" m)
          client_modules;
        Printf.printf "))))\n")
      else
        Printf.printf
          "(rule (target %s.ml) (deps ../%s.eliom ../tools/eliom_ppx_client.exe)\n\
          \  (action (with-stdout-to %%{target}\n\
          \    (chdir .. (run tools/eliom_ppx_client.exe --as-pp -server-cmo \
           %%{cmo:../%s} --impl %s.eliom)))))\n"
          base
          mod_path
          mod_path
          mod_path
    and emit_intf mod_path =
      Printf.printf
        "(rule (target %s.mli) (deps ../%s.eliomi ../tools/eliom_ppx_client.exe)\n\
        \  (action (with-stdout-to %%{target}\n\
        \    (chdir .. (run tools/eliom_ppx_client.exe --as-pp --intf %s.eliomi)))))\n"
        (Filename.basename mod_path)
        mod_path
        mod_path
    in
    if Filename.check_suffix path ".eliom" then
      emit_impl (Filename.chop_suffix path ".eliom")
    else if Filename.check_suffix path ".eliomi" then
      emit_intf (Filename.chop_suffix path ".eliomi")
  in
  List.iter emit all_files
