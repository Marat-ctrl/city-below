@tool
extends RefCounted
## Sweep an open or closed section (lateral offset, height) down sampled track.
## Godot expects clockwise winding. Each edge has its own normals for hard corners.
var batches := {}

class Surface:
    var positions := PackedVector3Array()
    var normals := PackedVector3Array()
    var uv := PackedVector2Array()
    var triangles := PackedInt32Array()

    func edge(axis: PackedVector3Array, rights: PackedVector3Array, p: Vector2, q: Vector2, first: int, last: int) -> void:
        var length := 0.0
        var width := p.distance_to(q)
        var v := (q - p).normalized()
        for i in range(first, last+1):
            var r := rights[i]
            var normal := r*v.y - Vector3.UP*v.x
            var k := positions.size()
            if i > first:
                length += axis[i].distance_to(axis[i-1])
                triangles.append_array(PackedInt32Array([k-2,k-1,k+1, k-2,k+1,k]))
            positions.append(axis[i] + r*p.x + Vector3.UP*p.y)
            positions.append(axis[i] + r*q.x + Vector3.UP*q.y)
            normals.append(normal)
            normals.append(normal)
            uv.append(Vector2(0, length))
            uv.append(Vector2(width, length))

    func commit(mesh: ArrayMesh, mat: Material) -> void:
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = positions
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_TEX_UV] = uv
        arrays[Mesh.ARRAY_INDEX] = triangles
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        mesh.surface_set_material(mesh.get_surface_count()-1, mat)

func sweep(material: String, axis: PackedVector3Array, rights: PackedVector3Array,
        cross_section: PackedVector2Array, first: int, last: int, cap_material := "") -> void:
    var high := -INF
    for v in cross_section: high = maxf(high, v.y)
    for j in cross_section.size():
        var p := cross_section[j]
        var q := cross_section[(j+1) % cross_section.size()]
        var key := cap_material if cap_material != "" and p.y == high and q.y == high else material
        if not batches.has(key): batches[key] = Surface.new()
        batches[key].edge(axis, rights, p, q, first, last)

func bar(material: String, axis: PackedVector3Array, rights: PackedVector3Array,
        x: float, width: float, bottom: float, top: float, first: int, last: int) -> void:
    var a := x-width/2
    var b := x+width/2
    sweep(material, axis, rights, [Vector2(a,bottom),Vector2(b,bottom),Vector2(b,top),Vector2(a,top)], first, last)

func rail(axis: PackedVector3Array, rights: PackedVector3Array, x: float, first: int, last: int) -> void:
    # Exact same section as the station GLBs. Gauge is measured on the inner faces.
    var w := 0.06985/2
    var section := PackedVector2Array([
        Vector2(-0.071,-0.156),Vector2(0.071,-0.156),Vector2(0.071,-0.142),
        Vector2(0.012,-0.129),Vector2(0.009,-0.052),Vector2(w,-0.041),
        Vector2(w,-0.006),Vector2(w-0.006,0),Vector2(-w+0.006,0),
        Vector2(-w,-0.006),Vector2(-w,-0.041),Vector2(-0.009,-0.052),
        Vector2(-0.012,-0.129),Vector2(-0.071,-0.142)])
    for i in section.size(): section[i].x += x
    sweep("oxide", axis, rights, section, first, last, "running")

func finish(parent: Node3D, label: String, palette: Dictionary) -> void:
    var obj := MeshInstance3D.new()
    obj.name = label
    var mesh := ArrayMesh.new()
    for mat in batches:
        batches[mat].commit(mesh, palette[mat])
    batches.clear()
    obj.mesh = mesh
    parent.add_child(obj)
    if not Engine.is_editor_hint():
        obj.create_trimesh_collision()
