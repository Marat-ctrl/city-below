extends SceneTree

const Tracks := preload("res://scripts/manhattan/network_tracks.gd")

func _initialize() -> void: run.call_deferred()

func project(x: float,z: float) -> Vector3: return Vector3(x,0,z)

func overlap_width(mesh: Node3D, section: float, height: float) -> float:
    var intervals: Array[Vector2] = []
    for chunk: Node3D in mesh.get_node("RailCorridors").get_children():
        var node := chunk.get_node_or_null("Rail profile") as MeshInstance3D
        if node == null: continue
        for surface in node.mesh.get_surface_count():
            if node.mesh.surface_get_material(surface) != mesh._palette.running: continue
            var arrays := node.mesh.surface_get_arrays(surface)
            var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            for i in range(0,indices.size(),3):
                var triangle := [node.to_global(vertices[indices[i]]),node.to_global(vertices[indices[i+1]]),
                    node.to_global(vertices[indices[i+2]])]
                if triangle.any(func(v: Vector3) -> bool: return absf(v.y-height) > .0001): continue
                var lateral: Array[float] = []
                for j in 3:
                    var a: Vector3 = triangle[j]
                    var b: Vector3 = triangle[(j+1)%3]
                    if (a.z<section and section>b.z) or (a.z>section and section<b.z) or is_equal_approx(a.z,b.z):
                        continue
                    lateral.append(lerpf(a.x,b.x,(section-a.z)/(b.z-a.z)))
                if lateral.size()<2: continue
                var left := float(lateral.min())
                var right := float(lateral.max())
                if right-left>.00001: intervals.append(Vector2(left,right))
    intervals.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
    var drawn := 0.0
    var union := 0.0
    var cursor := -INF
    for interval in intervals:
        drawn += interval.y-interval.x
        union += maxf(0.0,interval.y-maxf(interval.x,cursor))
        cursor = maxf(cursor,interval.y)
    return drawn-union

func run() -> void:
    var mesh := Tracks.new()
    root.add_child(mesh)
    var off := 2.0*(Tracks.TRACK_OFFSET + Tracks.RAIL_OFFSET)
    mesh.build([
        {"id":"A","paths":[[[0.0,0.0],[0.0,210.0]]]},
        {"id":"N","paths":[[[off,0.0],[off,210.0]]]},
    ],project,Callable(),Callable(),Callable(),Callable(),Callable(),true)
    mesh.stream_view(Vector3(0,0,100),20)
    var measurement := mesh.measure_running_lanes()
    var largest := 0.0
    for x: float in [21.37,58.74,110.53,144.12,181.51]:
        largest = maxf(largest,overlap_width(mesh,x,0.0))
    print("Distinct lane centers: duplicate lane trim %.3fm; visible top faces double-paint %.5fm (rail head %.5fm)." %
        [measurement.y,largest,Tracks.HEAD_WIDTH])
    quit(int(largest>.003))
