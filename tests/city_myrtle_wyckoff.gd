extends SceneTree

const STEP := 1.0/60
const RISE := 26.0*.3048
const STATION_Y := 1.0922
const Rider := preload("res://scripts/manhattan/passenger_ride.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const Builder := preload("res://scripts/manhattan/street_builder.gd")

var checks := 0
var failures := 0
var longest := 0.0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks+=1
    if ok: return
    failures+=1
    print("FAIL ",label)


func walk(scene: Node3D, at: Vector3, finish: Callable = Callable()) -> bool:
    var limit := ceili(scene.body.global_position.distance_to(at)*22.0)+100
    for tick in limit:
        var remaining: Vector3 = at-scene.body.global_position
        remaining.y = 0.0
        if finish.is_valid() and finish.call(): return true
        if remaining.length()<.10: return not finish.is_valid()
        scene.body.global_rotation.y = atan2(-remaining.x,-remaining.z)
        await physics_frame
        var position: Vector3 = scene.body.global_position
        scene.walk_step(STEP,Vector2(0,-1),false)
        longest = maxf(longest,position.distance_to(scene.body.global_position))
    print("Blocked at ",scene.body.global_position," aiming ",at)
    for k in scene.body.get_slide_collision_count():
        var hit: KinematicCollision3D = scene.body.get_slide_collision(k)
        print("  hit ",hit.get_collider()," shape ",hit.get_collider_shape_index()," normal ",hit.get_normal())
    return false



func transfer(scene: Node3D, from: int, to: int, side: int) -> void:
    scene.select_station(from)
    scene.train_draw.clear()
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(from,to),[])
    expect(path.size()>=4,"both station landings connect in world coordinates")
    if path.size()<4: return
    var reversed: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(to,from),[]).duplicate()
    reversed.reverse()
    expect(reversed==path,"the return uses the same floor")
    var model: Node3D = scene.station_nodes[from]
    var portal: Node3D = scene.transfer_portals[from]
    var landing: Vector3 = model.transfer_landing()
    var x: float = model.walk_spawn(1).x
    var approach := Vector3(x,STATION_Y,landing.z)
    if side<0:
        scene.body.global_position = model.to_global(Vector3(-5.28,STATION_Y,-24.60)) +Vector3.UP*.03
    else:
        scene.body.global_position = model.to_global(approach+Vector3.BACK*2)+Vector3.UP*.03
    scene.body.velocity = Vector3.ZERO
    for tick in 7:
        await physics_frame
        scene.walk_step(STEP,Vector2.ZERO,false)
    if side<0:
        for local in [Vector3(-5.28,STATION_Y,-25.79),Vector3(-5.28,-3.20,-36),Vector3(5.28,-3.20,-36),Vector3(5.28,STATION_Y,-25.79)]:
            if not await walk(scene,model.to_global(local)):
                expect(false,"opposite-direction platform can walk to the existing public landing")
                return
    expect(await walk(scene,model.to_global(approach)),"can walk from train floor to the signed connection")
    var out: Vector3 = portal.approach_direction()
    var threshold: Vector3 = portal.trigger_point()
    expect(await walk(scene,threshold+out*.4,func(): return scene.transfer_menu.visible or is_instance_valid(scene.active_passage)),
        "walk opens the correct public connection")
    var before: Vector3 = scene.body.global_position
    if not is_instance_valid(scene.active_passage) and scene.transfer_menu.visible:
        scene.transfer_menu.id_pressed.emit(0)
        scene.transfer_menu.hide()
    expect(before.distance_to(scene.body.global_position)<.001 and is_instance_valid(scene.active_passage),
        "paid passage begins without repositioning the player")
    if not is_instance_valid(scene.active_passage): return
    var passage: Node3D = scene.active_passage
    expect(passage.get_meta("level_variant","")=="myrtle_wyckoff_mezzanine","documented distinct mezzanine profile")
    expect("94fv-bak7" in String(passage.get_meta("level_source","")),"source retained at runtime")
    var route: PackedVector3Array = passage.walk_points()
    var blocked := 0
    var measured := 0
    var lower_mezzanine_at := maxf(route[0].y,route[-1].y)-RISE
    var on_lower := 0.0
    var on_upper := 0.0
    var distance := 0.0
    for i in range(1,route.size()):
        var span := route[i-1].distance_to(route[i])
        distance+=span
        if absf(absf(route[i].y-route[i-1].y)-RISE)<.025: measured+=1
        if absf(route[i].y-route[i-1].y)<.012:
            if absf(route[i].y-lower_mezzanine_at)<.025: on_lower+=span
            if absf(route[i].y-lower_mezzanine_at-RISE)<.025: on_upper+=span
        var probes := maxi(1,ceili(span/.7))
        for probe in range(probes+1):
            if Passage.blocked_by_rails(route[i-1].lerp(route[i],float(probe)/probes),scene.track_mesh):
                blocked+=1
        if not await walk(scene,route[i]):
            expect(false,"physical corridor waypoint %d" % i)
            return
        expect(absf(scene.body.global_position.y-route[i].y)<.28,"walk stays on floor at waypoint %d" % i)
    expect(blocked==0,"whole paid passage clears running trains")
    expect(measured==1,"main flight matches documented 26-foot rise")
    expect(on_lower>4.0 and on_upper>7.0,"both documented mezzanines are level walking surfaces")
    expect(distance<118.0,"replaces the remote uniform-grade detour")
    var toward := route[-1]-route[-2]
    toward.y = 0.0
    expect(await walk(scene,route[-1]+toward.normalized()*.58),"destination apron walkable")
    expect(scene.current_index==to and not is_instance_valid(scene.active_passage),"lands on the other station without reset")
    var destination: Node3D = scene.station_nodes[to]
    var other_landing: Vector3 = destination.transfer_landing()
    expect(await walk(scene,destination.to_global(Vector3(destination.walk_spawn(1).x,STATION_Y,other_landing.z))),
        "returns to the other train's normal platform")
    expect(absf(scene.body.global_position.y-destination.global_position.y-STATION_Y)<.12,"actual train boarding floor is reached")


