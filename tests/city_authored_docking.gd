extends SceneTree

const Passenger := preload("res://scripts/manhattan/passenger_ride.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    var city = load("res://scenes/city_preview.tscn").instantiate()
    root.add_child(city)
    await city.network_ready
    city.set_process(false)
    city.set_physics_process(false)
    var service = city.traffic
    for stop: String in ["139","142"]:
        city.select_station(city.by_id[stop])
        var platform: Dictionary = city._boarding_platform()
        var checked := 0
        var accepted := 0
        var opening_roles := {}
        for call_at: Dictionary in service._calls_by_station.get(stop,[]):
            var instance = call_at.run
            if instance.corridor.route != "1" or not call_at.has_rail: continue
            var leg: Dictionary = instance.legs[call_at.index]
            checked += 1
            var count := 0
            for i in service.CAR_COUNT:
                var direction := int(leg.direction)
                var pose: Transform3D = service._physical_car_pose(instance.corridor,leg.distance,direction,direction,i)
                var side := Passenger.platform_side(pose,platform)
                if side != 0:
                    count += Passenger.platform_door_slots(pose,side,platform).size()
            if count > 0:
                accepted += 1
                opening_roles["%s %s" % [leg.call_kind,leg.direction]] = count
        var matched := false
        for call_at: Dictionary in service._calls_by_station.get(stop,[]):
            var train = call_at.run
            if train.corridor.route != "1" or not call_at.has_rail: continue
            if train.legs[call_at.index].call_kind == "terminal_arrival": continue
            service._clock = train.start_times[call_at.index] + 2.5 - train.shift + train.delay + train.cycle
            service._stale = true
            city.train_draw.clear()
            city._render_station_trains(0.0)
            var state: Dictionary = service.ride_state(train.id)
            var doors: Array = city.train_draw.boardable_cars()
            print(stop," ",train.id," ",state.phase," physical ",state.physical,
                " doors ",doors.size()," due ",state.departs_in)
            if doors.any(func(c: Dictionary) -> bool: return c.id == train.id):
                matched = true
                break
        expect(matched,stop+" live renderer publishes open doors")
        expect(checked > 0 and accepted == checked and opening_roles.size() >= 2,stop+" every modeled call has usable doors")
        print(stop,": ",accepted,"/",checked," calls with a safe door; ",opening_roles)
    quit(int(failures>0))
