extends SceneTree

var failures := 0
func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        print("FAIL ",label)
        failures += 1

func press(key: Key, shift := false) -> void:
    var input := InputEventKey.new()
    input.physical_keycode = key
    input.pressed = true
    input.shift_pressed = shift
    root.push_input(input)
    input.pressed = false
    root.push_input(input)

func run() -> void:
    var old := (load("res://scenes/line_1_stations.tscn") as PackedScene).instantiate()
    root.add_child(old)
    var extension = old.get_node("FullLine1")
    if not extension.built: await extension.route_ready
    for i in 6: await process_frame
    var sound = old.get_node("Sound")
    var was_muted: bool = sound.muted
    press(KEY_M)
    expect(extension.is_map_open(),"M opens map in line 1 scene")
    expect(sound.muted == was_muted,"M does not mute")
    press(KEY_M)
    expect(not extension.is_map_open(),"M closes Line 1 map")
    press(KEY_M,true)
    expect(not extension.is_map_open(),"Shift+M does not open map")
    expect(sound.muted != was_muted,"Shift+M mutes")
    press(KEY_M,true)
    old.queue_free()
    await process_frame
    await process_frame
    var preview := (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(preview)
    if not preview.network_built: await preview.network_ready
    preview.select_station(preview.by_id["A27"])
    var where: Vector2 = preview.position_on_map()
    expect(where.is_finite() and where.x>40.75 and where.x<40.77,"map location follows actual 42 St position")
    press(KEY_M)
    expect(preview.borough_map.opened,"M opens Manhattan map")
    press(KEY_ESCAPE)
    expect(not preview.borough_map.opened,"Escape closes Manhattan map")
    preview.queue_free()
    for i in 6: await process_frame
    print("M map / Shift+M audio: 8 checks, %d failures." % failures)
    quit(failures)
