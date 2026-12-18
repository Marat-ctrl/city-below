extends RefCounted

const CityFeed := preload("res://scripts/manhattan/map_service_feed.gd")
const SIR := "res://data/nyc_sir_overview.json"
const STATIONS := "res://data/nyc_outer_station_evidence.json"
const TRANSFERS := "res://data/nyc_public_transfers.json"
const ENTRANCES := "res://data/nyc_outer_public_entrances.json"
const SUTPHIN_UPPER := "G06"
const SUTPHIN_LOWER := "G06-JZ"
const SUTPHIN_RISE := 5.273675 # MTA public escalator asset inventory ES436 and ES437.
const SUTPHIN_TRANSFER_SOURCE := "https://data.ny.gov/resource/94fv-bak7.json?station_complex_mrn=279"
const JAMAICA_UPPER := "G05"
const JAMAICA_LOWER := "G05-JZ"
const JAMAICA_E_TO_MEZZANINE := 3.3528 # Public 153rd St escalators ES443/444: 11 ft.
const JAMAICA_JZ_TO_MEZZANINE := 8.5344 # ES441/442: 28 ft to the same mezzanine.
const JAMAICA_RISE := JAMAICA_JZ_TO_MEZZANINE-JAMAICA_E_TO_MEZZANINE
const JAMAICA_TRANSFER_SOURCE := "https://data.ny.gov/resource/94fv-bak7.json?station_complex_mrn=278"

const LEXINGTON_LOCAL := "629"
const LEXINGTON_EXPRESS := "629-45"
const LEXINGTON_BROADWAY := "R11"
const LEXINGTON_LOCAL_TO_EXPRESS := 15.24 # Public escalators ES211 and ES212: 50 ft.
const LEXINGTON_LOCAL_TO_BROADWAY := 5.7912 # Public escalator ES215: 19 ft.
const LEXINGTON_SOURCE := "https://data.ny.gov/resource/94fv-bak7.json?station_complex_mrn=613"



static func read(path: String) -> Dictionary:
    if not FileAccess.file_exists(path): return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return data if data is Dictionary else {}

static func assemble(manhattan: Dictionary) -> Dictionary:
    var wide := CityFeed.read_city()
    var railway := read(SIR)
    var verified: Dictionary = read(STATIONS).get("stations",{})
    var stations: Array[Dictionary] = []
    var lookup := {}
    for value: Dictionary in manhattan.get("stations",[]):
        var station := value.duplicate(true)
        station["borough"] = "M"
        stations.append(station)
        lookup[station["id"]] = station
    for value: Dictionary in wide.get("stations",[]) + railway.get("stations",[]):
        var id := String(value["id"])
        if lookup.has(id):
            var existing: Dictionary = lookup[id]
            for route in value.get("routes",[]):
                if route not in existing["routes"]:
                    existing["routes"].append(route)
            continue
        var station := value.duplicate(true)
        station.erase("overview_only")
        var detail: Dictionary = verified.get(id,{})
        if not detail.is_empty():
            station["city_evidence"] = detail
        if id.begins_with("S") and "SI" in station.get("routes",[]):
            station["borough"] = "SI"
        stations.append(station)
        lookup[id] = station
    var sutphin_decks := _split_archer(stations,lookup,SUTPHIN_UPPER,SUTPHIN_LOWER,SUTPHIN_RISE,SUTPHIN_TRANSFER_SOURCE)
    var jamaica_decks := _split_archer(stations,lookup,JAMAICA_UPPER,JAMAICA_LOWER,JAMAICA_RISE,JAMAICA_TRANSFER_SOURCE)
    var lexington_decks := _split_lexington(stations,lookup)
    var lines: Array = wide.get("lines",[]) + railway.get("lines",[])
    lines = lines.duplicate(true)
    for line: Dictionary in lines:
        line["traffic_source"] = "city_3d"
        line.erase("overview_only")
        line["full_city_geometry"] = true
        var calls := {}
        var termini := []
        for i in line.get("path_variants",[]).size():
            var pattern: Array = line["path_variants"][i].get("stops",[])
            if pattern.size() < 2: continue
            var variant: Dictionary = line.path_variants[i]
            var route := String(line.id)
            if route in ["J","Z"]:
                if sutphin_decks: _replace_stop(pattern,SUTPHIN_UPPER,SUTPHIN_LOWER)
                if jamaica_decks: _replace_stop(pattern,JAMAICA_UPPER,JAMAICA_LOWER)
            if lexington_decks and uses_lexington_express(route,String(variant.get("id",""))):
                _replace_stop(pattern,LEXINGTON_LOCAL,LEXINGTON_EXPRESS)
            calls[i] = pattern
            if String(line["id"]) == "Q":
                _extend_96_street(line["paths"][i],pattern,lookup.get("Q05",{}))
            termini.append_array([pattern[0],pattern[-1]])
        if not calls.is_empty(): line["path_call_ids"] = calls
        if not termini.is_empty(): line["turnback_stops"] = termini
    var transfers: Array = manhattan.get("transfers",[]).duplicate(true)
    if sutphin_decks:
        transfers.append({"from":SUTPHIN_UPPER,"to":SUTPHIN_LOWER,"kind":"paid"})
    if jamaica_decks:
        transfers.append({"from":JAMAICA_UPPER,"to":JAMAICA_LOWER,"kind":"paid"})
    if lexington_decks:
        transfers.append({"from":LEXINGTON_LOCAL,"to":LEXINGTON_EXPRESS,"kind":"paid"})
    for link: Dictionary in read(TRANSFERS).get("transfers",[]):
        if link.get("kind") == "paid" and link.get("bidirectional",false):
            var a: String = link.get("from","")
            var b: String = link.get("to","")
            if lookup.has(a) and lookup.has(b):
                transfers.append(link)
    return {"stations":stations,"lines":lines,"transfers":transfers}

