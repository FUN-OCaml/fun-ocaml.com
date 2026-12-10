open Data_utils

module People = struct
  type other_social = { title : string; href : string } [@@deriving of_yaml]

  type metadata = {
    slug : string;
    name : string;
    affiliation : string;
    bio : string;
    github : string option;
    twitter : string option;
    linkedin : string option;
    mastodon : string option;
    twitch : string option;
    youtube : string option;
    bluesky : string option;
    other_socials : other_social list;
  }
  [@@deriving of_yaml]

  type metadata_list = metadata list [@@deriving of_yaml]

  type social =
    | GitHub of string
    | Twitter of string
    | LinkedIn of string
    | Mastodon of string
    | Twitch of string
    | YouTube of string
    | Bluesky of string
    | Other of { title : string; href : string }

  type t = {
    slug : string;
    img_src : string option;
        (* [None] when there is no photo in media/avatars/ *)
    name : string;
    affiliation : string;
    bio : string;
    socials : social list;
  }

  let of_metadata (m : metadata) : t =
    {
      slug = m.slug;
      img_src =
        (if Sys.file_exists ("data/2027/media/avatars/" ^ m.slug ^ ".jpg") then
           Some ("/2027/avatars/" ^ m.slug ^ ".jpg")
         else None);
      name = m.name;
      affiliation = m.affiliation;
      bio = m.bio;
      socials =
        ((match m.github with
         | Some username -> [ GitHub username ]
         | None -> [])
        @ (match m.twitter with
          | Some username -> [ Twitter username ]
          | None -> [])
        @ (match m.linkedin with
          | Some username -> [ LinkedIn username ]
          | None -> [])
        @ (match m.mastodon with
          | Some username -> [ Mastodon username ]
          | None -> [])
        @ (match m.twitch with
          | Some username -> [ Twitch username ]
          | None -> [])
        @
        match m.youtube with
        | Some username -> [ YouTube username ]
        | None -> [])
        @ (match m.bluesky with
          | Some username -> [ Bluesky username ]
          | None -> [])
        @ List.map
            (fun (o : other_social) -> Other { title = o.title; href = o.href })
            m.other_socials;
    }

  let decode data =
    let metadata = metadata_list_of_yaml data in
    Result.map (List.map of_metadata) metadata

  let all =
    Read_yaml.yaml_file decode "2027/people.yml"
    |> Read_yaml.Result.get_ok ~error:(fun (`Msg m) -> Invalid_argument m)

  let get_by_slug slug =
    try List.find (fun (speaker : t) -> speaker.slug = slug) all
    with Not_found ->
      Printf.printf "Could not find speaker with slug: %s\n" slug;
      Printf.printf "Available slugs: %s\n"
        (String.concat ", " (List.map (fun s -> s.slug) all));
      raise Not_found
end

module RecommendedEvents = struct
  type event = { name : string; logo_url : string; url : string }

  let all : event list = []
end

module Sessions = struct
  type link = { title : string; url : string } [@@deriving of_yaml]
  type slide_source = LocalFile of string | ExternalUrl of string

  type metadata = {
    slug : string;
    title : string;
    speakers : string list;
    abstract : string;
    kind : string;
    links : link list;
    slides : string option;
    youtube_video : string option;
    watch_ocaml_org_video : string option;
    meta_description : string option; [@default None]
  }
  [@@deriving of_yaml]

  type metadata_list = metadata list [@@deriving of_yaml]
  type kind = Workshop | Talk

  type t = {
    slug : string;
    title : string;
    speakers : People.t list;
    abstract : string;
    abstract_plain : string;
    kind : kind;
    links : link list;
    slides : slide_source option;
    youtube_video : string option;
    watch_ocaml_org_video : string option;
    meta_description : string option;
  }

  let of_metadata (m : metadata) : t =
    {
      slug = m.slug;
      title = m.title;
      speakers = m.speakers |> List.map People.get_by_slug;
      abstract =
        m.abstract
        |> Cmarkit.Doc.of_string ~strict:true
        |> Cmarkit_html.of_doc ~safe:false;
      abstract_plain = m.abstract;
      kind =
        (match m.kind with
        | "talk" -> Talk
        | "workshop" -> Workshop
        | t -> failwith ("session kind not recognized: " ^ t));
      links = m.links;
      slides =
        (match m.slides with
        | None -> None
        | Some s when String.length s > 8 && String.sub s 0 8 = "https://" ->
            Some (ExternalUrl s)
        | Some s when String.length s > 7 && String.sub s 0 7 = "http://" ->
            Some (ExternalUrl s)
        | Some s -> Some (LocalFile s));
      youtube_video = m.youtube_video;
      watch_ocaml_org_video = m.watch_ocaml_org_video;
      meta_description = m.meta_description;
    }

  let decode data =
    let metadata = metadata_list_of_yaml data in
    Result.map (List.map of_metadata) metadata

  let url slug = "/2027/" ^ slug ^ "/"

  let all =
    Read_yaml.yaml_file decode "2027/sessions.yml"
    |> Read_yaml.Result.get_ok ~error:(fun (`Msg m) -> Invalid_argument m)
end

let speakers =
  People.all (* FIXME: incorrect because there's also volunteers listed here *)

module Sponsors = struct
  type reason =
    | PlatinumSponsor
    | GoldSponsor
    | BronzeSponsor
    | Sponsor
    | VolunteerOrOrganizer

  type sponsor = {
    name : string;
    logo_url : string;
    url : string;
    reason : reason;
  }

  let all : sponsor list =
    [
      {
        name = "OCaml Software Foundation";
        logo_url = "/2027/sponsors/ocsf.svg";
        url = "https://ocaml-sf.org";
        reason = GoldSponsor;
      };
      {
        name = "Jane Street";
        logo_url = "/2027/sponsors/jane-street.png";
        url = "https://www.janestreet.com";
        reason = BronzeSponsor;
      };
      {
        name = "Tarides";
        logo_url = "/2027/sponsors/tarides.svg";
        url = "https://tarides.com";
        reason = VolunteerOrOrganizer;
      };
    ]
end

module Schedule = struct
  (* 2027 is single track on both days, so each row is one slot rather than
     one column per room. [kind] is one of "talk", "keynote", "workshop" or
     "break" and only affects styling. [slug] links to a session page once
     the session exists in sessions.yml. [note] is a short extra line, e.g.
     the time in another time zone. *)
  type schedule_row = {
    time : string;
    event : string;
    speaker : string option;
    slug : string option;
    kind : string option;
    note : string option;
  }
  [@@deriving of_yaml]

  type schedule = { date : string; schedule : schedule_row list }
  [@@deriving of_yaml]

  let day_one =
    Read_yaml.yaml_file schedule_of_yaml "2027/schedule/2027-01-25.yaml"
    |> Read_yaml.Result.get_ok ~error:(fun (`Msg m) -> Invalid_argument m)

  let day_two =
    Read_yaml.yaml_file schedule_of_yaml "2027/schedule/2027-01-26.yaml"
    |> Read_yaml.Result.get_ok ~error:(fun (`Msg m) -> Invalid_argument m)
end
