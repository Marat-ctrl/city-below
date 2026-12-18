extends SceneTree

const SOURCE := preload("res://assets/trains/r62a.glb")
const TIER := ["near", "middle", "far"]

func _initialize() -> void:
    var assembly := SOURCE.instantiate()
    for kind in ["A","B"]:
        build_tiers(assembly.get_node("Car"+kind), kind)
    assembly.free()
    quit()

func build_tiers(prototype: Node3D, kind: String) -> void:
    var prefix := kind+"_"
    var output_prefix := "network_r62a_" if kind == "A" else "network_r62a_b_"
    for tier in TIER.size():
        var packed := ArrayMesh.new()
        for glass in [false, true]:
            var vertices := PackedVector3Array()
            var normals := PackedVector3Array()
            var uvs := PackedVector2Array()
            var indices := PackedInt32Array()
            for part: MeshInstance3D in prototype.find_children("*", "MeshInstance3D", true, false):
                var nameplate := String(part.name)
                if "Interior" in nameplate or "Fixtures" in nameplate:
                    continue
                if tier == 2 and ("Link" in nameplate or "Underfloor" in nameplate):
                    continue
                var mesh := part.mesh as ArrayMesh
                var proxy: bool = tier == 2 and not glass and (nameplate == prefix+"Truck1" or nameplate == prefix+"Truck2")
                var proxy_at := Transform3D.IDENTITY
                if proxy:
                    var source_bounds := mesh.get_aabb()
                    var box := BoxMesh.new()
                    box.size = Vector3(source_bounds.size.x * .67, source_bounds.size.y * .38, source_bounds.size.z * .81)
                    proxy_at.origin = source_bounds.get_center() + Vector3.UP * .08
                    var build := ArrayMesh.new()
                    build.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
                    mesh = build
                var surface := 1 if glass else 0
                if mesh.get_surface_count() <= surface:
                    continue
                var arrays := mesh.surface_get_arrays(surface)
                var source_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
                var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
                var source_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
                var base_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
                var reduced := simplified_indices(mesh, surface, tier, base_indices)
                if not glass and nameplate == prefix+"Body" and tier > 0:
                    reduced = retain_route_panels(reduced, base_indices, source_uvs)
                var transform := part_transform(prototype, part) * proxy_at
                var normal_transform := transform.basis.inverse().transposed()
                var remap := {}
                for old_index in reduced:
                    if not remap.has(old_index):
                        remap[old_index] = vertices.size()
                        vertices.append(transform * source_vertices[old_index])
                        normals.append((normal_transform * source_normals[old_index]).normalized())
                        uvs.append(Vector2(.19,.066) if proxy else source_uvs[old_index] if old_index < source_uvs.size() else Vector2.ZERO)
                    indices.append(remap[old_index])
            if not glass and kind == "A":
                var first := vertices.size()
                var center := Vector3(-.82, 2.64, -7.517)
                for n in 4:
                    var direction := Vector2(-1 if n in [0,3] else 1, 1 if n < 2 else -1)
                    vertices.append(center + Vector3(direction.x*.245, direction.y*.229, 0))
                    uvs.append(Vector2(-.5 - direction.x*.499, -.5 - direction.y*.499))
                    normals.append(Vector3.FORWARD)
                for n in [0,1,2,0,2,3, 2,1,0,3,2,0]:
                    indices.append(first+n)
            var written := []
            written.resize(Mesh.ARRAY_MAX)
            written[Mesh.ARRAY_VERTEX] = vertices
            written[Mesh.ARRAY_NORMAL] = normals
            written[Mesh.ARRAY_TEX_UV] = uvs
            written[Mesh.ARRAY_INDEX] = indices
            packed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, written)
            print(kind, " ", TIER[tier], " ", "glass" if glass else "steel", " vertices ",vertices.size(), " tris ", indices.size()/3)
        packed.resource_name = "R62A NPC %s" % TIER[tier] if kind == "A" else "R62A B %s" % TIER[tier]
        assert(ResourceSaver.save(packed,"res://assets/trains/"+output_prefix+TIER[tier]+".res",ResourceSaver.FLAG_COMPRESS) == OK)

func simplified_indices(mesh: ArrayMesh, surface: int, tier: int, base: PackedInt32Array) -> PackedInt32Array:
    if tier == 0:
        return base
    var target := float(base.size()) * (.19 if tier == 1 else .052)
    var packed: Dictionary = mesh.get("_surfaces")[surface]
    var levels: Array = packed.get("lods", [])
    var stride := 2 if int(packed["vertex_count"]) <= 65536 else 4
    var best := INF
    var chosen := PackedByteArray()
    for i in range(1,levels.size(),2):
        var bytes: PackedByteArray = levels[i]
        var score := absf(log(float(bytes.size()) / stride / target))
        if score < best:
            best = score
            chosen = bytes
    if chosen.is_empty():
        return base
    var reduced := PackedInt32Array()
    reduced.resize(chosen.size()/stride)
    for i in reduced.size():
        reduced[i] = chosen.decode_u16(i*stride) if stride == 2 else chosen.decode_u32(i*stride)
    return reduced

func retain_route_panels(reduced: PackedInt32Array, base: PackedInt32Array, uvs: PackedVector2Array) -> PackedInt32Array:
    var keep := PackedInt32Array()
    for variant in 2:
        var sequence := reduced if variant == 0 else base
        var wants_panel := variant == 1
        for i in range(0, sequence.size(), 3):
            var in_panel := true
            for j in 3:
                var texel := uvs[sequence[i+j]] * 2048.0
                if texel.x < 1024.0 or texel.y < 1216.0 or (texel.y < 1792.0 and texel.x > 1408.0):
                    in_panel = false
                    break
            if in_panel == wants_panel:
                keep.append_array(PackedInt32Array([sequence[i], sequence[i+1], sequence[i+2]]))
    return keep

func part_transform(prototype: Node3D, part: Node3D) -> Transform3D:
    var at: Node3D = part
    var frame := Transform3D.IDENTITY
    while at != prototype:
        frame = at.transform * frame
        at = at.get_parent() as Node3D
    return frame
