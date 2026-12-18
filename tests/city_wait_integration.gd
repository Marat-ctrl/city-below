extends SceneTree

const Main := "res://scenes/city_preview.tscn"
const Manhattan := "res://scenes/manhattan_preview.tscn"
const WAIT_KEY := KEY_J
const BUTTON := "WaitForTrain"
const CASES := [
    ["A38","M"], ["A40","Bk"], ["D11","Bx"], ["A59","Q"], ["S31","SI"],
]

var checks := 0
var failures := 0
var world: Node3D
var service: RefCounted
var player: CharacterBody3D
var active_button: Button
var route_ids: Dictionary = {}
var case_names: Array[String] = []

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> bool:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1
    return ok

func press(key: Key) -> void:
    for is_pressed: bool in [true,false]:
        var event := InputEventKey.new()
        event.pressed = is_pressed
        event.physical_keycode = key
        event.keycode = key
        Input.parse_input_event(event)
        Input.flush_buffered_events()

func click(button: Button) -> void:
    var position := button.get_global_rect().get_center()
    var motion := InputEventMouseMotion.new()
    motion.position = position
    motion.global_position = position
    root.push_input(motion, true)
    for pressed: bool in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        event.position = position
        event.global_position = position
        root.push_input(event, true)

func clock(seconds: float) -> void:
    service._clock = seconds
    service._stale = true
    if world.outer_traffic != null:
        world.outer_traffic._clock = seconds
        world.outer_traffic._stale = true
    world._refresh_train_maps()
    world._update_train_wait_button()
    world.arrivals.refresh()

func place(index: int) -> void:
    world.select_station(index)
    world.set_physics_process(true)
    for i in 4: await physics_frame
    world.set_physics_process(false)

func station_id() -> String:
    return String(world.stops[world.current_index].id)

func oracle(match_side := true) -> Dictionary:
    var platform: Dictionary = world._boarding_platform()
    var frame: Transform3D = platform.frame
    var player_side := signf((frame.affine_inverse()*player.global_position).x)
    for row: Dictionary in service.next_arrivals(station_id(), 10000):
        if not bool(row.get("boards", false)): continue
        var run_instance: RefCounted = service._runs_by_id[row.id]
        for call: Dictionary in service._calls_by_run.get(row.id,[]):
            var leg: Dictionary = run_instance.legs[call.index]
            if str(leg.station_id) != station_id() or int(row.direction) != int(leg.direction): continue
            if str(leg.call_kind) != str(row.call_kind): continue
            if not call.has_rail: continue
            var has_valid_door := false
            for i in service.CAR_COUNT:
                var direction := int(leg.direction)
                var pose: Transform3D = service._pose(run_instance.corridor, float(leg.distance)-direction*service.CAR_PITCH*i, direction, direction)
                for side: int in [-1,1]:
                    for z: float in world.passenger.DOOR_Z:
                        var landing: Vector3 = world.passenger.doorway_landing(pose,side,z,platform)
                        if not landing.is_finite(): continue
                        if match_side and platform.form != "island" and signf((frame.affine_inverse()*landing).x) != player_side:
                            continue
                        has_valid_door = true
                        break
                    if has_valid_door: break
                if has_valid_door: break
            if has_valid_door: return row
    return {}

func clock_for_long_wait(start: float = 0.0) -> Dictionary:
    for attempt in 100:
        clock(start+attempt*7.185)
        var row := oracle()
        if not row.is_empty() and float(row.seconds) > 39.0:
            return row
    return {}

func marker(row: Dictionary) -> Dictionary:
    for other: Dictionary in world.borough_map._train_rows:
        if other.id == row.id: return other
    return {}

func expect_map_synced(label: String) -> void:
    var source: Array = service.map_snapshot(false)
    var seen := 0
    var differing := 0
    for row: Dictionary in source:
        var map_row := marker(row)
        if map_row.is_empty(): continue
        seen += 1
        if absf(float(map_row.lat)-float(row.lat)) > .000000001 or absf(float(map_row.lon)-float(row.lon)) > .000000001:
            differing += 1
    expect(seen >= 30 and differing == 0,label+" map marks the same timetable positions (%d checked)" % seen)

func open_world(res_name: String) -> void:
    change_scene_to_file(res_name)
    await scene_changed
    world = current_scene
    if not world.network_built: await world.network_ready
    await process_frame
    service = world.traffic
    player = world.body
    world.set_process(false)
    world.set_physics_process(false)
    active_button = world.arrivals.find_child(BUTTON,true,false) as Button

