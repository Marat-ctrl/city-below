extends SceneTree

const CASES := [
    ["A","A38",1,"Manhattan island"],
    ["A","A40",-1,"Brooklyn side"],
    ["B","D11",-1,"Bronx side"],
    ["A","A59",-1,"Queens elevated"],
    ["SI","S31",1,"Staten Island open"],
]
const STEP := 1.0 / 60.0

class MotionDriver extends Node:
    var scene: Node3D
    var tick := 0
    var jump := false

    func _physics_process(delta: float) -> void:
        scene.walk_step(delta,Vector2(0,-1),jump and tick < 3)
        tick += 1

var checks := 0
var failures := 0
var world: Node3D
var service: RefCounted
var player: CharacterBody3D
var driver: MotionDriver
var by_borough := {}
var use_auto_exit := true

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> bool:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1
    return ok

func key(keycode: Key, down: bool) -> void:
    var event := InputEventKey.new()
    event.pressed = down
    event.physical_keycode = keycode
    event.keycode = keycode
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func seek(run_instance: RefCounted, seconds: float) -> void:
    service._clock = fposmod(seconds-run_instance.shift, run_instance.cycle)
    service._stale = true

func plant(feet: Vector3, direction: Vector3) -> void:
    player.global_position = feet + Vector3.UP*.028
    player.global_rotation.y = atan2(-direction.x,-direction.z)
    player.velocity = Vector3.ZERO
    world.set_physics_process(true)
    for frame in 7: await physics_frame
    world.set_physics_process(false)

func walk(ticks: int, frame: Transform3D, animate_open := false, jump := false, stop_on_transition := false) -> Dictionary:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    var started: Vector3 = player.global_position
    var aboard_at_start: bool = world.passenger.is_aboard()
    var min_y := INF
    var input_supported := DisplayServer.get_name() != "headless"
    world.set_physics_process(input_supported)
    if input_supported:
        key(KEY_W, true)
        if jump: key(KEY_SPACE, true)
    else:
        # Headless DisplayServer can't capture mouse. Forward the same W vector
        # through a Node._physics_process callback at live CharacterBody timing.
        driver.tick = 0
        driver.jump = jump
        driver.set_physics_process(true)
    for i in ticks:
        await physics_frame
        var here := frame.affine_inverse()*player.global_position
        min_y = minf(min_y, here.y)
        if animate_open:
            world._render_station_trains(STEP)
        if stop_on_transition and aboard_at_start != world.passenger.is_aboard(): break
        if jump and i == 2: key(KEY_SPACE,false)
    key(KEY_W,false)
    if jump: key(KEY_SPACE,false)
    world.set_physics_process(false)
    driver.set_physics_process(false)
    return {"minimum_y":min_y,"end":frame.affine_inverse()*player.global_position,
        "distance":started.distance_to(player.global_position),"floor":player.is_on_floor()}

func floor_below() -> Dictionary:
    var feet: Vector3 = player.global_position
    var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP*.13,feet-Vector3.UP*.9,1,[player.get_rid()])
    return world.get_world_3d().direct_space_state.intersect_ray(ray)

func platform_edge(fixture: Array) -> void:
    var label := str(fixture[3])
    world.select_station(world.by_id[fixture[1]])
    world.train_draw.clear()
    var platform: Dictionary = world._boarding_platform()
    var frame: Transform3D = platform.frame
    var island: bool = platform.form == "island"
    var seed := Vector3((float(platform.edge) + (-.70 if island else .70)),1.12,12.0)
    var direction := frame.basis.x * (1.0 if island else -1.0)
    await plant(frame*seed, direction)
    var probe := await walk(33,frame)
    var crossed := absf(float(probe.end.x)) > float(platform.edge) if island else absf(float(probe.end.x)) < float(platform.edge)
    expect(probe.distance>1.0 and crossed,label+" real W crosses transverse edge at a clear section")
    world.set_physics_process(true)
    var near_y := float(probe.minimum_y)
    for i in 83:
        await physics_frame
        near_y = minf(near_y,(frame.affine_inverse()*player.global_position).y)
    world.set_physics_process(false)
    var settled := frame.affine_inverse()*player.global_position
    var hit := floor_below()
    expect(near_y > -1.1 and settled.y > -1.1 and not hit.is_empty() and player.is_on_floor(),
        "%s platform edge has a supporting floor; min %.2f settle %.2f actual ray %d" % [label,near_y,settled.y,hit.size()])
    expect(not world.passenger.is_aboard(),label+" cannot board an empty track")
    by_borough[label] = {"edge_min_y":snappedf(near_y,.01),"settled":snappedf(settled.y,.01)}

