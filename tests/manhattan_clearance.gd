extends SceneTree

const SCENE := "res://scenes/manhattan_preview.tscn"
const CASES := {"726":"island", "724":"island", "142":"island", "Q05":"island",
    "126":"side", "A25":"side", "637":"side", "D21":"dual", "R27":"dual"}

var count := 0
var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func check(value: bool, callback: String) -> void:
    count += 1
    if not value:
        failures += 1
        push_error(callback)

func _run() -> void:
    var scene: Node3D = load(SCENE).instantiate()
    root.add_child(scene)
    if not scene.get("network_built"):
        await scene.network_ready
    var nodes: Dictionary = scene.get("by_id")
    var data: Array = scene.get("stops")
    var track: Node3D = scene.get("track_mesh")
    var evidence = scene.get("evidence")
    check(evidence.entries.size() == 868 and evidence.profiles.size() == 153, "runtime evidence counts")
    var all_edges := {}
    for i in data.size():
        var adjacent: Array = scene.call("available_transfers", i)
        for j: int in adjacent:
            all_edges[Vector2i(mini(i,j),maxi(i,j))] = true
    check(all_edges.size() == 51, "51 runtime paid edges not %d" % all_edges.size())
    var s_neighbors: Array = scene.call("available_transfers", nodes["902"])
    var east_onward: Array = scene.call("available_transfers", nodes["D16"])
    check(nodes["D16"] in s_neighbors and nodes["724"] not in s_neighbors and nodes["724"] in east_onward,
        "East connector must be 902→D16→724, not direct 902→724")
    print("Runtime verification: %d direct paid corridors; explicit Bryant east present." % all_edges.size())
    for id: String in CASES:
        var index: int = nodes[id]
        scene.call("select_station", index)
        for f in range(5): await physics_frame
        var all_stations: Dictionary = scene.get("station_nodes")
        var model := all_stations[index] as Node3D
        var station: Dictionary = data[index]
        var form: String = model.get_meta("station_form")
        var family: String = track.call("_family", station["preview_route"])
        var widening: float = scene.call("_local_spacing", model.global_position, family)
        check(form == CASES[id], "%s has incorrect runtime platform %s" % [id,form])
        check(absf(widening - (3.75 if form == "island" else 1.905)) < 0.005, "%s has incorrect widening %.3f" % [id,widening])
        var far: float = scene.call("_local_spacing", model.to_global(Vector3(0,0,165)), family)
        var other: float = scene.call("_local_spacing", model.global_position, "//nonexistent//")
        check(absf(far - 1.905) < 0.005 and absf(other - 1.905) < 0.005,
            "%s widening leaked beyond right route/zone" % id)
        var tested := 0
        var near_rails := []
        for chunk in track.get_node("RailCorridors").get_children():
            if model.global_position.distance_to(chunk.global_position) < 175.0:
                var mesh := chunk.get_node_or_null("Railheads") as MeshInstance3D
                if mesh != null:
                    near_rails.append(mesh)
        for z: float in [-38.0,-20.0,-8.0,8.0,20.0,38.0]:
            var rails := _rail_widths(near_rails,model,z)
            if rails.size() < 4:
                print(id," z=",z," rails not complete at this plane: ",rails)
                continue
            var platforms := _platform_intervals(model,z)
            var separation := INF
            for rail: Vector2 in rails:
                for plat: Vector2 in platforms:
                    var clearance := maxf(plat.x-rail.y,rail.x-plat.y)
                    separation = minf(separation,clearance)
            tested += 1
            print(id," ",form," z=",z," rails=",rails," platforms=",platforms," min_clearance=",snappedf(separation,0.001))
            check(not platforms.is_empty(), "%s platform deck absent at z=%s" % [id,z])
            check(separation > .20, "%s track intrudes on platform envelope at z=%s: %.3f m" % [id,z,separation])
        check(tested == 6, "%s has incomplete rails along the test platform" % id)
    scene.queue_free()
    await process_frame
    print("Evidence and geometry: %d runtime checks / %d failures." % [count,failures])
    quit(0 if failures==0 else 1)

func _rail_widths(near_rails: Array, model: Node3D, z: float) -> Array[Vector2]:
    var crossings := PackedFloat64Array()
    var inverse := model.global_transform.affine_inverse()
    for node: MeshInstance3D in near_rails:
        var transform: Transform3D = inverse * node.global_transform
        for surface in node.mesh.get_surface_count():
            var arrays: Array = node.mesh.surface_get_arrays(surface)
            var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var ind: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            if ind.is_empty(): continue
            for j in range(0,ind.size(),3):
                var a := transform * pos[ind[j]]
                var b := transform * pos[ind[j+1]]
                var c := transform * pos[ind[j+2]]
                if minf(a.z,minf(b.z,c.z)) > z or maxf(a.z,maxf(b.z,c.z)) < z:
                    continue
                for edge in [[a,b],[b,c],[c,a]]:
                    var start: Vector3 = edge[0]
                    var finish: Vector3 = edge[1]
                    if (start.z-z)*(finish.z-z) > 0 or absf(start.z-finish.z) < 0.00001:
                        continue
                    var p := start.lerp(finish,(z-start.z)/(finish.z-start.z))
                    if absf(p.y) <= 0.11 and absf(p.x) < 7.0:
                        crossings.append(p.x)
    crossings.sort()
    var result: Array[Vector2] = []
    for x in crossings:
        if result.is_empty() or x - result[-1].y > .13:
            result.append(Vector2(x,x))
        else:
            result[-1].y = x
    return result

func _platform_intervals(model: Node3D, z: float) -> Array[Vector2]:
    var physics := model.get_world_3d().direct_space_state
    var result: Array[Vector2] = []
    for i in range(-360,361):
        var x := i*.02
        var query := PhysicsRayQueryParameters3D.create(model.to_global(Vector3(x,1.4,z)),
            model.to_global(Vector3(x,.9,z)),1)
        var hit := physics.intersect_ray(query)
        if hit.is_empty() or not model.is_ancestor_of(hit.collider): continue
        if absf(model.to_local(hit.position).y-1.0922) > .035: continue
        if result.is_empty() or x - result[-1].y > .028:
            result.append(Vector2(x,x))
        else:
            result[-1].y = x
    return result
