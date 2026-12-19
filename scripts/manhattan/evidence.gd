extends RefCounted

const STATIONS := "res://data/manhattan_station_evidence.json"
const ENTRANCES := "res://data/manhattan_public_entrances.json"
const GROUND := "res://data/manhattan_ground.json"
const LEVELS := "res://data/manhattan_levels.json"
const TRANSFERS := "res://data/manhattan_transfer_evidence.json"
const CITY_TRANSFERS := "res://data/nyc_public_transfers.json"

# Entrance archive pins do not establish a step-free route to the platform.
const STREET_LIFT_REFERENCES := {
    "row-kc9g~z2dt_4y8r": "Broadway Plaza: лифт до вестибюля. В игре к S ведёт лестница.",
    "row-x3iq~d3qq-wk9j": "Есть лифт до вестибюля. Лифты до платформ MTA ещё строит.",
}

var ground_by_station: Dictionary = {}
var public_levels: Dictionary = {}

var profiles: Dictionary = {}
var entries: Array = []
var passages: Dictionary = {}
var entrances_by_complex: Dictionary[String, Array] = {}

func load_all() -> void:
    profiles = _json(STATIONS).get("profiles",{})
    entries = _json(ENTRANCES).get("entries",[])
    var transfer_data := _json(TRANSFERS)
    passages = transfer_data.get("profiles",{})
    _set_manhattan_signage(transfer_data.get("platform_signage",{}))
    var ground := _json(GROUND)
    ground_by_station = ground.get("stations", {})
    var ground_by_entrance: Dictionary = ground.get("entrances", {})
    public_levels = _json(LEVELS).get("stations", {})
    for id: String in profiles:
        if public_levels.has(id):
            profiles[id]["public_vertical"] = public_levels[id]
    entrances_by_complex.clear()
    for entry: Dictionary in entries:
        var entry_id := String(entry.get("id",""))
        if ground_by_entrance.has(entry_id):
            entry["ground_navd88_m"] = ground_by_entrance[entry_id]
        var complex := String(entry.get("complex",""))
        if complex.is_empty(): continue
        if not entrances_by_complex.has(complex):
            entrances_by_complex[complex] = []
        entrances_by_complex[complex].append(entry)

func _set_manhattan_signage(platforms: Dictionary) -> void:
    for key: String in passages:
        var names := {}
        var routes := {}
        for id: String in key.split("|"):
            var note: Dictionary = platforms.get(id,{})
            if note.is_empty(): continue
            names[id] = note.get("name","")
            routes[id] = " / ".join(note.get("routes",[]))
        passages[key]["platform_names"] = names
        passages[key]["platform_routes"] = routes

func add_city_profiles(stops: Array) -> void:
    var public_routes := {}
    var public_names := {}
    for station: Dictionary in stops:
        var id := String(station["id"])
        var raw: Dictionary = station.get("city_evidence",{})
        var routes: Array = raw.get("daytime_labels",[])
        if not routes.is_empty():
            public_routes[id] = " / ".join(routes)
            public_names[id] = String(raw.get("name",station.get("name","")))
        if profiles.has(id) or raw.is_empty(): continue
        var strength := String(raw.get("layout_confidence",""))
        var confidence := "official_structure"
        match strength:
            "documented_public_layout": confidence = "documented_layout"
            "official_public_levels": confidence = "public_layout_note"
            "historical_public_layout": confidence = "historical_public"
        var detail := String(raw.get("detail_ru",raw.get("detail","")))
        if detail.is_empty(): detail = "Тип станции из открытого справочника MTA; геометрия в игре условная."
        var source_list: Array = raw.get("public_layout_sources",raw.get("sources",[]))
        if source_list.is_empty():
            source_list = [{"label":"MTA Subway Stations","url":"https://data.ny.gov/d/39hk-dx4f"}]
        var profile := {"confidence":confidence,"detail":detail,"sources":source_list}
        if raw.has("public_platform_levels") and confidence != "historical_public":
            profile["public_vertical"] = {"public_platform_levels":int(raw["public_platform_levels"])}
        profiles[id] = profile
    _add_city_transfers(public_routes,public_names)

func _add_city_transfers(public_routes: Dictionary, public_names: Dictionary) -> void:
    for link: Dictionary in _json(CITY_TRANSFERS).get("transfers",[]):
        var a := String(link.get("from",""))
        var b := String(link.get("to",""))
        if a.is_empty() or b.is_empty() or a == b or not link.get("bidirectional",false): continue
        var key := _pair_key(a,b)
        if passages.has(key): continue
        var reference: Dictionary = link.get("public_layout_source",{})
        var source := String(reference.get("url",link.get("source","")))
        if source.is_empty(): continue
        passages[key] = {"alignment":"public_reference","source":source,
            "title":String(link.get("title",link.get("name",""))),
            "detail":String(link.get("detail_ru","")),
            "layout":String(link.get("layout","passage")),
            "platform_names":{a:public_names.get(a,""), b:public_names.get(b,"")},
            "platform_routes":{a:public_routes.get(a,""), b:public_routes.get(b,"")}}

func add_city_entrances(extra: Array) -> void:
    var seen := {}
    for entry: Dictionary in entries: seen[String(entry.get("id",""))] = true
    for entry: Dictionary in extra:
        var key := String(entry.get("id",""))
        var complex := String(entry.get("complex",""))
        if key.is_empty() or complex.is_empty() or seen.has(key): continue
        seen[key] = true
        entries.append(entry)
        if not entrances_by_complex.has(complex): entrances_by_complex[complex] = []
        entrances_by_complex[complex].append(entry)

func _json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path): return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return data if data is Dictionary else {}

func verified_profile(id: String) -> Dictionary:
    var profile: Dictionary = profiles.get(id,{})
    var confidence := String(profile.get("confidence","reference_only"))
    var sources: Array = profile.get("sources",[])
    return profile if confidence in ["documented_layout","public_photo"] and not sources.is_empty() else {}

func used_form(id: String) -> String:
    var candidate := String(verified_profile(id).get("form","side"))
    return candidate if candidate in ["side","island","dual"] else "side"

func pair(a: String, b: String) -> Dictionary:
    return passages.get(_pair_key(a,b),{})

func _pair_key(a: String, b: String) -> String:
    return "%s|%s" % [a,b] if a < b else "%s|%s" % [b,a]

func style_name(raw: String) -> String:
    match raw.to_lower():
        "rebuilt","contemporary","modern","second_avenue":
            return "modern"
        "deep","cavern","vault","vaulted":
            return "vault"
        "elevated","viaduct","open","surface":
            return "elevated"
        "ind","bmt","irt":
            return raw.to_lower()
    return ""
