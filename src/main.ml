let write_file path content =
  try
    let parent_dir =
      Fpath.of_string path |> Result.get_ok |> Fpath.parent |> Fpath.to_string
    in
    Sys.command ("mkdir -p " ^ parent_dir) |> ignore;
    let oc = open_out path in
    Printf.fprintf oc "%s" content;
    close_out oc
  with e ->
    Printf.printf "Error writing file %s: %s\n" path (Printexc.to_string e);
    raise e

(* html_of_jsx 0.1.0's ppx pre-renders static markup and drops the doctype
   that JSX.render would otherwise add before <html>. *)
let render_page page = "<!DOCTYPE html>" ^ JSX.render page

let render_homepage () =
  try
    let html = Templates2024.Home.make () |> render_page in
    write_file "output/2024/index.html" html;
    let html = Templates2025.Home.make () |> render_page in
    write_file "output/2025/index.html" html;
    let html = Templates2027.Home.make () |> render_page in
    write_file "output/index.html" html;
    write_file "output/2027/index.html" html
  with e ->
    Printf.printf "Error rendering homepage: %s\n" (Printexc.to_string e);
    raise e

let render_session_page (s : Data2024.Sessions.t) =
  try
    let html = Templates2024.Session.render s |> render_page in
    write_file ("output/2024/" ^ s.slug ^ "/index.html") html
  with e ->
    Printf.printf "Error rendering session page for %s: %s\n" s.slug
      (Printexc.to_string e);
    raise e

let render_2025_session_page (s : Data2025.Sessions.t) =
  try
    let html = Templates2025.Session.render s |> render_page in
    write_file ("output/2025/" ^ s.slug ^ "/index.html") html
  with e ->
    Printf.printf "Error rendering session page for %s: %s\n" s.slug
      (Printexc.to_string e);
    raise e

let render_2027_session_page (s : Data2027.Sessions.t) =
  try
    let html = Templates2027.Session.render s |> render_page in
    write_file ("output/2027/" ^ s.slug ^ "/index.html") html
  with e ->
    Printf.printf "Error rendering session page for %s: %s\n" s.slug
      (Printexc.to_string e);
    raise e

let render_privacy_policy () =
  try
    let html = Templates2027.Privacy.make () |> render_page in
    write_file "output/privacy/index.html" html
  with e ->
    Printf.printf "Error rendering privacy policy: %s\n" (Printexc.to_string e);
    raise e

let render_about_page () =
  try
    let html = Templates2027.About.make () |> render_page in
    write_file "output/about/index.html" html
  with e ->
    Printf.printf "Error rendering about page: %s\n" (Printexc.to_string e);
    raise e

let render_travel_guide_page () =
  try
    let html = Templates2027.Travel_guide.make () |> render_page in
    write_file "output/travel-guide/index.html" html
  with e ->
    Printf.printf "Error rendering travel guide: %s\n" (Printexc.to_string e);
    raise e

let base_url = "https://fun-ocaml.com"

