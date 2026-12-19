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


func sample(id: String, origin: Vector3, direction := 1, station := "") -> Dictionary:
    var cars: Array[Dictionary] = []
    var basis := Basis(Vector3.UP, PI) if direction < 0 else Basis.IDENTITY
    for i in 10:
        cars.append({"position": origin + basis.z * 15.6464 * i, "basis": basis})
    return {"id": id, "route": "7X", "position": origin, "basis": basis, "cars": 10,
        "car_samples": cars, "direction": direction, "station_id": station,
        "dwell": not station.is_empty(), "speed": 0.0, "departs_in": 9.0,
        "boards": true, "exit_only": false}


func run() -> void:
    var painter := Painter.new()
    root.add_child(painter)
    var outbound := sample("express", Vector3(0, 0, -18), 1, "stop")
    var other := sample("parked", Vector3(3.8, 0, -18), 1, "stop")
    var parked_third := sample("third", Vector3(-3.8, 0, -18), 1, "stop")
    var parked_fourth := sample("fourth", Vector3(7.6, 0, -18), 1, "stop")
    var nearby_rows := [outbound, other, parked_third, parked_fourth]
    var distant := sample("distant", Vector3(66, 0, -250))
    nearby_rows.append(distant)
    var exterior := Vector3(1.7, 1.11, -18)
    var side := func(_row: Dictionary, _pose: Transform3D) -> int: return 1
    for i in 40:
        await process_frame
        painter.update_trains(nearby_rows, exterior, Callable(),
            Vector3.INF, "stop", side)
    expect(painter.get_meta("detailed_cars") == Painter.DETAIL_CARS, "full detail has a fixed budget")
    expect(painter.can_display_detailed("express", 0), "close arrival has full car")
    expect(not painter.can_display_detailed("distant", 0), "far train retains batch")
    var state: Dictionary = painter._detailed["express/0"]
    var train = state.node
    expect(train.model.has_node("A_InteriorA"), "source interior visible")
    expect(train.body.get_surface_override_material(1) != null, "original translucent glazing present")
    expect(int(train.body.get_instance_shader_parameter("route_badge")) == painter._route_slot("7X"),
        "high detail preserves express sign")
    expect(is_equal_approx(train.leaves[0].position.z, 0.0), "track-side door stays shut")
    expect(absf(train.leaves[2].position.z) > .6, "platform door actually slides")
    expect(painter.boardable_cars().any(func(row: Dictionary) -> bool:
        return row.id == "express" and row.car_index == 0 and row.side == 1 and row.opening >= .9),
        "only physically open detailed car available for board")
    other.boards = false
    other.exit_only = true
    painter.update_trains(nearby_rows, exterior, Callable(), Vector3.INF, "stop", side)
    expect(not painter.boardable_cars().any(func(row: Dictionary) -> bool: return row.id == "parked"),
        "terminal car rejects boarding")
    expect(painter.door_cars().any(func(row: Dictionary) -> bool: return row.id == "parked" and row.exit_only),
        "terminal door still available to alight")
    outbound.departs_in = .5
    painter.update_trains(nearby_rows, exterior, Callable(), Vector3.INF, "stop", side)
    expect(not painter.boardable_cars().any(func(row: Dictionary) -> bool: return row.id == "express"),
        "boarding stops before doors close")
    painter.pin_passenger("express", 0)
    var returning := sample("express", Vector3(0, 0, 0), -1)
    painter.update_trains([returning], Vector3(50, 0, -18))
    var pinned := painter.car_pose("express", 0)
    expect(painter.can_display_detailed("express", 0), "passenger's car cannot demote")
    expect(pinned.basis.is_equal_approx(Basis.IDENTITY), "canonical pose doesn't flip on reversal")
    expect(absf(pinned.origin.z + 140.8176) < .02, "return samples the same physical carriage")
    painter.update_trains([], Vector3.ZERO)
    expect(painter.can_display_detailed("express", 0), "short visibility gap doesn't drop rider interior")
    painter.clear_passenger()
    painter.update_trains([distant], Vector3.ZERO)
    expect(painter.get_meta("detailed_cars") == 0 and painter.get_meta("visible_cars") == 10,
        "leaving detail range restores instanced rolling stock")
    painter.clear()
    expect(painter.door_cars().is_empty() and painter.get_meta("visible_cars") == 0, "scene clears models and open doors")
    painter.free()
    print("Network train detail: %d checks, %d failures." % [checks, failures])
    quit(failures)
