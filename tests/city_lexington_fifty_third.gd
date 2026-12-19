extends SceneTree

const STEP := 1.0/60
const RISE := 56.0*.3048
const STATION_Y := 1.0922
const Rider := preload("res://scripts/manhattan/passenger_ride.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const East53 := preload("res://scripts/manhattan/east_fifty_third.gd")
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


func walk_points(scene: Node3D, station: Node3D, points: PackedVector3Array, note: String) -> bool:
    for i in range(1,points.size()):
        var target := station.to_global(points[i])
        if not await walk(scene,target):
            expect(false,"%s waypoint %d" % [note,i])
            return false
        expect(absf(scene.body.global_position.y-target.y)<.22,"%s floor at waypoint %d" % [note,i])
    return true


func exercise(scene: Node3D, from: int, to: int, side: int) -> void:
    scene.select_station(from)
    scene.train_draw.clear()
    var path: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(from,to),[])
    expect(path.size()>=4,"connected transfer has an in-world corridor")
    if path.size()<4: return
    var reversed: PackedVector3Array = scene._world_transfer_paths.get(Vector2i(to,from),[]).duplicate()
    reversed.reverse()
    expect(reversed==path,"other direction uses identical floor geometry")
    var queens: Node3D = scene.station_nodes[scene.by_id["F11"]]
    var egress: Vector3 = queens.transfer_landing()
    expect(absf(egress.y-STATION_Y-RISE)<.015,"E/F mezzanine uses public 56 ft vertical rise")
    var low_y: float = queens.global_position.y+STATION_Y
    expect(path[0].y>low_y and path[-1].y>low_y,"passengers do not walk beneath the lower E/F platform")
    var upper: Node3D = scene.station_nodes[scene.by_id["630"]]
    expect(absf(upper.global_position.y+6.0)<.01 and absf(queens.global_position.y+12.0)<.01,
        "distinct existing railhead levels retained")
    var model: Node3D = scene.station_nodes[from]
    expect(model.has_method("east_53_walk_points"),"mezzanine has actual access from passenger platforms")
    if not model.has_method("east_53_walk_points"): return
    var points: PackedVector3Array = model.east_53_walk_points(side)
    if points.is_empty():
        expect(false,"platform origin for transfer")
        return
    var portal: Node3D = scene.transfer_portals[from]
    var threshold: Vector3 = portal.trigger_point()
    var outward: Vector3 = portal.approach_direction()
    expect(points[-1].distance_to(model.to_local(path[0]))<.02,"path begins at exact physical transfer mouth")
    scene.body.global_position = model.to_global(points[0])+Vector3.UP*.036
    scene.body.velocity = Vector3.ZERO
    for tick in 7:
        await physics_frame
        scene.walk_step(STEP,Vector2.ZERO,false)
    if not await walk_points(scene,model,points,"walk from platform to paid mouth"): return
    expect(await walk(scene,threshold+outward*.41,func(): return is_instance_valid(scene.active_passage)),
        "walk opens the signed passage directly")
    if not is_instance_valid(scene.active_passage): return
    expect(not scene.transfer_menu.visible,"no map, button, or menu to traverse")
    expect(scene.active_passage.get_meta("level_variant","")=="east_53_mezzanine","public levels used")
    expect(not String(scene.active_passage.get_meta("level_source","")).is_empty(),"attribution retained")
    var route: PackedVector3Array = scene.active_passage.walk_points()
    var rail_gaps := 0
    var upper_run := 0.0
    for i in range(1,route.size()):
        var length := route[i-1].distance_to(route[i])
        if absf(route[i-1].y-egress.y-queens.global_position.y)<.06 \
                and absf(route[i].y-route[i-1].y)<.035:
            upper_run += length
        var probes := maxi(1,ceili(length/1.6))
        for probe in probes:
            if Passage.blocked_by_rails(route[i-1].lerp(route[i],float(probe)/probes),scene.track_mesh):
                rail_gaps += 1
    expect(rail_gaps==0,"public passage clears modeled running rails")
    expect(upper_run>34.0,"long E 53 St mezzanine is level before the E/F flight")
    for i in range(1,route.size()):
        if not await walk(scene,route[i]):
            expect(false,"physical paid passage waypoint %d" % i)
            return
        expect(absf(scene.body.global_position.y-route[i].y)<.28,"walker remains on hall floor waypoint %d" % i)
    var direction := route[-1]-route[-2]
    direction.y = 0.0
    expect(await walk(scene,route[-1]+direction.normalized()*.58),"destination apron walkable")
    expect(scene.current_index==to and not is_instance_valid(scene.active_passage),"walker reaches other station without reset")
    model = scene.station_nodes[to]
    points = model.east_53_walk_points(side)
    points.reverse()
    await walk_points(scene,model,points,"destination station approach")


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


