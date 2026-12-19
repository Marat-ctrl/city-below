extends SceneTree

const City := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const Platform := preload("res://scripts/manhattan/culver_local_platforms.gd")

var failures := PackedStringArray()


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    if not condition: failures.append(label)


func corridor_for(live: RefCounted, model: String) -> RefCounted:
    var trial := Service.Corridor.new()
    trial.route = "G"
    trial.points = live.points
    trial.metres = live.metres
    trial.track_rights = live.track_rights
    trial.track_widths = live.track_widths
    trial.hidden_spans = live.hidden_spans
    trial.set_stock(model)
    return trial


func verify_shape(curve: RefCounted) -> void:
    var old := Platform.Section.new()
    old.frame = curve.frame
    old.rows = curve.rows
    old.is_island = true
    var edge := old.flat_coping()
    var largest := 0.0
    var inverse_error := 0.0
    var outside := 0.0
    for z: float in [-90,-45,-18,0,18,33.9,34.0,36,37.5,40,42.5,45,46.0,46.1,90]:
        for x: float in [-edge-.20,-edge,0,1.4,edge-.90,edge-.40,edge,edge+.30]:
            var flat := Vector3(x,1.1,z)
            var adjusted: Vector3 = curve.bend(flat)
            var changed := adjusted.distance_to(old.bend(flat))
            largest = maxf(largest,changed)
            inverse_error = maxf(inverse_error,flat.distance_to(curve.unbend(adjusted)))
            if x<=edge-.90 or z<=34.0 or z>=46.0:
                outside = maxf(outside,changed)
    expect(largest>.040 and largest<.048,"local coping stays within the 46 mm gameplay allowance")
    expect(inverse_error<.002,"edge transforms remain invertible for walking and doors")
    expect(outside<.001,"opposite face, main island and walk connection coordinates are unchanged")
    print("G24 platform shape: max retreat %.3fm, max inverse residual %.4fm, max outside displacement %.4fm."
        % [largest,inverse_error,outside])


func old_curve(curve: RefCounted) -> RefCounted:
    var prior := Platform.Section.new()
    prior.frame = curve.frame
    prior.rows = curve.rows
    prior.is_island = true
    return prior


func with_curve(deck: Dictionary, curve: RefCounted) -> Dictionary:
    var copy := deck.duplicate()
    copy["retained_curve"] = curve
    copy["to_coordinates"] = curve.world_to_flat.bind(deck.frame)
    copy["from_coordinates"] = curve.flat_to_world.bind(deck.frame)
    copy["basis_at"] = curve.world_basis.bind(deck.frame)
    return copy


func floor_hit(city: Node3D, at: Vector3) -> bool:
    var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.12,at-Vector3.UP*.17,1)
    return not city.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func measure_coping_collision(city: Node3D, index: int, curve: RefCounted) -> void:
    city.select_station(index)
    city.train_draw.clear()
    await physics_frame
    await physics_frame
    var deck: Dictionary = city.station_nodes[index].boarding_geometry()
    var prior := old_curve(curve)
    var edge := float(deck.edge)
    var plane := Passenger.PLATFORM_Y
    expect(not floor_hit(city,prior.flat_to_world(Vector3(edge-.018,plane,40),deck.frame)),
        "built collision does not project into the old coping band at the contact")
    expect(floor_hit(city,curve.flat_to_world(Vector3(edge-.028,plane,40),deck.frame)),
        "retreated platform and yellow-edge slab still provide physical floor")
    expect(floor_hit(city,prior.flat_to_world(Vector3(-edge+.028,plane,40),deck.frame)),
        "the opposite physical slab is unchanged")