func board_paid_train(scene: Node3D, index: int, route: String) -> void:
    scene.select_station(index)
    scene.train_draw.clear()
    var id: String = scene.stops[index].id
    var traffic = scene.traffic
    var platform: Dictionary = scene._boarding_platform()
    for run in traffic._runs:
        if run.corridor.route!=route: continue
        for i in run.legs.size():
            var leg: Dictionary = run.legs[i]
            if leg.station_id!=id or leg.kind!=traffic.Leg.DWELL: continue
            traffic._clock = fposmod(run.start_times[i]+2.0-run.shift+run.delay,run.cycle)
            traffic._stale = true
            for car_index: int in [5,4,6,3,7,2,8,1,9,0]:
                var row: Dictionary = traffic.ride_state(run.id,car_index)
                if not row.get("boards",false): continue
                var pose: Transform3D = row.pose
                var side := Rider.platform_side(pose,platform)
                if side==0: continue
                var slots := Rider.platform_door_slots(pose,side,platform)
                if slots.is_empty(): continue
                var at := Rider.doorway_landing(pose,side,slots[0],platform)
                if not at.is_finite(): continue
                var forward := -pose.basis.x*side
                scene.body.global_position = at-forward*.12+Vector3.UP*.026
                scene.body.rotation.y = atan2(-forward.x,-forward.z)
                scene.body.velocity = Vector3.ZERO
                for tick in 7:
                    await physics_frame
                    scene.walk_step(STEP,Vector2.ZERO,false)
                for tick in 22: scene._render_station_trains(.065)
                var displayed: Array = scene.train_draw.boardable_cars()
                if not displayed.any(func(draw: Dictionary)->bool: return draw.id==run.id):
                    continue
                for tick in 84:
                    await physics_frame
                    scene.walk_step(STEP,Vector2(0,-1),false)
                    if scene.passenger.is_aboard() and not scene.passenger.transitioning(): break
                expect(scene.passenger.is_aboard() and scene.passenger.train_id==run.id,
                    route+" still boards from its own physical platform")
                return
    expect(false,route+" timed boarding fixture at "+id)



func run() -> void:
    Engine.max_fps=0
    var scene := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var lower: int = scene.by_id["L17"]
    var upper: int = scene.by_id["M08"]
    expect(scene.placements[lower].origin.y<18.0 and scene.placements[upper].origin.y>23.0,
        "distinct existing railheads are not moved")
    await transfer(scene,lower,upper,1)
    await transfer(scene,upper,lower,1)
    await transfer(scene,lower,upper,-1)
    await transfer(scene,upper,lower,-1)
    await board_paid_train(scene,lower,"L")
    await board_paid_train(scene,upper,"M")
    expect(longest<.23,"no instantaneous movement (max %.3f m per tick)" % longest)
    print("Myrtle–Wyckoff paid mezzanines: %d checks, %d failed, max step %.3f m." % [checks,failures,longest])
    quit(failures)
