extends SceneTree

const Ride := preload("res://scripts/manhattan/passenger_ride.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        print("FAIL ",label)
        failures += 1

func run() -> void:
    var ride := Ride.new()
    var platform := {"frame":Transform3D.IDENTITY,"form":"side","edge":3.335,"outer":6.63,"half_length":83.0}
    var pose := Transform3D(Basis.IDENTITY,Vector3(1.905,0,0))
    var car := {"id":"A/0/1","route":"A","car_index":1,"pose":pose,"side":1,"opening":1.0,"boards":true}
    expect(not ride.walking_entry([car],platform,Vector3(3.24,1.10,0),Vector3(-.052,0,0)).is_empty(),
        "a capsule still grounded on the platform lip can board")
    expect(not ride.walking_entry([car],platform,Vector3(3.55,1.10,.371),Vector3(-.115,0,0)).is_empty(),
        "the boarding lane uses the same clearance as the real leaf opening")
    expect(not ride.walking_entry([car],platform,Vector3(3.51,1.10,.10),Vector3(-.012,0,.063)).is_empty(),
        "an oblique walk still boards when crossing a real door plane")
    expect(ride.walking_entry([car],platform,Vector3(3.51,1.10,.10),Vector3(0,0,.063)).is_empty(),
        "parallel walking cannot board")
    car["slots"] = [0.0]
    expect(ride.walking_entry([car],platform,Vector3(3.55,1.10,4.8006),Vector3(-.115,0,0)).is_empty(),
        "a rendered open bay without a supported landing cannot board")
    expect(not ride.walking_entry([car],platform,Vector3(3.55,1.10,0),Vector3(-.115,0,0)).is_empty(),
        "a supported bay of the same car remains boardable")
    expect(ride.walking_entry([car],platform,Vector3(3.55,-.48,0),Vector3(-.115,0,0)).is_empty(),
        "standing on track slab cannot board the high doors")
    car.erase("slots")
    pose.origin.x = 8.06
    car["pose"] = pose
    car["side"] = -1
    platform["form"] = "dual"
    expect(not ride.walking_entry([car],platform,Vector3(6.32,1.10,0),Vector3(.28,0,0)).is_empty(),
        "dual-platform outer tracks board toward the middle platform, not the wall")
    platform["form"] = "side"
    expect(ride.walking_entry([car],platform,Vector3(6.32,1.10,0),Vector3(.28,0,0)).is_empty(),
        "ordinary side platform creates no imaginary outer edge")
    pose.origin = Vector3(1.905,.32875,0)
    car["pose"] = pose
    car["side"] = 1
    platform["floor_y"] = 1.44
    var adjusted := Ride.doorway_landing(pose,1,0,platform)
    expect(adjusted.is_finite() and absf(adjusted.y-1.484)<.001,
        "an exact station adapter supplies the measured floor datum")
    platform["to_coordinates"] = func(world: Vector3) -> Vector3:
        return Vector3(world.x-.004*world.z*world.z,world.y,world.z)
    platform["from_coordinates"] = func(local: Vector3) -> Vector3:
        return Vector3(local.x+.004*local.z*local.z,local.y,local.z)
    platform["basis_at"] = func(z: float) -> Basis:
        var tangent := Vector3(.008*z,0,1).normalized()
        return Basis(Vector3.UP.cross(tangent),Vector3.UP,tangent)
    pose.origin = Vector3(1.905+.004*40.0*40.0,.32875,40.0)
    var curved := Ride.doorway_landing(pose,1,0,platform)
    expect(curved.is_finite() and Ride.is_on_platform(curved,platform),
        "curved station coordinates map the same physical doorstep back onto the deck")
    print("Passenger door contact: ",failures," failures.")
    quit(failures)
