extends SceneTree

var checks := 0
var failures := 0
var mode := "line_walk"
var modal_open := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1

func press(panel: CanvasLayer, keycode: Key, repeats := false, shift := false) -> void:
    var key := InputEventKey.new()
    key.pressed = true
    key.echo = repeats
    key.physical_keycode = keycode
    key.shift_pressed = shift
    panel._input(key)

func run() -> void:
    var script := load("res://scripts/controls_reference.gd") as GDScript
    if script == null:
        print("FAIL control reference script is available")
        quit(1)
        return
    var panel: CanvasLayer = script.new()
    panel.setup(func() -> String: return mode, func() -> bool: return modal_open)
    root.size = Vector2i(1280, 800)
    root.add_child(panel)
    await process_frame
    check(not panel.opened and not panel.get_node("ControlReference").visible, "controls start closed")
    press(panel, KEY_TAB, false, true)
    check(not panel.opened, "Shift+Tab remains GUI navigation")
    press(panel, KEY_TAB)
    check(panel.opened and panel.get_node("ControlReference").visible, "plain Tab opens help")
    press(panel, KEY_TAB, true)
    check(panel.opened, "held Tab does not toggle again")
    check(panel.get_node("ControlReference").key_names().has("T"), "Line 1 foot controls include the cab")
    check(panel.get_node("ControlReference").position.y > 135, "Line 1 panel clears existing top-left HUD")
    mode = "line_drive"
    await process_frame
    check(panel.get_node("ControlReference").key_names().has("C"), "driving help advertises the reassigned wagon key")
    check(not panel.get_node("ControlReference").key_names().has("WASD"), "driving context does not show walking keys")
    mode = "line_fly"
    await process_frame
    check(panel.get_node("ControlReference").key_names().has("E / Q"), "flight help includes ascent and descent")
    mode = "manhattan_walk"
    await process_frame
    check(panel.get_node("ControlReference").key_names().has("X"), "Manhattan walk includes the exit list")
    check(panel.get_node("ControlReference").position.y < 30, "Manhattan help uses free upper-left space")
    mode = "manhattan_street"
    await process_frame
    check(panel.get_node("ControlReference").key_names().has("E / X"), "surface mode indicates how to return to a station")
    modal_open = true
    await process_frame
    check(not panel.get_node("ControlReference").visible, "blocking modal suppresses reference")
    press(panel, KEY_TAB)
    check(panel.opened, "Tab passes through while map or popup is open")
    modal_open = false
    await process_frame
    check(panel.get_node("ControlReference").visible, "reference resumes after modal closes")
    var entry := LineEdit.new()
    root.add_child(entry)
    entry.grab_focus()
    press(panel, KEY_TAB)
    check(panel.opened, "focused text controls retain Tab")
    entry.release_focus()
    press(panel, KEY_TAB)
    check(not panel.opened, "second unmodified Tab hides reference")
    if DisplayServer.get_name() != "headless":
        mode = "line_fly"
        press(panel, KEY_TAB)
        await process_frame
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://tab_controls.png")
    print("%d checks, %d failures." % [checks, failures])
    quit(failures)
