extends SceneTree

const SCENE := preload("res://scenes/city_preview.tscn")
const Service := preload("res://scripts/manhattan/network_service.gd")
const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
const TRAIN := "A:0:0"
const STATION := "A38"
const LAST_CAR := Service.CAR_COUNT - 1

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func seek_departure(service: RefCounted) -> float:
    var run_item = service._runs_by_id[TRAIN]
    for i in run_item.legs.size():
        var leg: Dictionary = run_item.legs[i]
        if leg.kind == Service.Leg.DWELL and leg.station_id == STATION and int(leg.direction) == 1:
            var departure := float(run_item.start_times[i+1])-float(run_item.shift)+3.0*float(run_item.cycle)
            service._clock = departure-2.0
            service._stale = true
            return departure
    return INF


func run() -> void:
    var scene := SCENE.instantiate()
    root.add_child(scene)
    if not scene.network_built: await scene.network_ready
    await process_frame
    scene.set_process(false)
    scene.set_physics_process(false)
    scene.select_station(scene.by_id[STATION])
    var service = scene.traffic
    var departure := seek_departure(service)
    if not is_finite(departure):
        expect(false,"real A line departure fixture exists")
        quit(failures)
        return
    var tail: Dictionary = service.ride_state(TRAIN,LAST_CAR)
    var world: Transform3D = tail.pose
    var deck: Dictionary = scene._boarding_platform()
    var side := Passenger.platform_side(world,deck)
    var landing := Vector3.INF
    for z: float in Passenger.DOOR_Z:
        landing = Passenger.doorway_landing(world,side,z,deck)
        if landing.is_finite(): break
    if not landing.is_finite():
        expect(false,"tail door alignable alongside platform")
        quit(failures)
        return
    scene.body.global_position = landing
    for frame in 26:
        scene._process(.033)
    var before: Transform3D = scene.train_draw.car_pose(TRAIN,LAST_CAR)
    var label := "line A at Fulton St"
    expect(scene.train_draw.visible_consist_ids().has(TRAIN),"same closing train is drawn at " + label)
    expect(before.origin.distance_to(world.origin) < .02,"initial tail shown at its Fulton berth")
    expect(scene.train_draw.can_display_detailed(TRAIN,LAST_CAR),"near tail promoted before departure")
    var same_tail := 0
    for frame in 5*30:
        scene._process(1.0/30.0)
        var row: Dictionary = service.ride_state(TRAIN,LAST_CAR)
        var drawn: Transform3D = scene.train_draw.car_pose(TRAIN,LAST_CAR)
        if not scene.train_draw.visible_consist_ids().has(TRAIN) or drawn.origin.distance_to(row.pose.origin) > .06:
            break
        same_tail += 1
    expect(same_tail == 150,"same tail stays rendered all 150 frames through departure")
    var after: Transform3D = scene.train_draw.car_pose(TRAIN,LAST_CAR)
    expect(after.origin.distance_to(before.origin) > 4.0,"tail actually pulled away")
    expect(scene.train_draw.visible_consist_ids().has(TRAIN),"no overlap cull after doors close")
    expect(not scene.train_draw.boardable_cars().any(func(car: Dictionary) -> bool: return car.id == TRAIN),
        "departing train is rendered but cannot be boarded")
    scene.queue_free()
    print("City departure draw: %d checks, %d failures." % [checks,failures])
    quit(failures)