let render_sitemap () =
  try
    (* Helper to create URL entry with metadata *)
    let make_url ~loc ~priority ~changefreq ~lastmod =
      Printf.sprintf
        {|  <url>
    <loc>%s%s</loc>
    <lastmod>%s</lastmod>
    <changefreq>%s</changefreq>
    <priority>%.1f</priority>
  </url>|}
        base_url loc lastmod changefreq priority
    in
    
    (* Get current date in ISO format *)
    let current_date =
      let t = Unix.gmtime (Unix.time ()) in
      Printf.sprintf "%04d-%02d-%02d" (t.tm_year + 1900) (t.tm_mon + 1) t.tm_mday
    in
    
    let url_list =
      [
        (* Homepage - highest priority *)
        make_url ~loc:"/" ~priority:1.0 ~changefreq:"weekly" ~lastmod:current_date;
        
        (* Event year pages *)
        make_url ~loc:"/2024/" ~priority:0.6 ~changefreq:"yearly" ~lastmod:"2024-09-17";
        make_url ~loc:"/2025/" ~priority:0.6 ~changefreq:"yearly" ~lastmod:"2025-12-15";
        make_url ~loc:"/2027/" ~priority:0.9 ~changefreq:"weekly" ~lastmod:current_date;
        
        (* About page - high priority for SEO *)
        make_url ~loc:"/about/" ~priority:0.8 ~changefreq:"monthly" ~lastmod:current_date;
        
        (* Travel guide *)
        make_url ~loc:"/travel-guide/" ~priority:0.7 ~changefreq:"monthly" ~lastmod:current_date;
        
        (* Privacy page - low priority *)
        make_url ~loc:"/privacy/" ~priority:0.3 ~changefreq:"yearly" ~lastmod:current_date;
      ]
      (* 2024 session pages - archived, lower priority *)
      @ (Data2024.Sessions.all
        |> List.map (fun (s : Data2024.Sessions.t) ->
               make_url
                 ~loc:("/2024/" ^ s.slug ^ "/")
                 ~priority:0.6
                 ~changefreq:"yearly"
                 ~lastmod:"2024-09-17"))
      (* 2025 session pages - archived, lower priority *)
      @ (Data2025.Sessions.all
        |> List.map (fun (s : Data2025.Sessions.t) ->
               make_url
                 ~loc:("/2025/" ^ s.slug ^ "/")
                 ~priority:0.6
                 ~changefreq:"yearly"
                 ~lastmod:"2025-12-15"))
      (* 2027 session pages - current, higher priority *)
      @ (Data2027.Sessions.all
        |> List.map (fun (s : Data2027.Sessions.t) ->
               make_url
                 ~loc:("/2027/" ^ s.slug ^ "/")
                 ~priority:0.7
                 ~changefreq:"monthly"
                 ~lastmod:current_date))
    in
    
    let sitemap =
      Printf.sprintf
        {|<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
%s
</urlset>|}
        (String.concat "\n" url_list)
    in
    write_file "output/sitemap.xml" sitemap
  with e ->
    Printf.printf "Error rendering sitemap: %s\n" (Printexc.to_string e);
    raise e


(* /llms.txt: a plain-text summary for LLMs and answer engines *)
let render_llms_txt () =
  let session (s : Data2027.Sessions.t) =
    let speakers =
      s.speakers |> List.map (fun (p : Data2027.People.t) -> p.name) |> String.concat ", "
    in
    let kind = match s.kind with Data2027.Sessions.Workshop -> "workshop" | Talk -> "talk" in
    Printf.sprintf "- [%s](%s/2027/%s/): %s by %s" s.title base_url s.slug kind speakers
  in
  let sessions kind =
    Data2027.Sessions.all
    |> List.filter (fun (s : Data2027.Sessions.t) -> s.kind = kind)
    |> List.map session |> String.concat "\n"
  in
  let txt =
    Printf.sprintf
      {|# FUN OCaml 2027

> FUN OCaml 2027 is a two-day OCaml and functional programming conference in Bengaluru (Bangalore), India, on January 25–26, 2027, at MLR Convention Centre, JP Nagar. Day 1 has a keynote by KC Sivaramakrishnan and talks, live-streamed on YouTube (https://www.youtube.com/@FUNOCaml). Day 2 has hands-on workshops and hacking. Tickets cost ₹1,000, food and drinks included. It is hosted by FP Launchpad, IIT Madras. Earlier editions took place in Berlin (2024) and Warsaw (2025).

## Key pages

- [FUN OCaml 2027 home, program and registration](%s/)
- [About FUN OCaml](%s/about/)
- [Travel guide for Bengaluru](%s/travel-guide/)
- [Registration](https://conf.code.iitm.ac.in/conf/Fun_OCaml_2027/login)
- [Recordings of earlier editions on YouTube](https://www.youtube.com/@FUNOCaml)
- [Recordings on watch.ocaml.org](https://watch.ocaml.org/c/funocaml/videos)

## Talks (January 25, 2027)

%s

## Workshops (January 26, 2027)

%s

## Earlier editions

- [FUN OCaml 2025, Warsaw](%s/2025/)
- [FUN OCaml 2024, Berlin](%s/2024/)
|}
      base_url base_url base_url
      (sessions Data2027.Sessions.Talk)
      (sessions Data2027.Sessions.Workshop)
      base_url base_url
  in
  write_file "output/llms.txt" txt

let () =
  try
    render_homepage ();
    render_privacy_policy ();
    render_about_page ();
    render_travel_guide_page ();
    render_sitemap ();
    render_llms_txt ();
    Data2024.Sessions.all
    |> List.iter (fun (s : Data2024.Sessions.t) -> render_session_page s);
    Data2025.Sessions.all
    |> List.iter (fun (s : Data2025.Sessions.t) -> render_2025_session_page s);
    Data2027.Sessions.all
    |> List.iter (fun (s : Data2027.Sessions.t) -> render_2027_session_page s)
  with e ->
    Printf.printf "Fatal error: %s\n" (Printexc.to_string e);
    exit 1
