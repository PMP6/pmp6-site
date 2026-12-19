(* Generates, for every .eliom/.eliomi under src, a dune rule that produces the
   client-side .ml/.mli by running the standalone client ppx. Rules are emitted for
   inclusion in client/dune via dynamic_include, so paths in deps/%{cmo:} are relative to
   client/, while the action chdirs to the project root to match the server compilation
   paths. *)

let root = "../../.." (* cwd is _build/default/gen; this is the repo root *)

let rec walk dir acc =
  Array.fold_left
    (fun acc entry ->
      let path = if dir = "" then entry else Filename.concat dir entry in
      if entry.[0] = '.' || entry.[0] = '_' || Filename.check_suffix entry "~" then acc
      else if Sys.is_directory (Filename.concat root path) then walk path acc
      else acc @ [ path ])
    acc
    (Sys.readdir (Filename.concat root dir))

let () =
  let all_files = walk "src" [] |> List.sort compare in
  let client_modules =
    all_files
    |> List.filter (fun p ->
        Filename.check_suffix p ".eliom" && Filename.basename p <> "pmp6.eliom")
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
