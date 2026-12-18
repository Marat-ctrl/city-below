extends SceneTree

var checks := 0
var failures := 0
var travel_calls := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1

func run() -> void:
    var script := load("res://scripts/manhattan/borough_map.gd") as GDScript
    if script == null:
        quit(1)
        return
    var map: CanvasLayer = script.new()
    check(map.has_method("set_outer_services"), "outer services can be configured independently")
    if failures > 0:
        map.free()
        quit(failures)
        return
    var network := JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json")) as Dictionary
    var official := JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_public_entrances.json")) as Dictionary
    map.setup(network.lines, network.stations, func() -> Vector2: return Vector2(40.7096, -74.0087))
    var three: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/outer_shuttles.json"))
    map.set_outer_services(three.lines,three.stations)
    map.set_evidence(official.entries, {})
    map.set_entrance_travel(func(_row: Dictionary) -> bool:
        travel_calls += 1
        return true
    )
    map.set_train_positions([
        {"id":"core", "route":"3", "lat":40.7124, "lon":-74.0091},
        {"id":"outer-g", "route":"G", "lat":40.688, "lon":-73.976, "overview_only":true},
        {"id":"outer-h", "route":"H", "lat":40.580, "lon":-73.825, "overview_only":true},
        {"id":"outer-fs", "route":"FS", "lat":40.669, "lon":-73.956, "overview_only":true}
    ])
    root.size = Vector2i(1280, 800)
    root.add_child(map)
    await process_frame
    map.open_overview()
    await process_frame
    var surface: Control = map._surface
    var mini: Control = map.get_node("Minimap")
    var manhattan_scale: float = surface._scale()
    var manhattan_center: Vector2 = surface.map_center
    check(not map.outer_services_visible and surface.routes.size() == 25, "default remains Manhattan")
    check(surface.outer_routes.size() == 3 and surface.outer_stations.size() == 30, "official optional layer auto-loads 3 routes / 30 stops")
    check(map._outer_toggle.visible, "main toolbar exposes optional map")
    check(surface.train_markers.trains.size() == 1 and mini.chart.trains.size() == 1, "outer trains excluded by default")
    check(surface.entrances.size() == official.entries.size(), "official entrances still indexed")
    map._outer_toggle.button_pressed = true
    await process_frame
    check(map.outer_services_visible and surface._scale() < manhattan_scale, "optional map fits added geographic extent")
    check(surface.train_markers.trains.size() == 4 and mini.chart.trains.size() == 1, "outer trains appear in wide map only")
    var minimap_routes := {}
    for ribbon in mini.chart.ink.ribbons:
        minimap_routes[ribbon.route] = true
    check(minimap_routes.size() == 25 and not minimap_routes.has("H"), "minimap never receives map-only outer shapes")
    var rockaway_at := Vector2.ZERO
    for stop in surface.outer_stations:
        if stop.id == "H15":
            rockaway_at = surface.project(stop.point)
    check(Rect2(Vector2.ZERO, surface.size).has_point(rockaway_at) and rockaway_at != Vector2.ZERO, "Rockaway terminal fits visible area")
    surface._select_station(rockaway_at)
    check(map.opened and travel_calls == 0, "outer station click is not a teleport")
    check(map._details.text.contains("Rockaway") and map._details.text.contains("только карта"), "outer station shows explicit scope")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://outer_services.png")
    map._outer_toggle.button_pressed = false
    await process_frame
    check(not map.outer_services_visible and surface._scale() == manhattan_scale and surface.map_center == manhattan_center, "toggle restores Manhattan fit")
    check(surface.train_markers.trains.size() == 1, "outer train markers switch off immediately")
    map._entrance_list_toggle.pressed.emit()
    check(map._entrance_list.item_count == official.entries.size(), "outer toggle does not rewrite entrance records")
    map.set_outer_services([],[])
    check(not map._outer_toggle.visible and surface.outer_stations.is_empty(), "absent optional data leaves base map intact")
    print("%d checks, %d failures." % [checks, failures])
    quit(failures)
