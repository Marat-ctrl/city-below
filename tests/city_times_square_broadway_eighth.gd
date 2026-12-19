extends SceneTree

const StreetBuilder := preload("res://scripts/manhattan/street_builder.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const STOP_SPEC := {
    "R16": {"routes": ["N","Q","R","W"], "express": ["Q"], "inner": 2.05, "outer": 11.38, "stagger": 0.0},
    "A27": {"routes": ["A","C","E"], "express": ["A"], "inner": 2.16, "outer": 12.55, "stagger": 76.0},
    "D16": {"routes": ["B","D","F","FX","M"], "express": ["B","D"], "inner": 1.905, "outer": 8.05, "stagger": 0.0},
}
const PLATFORM_Y := 1.0922

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ", label)


func drawn_lanes(rails: Node3D, station: Transform3D, z: float, routes: Array) -> Array[float]:
    var lanes: Array[float] = []
    var world := station * Vector3(0, 0, z)
    var cell: Vector2i = rails._cell(Vector2(world.x,world.z),rails.MERGE_CELL)
    var inverse := station.affine_inverse()
    for dx in range(-1,2):
        for dz in range(-1,2):
            for span in rails._merge_grid.get(cell+Vector2i(dx,dz),[]):
                if span.route not in routes: continue
                rails._prepare_running_lanes(span)
                rails._prepare_rail_heads(span)
                for i in span.lane_sources.size():
                    var a: Vector3 = inverse*span.lane_sources[i].begin
                    var b: Vector3 = inverse*span.lane_sources[i].end
                    if (a.z-z)*(b.z-z)>0.0 or absf(a.z-b.z)<.001: continue
                    var t := (z-a.z)/(b.z-a.z)
                    if not rails._inside_lane_part(span.lane_parts[i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i],t): continue
                    if not rails._inside_lane_part(span.head_parts[2*i+1],t): continue
                    var at := a.lerp(b,t)
                    if absf(at.y)<.2 and not lanes.any(func(x: float) -> bool: return absf(x-at.x)<.12):
                        lanes.append(at.x)
    lanes.sort()
    return lanes


func train_calls(city: Node3D, id: String, deck: Dictionary, spec: Dictionary) -> void:
    var calls := {}
    var traffic = city.traffic
    var inverse: Transform3D = deck.frame.affine_inverse()
    for run_item in traffic._runs:
        var corridor = run_item.corridor
        if corridor.route not in spec.routes: continue
        for leg: Dictionary in run_item.legs:
            if leg.kind!=traffic.Leg.DWELL or leg.station_id!=id: continue
            var direction := int(leg.direction)
            var key := "%s/%s/%d" % [corridor.route,corridor.variant,direction]
            if calls.has(key): continue
            calls[key] = true
            var express: bool = corridor.route in spec.express
            var expected_x := float(spec.inner) if express else float(spec.outer)
            var docks := 0
            var gaps := 0
            var center := Vector3.ZERO
            for car in traffic.CAR_COUNT:
                var pose: Transform3D = traffic._physical_car_pose(corridor,leg.distance,direction,direction,car)
                var local := inverse*pose.origin
                center += local/traffic.CAR_COUNT
                if absf(absf(local.x)-expected_x)<.2 and absf(local.y)<.2: docks += 1
                var side := Passenger.platform_side(pose,deck)
                if side==0: continue
                var faces_out := (inverse.basis*(pose.basis.x*side)).x*local.x>0.0
                var slots := Passenger.platform_door_slots(pose,side,deck)
                # The Bryant Park local pair can face a guarded stair at individual bays.
                var expected_slots := 1 if id=="D16" and not express else Passenger.DOOR_Z.size()
                if faces_out!=express or slots.size()<expected_slots: continue
                var rider := Passenger.new()
                var opening := {"id":"test","route":corridor.route,"pose":pose,"opening":1.0,"boards":true,
                    "side":side,"slots":slots,"car_index":car}
                for slot: float in slots:
                    var landing := Passenger.doorway_landing(pose,side,slot,deck)
                    var entry := rider.walking_entry([opening],deck,landing,pose.basis.x*(-side*.35))
                    if entry.is_empty(): continue
                    gaps += 1
                    break
            expect(docks==10 and gaps==10,"%s %s: %d/10 cars dock, %d/10 can be walked into" % [id,key,docks,gaps])
            var expected_z := -signf(center.x)*float(spec.stagger)
            expect(absf(center.z-expected_z)<.5,"%s %s stops at %.1f m, expected %.1f m" % [id,key,center.z,expected_z])
    for route: String in spec.routes:
        for direction in [-1,1]:
            var regular := "%s/representative_weekday/%d" % [route,direction]
            expect(calls.has(regular),"%s retains %s" % [id,regular])


