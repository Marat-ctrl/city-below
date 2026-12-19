extends SceneTree

const Painter := preload("res://scripts/manhattan/network_train_visuals.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1


func sample(origin: Vector3, station: String) -> Dictionary:
    return {"id":"train", "route":"7X", "position":origin, "basis":Basis.IDENTITY,
        "direction":1, "cars":1, "station_id":station, "dwell":not station.is_empty(),
        "speed":0.0 if not station.is_empty() else 9.0, "departs_in":8.0, "boards":true}


func run() -> void:
    var painter := Painter.new()
    root.add_child(painter)
    var first := sample(Vector3(0,0,-12), "origin")
    var other_side := sample(Vector3(0,0,-18), "destination")
    var right := func(_row: Dictionary, _pose: Transform3D) -> int: return 1
    var left := func(_row: Dictionary, _pose: Transform3D) -> int: return -1
    var view := Vector3.ZERO
    painter.update_trains([first], view, Callable(), Vector3.INF, "origin", right, 1.0)
    var car = painter._detailed["train/0"].node
    expect(car.opening >= .9 and car.door_side == 1, "right platform leaves open before waiting")
    expect(painter.boardable_cars().size() == 1, "open berth is visible before a reset")
    painter.pin_passenger("train", 0)
    var wheel_angle: float = car.wheels[0].rotation.x
    painter.reset_after_time_warp()
    expect(painter.boardable_cars().is_empty() and painter.door_cars().is_empty(),
        "old doors cannot be used after time changes")
    expect(painter.car_pose("train", 0).is_equal_approx(Transform3D.IDENTITY),
        "old berth pose is cleared before a fresh frame")
    expect(car.opening == 0.0 and car.door_side == 0, "detailed model forgets previous platform side")
    for door in car.leaves:
        expect(is_zero_approx(door.position.z), "closed leaf at frame zero")

    var approaching := sample(other_side.position, "")
    painter.update_trains([approaching], view, Callable(), Vector3.INF, "destination", left, 0)
    expect(painter.door_cars().is_empty() and car.opening == 0.0,
        "approaching train has no stale opening")
    expect(is_equal_approx(car.wheels[0].rotation.x,wheel_angle),
        "skipped distance is not interpreted as wheel movement")
    expect(painter._detailed["train/0"].node == car, "time change keeps the same detailed model")
    expect(painter.car_pose("train",0).origin.is_equal_approx(other_side.position),
        "fresh frame reports new position")

    painter.update_trains([other_side], view, Callable(), Vector3.INF, "destination", left, .2)
    expect(car.door_side == -1 and car.opening > 0.0 and car.opening < .9,
        "new opposite platform side starts opening without a stale close cycle")
    expect(painter.door_cars().is_empty(), "wait does not bypass door animation")
    expect(not is_zero_approx(car.leaves[0].position.z) and is_zero_approx(car.leaves[2].position.z),
        "only the new platform side moves")
    painter.update_trains([other_side], view, Callable(), Vector3.INF, "destination", left, .9)
    expect(painter.door_cars().size() == 1 and painter.door_cars()[0].side == -1,
        "boarding returns only at the new open side")
    painter.free()
    print("Time change and train render: %d checks, %d failures." % [checks, failures])
    quit(failures)
