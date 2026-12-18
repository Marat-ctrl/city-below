extends RefCounted

const STATIONS := "res://data/manhattan_station_evidence.json"
const ENTRANCES := "res://data/manhattan_public_entrances.json"
const GROUND := "res://data/manhattan_ground.json"
const LEVELS := "res://data/manhattan_levels.json"
const TRANSFERS := "res://data/manhattan_transfer_evidence.json"

var ground_by_station: Dictionary = {}
var public_levels: Dictionary = {}

var profiles: Dictionary = {}
var entries: Array = []
var passages: Dictionary = {}
var entrances_by_complex: Dictionary[String, Array] = {}

func load_all() -> void:
    profiles = _json(STATIONS).get("profiles",{})
    entries = _json(ENTRANCES).get("entries",[])
    passages = _json(TRANSFERS).get("profiles",{})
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

func add_city_profiles(stops: Array) -> void:
    for station: Dictionary in stops:
        var id := String(station["id"])
        var raw: Dictionary = station.get("city_evidence",{})
        if profiles.has(id) or raw.is_empty(): continue
        var strength := String(raw.get("layout_confidence",""))
        var confidence := "official_structure"
        if strength == "documented_public_layout": confidence = "documented_layout"
        if strength == "historical_public_layout": confidence = "historical_public"
        var detail := String(raw.get("detail",raw.get("public_level_evidence","")))
        if detail.is_empty(): detail = "Тип станции из открытого справочника MTA; геометрия в игре условная."
        var source_list: Array = raw.get("sources",[])
        if source_list.is_empty():
            source_list = [{"label":"MTA Subway Stations","url":"https://data.ny.gov/d/39hk-dx4f"}]
        profiles[id] = {"confidence":confidence,"detail":detail,"sources":source_list}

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
    var key := "%s|%s" % [a,b] if a < b else "%s|%s" % [b,a]
    return passages.get(key,{})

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
