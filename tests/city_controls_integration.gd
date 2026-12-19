extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func press(key: Key) -> void:
    var input := InputEventKey.new()
    input.physical_keycode = key
    input.pressed = true
    root.push_input(input)
    input.pressed = false
    root.push_input(input)

func run() -> void:
    var world := (load("res://scenes/line_1_stations.tscn") as PackedScene).instantiate()
    root.add_child(world)
    var route = world.get_node("FullLine1")
    if not route.built: await route.route_ready
    var observer = world.get_node("Observer")
    if not observer.has_method("controls_context"):
        expect(false,"startup scene attaches the real Tab control reference")
        quit(1)
        return
    var panel = observer.controls_reference
    expect(not panel.opened,"F5 starts with help closed")
    expect(observer.controls_context() == "line_walk","automatic train does not take the player's camera")
    press(KEY_TAB)
    expect(panel.opened,"Tab opens help from Line 1")
    press(KEY_TAB)
    expect(not panel.opened,"second Tab closes help")
    route.borough_map.set_open(true)
    press(KEY_TAB)
    expect(not panel.opened,"Tab on main map is reserved for UI focus")
    route.borough_map.set_open(false)
    observer.ride.take_controls()
    expect(observer.controls_context() == "line_drive","driver help context")
    var direction: int = observer.ride.direction
    var old_car: int = observer.ride.focus_car
    press(KEY_TAB)
    expect(panel.opened and observer.ride.focus_car == old_car,"Tab doesn't change car or camera")
    press(KEY_C)
    expect(observer.ride.focus_car != old_car and observer.ride.direction == direction,"C changes car when driving")
    world.queue_free()
    await process_frame
    var manhattan := (load("res://scenes/manhattan_preview.tscn") as PackedScene).instantiate()
    root.add_child(manhattan)
    if not manhattan.network_built: await manhattan.network_ready
    manhattan.borough_map.set_open(false)
    var help = manhattan.controls_reference
    expect(not help.opened,"Manhattan starts with help closed")
    press(KEY_TAB)
    expect(help.opened and manhattan.controls_context() == "manhattan_walk","Tab opens Manhattan walking keys")
    manhattan.borough_map.set_open(true)
    expect(not help.opened,"opening the map dismisses the contextual help")
    expect(not manhattan.selector.visible and not manhattan.transfer_hud.visible,
        "glass map does not show the station picker or walking hint underneath")
    manhattan.borough_map.set_open(false)
    expect(manhattan.selector.visible and manhattan.transfer_hud.visible,
        "station picker and walking hint return together after closing the map")
    print("Both scene controls: %d checks, %d failures." % [checks,failures])
    quit(failures)
