extends SceneTree

var player := Vector2(40.7096, -74.0087)
var failures := 0
var checks := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1

func press(map: CanvasLayer, keycode: Key, shift := false) -> void:
    var key := InputEventKey.new()
    key.pressed = true
    key.physical_keycode = keycode
    key.shift_pressed = shift
    map._input(key)

func in_bounds(markers: Control) -> int:
    var count := 0
    for train in markers.trains:
        var projection: Vector2 = markers.project_point.call(train.point)
        if Rect2(Vector2.ZERO, markers.size).has_point(projection):
            count += 1
    return count

func run() -> void:
    var script := load("res://scripts/manhattan/borough_map.gd") as GDScript
    if script == null:
        quit(1)
        return
    var map: CanvasLayer = script.new()
    check(map.has_method("set_train_positions"), "map exposes simulation position input")
    if failures > 0:
        map.free()
        quit(failures)
        return
    var borough := JSON.parse_string(FileAccess.get_file_as_string("res://data/manhattan_network.json")) as Dictionary
    map.setup(borough.lines, borough.stations, func() -> Vector2: return player, false)
    map.set_train_positions([
        {"id":"r142-lower-manhattan", "route":"3", "lat":40.7124, "lon":-74.0091},
        {"id":"a-local", "route":"A", "color":"#0039a6", "lat":40.7105, "lon":-74.0089},
        {"id":"far", "route":"A", "lat":40.82, "lon":-73.95},
        {"id":"invalid", "route":"X", "lat":180.1, "lon":-74.0},
        {"id":"invalid2", "route":"X", "lat":NAN, "lon":-74.0},
        null,
    ])
    root.size = Vector2i(1100, 680)
    root.add_child(map)
    await process_frame
    var mini: Control = map.get_node("Minimap")
    check(not map.opened and mini.visible, "minimap is visible during gameplay")
    var bottom_margin := 70.0 * maxf(1.0, float(mini.ui_scale))
    check(is_equal_approx(mini.position.x,18.0) and absf(root.get_visible_rect().size.y-mini.position.y-mini.size.y-bottom_margin)<1.0, "minimap uses a safe lower-left margin")
    check(mini.size.x>=290 and mini.size.y>=210, "minimap is comfortably enlarged")
    check(float(mini.chart.ink.PIXELS_PER_KM)>250.0, "minimap is zoomed in more closely")
    check(mini.mouse_filter == Control.MOUSE_FILTER_IGNORE, "minimap does not intercept game input")
    var mini_center: Vector2 = mini.chart.size * 0.5
    check(mini.chart.project(mini.chart.map_center).distance_to(mini_center) < 0.01, "player marks the center of the minimap")
    check(mini.chart.trains.size() == 3, "valid pre-ready positions appear, invalid and nonfinite rows are ignored")
    check(in_bounds(mini.chart.markers) == 2, "offscreen train is clipped from minimap")
    check(map._surface.train_markers.trains[0].color == Color("#d82233"), "unknown color uses route network color")
    check(map._surface.train_markers.trains[1].color == Color("#0039a6"), "explicit color overrides route color")
    var old_center: Vector2 = mini.chart.map_center
    player = Vector2(40.711, -74.006)
    map._process(0.1)
    check(old_center.distance_to(mini.chart.map_center) > 0.20, "minimap pans as player moves even when M map is closed")
    var gps: Vector2 = mini.chart.map_center
    check(mini.chart.project(gps).distance_to(mini_center) < 0.01, "player remains centered after movement")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        var mini_frame := root.get_texture().get_image()
        if "--screens" in OS.get_cmdline_user_args(): mini_frame.save_png("res://minimap.png")
        var player_screen := Vector2i(mini.position + mini.chart.position + mini_center)
        var pixel := mini_frame.get_pixelv(player_screen)
        check(pixel.b > 0.9 and pixel.g > 0.9, "screenshot has bright centered player dot")
        var train_screen := Vector2i(mini.position + mini.chart.position + mini.chart.project(mini.chart.trains[0].point))
        var train_pixel := mini_frame.get_pixelv(train_screen)
        check(train_pixel.r > 0.75 and train_pixel.g < 0.45, "screenshot has a red route marker at its geographic projection")
    press(map, KEY_M, true)
    check(not map.opened and mini.visible, "Shift+M does not toggle the map")
    press(map, KEY_M)
    await process_frame
    check(map.opened and not mini.visible, "minimap yields to full map")
    check(in_bounds(map._surface.train_markers) == 3, "full M map shows all in-bounds trains")
    check(map._surface.train_markers.mouse_filter == Control.MOUSE_FILTER_IGNORE, "train markers do not intercept station selection")
    var station_center: Vector2 = map._surface.project(map._surface.stations[0].point)
    map._surface._select_station(station_center)
    check(map._surface.selected_index >= 0, "station click still works with train layer present")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        if "--screens" in OS.get_cmdline_user_args(): root.get_texture().get_image().save_png("res://full_train_map.png")
    map.set_train_positions([])
    check(map._surface.train_markers.trains.is_empty() and mini.chart.trains.is_empty(), "empty snapshot clears both layers")
    press(map, KEY_ESCAPE)
    check(not map.opened and mini.visible, "Escape restores minimap")
    player = Vector2(INF, NAN)
    map._process(0.1)
    check(not mini.visible, "unknown player position hides minimap")
    player = Vector2(40.728, -73.999)
    map._process(0.1)
    check(mini.visible, "valid position restores minimap")
    map.setup(borough.lines, borough.stations, func() -> Vector2: return player, true)
    var hud_scale := clampf(root.get_visible_rect().size.x / 1280.0, 0.68, 1.35)
    check(mini.position.y >= ceilf(133.0 * hud_scale) + 10, "option reserves Line 1 HUD space")
    map.queue_free()
    await process_frame
    print("%d checks, %d failures." % [checks, failures])
    quit(failures)
