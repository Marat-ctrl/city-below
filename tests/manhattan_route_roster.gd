extends SceneTree

const Feed := preload("res://scripts/manhattan/map_service_feed.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var main: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json"))
    var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_line_descriptions.json"))
    var outside := Feed.read_outer()
    var city := Feed.read_city()
    expect(city.lines.size() == 28 and city.stations.size() == 475,"city atlas has 28 route IDs and 475 station records")
    var overview := Feed.make_service(city)
    var expanded := {}
    for minute in 40:
        for record: Dictionary in Feed.outer_markers(overview): expanded[record.route] = true
        overview.advance(60.0)
    expect(expanded.size() == 28,"all city routes have animated map traffic")
    var ids := {}
    for route: Dictionary in main.lines+outside.lines:
        var key: String = route["id"]
        expect(not ids.has(key) and catalog.lines.has(key),"unique route with official description: "+key)
        ids[key] = true
    expect(ids.size() == 28 and not ids.has("SI"),"all subway identifiers, no separate Staten Island Railway")
    for route: String in ["6X","7X","FX","GS","FS","H","G"]:
        expect(ids.has(route),"special service represented: "+route)
    var service := Feed.make_service(outside)
    var seen := {}
    var identities := {}
    var reversed := {}
    for tick in 1600:
        for record: Dictionary in Feed.outer_markers(service):
            var key: String = "%s/%d" % [record.route,record.direction]
            seen[key] = true
            var id: String = record.id
            if identities.has(id) and int(identities[id]) != int(record.direction):
                reversed[record.route] = true
            identities[id] = record.direction
        service.advance(5.0)
    expect(seen.size() == 6 and reversed.size() == 3,"all three extra map services travel both ways and reverse")
    var manhattan_ids := {}
    for row in main.stations: manhattan_ids[str(row.id)] = true
    for row: Dictionary in outside.stations:
        expect(not manhattan_ids.has(row.id) and row.overview_only,"outside station cannot be selected as 3D")
    print("Subway route roster: %d IDs, %d map-only services, %d checks, %d failures." %
        [ids.size(),outside.lines.size(),checks,failures])
    quit(failures)