func play_fixture(id: String, borough: String, use_click: bool) -> void:
    if not expect(world.by_id.has(id),borough+" fixture present"): return
    await place(world.by_id[id])
    var row := clock_for_long_wait(5.0)
    if not expect(not row.is_empty(),borough+" source timeline has boardable wait >39s"): return
    var initial := float(service._clock)
    var old_position := player.global_position
    var old_index := int(world.current_index)
    expect(float(row.seconds)>30.0,borough+" long wait confirmed independently")
    expect(active_button.is_visible_in_tree() and not active_button.disabled,borough+" wait action enabled on platform")
    if use_click:
        press(KEY_ESCAPE)
        await process_frame
        click(active_button)
    else:
        press(WAIT_KEY)
    await process_frame
    var updated := oracle()
    var after := float(service._clock)
    expect(after > initial and absf(after-initial-(float(row.seconds)-30.0)) < .06,borough+" "+("physical click" if use_click else "J key")+" advances exactly to ETA 30 s")
    expect(not updated.is_empty() and updated.id == row.id and updated.seconds <= 30.001 and not updated.at_station,borough+" same upcoming train and direction preserved")
    expect(world.current_index == old_index and player.global_position.distance_to(old_position)<.02,borough+" no teleport or scene change")
    expect_map_synced(borough)
    if world.outer_traffic != null:
        expect(absf(world.outer_traffic._clock-service._clock)<.001,borough+" 2D outer and simulated 3D service clocks advance together")
    var states_before_repeated: Array = service.map_snapshot(false)
    press(WAIT_KEY)
    if use_click and active_button.is_visible_in_tree(): click(active_button)
    await process_frame
    expect(absf(service._clock-after)<.00001 and states_before_repeated==service.map_snapshot(false),borough+" immediate repeat is idempotent")
    clock(after+float(updated.get("seconds",30.0))+.5)
    expect(not oracle().is_empty() and bool(oracle().at_station),borough+" same nearest consist is now boarding")
    var dwelling := float(service._clock)
    press(WAIT_KEY)
    await process_frame
    expect(absf(service._clock-dwelling)<.00001,borough+" already dwelling does not skip")
    route_ids[str(row.route)] = true
    case_names.append(id)


func ignores_terminal_arrivals() -> void:
    await place(world.by_id["S31"])
    var wanted := {}
    var first := {}
    for attempt in 660:
        service._clock = attempt*.987
        service._stale = true
        var sample: Array = service.next_arrivals("S31",1)
        if sample.is_empty() or bool(sample[0].boards): continue
        var boarding := oracle()
        if not boarding.is_empty() and float(boarding.seconds)>31.0 and float(sample[0].seconds) < 30.0:
            first = sample[0]
            wanted = boarding
            break
    if not expect(not wanted.is_empty(),"SIR physical terminal has an alight-only arrival before boardable departure"): return
    var before := float(service._clock)
    var result: Dictionary = world.wait_for_train()
    expect(String(result.get("id",""))==wanted.id and int(result.get("direction",0))==int(wanted.direction),
        "ignore earlier terminal alight-only arrival and target the actual boardable direction")
    expect(float(result.get("seconds",INF))<=30.001 and absf(float(service._clock)-before-(float(wanted.seconds)-30.0)) < .06,
        "terminal boardable target reaches exactly 30 seconds; ignored arrival ETA %.2f" % float(first.seconds))



func ignores_opposite_side() -> void:
    await place(world.by_id["116"])
    var platform: Dictionary = world._boarding_platform()
    var frame: Transform3D = platform.frame
    expect(platform.form != "island", "Queens fixture really has separate side platforms")
    var local := frame.affine_inverse()*player.global_position
    local.x = -absf(local.x)
    player.global_position = frame*local
    var wanted := {}
    var first := {}
    for attempt in 150:
        service._clock = attempt*6.742
        service._stale = true
        var any_side := oracle(false)
        var this_side := oracle()
        if any_side.is_empty() or this_side.is_empty(): continue
        if float(this_side.seconds)<39.0 or float(any_side.seconds)>30.0: continue
        if this_side.id == any_side.id and this_side.direction == any_side.direction: continue
        first = any_side
        wanted = this_side
        break
    if not expect(not wanted.is_empty(),"separate side has an earlier train on the OTHER platform"): return
    var before := float(service._clock)
    var result: Dictionary = world.wait_for_train()
    expect(String(result.get("id",""))==wanted.id and int(result.get("direction",0))==int(wanted.direction),
        "skip selects the train reachable from the player's platform side")
    expect(float(result.get("seconds",INF))<=30.001 and absf(float(service._clock)-before-(float(wanted.seconds)-30.0)) < .06,
        "an opposite-side train at %.2fs does not turn the wait into a no-op" % float(first.seconds))


