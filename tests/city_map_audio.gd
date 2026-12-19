extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func press(key: Key, shift := false) -> void:
    for down in [true,false]:
        var event := InputEventKey.new()
        event.physical_keycode = key
        event.keycode = key
        event.shift_pressed = shift
        event.pressed = down
        root.push_input(event,true)

func run() -> void:
    var scene = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    var mixer = scene.find_child("CitySound",true,false)
    expect(mixer != null,"city scene has its own audio source")
    if mixer == null:
        quit(1)
        return
    var config := "user://city-map-audio-test-%d.cfg" % OS.get_process_id()
    mixer.settings_file = config
    var map = scene.borough_map
    var control = map.audio_control
    var slider: HSlider = control.slider
    mixer._set_volume(80)
    expect(not control.is_visible_in_tree() and not map.opened,"street startup has no volume slider")
    press(KEY_M)
    await process_frame
    expect(control.is_visible_in_tree() and map.opened,"slider on main map")
    var point := slider.get_global_rect().get_center()
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = point
        event.global_position = point
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event,true)
    await process_frame
    expect(slider.value >= 46.0 and slider.value <= 54.0,"mouse click changes volume")
    var index := AudioServer.get_bus_index(mixer._bus)
    expect(index > 0 and not AudioServer.is_bus_mute(index),"city sounds use a working bus")
    expect(is_equal_approx(AudioServer.get_bus_volume_db(index),linear_to_db(pow(slider.value/100.0,1.6))),"volume changes actual bus gain")
    expect(mixer._station.playing and mixer._roll.bus == mixer._bus and mixer._foot.bus == mixer._bus,"loop and movement sound on game bus")
    slider.value = 0.0
    expect(AudioServer.is_bus_mute(index),"zero mutes game")
    press(KEY_M,true)
    expect(not AudioServer.is_bus_mute(index) and slider.value>0.0 and map.opened,"Shift+M restores last volume without closing map")
    mixer._process(.25)
    var cfg := ConfigFile.new()
    expect(cfg.load(config) == OK and float(cfg.get_value("sound","volume",0)) == slider.value,"volume persisted")
    press(KEY_M)
    expect(not map.opened and not control.is_visible_in_tree(),"hidden outside map")
    press(KEY_M)
    expect(map.opened and control.is_visible_in_tree(),"M opens map with same slider")
    var bus_name: StringName = mixer._bus
    scene.queue_free()
    await process_frame
    await process_frame
    expect(AudioServer.get_bus_index(bus_name) == -1,"scene cleans up audio bus")
    if FileAccess.file_exists(config): DirAccess.remove_absolute(ProjectSettings.globalize_path(config))
    print("City map audio: ",checks," checks, ",failures," failures.")
    quit(failures)
