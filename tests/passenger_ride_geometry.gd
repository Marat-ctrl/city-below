extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var script := "res://scripts/manhattan/passenger_ride.gd"
    if not ResourceLoader.exists(script):
        expect(false,"passenger controller resource exists")
        quit(failures)
        return
    var ride: RefCounted = load(script).new()
    var platform := {"frame":Transform3D.IDENTITY,"form":"side","edge":3.335,"outer":6.63,"half_length":83.0}
    var pose := Transform3D(Basis.IDENTITY,Vector3(1.905,0,0))
    expect(ride.platform_side(pose,platform) == 1,"doors open away from tracks on a side platform")
    pose.origin.x = -1.905
    expect(ride.platform_side(pose,platform) == -1,"other track opens toward its own platform")
    pose = Transform3D(Basis(Vector3.UP,PI),Vector3(-1.905,0,0))
    expect(ride.platform_side(pose,platform) == 1,"reversed car opens on correct world side")
    pose.origin.y = 5
    expect(ride.platform_side(pose,platform) == 0,"overlapping levels cannot board")
    pose.origin = Vector3(1.905,0,92)
    expect(ride.platform_side(pose,platform) == 0,"no door opening beyond platform end")
    pose = Transform3D(Basis.IDENTITY,Vector3(3.75,0,0))
    platform.form = "island"
    platform.edge = 2.32
    expect(ride.platform_side(pose,platform) == -1,"doors face inward at the island platform")
    pose.origin.x = 8.0
    expect(ride.platform_side(pose,platform) == 0,"a car too far from the platform cannot open doors")
    pose.origin.x = 3.75
    var car := {"id":"A/0/1","route":"A","car_index":1,"pose":pose,"side":-1,"opening":1.0,"boards":true}
    expect(ride.boarding_point([car],platform,Vector3(0,1.1,7)).is_empty(),"cannot board across the island or away from doorway")
    var entry: Dictionary = ride.boarding_point([car],platform,Vector3(1.92,1.11,4.81))
    expect(not entry.is_empty(),"nearby open door available")
    car.opening = .4
    expect(ride.boarding_point([car],platform,Vector3(1.92,1.11,4.81)).is_empty(),"doors not open enough to board")
    car.opening = 1.0
    car.boards = false
    expect(ride.boarding_point([car],platform,Vector3(1.92,1.11,4.81)).is_empty(),"exit-only cannot board")
    if not entry.is_empty():
        ride.board(entry)
        expect(ride.is_aboard() and ride.train_id == "A/0/1" and ride.car_index == 1,"boards a specific physical car")
        expect((ride.world_floor(pose)-pose.origin).distance_to(Vector3(-.72,1.11125,4.8006))<.010,"places the rider inside the door")
        ride.walk(Vector3(-100,0,100))
        expect(absf(ride.floor_local.x)<=.73 and absf(ride.floor_local.z)<=6.4,"body cannot walk beyond walls and ends")
        expect(ride.alighting_point([car],platform).is_empty(),"must be close to a doorway inside the car")
        ride.floor_local = Vector3(-.72,1.11125,4.8006)
        var exit: Dictionary = ride.alighting_point([car],platform)
        expect(not exit.is_empty(),"exit-only allows leaving through the open door")
        platform.stair_bounds = [Rect2(-1.78,4.0,3.56,2.0)]
        expect(ride.alighting_point([car],platform).is_empty(),"guard wall must clear the full passenger capsule")
        expect(ride.platform_door_slots(pose,-1,platform).size()==2,"only the affected door is blocked")
        platform.erase("stair_bounds")
        expect(ride.alighting_point([],platform).is_empty(),"cannot leave the moving car")
        ride.clear()
        expect(not ride.is_aboard(),"ride state clears")
    print("Passenger doorway geometry: %d checks, %d failures." % [checks,failures])
    quit(failures)
