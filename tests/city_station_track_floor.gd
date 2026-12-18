extends SceneTree

const Kit := preload("res://scripts/manhattan/station_kit.gd")

var checked := 0
var failures := 0

func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        print("FAIL ",label)


func run() -> void:
    var fixtures: Array[Dictionary] = [
        {"id":"R25","style":"bmt","environment":"tunnel","form":"side"},
        {"id":"A38","style":"ind","environment":"tunnel","form":"island","through_offset":3.75},
        {"id":"A40","style":"ind","environment":"tunnel","form":"dual","tracks":4},
        {"id":"414","style":"elevated","environment":"elevated","form":"side"},
        {"id":"S31","style":"elevated","environment":"open","form":"side"},
    ]
    for spec in fixtures:
        var station := Kit.new()
        root.add_child(station)
        station.build({"id":spec.id,"name":"Station " + spec.id,"routes":["A"],
            "city_evidence":{"structure":"Open Cut" if spec.id == "S31" else ""}},spec)
        await physics_frame
        await physics_frame
        var floor_points: Array[float] = [-1.905,0,1.905,-Kit.EDGE_X+.15,Kit.EDGE_X-.15]
        if spec.form == "island":
            floor_points = [-5.17,-3.75,-2.62,2.62,3.75,5.17]
        var half := .5*float(station.get_meta("platform_length_m"))
        for x in floor_points:
            for z: float in [-half+.29,-11.8,0.0,12.5,half-.29]:
                expect(_hits_y(station,Vector3(x,.46,z),-.48),spec.id+" track bed at (%.2f,%.2f)" % [x,z])
        if spec.form == "dual":
            for x: float in [-8.05,8.05]:
                expect(_hits_y(station,Vector3(x,.46,0),-.257),spec.id+" visible outer bed has a floor")
        var platform := station.walk_spawn()
        expect(_hits_y(station,platform+Vector3.UP*.14,Kit.PLATFORM_Y),spec.id+" original platform stays unchanged")
        var lower := _hit(station,Vector3(1.905,.35,half+30.0),Vector3(1.905,-7.0,half+30.0))
        expect(lower.is_empty(),spec.id+" no unlimited safety plane")
        if spec.environment != "tunnel":
            for side: float in [-1,1]:
                for end: float in [-1,1]:
                    var outer := Vector3(side*4.85,Kit.PLATFORM_Y+.91,(half+1.5)*end)
                    var inner := Vector3(side*4.85,Kit.PLATFORM_Y+.91,(half-1.50)*end)
                    expect(not _hit(station,inner,outer).is_empty(),spec.id+" deck end has a visible guard")
        root.remove_child(station)
        station.queue_free()
    print("Station track floors: %d checks, %d failures." % [checked,failures])
    quit(failures)


func _hit(station: Node3D, a: Vector3, b: Vector3) -> Dictionary:
    return station.get_world_3d().direct_space_state.intersect_ray(
        PhysicsRayQueryParameters3D.create(station.to_global(a),station.to_global(b),1))


func _hits_y(station: Node3D, start: Vector3, y: float) -> bool:
    var result := _hit(station,start,Vector3(start.x,y-.61,start.z))
    return not result.is_empty() and absf(station.to_local(result.position).y-y)<.018
