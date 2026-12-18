extends SceneTree

const DT := 1.0 / 60.0
var checks := 0
var failures := 0

func _initialize() -> void:
    _test.call_deferred()

func _test() -> void:
    var scene := load("res://scenes/line_1_stations.tscn") as PackedScene
    var world := scene.instantiate() as Node3D
    root.add_child(world)
    var train := world.get_node("R62A") as Node3D
    var observer := world.get_node("Observer") as CharacterBody3D
    var walking_camera := observer.get_node("Camera") as Camera3D
    train.set_physics_process(false)
    observer.set_physics_process(false)
    await physics_frame
    var departure: float = train.departure
    var arrival: float = train.arrival
    _expect(not bool(train.active) and walking_camera.current,
        "Default F5 unexpectedly took the walking camera")
    var starting_offset: float = train.progress - departure
    _expect(starting_offset > 25.0 and starting_offset < 50.0 and float(train.speed) > 5.0
        and not bool(train.doors_open) and float(train.door_amount) == 0.0,
        "F5 did not start with the train already departing with doors closed")
    _expect(int(train.cars[0].hull.collision_layer) == 0,
        "The initial moving train still puts blocking boarding shapes across the platform")

    var initial_ticks := 0
    var moved_with_open_doors := false
    var peak_speed := 0.0
    var last_progress: float = train.progress
    var motion_jump := false
    var blocked_by_moving_hull := false
    var reduced_speed := false
    while initial_ticks < 5000 and float(train.progress) < arrival:
        var last_speed: float = train.speed
        train._physics_process(DT)
        initial_ticks += 1
        var distance := absf(float(train.progress) - last_progress)
        if distance > 0.001 and float(train.door_amount) > .001:
            moved_with_open_doors = true
        if distance > maxf(float(train.speed), last_speed) * DT + .020:
            motion_jump = true
        if float(train.speed) > .055:
            for car: Node3D in train.cars:
                if int(car.hull.collision_layer) != 0:
                    blocked_by_moving_hull = true
        peak_speed = maxf(peak_speed, float(train.speed))
        reduced_speed = reduced_speed or float(train.acceleration) < -.45
        last_progress = float(train.progress)
    _expect(float(train.progress) == arrival and float(train.speed) == 0,
        "Automatic train did not arrive at the exact Rector stop")
    _expect(initial_ticks > 1100 and peak_speed > 9.0 and reduced_speed and not motion_jump,
        "Automatic train did not accelerate and brake continuously using the modeled track")
    _expect(not moved_with_open_doors and not blocked_by_moving_hull,
        "A moving demo train opened doors or kept boarding collision active")
    _expect(walking_camera.current and not bool(train.active),
        "The demo train seized manual control while driving")

    var dwell_ticks := 0
    var opened_at_rect := false
    while dwell_ticks < 1200 and int(train.direction) == 1:
        train._physics_process(DT)
        dwell_ticks += 1
        opened_at_rect = opened_at_rect or float(train.door_amount) > .99
    _expect(int(train.direction) == -1 and float(train.progress) == arrival,
        "The Rector turnaround did not change ends at the stop")
    _expect(dwell_ticks >= 360 and opened_at_rect, "The Rector terminal dwell was skipped")
    var return_ticks := 0
    while return_ticks < 5000 and float(train.progress) > departure:
        train._physics_process(DT)
        return_ticks += 1
    _expect(float(train.progress) == departure and float(train.speed) == 0,
        "The automatic southbound trip did not reach South Ferry")

    for i in 75:
        train._physics_process(DT)
    var riding_point: Vector3 = train.cars[5].to_global(Vector3(0, 1.11125, 0))
    observer.global_position = riding_point
    for i in 720:
        train._physics_process(DT)
    _expect(float(train.progress) == departure and float(train.door_amount) > .99,
        "Demo train departed while the walking observer was inside")
    observer.global_position = riding_point + Vector3.RIGHT * 18.0
    var departure_ticks := 0
    while departure_ticks < 1200 and float(train.progress) < departure + 1.0:
        train._physics_process(DT)
        departure_ticks += 1
    _expect(float(train.progress) >= departure + 1.0, "Demo did not resume after leaving the saloon")
    var moving_at: float = train.progress
    var moving_speed: float = train.speed
    train.take_controls()
    _expect(bool(train.active) and train.camera.current and is_equal_approx(float(train.progress), moving_at)
        and is_equal_approx(float(train.speed), moving_speed), "Taking controls jumped or stopped the live train")
    var strongest_brake := 0.0
    for i in 150:
        train.drive_step(DT, 0.0, true)
        strongest_brake = minf(strongest_brake, float(train.acceleration))
    _expect(strongest_brake < -.7 and float(train.speed) < moving_speed * .2,
        "Manual control did not retain the existing graded service brake")
    var released_at: float = train.progress
    train.leave_controls()
    walking_camera.make_current()
    for i in 120:
        train._physics_process(DT)
    _expect(not bool(train.active) and walking_camera.current and float(train.progress) > released_at + .25,
        "Leaving manual controls did not release back to the automatic train")
    print("F5 demo train: %d checks, %d failures; first trip %.1fs, Rector dwell %.1fs, return %.1fs." %
        [checks, failures, initial_ticks * DT, dwell_ticks * DT, return_ticks * DT])
    world.queue_free()
    for i in 3:
        await process_frame
    quit(1 if failures else 0)

func _expect(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error(message)