func blocked_contexts() -> void:
    await place(world.by_id["A38"])
    var long_wait := clock_for_long_wait(7.0)
    if not expect(not long_wait.is_empty(),"guard fixture has an actual long wait"): return
    var before := float(service._clock)
    world.show_overview()
    world.arrivals.refresh()
    await process_frame
    press(WAIT_KEY)
    expect(service._clock == before and not active_button.is_visible_in_tree(),"map hides action and rejects J")
    world.borough_map.set_open(false)
    world._update_train_wait_button()
    world.arrivals.refresh()
    press(KEY_TAB)
    await process_frame
    press(WAIT_KEY)
    expect(service._clock == before and not active_button.is_visible_in_tree(),"controls card hides action and rejects J")
    press(KEY_TAB)
    world._update_train_wait_button()
    world.arrivals.refresh()
    var transfer_options: Array = world.available_transfers(world.current_index)
    if expect(not transfer_options.is_empty(),"Fulton has directed public transfer"):
        expect(world.start_transfer(transfer_options[0]),"schematic passage can be entered")
        world._update_train_wait_button()
        world.arrivals.refresh()
        press(WAIT_KEY)
        expect(service._clock == before and not active_button.is_visible_in_tree(),"transfer rejects action and hides button")
    await place(world.by_id["A38"])
    clock(before)
    var feet := player.global_position
    player.global_position += Vector3.UP*2.0
    world._update_train_wait_button()
    world.arrivals.refresh()
    press(WAIT_KEY)
    expect(service._clock == before and (active_button.disabled or not active_button.is_visible_in_tree()),"not on platform floor rejects J")
    player.global_position = feet
    await place(world.by_id["116"])
    if expect(world.enter_street(),"selected outdoor station enters street"):
        var street_clock := float(service._clock)
        world._update_train_wait_button()
        world.arrivals.refresh()
        press(WAIT_KEY)
        expect(service._clock == street_clock and not active_button.is_visible_in_tree(),"street rejects waiting")
    await place(world.by_id["A38"])
    var row := clock_for_long_wait(5.0)
    if row.is_empty(): return
    var base := float(service._clock)
    var id := str(row.id)
    clock(base+float(row.seconds)+.8)
    var payload: Dictionary = service.ride_row(id)
    var platform: Dictionary = world._boarding_platform()
    var found := false
    for idx in payload.get("car_samples",[]).size():
        var state: Dictionary = service.ride_state(id,idx)
        var side: int = world.passenger.platform_side(state.pose,platform)
        if side == 0: continue
        for z: float in world.passenger.DOOR_Z:
            var landing: Vector3 = world.passenger.doorway_landing(state.pose,side,z,platform)
            if not landing.is_finite(): continue
            player.global_position = landing
            for frame in 32:
                world._render_station_trains(1.0/30.0)
                await process_frame
            press(KEY_E)
            if world.passenger.is_aboard():
                found = true
                break
        if found: break
    if expect(found,"real E boarding created occupied-car guard fixture"):
        clock(base)
        var aboard_clock := float(service._clock)
        world._update_train_wait_button()
        world.arrivals.refresh()
        press(WAIT_KEY)
        expect(service._clock == aboard_clock and world.passenger.is_aboard() and not active_button.is_visible_in_tree(),"J cannot skip while inside an occupied car")

func run() -> void:
    await open_world(Main)
    if not expect(active_button != null,"main scene adds actual timetable button"):
        quit(failures)
        return
    for borough in CASES:
        await play_fixture(str(borough[0]),str(borough[1]),str(borough[1])=="Q")
    await ignores_terminal_arrivals()
    await ignores_opposite_side()
    await open_world(Manhattan)
    if expect(active_button != null,"preserved Manhattan scene also exposes wait"):
        await play_fixture("A38","Manhattan two feeds",false)
        await blocked_contexts()
    print("Independent wait QA: ",checks," checks, ",failures," failures. Borough stations: ",case_names,"; routes: ",route_ids.keys())
    quit(failures)
