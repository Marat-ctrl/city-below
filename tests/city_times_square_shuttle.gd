extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const TIMES_SQUARE := "902"

var failures := 0
var door_count := 0
var berth_sides: Dictionary = {}


func _initialize() -> void: run.call_deferred()


func expect(condition: bool, label: String) -> void:
    if condition: return
    failures += 1
    print("FAIL ",label)


func run() -> void:
    var city: Node3D = (load("res://scenes/city_preview.tscn") as PackedScene).instantiate()
    root.add_child(city)
    if not city.network_built: await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var index: int = city.by_id[TIMES_SQUARE]
    var station: Node3D = city._build_station_model(index,city)
    var deck: Dictionary = station.boarding_geometry()
    var edge := 28.0 * .3048 * .5
    expect(deck.form == "island" and absf(float(deck.edge)-edge)<.001,"28 ft island between the berths")
    expect(int(city._finish(city.stops[index]).tracks)==2,"two shuttle tracks at Times Square")
    expect(is_equal_approx(float(city._finish(city.stops[city.by_id["901"]]).through_offset),3.75),
        "Grand Central keeps its existing footprint")
    await physics_frame
    await physics_frame
    for side: int in [-1,1]:
        for z: float in [-49.0,0.0,49.0]:
            expect(has_floor(station,Vector3(side*(edge-.07),Kit.PLATFORM_Y,z)),"edge is walkable at %s/%s" % [side,z])
            expect(not has_floor(station,Vector3(side*(edge+.12),Kit.PLATFORM_Y,z)),"no deck beyond edge at %s/%s" % [side,z])

    var service: RefCounted = city.traffic
    for shuttle in service._runs:
        if shuttle.corridor.route != "GS": continue
        for leg: Dictionary in shuttle.legs:
            if leg.kind == service.Leg.DWELL and leg.station_id == TIMES_SQUARE:
                check_berth(service,shuttle.corridor,leg,station,deck)
    expect(berth_sides.has(-1) and berth_sides.has(1),"both shuttle berths serve the island")
    expect(door_count >= 2*6*Passenger.DOOR_Z.size(),"all cars expose inward doors at both stops")
    print("Times Square shuttle: %d berths, %d platform doors, %d failures." % [berth_sides.size(),door_count,failures])
    city.queue_free()
    await process_frame
    quit(failures)


func check_berth(service: RefCounted, corridor: RefCounted, stop: Dictionary, station: Node3D, deck: Dictionary) -> void:
    var direction := int(stop.direction)
    var lane: float = service._physical_side(corridor,direction)
    expect(corridor.car_count==6,"six cars per Shuttle train")
    for car: int in corridor.car_count:
        var pose: Transform3D = service._physical_car_pose(corridor,float(stop.distance),direction,lane,car)
        var centre := station.to_local(pose.origin)
        var side := roundi(signf(centre.x))
        expect(absf(absf(centre.x) - float(deck.edge) - 1.43) < .02,"car %d follows berth %d" % [car,side])
        var inward := -roundi(signf(pose.basis.x.dot(station.global_basis.x)))*side
        var slots := Passenger.platform_door_slots(pose,inward,deck)
        expect(slots.size()==Passenger.DOOR_Z.size(),"car %d reaches the island from berth %d" % [car,side])
        expect(Passenger.platform_door_slots(pose,-inward,deck).is_empty(),"car %d rejects the track-wall side" % car)
        for z: float in slots:
            var landing := Passenger.doorway_landing(pose,inward,z,deck)
            expect(has_floor(station,station.to_local(landing)),"car %d doorway lands on the island" % car)
        door_count += slots.size()
        berth_sides[side] = true


func has_floor(station: Node3D, point: Vector3) -> bool:
    var top := station.to_global(point+Vector3.UP*.15)
    var bottom := station.to_global(point-Vector3.UP*.22)
    var ray := PhysicsRayQueryParameters3D.create(top,bottom,1)
    var hit := root.world_3d.direct_space_state.intersect_ray(ray)
    return not hit.is_empty() and station.is_ancestor_of(hit.collider)