func track_climb_and_rescue(fixture: Array) -> void:
    var label := str(fixture[3])
    world.select_station(world.by_id[fixture[1]])
    world.train_draw.clear()
    var platform: Dictionary = world._boarding_platform()
    var frame: Transform3D = platform.frame
    var island: bool = platform.form == "island"
    var toward_platform := frame.basis.x * (-1.0 if island else 1.0)
    var track_feet := Vector3((float(platform.edge) + (.44 if island else -.44)),-.46,12.0)
    await plant(frame*track_feet,toward_platform)
    if expect(player.is_on_floor(),"safe recovery fixture starts supported on the rail bed"):
        key(KEY_E,true)
        await process_frame
        key(KEY_E,false)
        var new_feet := frame.affine_inverse()*player.global_position
        expect(new_feet.y>1.0 and absf(new_feet.z-track_feet.z)<.06 and not world.passenger.is_aboard(),
            label+" E climbs back to same platform, not the station spawn")
    world.set_physics_process(true)
    for frame_index in 5: await physics_frame
    world.set_physics_process(false)
    var last: Vector3 = player.global_position
    player.global_position = frame*Vector3(0,-4.7,140)
    world.set_physics_process(true)
    for frame_index in 8: await physics_frame
    world.set_physics_process(false)
    expect(player.global_position.distance_to(last)<.23,"deep out-of-bounds returns to tracked last platform floor")


func dock_candidates(fixture: Array) -> Array:
    var result := []
    for journey: Dictionary in service._calls_by_station.get(fixture[1], []):
        var run_instance: RefCounted = journey.run
        var leg: Dictionary = run_instance.legs[journey.index]
        if run_instance.corridor.route != fixture[0] or leg.direction != fixture[2]:
            continue
        if not (leg.call_kind in ["arrival","terminal_departure"]):
            continue
        if not journey.has_rail: continue
        var start: float = run_instance.start_times[journey.index]
        seek(run_instance,start+1.5)
        var row: Dictionary = service.ride_row(run_instance.id)
        if row.is_empty(): continue
        var platform: Dictionary = world._boarding_platform()
        for i in row.car_samples.size():
            var car_index: int = row.car_samples.size()-1-i if row.direction < 0 else i
            var state: Dictionary = service.ride_state(run_instance.id,car_index)
            var pose: Transform3D = state.pose
            var side: int = world.passenger.platform_side(pose,platform)
            if side == 0: continue
            for door: float in [0.0,-4.8006,4.8006]:
                var landing: Vector3 = world.passenger.doorway_landing(pose,side,door,platform)
                if not landing.is_finite(): continue
                var rows: Array = service.sample_near(landing,2600.0,4.8,world.stops[world.current_index].routes)
                if not rows.any(func(entry):return entry.id==run_instance.id):
                    continue
                result.append({"run":run_instance,"origin":journey.index,"landing":landing,"car":car_index,
                    "side":side,"door":door,"pose":pose,"from":start,"dwell":leg.duration})
    return result

func refresh_doors(delta := STEP, ticks := 62) -> void:
    for frame in ticks:
        world._render_station_trains(delta)
        await physics_frame

func track_local_door(choice: Dictionary, offset_from_door := .56, panel := false) -> Vector3:
    var side := float(choice.side)
    var pose: Transform3D = choice.pose
    var alongside: Vector3 = choice.landing
    if panel:
        alongside += pose.basis.z * (2.40 if choice.door < 4.7 else -2.40)
    return alongside + pose.basis.x * side * offset_from_door

func find_loaded(choice: Dictionary) -> bool:
    return world.train_draw.boardable_cars().any(func(row): return row.id==choice.run.id and row.car_index==choice.car)

func install_choice(fixture: Array, emphasize_open := true) -> Dictionary:
    world.select_station(world.by_id[fixture[1]])
    var choices := dock_candidates(fixture)
    if choices.is_empty(): return {}
    var choice: Dictionary = choices[0]
    await reset_choice(fixture,choice,emphasize_open)
    return choice

func reset_choice(fixture: Array, choice: Dictionary, emphasize_open: bool) -> void:
    world.select_station(world.by_id[fixture[1]])
    world.train_draw.clear()
    seek(choice.run,choice.from+1.5)
    var pose: Transform3D = choice.pose
    var outward := pose.basis.x*float(choice.side)
    await plant(track_local_door(choice),-outward)
    await refresh_doors(STEP if emphasize_open else 0.0,62 if emphasize_open else 3)