static func _split_archer(stations: Array[Dictionary], lookup: Dictionary, upper_id: String,
        lower_id: String, rise: float, source: String) -> bool:
    if not lookup.has(upper_id): return false
    var upper: Dictionary = lookup[upper_id]
    if not upper.routes.has("E") or not upper.routes.has("J"): return false
    upper["public_routes"] = upper.routes.duplicate()
    upper["routes"] = ["E"]
    var lower := upper.duplicate(true)
    lower["id"] = lower_id
    lower["public_stop_id"] = upper_id
    lower["routes"] = ["J","Z"]
    lower["rail_level_offset"] = -rise
    for deck: Dictionary in [upper,lower]:
        var profile: Dictionary = deck.get("city_evidence",{})
        profile["form"] = "island"
        profile["tracks"] = 2
        profile["public_level_evidence"] = source
        deck["city_evidence"] = profile
    stations.append(lower)
    lookup[lower_id] = lower
    return true

static func _split_lexington(stations: Array[Dictionary], lookup: Dictionary) -> bool:
    if not lookup.has(LEXINGTON_LOCAL) or not lookup.has(LEXINGTON_BROADWAY): return false
    var upper: Dictionary = lookup[LEXINGTON_LOCAL]
    if not upper.routes.has("6") or not upper.routes.has("5"): return false
    upper["public_routes"] = upper.routes.duplicate()
    upper["routes"] = ["4","6","6X"]
    var lower := upper.duplicate(true)
    lower["id"] = LEXINGTON_EXPRESS
    lower["public_stop_id"] = LEXINGTON_LOCAL
    lower["routes"] = ["4","5"]
    lower["city_evidence"] = {"form":"side","tracks":2,"public_level_evidence":LEXINGTON_SOURCE}
    stations.append(lower)
    lookup[LEXINGTON_EXPRESS] = lower
    return true

static func _replace_stop(pattern: Array, current: String, deck: String) -> void:
    for i in pattern.size():
        if pattern[i] == current: pattern[i] = deck

static func is_archer_deck(id: String) -> bool:
    return id in [SUTPHIN_UPPER,SUTPHIN_LOWER,JAMAICA_UPPER,JAMAICA_LOWER]


static func uses_lexington_express(route: String, variant: String) -> bool:
    return route=="5" or (route=="4" and variant!="overnight_local_new_lots")

static func public_stops(stations: Array) -> Array:
    var official: Array = []
    for stop: Dictionary in stations:
        if stop.has("public_stop_id"): continue
        if stop.has("public_routes"):
            var merged := stop.duplicate()
            merged["routes"] = stop.public_routes
            official.append(merged)
        else:
            official.append(stop)
    return official

static func entrances() -> Array:
    return read(ENTRANCES).get("entries",[])

static func _extend_96_street(path: Array, pattern: Array, station: Dictionary) -> void:
    if path.size() < 3 or station.is_empty(): return
    var corner := [station["lat"],station["lon"]]
    if String(pattern[-1]) == "Q05" and _short_end_gap(path[-1],corner):
        path.append(corner)
    elif String(pattern[0]) == "Q05" and _short_end_gap(path[0],corner):
        path.push_front(corner)

static func _short_end_gap(endpoint: Array, station: Array) -> bool:
    var a := CityFeed.project(endpoint[0],endpoint[1])
    var b := CityFeed.project(station[0],station[1])
    var gap := a.distance_to(b)
    # The published Q shape ends a little short of its public platform.
    # This straight game lead reaches the station dot; it is not a switch layout.
    return gap > 30.0 and gap < 135.0