func walk_third_avenue_stair(scene: Node3D, index: int) -> void:
    scene.select_station(index)
    scene.train_draw.clear()
    var model: Node3D = scene.station_nodes[index]
    var geometry := Builder.east_53_side_exit(model.global_transform)
    expect(not geometry.is_empty(),"known Third Avenue staircase has a mezzanine branch")
    if geometry.is_empty(): return
    var exit: Node3D = scene._east_53_side_exit
    var mouth: Vector3 = exit.trigger_point()
    var out: Vector3 = exit.approach_direction()
    var near: Vector3 = geometry.mouth
    var hall := model.to_global(Vector3(East53.HALL_X,near.y,near.z))
    scene.body.global_position = hall+Vector3.UP*.036
    scene.body.velocity = Vector3.ZERO
    for tick in 7:
        await physics_frame
        scene.walk_step(STEP,Vector2.ZERO,false)
    expect(await walk(scene,mouth+out*.38,func(): return scene._uses_east_53_side_stair(index)),
        "walk opens the known street stair, not the paid corridor")
    if not scene._uses_east_53_side_stair(index): return
    var link: Node3D = scene.street_entrance
    var point: Vector3 = link.street_position()
    var source := Builder.saved_position(East53.SIDE_STAIR)
    expect(not source.is_empty() and Vector2(point.x,point.z).distance_to(Vector2(source.position[0],source.position[2]))<.01,
        "Third Avenue curb pin unchanged")
    var points: PackedVector3Array = link.walk_points()
    var peek := link.get_node_or_null("StreetApproachPeek") as Node3D
    expect(is_instance_valid(peek) and peek.find_children("*","CollisionShape3D",true,false).is_empty(),
        "only the render liner is visible when the station model is unloaded")
    expect(is_instance_valid(peek) and not peek.visible,"peek does not duplicate the real gallery indoors")
    var hole: Array = link.street_hole()
    expect(not hole.is_empty() and float(hole[3])<East53.SIDE_STAIR_RUN-2.0,
        "public terrain cut stops at the beginning of the covered lower flight")
    for i in range(1,points.size()):
        if not await walk(scene,points[i]):
            expect(false,"could not reach Third Avenue waypoint %d" % i)
            return
    var apron: Vector3 = point+link.street_out()*.62
    expect(await walk(scene,apron) and scene.street_active,"reaches the exact street landing on foot")
    expect(is_instance_valid(peek) and peek.visible,"sidewalk sees the lit gallery turn instead of a void")
    for i in range(points.size()-1,-1,-1):
        if not await walk(scene,points[i]):
            expect(false,"could not enter through Third Avenue waypoint %d" % i)
            return
    expect(await walk(scene,hall) and scene.current_index==index and not scene.street_active,
        "same stair lands in the F11 mezzanine on entry")


func run() -> void:
    Engine.max_fps=0
    var scene := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    scene.set_process(false)
    scene.set_physics_process(false)
    var local: int = scene.by_id["630"]
    var queens: int = scene.by_id["F11"]
    await exercise(scene,local,queens,-1)
    await exercise(scene,queens,local,1)
    await walk_third_avenue_stair(scene,queens)
    await board_paid_train(scene,local,"6")
    await board_paid_train(scene,queens,"E")
    await board_paid_train(scene,queens,"F")
    expect(longest<.23,"no instantaneous movement (max %.3f m per tick)" % longest)
    print("51/53 St paid mezzanine: %d checks, %d failed, max step %.3f m." % [checks,failures,longest])
    quit(failures)
