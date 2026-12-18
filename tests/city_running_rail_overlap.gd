extends SceneTree

const Tracks := preload("res://scripts/manhattan/network_tracks.gd")

var checked := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func expect(condition: bool, label: String) -> void:
    checked += 1
    if not condition:
        failures += 1
        printerr(label)


func run() -> void:
    var mesh := Tracks.new()
    root.add_child(mesh)
    mesh.build([
        {"id":"A","paths":[[[0.0,0.0],[0.0,240.0]]]},
        {"id":"N","paths":[[[3.81,30.0],[3.81,180.0],[3.81,240.0]]]},
    ],project,Callable(),Callable(),Callable(),Callable(),Callable(),true)
    var centerline := float(mesh.get_meta("retained_length_m"))
    var measured := mesh.measure_running_lanes()
    var clipped := measured.y
    expect(is_equal_approx(centerline,450.0),"parallel corridor source geometry stays intact")
    expect(absf(clipped-210.0) < .20,
        "an exact shared lane is drawn once, including unequal source segmentation and tile boundaries")
    expect(absf(measured.x-690.0) < .20,
        "the other running lanes are retained")

    mesh.configure_enclosures(func(_point: Vector2) -> float: return 9.0)
    mesh.build([
        {"id":"A","paths":[[[0.0,0.0],[0.0,240.0]]]},
        {"id":"N","paths":[[[3.81,240.0],[3.81,0.0]]]},
    ],project,Callable(),Callable(),Callable(),Callable(),Callable(),true)
    expect(absf(mesh.measure_running_lanes().y-240.0) < .20,
        "opposite source direction still shares the same physical lane")

    mesh.stream_view(Vector3(0,0,110),20)
    var three_lanes := sleeper_count(mesh)
    expect(three_lanes > 1100 and three_lanes < 1250,
        "streamed meshes emit sleepers for three lanes rather than overdraw a fourth")
    var bed_area := top_area(mesh,"Track bed",-.245)
    expect(absf(bed_area-2167.2)<.5,
        "bed top only covers the three surviving lanes; actual area %.2f" % bed_area)
    var roof_area := top_area(mesh,"Tunnel lining",4.43)
    expect(absf(roof_area-2231.136)<.5,
        "shared-lane roof is not swept a second time; actual area %.2f" % roof_area)

    var base := Tracks.TrackSpan.new(Vector3.ZERO,Vector3(0,0,5.4),Vector3.RIGHT,Vector3.RIGHT,0.0,"A")
    var peeling := Tracks.TrackSpan.new(Vector3(0,0,0),Vector3(.15,0,5.4),Vector3.RIGHT,Vector3.RIGHT,0.0,"N")
    var interval: Vector2 = mesh._overlap(peeling,base,true)
    expect(interval.x<.02 and interval.y>3.2 and interval.y<3.7,
        "clip the shared start of a gentle turnout without removing its diverging end")
    var rising := Tracks.TrackSpan.new(Vector3(0,0,0),Vector3(0,.11,5.4),Vector3.RIGHT,Vector3.RIGHT,0.0,"N")
    var grade_interval: Vector2 = mesh._overlap(rising,base,true)
    expect(is_equal_approx(grade_interval.y,2.7),
        "clip only the shared start when the second lane climbs away")

    mesh.build([
        {"id":"A","paths":[[[0.0,0.0],[0.0,240.0]]]},
        {"id":"N","paths":[[[3.81,0.0],[3.81,240.0]]]},
    ],project,level,Callable(),Callable(),Callable(),Callable(),true)
    expect(is_zero_approx(mesh.measure_running_lanes().y),
        "grade-separated physical lanes stay distinct")

    mesh.build([
        {"id":"A","paths":[[[0.0,0.0],[0.0,240.0]]]},
        {"id":"N","paths":[[[-20.0,60.0],[12.0,180.0]]]},
    ],project,Callable(),Callable(),Callable(),Callable(),Callable(),true)
    expect(is_zero_approx(mesh.measure_running_lanes().y),
        "crossing approaches are not erased")
    mesh.free()
    print("Running rail overlap: %d checks, %d failures." % [checked,failures])
    quit(failures)


func sleeper_count(mesh: Node3D) -> int:
    var count := 0
    for cell in mesh.get_node("RailCorridors").get_children():
        var sleepers := cell.get_node_or_null("Sleepers") as MultiMeshInstance3D
        if sleepers != null:
            count += sleepers.multimesh.instance_count
    return count


func top_area(mesh: Node3D, label: String, height: float) -> float:
    var area := 0.0
    for cell in mesh.get_node("RailCorridors").get_children():
        var instance := cell.get_node_or_null(label) as MeshInstance3D
        if instance == null: continue
        for part in instance.mesh.get_surface_count():
            var arrays := instance.mesh.surface_get_arrays(part)
            var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            for k in range(0,indices.size(),3):
                var a := vertices[indices[k]]
                var b := vertices[indices[k+1]]
                var c := vertices[indices[k+2]]
                if absf(a.y-height)<.002 and absf(b.y-height)<.002 and absf(c.y-height)<.002:
                    area += absf((b-a).cross(c-a).y)*.5
    return area


func project(x: float, z: float) -> Vector3:
    return Vector3(x,0,z)


func level(_x: float, _z: float, route: String) -> float:
    return 3.8 if route == "N" else 0.0
