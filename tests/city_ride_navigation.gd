extends SceneTree

const MAIN := "res://scenes/line_1_stations.tscn"
const BOROUGH := "res://scenes/manhattan_preview.tscn"
const STEP := 1.0/60.0

var checks := 0
var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    change_scene_to_file(MAIN)
    await scene_changed
    var main := current_scene
    var line = main.get_node("FullLine1")
    if not line.built:
        await line.route_ready
    await process_frame
    await physics_frame
    var observer := main.get_node("Observer")
    var ride = main.get_node("R62A")
    var help := observer.get_node_or_null("ControlsReference")
    if not _expect(help != null,"actual F5 observer has Tab controls"):
        await _finish()
        return
    ride.set_physics_process(false)
    _expect(not ride.active and root.get_camera_3d()==observer.camera,
        "opening F5 leaves gameplay camera with player, not the automatic train")
    var start: float = ride.progress
    for tick in 240:
        ride._physics_process(STEP)
    _expect(not ride.active and absf(ride.progress-start)>1.1 and ride.speed>0.2,
        "train moves on its own while the player remains on foot")
    _press(KEY_TAB)
    _expect(help.opened,"Tab opens walking keys")
    _press(KEY_M)
    _expect(line.borough_map.opened and not help.opened,"M supersedes Tab help")
    var map_start: float = ride.progress
    for tick in 90:
        ride._physics_process(STEP)
    _expect(absf(ride.progress-map_start)>1.0,"tunnel timetable keeps running while the map is open")
    _press(KEY_ESCAPE)
    _expect(not line.borough_map.opened,"Escape dismisses F5 map")
    var before_takeover: float = ride.progress
    var velocity_before: float = ride.speed
    _press(KEY_T)
    _expect(ride.active and root.get_camera_3d()==ride.camera,"T takes over the moving automatic train")
    _expect(absf(ride.progress-before_takeover)<.05 and absf(ride.speed-velocity_before)<.05,
        "T inherits position and speed")
    var car_before: int = ride.focus_car
    _press(KEY_TAB)
    _expect(help.opened and ride.focus_car==car_before and observer.controls_context()=="line_drive",
        "Tab shows driving keys without stepping the camera between cars")
    _press(KEY_C)
    _expect(ride.focus_car!=car_before,"C changes camera car after the Tab remap")
    _press(KEY_TAB)
    _expect(not help.opened,"Tab dismisses driving keys again")
    _press(KEY_F3)
    var deadline := Time.get_ticks_msec()+16000
    while (current_scene==null or current_scene.scene_file_path!=BOROUGH
            or not current_scene.get("network_built")) and Time.get_ticks_msec()<deadline:
        await process_frame
    var district := current_scene
    if not _expect(district!=null and district.scene_file_path==BOROUGH and district.get("network_built"),
            "F3 from manual cab crosses scenes and starts Manhattan"):
        await _finish()
        return
    _expect(district.borough_map.opened,"cross-scene F3 opens Manhattan's 2D map")
    _press(KEY_TAB)
    _expect(not district.controls_reference.opened,"Tab doesn't replace the full map")
    _press(KEY_ESCAPE)
    _press(KEY_TAB)
    _expect(district.current_index>=0 and district.controls_reference.opened
        and district.controls_context()=="manhattan_walk",
        "after Escape, Tab displays Manhattan walking controls without a stale cab context")
    _press(KEY_M)
    _expect(district.borough_map.opened and not district.controls_reference.opened,
        "Manhattan map closes help after transition from Line 1")
    var first := _markers(district.traffic.map_snapshot(false))
    district.traffic.advance(6.0)
    var later := _markers(district.traffic.map_snapshot(false))
    var moving := 0
    for id: String in first:
        if later.has(id) and first[id].distance_to(later[id])>.00002:
            moving+=1
    _expect(moving>20,"Manhattan still advances multiple stable-ID train markers after scene handoff")
    await _finish()

func _markers(rows: Array) -> Dictionary:
    var markers := {}
    for row: Dictionary in rows:
        markers[row.id]=Vector2(row.lat,row.lon)
    return markers

func _press(key: Key) -> void:
    for is_down: bool in [true,false]:
        var input := InputEventKey.new()
        input.keycode=key
        input.physical_keycode=key
        input.pressed=is_down
        Input.parse_input_event(input)
        Input.flush_buffered_events()

func _expect(ok: bool, description: String) -> bool:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",description)
    return ok

func _finish() -> void:
    print("Cross-scene ride controls: %d checks, %d failures." % [checks,failures])
    if current_scene!=null:
        current_scene.queue_free()
    await process_frame
    await process_frame
    quit(0 if failures==0 else 1)
