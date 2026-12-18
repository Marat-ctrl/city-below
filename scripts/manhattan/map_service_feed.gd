extends RefCounted

const Service := preload("res://scripts/manhattan/network_service.gd")
const CAPE := Vector2(40.70078,-74.01419)
const CITY_GAME := "res://data/nyc_subway_overview.json"
const OUTER_GAME := "res://data/outer_shuttles.json"

static func project(lat: float, lon: float) -> Vector3:
    return Vector3((lon-CAPE.y)*111320.0*cos(deg_to_rad(CAPE.x)),0.0,-(lat-CAPE.x)*111047.0)

static func read_outer() -> Dictionary:
    if not FileAccess.file_exists(OUTER_GAME): return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTER_GAME))
    return data if data is Dictionary else {}

static func read_city() -> Dictionary:
    if FileAccess.file_exists(CITY_GAME):
        var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CITY_GAME))
        if data is Dictionary: return data
    return read_outer()

static func geometry_lines(lines: Array) -> Array:
    var result := lines.duplicate(true)
    var path := "res://data/manhattan_gtfs_paths.json"
    if not FileAccess.file_exists(path): return result
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not raw is Dictionary: return result
    var corrections: Dictionary = raw.get("routes",{})
    for line: Dictionary in result:
        if line.get("overview_only",false) or not corrections.has(line["id"]): continue
        var route: Dictionary = corrections[line["id"]]
        var paths: Array = route.get("paths",[])
        var calls: Array = route.get("calls",[])
        if paths.is_empty() or calls.size() != paths.size(): continue
        var indexed := {}
        var valid := true
        for index in paths.size():
            if paths[index].size() < 2 or calls[index].size() < 2:
                valid = false
                break
            indexed[index] = calls[index]
        if not valid: continue
        line["paths"] = paths
        line["path_call_ids"] = indexed
        line["verified_substitution"] = true
    return result

static func make_service(data: Dictionary) -> RefCounted:
    var feed := Service.new()
    var lines := game_lines(geometry_lines(data.get("lines",[])))
    for line: Dictionary in lines:
        if not line.get("overview_only",false): continue
        var route_stops: Array = line.get("stops",[])
        var termini := []
        var authored := {}
        for variant in line.get("path_variants",[]).size():
            var pattern: Array = line["path_variants"][variant].get("stops",[])
            if pattern.size() < 2: continue
            authored[variant] = pattern
            termini.append_array([pattern[0],pattern[-1]])
        if route_stops.size() >= 2:
            termini.append_array([route_stops[0],route_stops[-1]])
        if not authored.is_empty(): line["path_call_ids"] = authored
        if not termini.is_empty(): line["turnback_stops"] = termini
    feed.build(lines,data.get("stations",[]),project,Callable())
    return feed

static func outer_markers(feed: RefCounted) -> Array:
    var rows: Array = feed.map_snapshot(false)
    for row: Dictionary in rows:
        row["overview_only"] = true
    return rows

static func game_lines(lines: Array) -> Array:
    var result := lines.duplicate(true)
    var path := "res://data/manhattan_service_calls.json"
    if not FileAccess.file_exists(path): return result
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not raw is Dictionary: return result
    var recipes: Dictionary = raw.get("routes",{})
    for line: Dictionary in result:
        if line.get("verified_substitution",false): continue
        var calls := {}
        var trim_ends := {}
        var paths: Array = line.get("paths",[])
        for profile: Dictionary in recipes.get(line["id"],[]):
            var index := int(profile.get("index",-1))
            var ordered: Array = profile.get("ordered_stop_ids",[])
            if index < 0 or index >= paths.size() or ordered.size() < 2: continue
            var source: Array = paths[index]
            if source.size() != int(profile.get("point_count",-1)): continue
            if source[0] != profile.get("first",[]) or source[-1] != profile.get("last",[]): continue
            calls[index] = ordered
            if profile.get("known_wrong_branch_after_last_call",false): trim_ends[index] = true
        if not calls.is_empty(): line["path_call_ids"] = calls
        if not trim_ends.is_empty(): line["trim_bad_tail"] = trim_ends
    return result