func walking_door(fixture: Array, extra_rejections := false) -> void:
    var label := str(fixture[3])
    var choice := await install_choice(fixture)
    if not expect(not choice.is_empty(),label+" correct public stop has an actual scheduled aligned doorway"):
        return
    var frame: Transform3D = world._boarding_platform().frame
    if not expect(find_loaded(choice),label+" actual selected detailed car doors are open"):
        return
    var pose: Transform3D = choice.pose
    var outward: Vector3 = pose.basis.x * float(choice.side)
    var step: Dictionary = await walk(72,frame,false,false,true)
    var boarded: bool = world.passenger.is_aboard() and world.passenger.train_id == choice.run.id and world.passenger.car_index == choice.car
    var detail := "%s walk straight through agreed open doorway (no E): move %.2f min_y %.2f aboard %s" % [label,step.distance,step.minimum_y,str(boarded)]
    expect(boarded and step.minimum_y> .50,detail)
    by_borough[label].walk_door = boarded
    if boarded and use_auto_exit:
        player.global_rotation.y = atan2(-outward.x,-outward.z)
        var alight: Dictionary = await walk(86,frame,false,false,true)
        expect(not world.passenger.is_aboard() and alight.minimum_y > .50,label+" walk physically out of the same open door")
        if not world.passenger.is_aboard():
            expect(not floor_below().is_empty(),label+" walk-out lands on real platform")
    await reset_choice(fixture,choice,true)
    # This proves the fixture was already a valid door before automatic boarding.
    await plant(choice.landing,-outward)
    key(KEY_E,true)
    await process_frame
    key(KEY_E,false)
    expect(world.passenger.is_aboard(), label+" E remains an available fallback from the real doorway")
    if not extra_rejections: return
    await reset_choice(fixture,choice,false)
    var closed: Dictionary = await walk(54,frame)
    var closed_car_local := pose.affine_inverse()*player.global_position
    expect(not world.passenger.is_aboard() and closed.minimum_y > -1.10,
        "closed leaves cannot board or fall through floor (min %.2f)" % closed.minimum_y)
    expect(closed_car_local.x * float(choice.side) > 1.0, "closed body is physically impenetrable from the platform")
    await reset_choice(fixture,choice,true)
    await plant(track_local_door(choice,.31,true),-outward)
    var panel: Dictionary = await walk(54,frame)
    expect(not world.passenger.is_aboard(),"walking straight into a between-door solid panel is rejected")
    expect((pose.affine_inverse()*player.global_position).x*float(choice.side)>1.0 and panel.minimum_y>-1.10,
        "between-door shell stops the player without a void")
    await reset_choice(fixture,choice,true)
    await plant(track_local_door(choice,.04),pose.basis.z)
    var parallel: Dictionary = await walk(55,frame)
    expect(not world.passenger.is_aboard() and parallel.distance>1.0,"walking along the platform parallel to open doors does not auto-board")
    await reset_choice(fixture,choice,true)
    var first_motion: int = int(choice.origin)+1
    seek(choice.run,float(choice.run.start_times[first_motion])+1.1)
    await refresh_doors(STEP,62)
    var moving: Dictionary = await walk(54,frame)
    expect(not world.passenger.is_aboard() and moving.minimum_y>-1.10,"walking toward a moving train does not board or fall into void")

func end_at_platform(fixture: Array) -> void:
    world.select_station(world.by_id[fixture[1]])
    world.train_draw.clear()
    var platform: Dictionary = world._boarding_platform()
    var frame: Transform3D = platform.frame
    var x := 0.55 if platform.form == "island" else (float(platform.edge)+float(platform.outer))*0.5
    await plant(frame*Vector3(x,1.12,float(platform.half_length)-.66),frame.basis.z)
    var probe := await walk(95,frame)
    expect(probe.minimum_y>-1.10 and not floor_below().is_empty(),str(fixture[3])+" platform end remains physically supported")
    expect(float(probe.end.z)<float(platform.half_length)+7.0,str(fixture[3])+" no unbounded invisible passage off the platform end")

func run() -> void:
    change_scene_to_file("res://scenes/city_preview.tscn")
    await scene_changed
    world = current_scene
    if not world.network_built: await world.network_ready
    await process_frame
    service = world.traffic
    player = world.body
    driver = MotionDriver.new()
    driver.scene = world
    root.add_child(driver)
    driver.set_physics_process(false)
    world.set_process(false)
    world.set_physics_process(false)
    for fixture in CASES:
        await platform_edge(fixture)
        if str(fixture[1])=="A38": await track_climb_and_rescue(fixture)
        await end_at_platform(fixture)
        await walking_door(fixture,str(fixture[1])=="A38")
    print("Independent platform/train physics: ",checks," checks, ",failures," failures. ",by_borough)
    quit(failures)