func physical_platform(city: Node3D, deck: Dictionary, spec: Dictionary, id: String) -> void:
    var frame: Transform3D = deck.frame
    var space := root.world_3d.direct_space_state
    var ignore: Array[RID] = [city.body.get_rid()]
    var half := 91.0 + float(spec.stagger)
    var expected := [-float(spec.outer),-float(spec.inner),float(spec.inner),float(spec.outer)]
    for z: float in [-half-14.0,-half+12.0,0.0,half-12.0,half+14.0]:
        var lanes := drawn_lanes(city.track_mesh,frame,z,spec.routes)
        var correct := lanes.size()==expected.size()
        if correct:
            for i in lanes.size(): correct = correct and absf(lanes[i]-expected[i])<.2
        expect(correct,"%s four running lanes and both railheads at %.1f m: %s" % [id,z,lanes])
    for lane: float in expected:
        for edge: float in [-1.12,1.12]:
            var a := frame*Vector3(lane+edge,1.53,-half-14.0)
            var b := frame*Vector3(lane+edge,1.53,half+14.0)
            var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,ignore))
            expect(hit.is_empty(),"%s lane %.2f clears shell and portals on side %.2f" % [id,lane,edge])
    if id!="A27": return
    var berth := (float(deck.edge)+float(deck.outer))*.5
    for side: float in [-1.0,1.0]:
        var center := -side*float(spec.stagger)
        for z: float in [center-84.0, center, center+84.0]:
            var point := Vector3(side*berth,PLATFORM_Y+.045,z)
            expect(Passenger.is_on_platform(frame*point,deck),"A27 passenger floor includes %.1f m" % z)
            var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(frame*(point+Vector3.UP*.13),
                frame*(point-Vector3.UP*.20),1,ignore))
            expect(not hit.is_empty(),"A27 floor collision at %.1f m" % z)
        var other := Vector3(side*berth,PLATFORM_Y+.045,-center)
        expect(not Passenger.is_on_platform(frame*other,deck),"A27 has no island on the other side at %.1f m" % -center)
        var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(frame*(other+Vector3.UP*.13),
            frame*(other-Vector3.UP*.20),1,ignore))
        expect(hit.is_empty(),"A27 no phantom floor collision at %.1f m" % -center)


func run() -> void:
    var city := preload("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    for id: String in STOP_SPEC:
        var index: int = city.by_id[id]
        var unloaded := StreetBuilder.landing(city,index)
        var model: Node3D = city._build_station_model(index,city)
        city.station_nodes[index] = model
        var loaded := StreetBuilder.landing(city,index)
        expect(loaded.is_equal_approx(unloaded),"%s loaded and unloaded entrances share a mouth" % id)
        if id=="D16":
            expect(loaded.is_equal_approx(Vector3(14.38,-3.2,-18.0)),"D16 retains its existing transfer mouth")
        else:
            expect(loaded.y>PLATFORM_Y,"%s street mouth connects from the overhead landing" % id)
        var deck: Dictionary = model.boarding_geometry()
        var spec: Dictionary = STOP_SPEC[id]
        expect(deck.form=="dual","%s retains two public islands" % id)
        train_calls(city,id,deck,spec)
        await physics_frame
        await physics_frame
        physical_platform(city,deck,spec,id)
        city.station_nodes.erase(index)
        model.queue_free()
        await process_frame
    print("Times Square Broadway, Sixth and Eighth Avenue: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    await process_frame
    quit(failures)