func compare_apertures(poses: Array[Transform3D], prior: Dictionary, fresh: Dictionary,
        stock: Dictionary, direction: int) -> void:
    var full_landing := 0
    var old_landing := 0
    var full_lane := 0
    var lane_edge := Passenger._walk_clear_z("R211T",stock)*.9
    for i in poses.size():
        var pose := poses[i]
        var kind := Stock.car_kind("R211T",i)
        var reversed := Stock.cab_reversed("R211T",i)
        var side := Passenger.platform_side(pose,fresh,"R211T",kind,reversed)
        expect(side!=0,"R211T lane %d has a usable door on car %d" % [direction,i+1])
        if side==0: continue
        for bay: float in Stock.door_slots("R211T",kind,reversed,side):
            var now := Passenger.doorway_landing(pose,side,bay,fresh,"R211T").is_finite()
            var before := Passenger.doorway_landing(pose,side,bay,prior,"R211T").is_finite()
            full_landing += int(now)
            old_landing += int(before)
            var cuts_old := true
            var cuts_new := true
            var gap_old: Array[float] = []
            var gap_new: Array[float] = []
            for z: float in [bay-lane_edge,bay,bay+lane_edge]:
                var sill := pose*Vector3(side*float(stock.threshold_x),float(stock.floor_y),z)
                gap_old.append(absf(Passenger.platform_coordinates(sill,prior).x)-float(prior.edge))
                gap_new.append(absf(Passenger.platform_coordinates(sill,fresh).x)-float(fresh.edge))
                cuts_old = cuts_old and Passenger.doorway_landing(pose,side,z,prior,"R211T").is_finite()
                cuts_new = cuts_new and Passenger.doorway_landing(pose,side,z,fresh,"R211T").is_finite()
            full_lane += int(cuts_new)
            expect(not before or now,"coping cannot remove a previously usable R211T door center")
            expect(not cuts_old or cuts_new,"coping cannot remove a previously clear R211T aperture")
            if not now or not cuts_new:
                print("G24 R211T lane %d car %d door z%.3f center %s→%s, strict lane %s→%s, gaps %s→%s"
                    % [direction,i+1,bay,before,now,cuts_old,cuts_new,gap_old,gap_new])
    print("G24 R211T lane %d door centers %d→%d/20, strict walker lanes %d/20."
        % [direction,old_landing,full_landing,full_lane])


func run() -> void:
    var city := City.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    var live
    for trip in service._runs:
        if trip.corridor.route=="G":
            live = trip.corridor
            break
    if live==null:
        push_error("No native G route")
        quit(2)
        return
    var index: int = city.by_id["G24"]
    var deck: Dictionary = city._preview_stock_deck("G24")
    var at: Vector2 = service._closest_along(live,Vector3(deck.frame.origin))
    var pins: Array[Dictionary] = city.StreetBuilder.options(city,index)
    expect(pins.size()==3,"all three verified public street pins remain")
    verify_shape(city.twenty_first_g.deck)
    var prior := with_curve(deck,old_curve(city.twenty_first_g.deck))
    await measure_coping_collision(city,index,city.twenty_first_g.deck)
    for model: String in [Stock.LEGACY,"R211T"]:
        var trial := corridor_for(live,model)
        for side in [-1,1]:
            var poses: Array[Transform3D] = service._physical_car_poses(trial,
                at.x+side*trial.half_body_centres,side,side)
            expect(service._rail_covers(trial,at.x),model+" berth has full rail coverage")
            if model==Stock.LEGACY:
                var bays := 0
                for pose: Transform3D in poses:
                    bays += maxi(Passenger.platform_door_slots(pose,-1,deck).size(),
                        Passenger.platform_door_slots(pose,1,deck).size())
                expect(bays==30,"legacy lane %d has %d/30 door bays" % [side,bays])
            else:
                var issues := Passenger.platform_service_issues(poses,deck,model)
                expect(Passenger.platform_service_allowed(issues),
                    "R211T lane %d has no hard contact or stranded car: %s" % [side,issues])
                if side<0: expect(issues.is_empty(),"the opposite R211T berth stays fully clear")
                else: print("G24 R211T +1 bounded coping checks: ",issues)
                compare_apertures(poses,prior,deck,trial.profile,side)
            var contacts := PackedFloat64Array()
            for step in range(-448,449):
                var car_chain := at.x+float(step)*.25
                var pose: Transform3D = service._pose(trial,car_chain,1,side)
                if Passenger._shell_clears_platform(pose,deck,trial.profile): continue
                contacts.append(car_chain)
            print("G24 %s lane %d: %d moving shell contacts across %d stations, 0.25m sampling."
                % [model,side,contacts.size(),897])
            expect(contacts.is_empty(),"%s lane %d moving shell is clear" % [model,side])
    for failure in failures: print("FAIL ",failure)
    print("G24 local coping: ",failures.size()," failures")
    city.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
