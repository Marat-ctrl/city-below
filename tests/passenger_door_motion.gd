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
    if not ride.has_method("begin_boarding"):
        expect(false,"a boarding request preserves feet and advances across doorway over physics ticks")
        quit(failures)
        return
    var pose := Transform3D(Basis.IDENTITY, Vector3(1.905,0,0))
    var entry := {"id":"A/0/1","route":"A","car_index":1,"pose":pose,"side":1,"local_z":4.82}
    var starting_feet := Vector3(3.57,1.10,4.82)
    ride.begin_boarding(entry)
    expect(ride.transitioning(),"boarding enters the animated threshold state")
    var feet := starting_feet
    var last_distance := INF
    for tick in 55:
        if not ride.transitioning(): break
        var next: Vector3 = ride.advance_threshold(feet,pose,1.0/60.0)
        expect(next.distance_to(feet) <= 3.05/60+.001,"boarder never jumps farther than a walking step")
        expect(next.distance_to(ride.world_floor(pose)) <= last_distance,"closing in on the real floor")
        last_distance = next.distance_to(ride.world_floor(pose))
        feet = next
    expect(not ride.transitioning() and feet.distance_to(ride.world_floor(pose)) < .001,"inside at the true aisle after walking")
    ride.begin_alighting(starting_feet)
    for tick in 55:
        if not ride.transitioning(): break
        var next: Vector3 = ride.advance_threshold(feet,pose,1.0/60.0)
        expect(next.distance_to(feet) <= 3.05/60+.001,"walks out over the step without a jump")
        feet = next
    expect(not ride.transitioning() and feet.distance_to(starting_feet) < .001,"alights continuously onto landing")
    print("Passenger moving thresholds: ",failures," failures.")
    quit(failures)
