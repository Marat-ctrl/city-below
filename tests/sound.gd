extends "res://tests/stations.gd"

func _test() -> void:
    root.size = Vector2i(1440,810)
    var scene = load("res://scenes/line_1_stations.tscn").instantiate()
    var sound = scene.get_node("Sound")
    var cfg := "user://test-volume-%d.cfg" % OS.get_process_id()
    sound.settings_file = cfg
    root.add_child(scene)
    for i in 8: await physics_frame
    for key in sound.players:
        var channel: AudioStreamPlayer = sound.players[key]
        check(float(channel.stream.get_length()>.35),1,"sample "+key)
        check(float(channel.stream.loop),float(sound.BED.has(key)),"loop "+key)
    var map = scene.get_node("FullLine1").borough_map
    check(float(not sound.control.is_visible_in_tree()),1,"not in walking HUD")
    map.set_open(true)
    await process_frame
    check(float(sound.control.is_visible_in_tree()),1,"visible only on opened map")
    var bus := AudioServer.get_bus_index(sound.bus)
    var slider: HSlider = sound.control.slider
    var bounds := slider.get_global_rect()
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = bounds.position+bounds.size*Vector2(.31,.5)
        event.global_position = event.position
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = down
        root.push_input(event,true)
    for i in 17: await physics_frame
    check(float(sound.volume>25 and sound.volume<36),1,"click sets level")
    check(AudioServer.get_bus_volume_db(bus),linear_to_db(pow(sound.volume/100.,1.6)),"mix gain")
    var stored := ConfigFile.new()
    check(stored.load(cfg),OK,"options saved")
    check(stored.get_value("sound","volume",-1),sound.volume,"saved gain")
    var mute := InputEventKey.new()
    mute.pressed = true
    mute.physical_keycode = KEY_M
    mute.shift_pressed = true
    root.push_input(mute)
    check(float(AudioServer.is_bus_mute(bus)),1,"M mutes")
    check(float(map.opened),1,"mute shortcut keeps map open")
    slider.value = 64
    check(float(AudioServer.is_bus_mute(bus)),0,"slider restores sound")
    slider.value = 0
    check(float(AudioServer.is_bus_mute(bus)),1,"zero mutes")
    root.push_input(mute.duplicate())
    check(slider.value,64,"restore previous level")
    for i in 17: await physics_frame
    map.set_open(false)
    check(float(not sound.control.is_visible_in_tree()),1,"closing map hides sound control")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
    print("Sound: ",measurements," measurements, ",failures," failures.")
    await finish(scene)
