extends SceneTree

const CITY := preload("res://scenes/city_preview.tscn")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const STATION := "D43"
const F_EDGES := Vector2(-9.46,-3.34)
const DQN_AXES := {"D":-19.5,"Q":6.5,"N":19.5}

var checks := 0
var failures := 0


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func inspect_deck(city: Node3D, model: Node3D, index: int) -> void:
    var geometry: Dictionary = model.boarding_geometry()
    var planned: Dictionary = city._preview_stock_deck(STATION)
    var spans: Array = geometry.platform_spans
    expect(spans == planned.platform_spans,"visible platform uses the same coping as boarding")
    expect(Vector2(spans[1]).distance_to(F_EDGES) < .002,"the F island has its own two coping edges")
    for route: String in DQN_AXES:
        var axis := float(DQN_AXES[route])
        var deck := { "D":0,"Q":2,"N":3 }[route] as int
        expect(Vector2(spans[deck]).distance_to(Vector2(axis-3.17,axis+3.17)) < .002,
            route+" platform edges remain at the original Stillwell dimensions")
    var slab_seen := false
    for node in model._physics.get_children():
        var collider := node as CollisionShape3D
        if not is_instance_valid(collider) or not collider.shape is BoxShape3D: continue
        var half_x: float = collider.shape.size.x*.5
        var half_z: float = collider.shape.size.z*.5
        if not is_equal_approx(collider.shape.size.y,1.54) or absf(collider.position.z) > half_z: continue
        if absf(collider.position.x+6.40) > .10: continue
        var edges := Vector2(collider.position.x-half_x,collider.position.x+half_x)
        if edges.distance_to(F_EDGES) < .002: slab_seen = true
    expect(slab_seen,"solid F platform slab uses the same coping as the visible and boarding edges")
    expect(city.stops[index].id == STATION,"no replacement station or passenger transfer was introduced")


func inspect_calls(city: Node3D) -> void:
    var service = city.traffic
    var deck: Dictionary = city._preview_stock_deck(STATION)
    var local := (deck.frame as Transform3D).affine_inverse()
    var seen := {}
    var neighbor_routes := {}
    var worst_gap := INF
    var f_calls := 0
    var clearance_track := INF
    for trip in service._runs:
        var corridor = trip.corridor
        var route := String(corridor.route)
        if route not in ["F","FX","D","Q","N"]: continue
        var initial_stock := String(corridor.profile.id)
        var initial_half := float(corridor.half_body_centres)
        for leg: Dictionary in trip.legs:
            if leg.kind != service.Leg.DWELL or leg.station_id != STATION: continue
            var direction := int(leg.direction)
            var key := "%s %d %d" % [route,corridor.index,direction]
            if seen.has(key): continue
            seen[key] = true
            var centre := float(leg.distance)-direction*initial_half
            var side: float = service._physical_side(corridor,direction)
            var rail: Vector3 = local*Vector3(service._track_point(corridor,centre,side))
            if route in DQN_AXES:
                neighbor_routes[route] = true
                var same := absf(absf(rail.x-float(DQN_AXES[route]))-4.60)
                expect(same < .035,route+" still uses the original railhead centers")
                var legacy: Array[Transform3D] = service._physical_car_poses(corridor,float(leg.distance),direction,side)
                var n := 0
                for pose: Transform3D in legacy:
                    if not Passenger.platform_door_slots(pose,-1,deck).is_empty() or not Passenger.platform_door_slots(pose,1,deck).is_empty():
                        n += 1
                expect(n == corridor.car_count,route+" still boards from its own island")
                continue
            if route == "F": f_calls += 1
            expect(initial_stock == Stock.LEGACY and not service._has_terminal_road(corridor,STATION),
                "the local pilot does not enable R160B or claim a physical F turnback")
            expect(minf(absf(rail.x+11.10),absf(rail.x+1.70)) < .035,
                "F uses the documented fitted Track 5 / Track 6 berth positions")
            corridor.set_stock("R160B")
            var nose := centre+direction*float(corridor.half_body_centres)
            var poses: Array[Transform3D] = service._physical_car_poses(corridor,nose,direction,side)
            expect(service._rail_covers(corridor,centre),"the ten-car pilot berth lies within the built rails")
            expect(Passenger.formation_fits_platform(poses,deck,"R160B"),
                "each R160B aperture and the whole shell clear the F platform at this stop")
            var margin := minf(centre,float(corridor.metres[-1])-centre)-float(corridor.half_consist)
            worst_gap = minf(worst_gap,margin)
            for car: Transform3D in poses:
                var x := (local*car.origin).x
                var flank_clear := minf(absf(x-(-14.90)),absf(x-1.90))-1.524-1.35
                clearance_track = minf(clearance_track,flank_clear)
            corridor.set_stock(initial_stock)
    expect(f_calls == 4 and neighbor_routes.size() == 3,
        "both regular F corridor patterns and all three neighbor routes were measured")
    expect(clearance_track > .65,"adjacent D/Q consists keep a positive berth clearance")
    print("Stillwell R160B berth rail reserve %.3fm; adjacent train envelope clearance %.3fm." %
        [worst_gap,clearance_track])


func run() -> void:
    var city := CITY.instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index := int(city.by_id[STATION])
    city.select_station(index)
    var model: Node3D = city.station_nodes[index]
    inspect_deck(city,model,index)
    inspect_calls(city)
    print("Stillwell F pilot: %d checks, %d failures." % [checks,failures])
    city.queue_free()
    await process_frame
    quit(failures)
