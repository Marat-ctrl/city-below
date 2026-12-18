extends SceneTree

const Painter := preload("res://scripts/manhattan/network_train_visuals.gd")
const Detail := preload("res://scripts/manhattan/network_detail_car.gd")
const FORMATION := [Painter.Wagon.A,Painter.Wagon.B,Painter.Wagon.B,Painter.Wagon.B,
    Painter.Wagon.A_REVERSED,Painter.Wagon.A,Painter.Wagon.B,Painter.Wagon.B,Painter.Wagon.B,Painter.Wagon.A_REVERSED]

var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ",label)
        failures += 1


func track(offset: float) -> Transform3D:
    var phase := offset/27.0
    var through := Vector3(cos(phase)*5.0/27.0,.008,1.0).normalized()
    return Transform3D(Basis.looking_at(-through),Vector3(sin(phase)*5.0,offset*.008,offset))


func run() -> void:
    var fleet := Painter.new()
    root.add_child(fleet)
    var head := track(0)
    var train := {"id":"express","route":"A","position":head.origin,"basis":head.basis,"direction":1,
        "cars":10,"dwell":true,"station_id":"platform","boards":true,"departs_in":10.0,"dwell_elapsed":2.4}
    var sampler := func(_train_id: String,distance: float) -> Transform3D: return track(distance)
    var select_side := func(_train: Dictionary,_pose: Transform3D) -> int: return 1
    for i in 10:
        var pose := track(Painter.CAR_PITCH*i)
        var viewer := pose*Vector3(3.75,1.72,0)
        fleet.update_trains([train],viewer,sampler,Vector3.INF,"platform",select_side,.032)
        expect(Painter.formation_at(i,10) == FORMATION[i],"canonical wagon type %d" % i)
        expect(fleet.get_meta("visible_cars") == 10,"all ten physical frames visible near wagon %d" % i)
        expect(fleet.can_display_detailed("express",i),"walk to full model on wagon %d" % i)
        if not fleet.can_display_detailed("express",i):
            continue
        var state: Dictionary = fleet._detailed["express/%d" % i]
        var car = state.node
        var expected_cab: bool = FORMATION[i] != Painter.Wagon.B
        expect(state.cab == expected_cab and car.model.name == ("CarA" if expected_cab else "CarB"),
            "source cab or saloon template %d" % i)
        expect(is_equal_approx(absf(car.model.rotation.y),PI if FORMATION[i] == Painter.Wagon.A_REVERSED else 0.0),
            "correct A-end facing %d" % i)
        expect(int(car.body.get_instance_shader_parameter("plate")) == i,
            "original pair of number series in canonical order %d" % i)
        var board := fleet.boardable_cars()
        expect(board.any(func(record: Dictionary) -> bool: return record.id == "express" and record.car_index == i),
            "boardable door even at carriage %d" % (i+1))
        var front := track(Painter.CAR_PITCH*i-Detail.HALF_TRUCK_SPACING)
        var rear := track(Painter.CAR_PITCH*i+Detail.HALF_TRUCK_SPACING)
        var expected_front: Transform3D = rear if FORMATION[i] == Painter.Wagon.A_REVERSED else front
        var truck: Node3D = car._trucks[1]
        expect(truck.global_position.distance_to(expected_front.origin+expected_front.basis.y*Detail.WHEEL_RADIUS) < .002,
            "visible leading bogie follows the actual rail on curves %d" % i)

    fleet.update_trains([train],track(Painter.CAR_PITCH*4.5).origin,sampler)
    var fourth = fleet._detailed["express/4"].node
    var fifth = fleet._detailed["express/5"].node
    var back_link: Node3D = fourth._links[0]
    var front_link: Node3D = fifth._links[0]
    var junction_a := back_link.global_position-back_link.global_basis.z*Detail.COUPLER_REACH
    var junction_b := front_link.global_position-front_link.global_basis.z*Detail.COUPLER_REACH
    expect(junction_a.distance_to(junction_b) < .002,"two five-car units meet at the visible couplers")

    fleet.update_trains([train],Vector3(570,2,70),sampler)
    expect(fleet.get_meta("detailed_cars") == 0 and fleet.get_meta("visible_cars") == 10,
        "distant ten-car train uses no full models")
    expect(fleet._batches[2].multimesh.visible_instance_count == 4,
        "four original cab ends retained in the far A batch")
    expect(fleet._batches[5].multimesh.visible_instance_count == 6,
        "six original middle-car silhouettes retained in the far B batch")
    fleet.free()
    print("Ten-car fleet presentation: %d checks, %d failures." % [checks,failures])
    quit(failures)
