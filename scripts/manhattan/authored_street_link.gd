extends Node3D
## Couples an existing authored stair lip to an eligible public MTA point.

const Exact := preload("res://scripts/manhattan/authored_line_one.gd")
const HEIGHT_TOLERANCE := .34

var _street := Vector3.ZERO
var _out := Vector3.ZERO
var _path := PackedVector3Array()
var _half_width := 1.0
var _apron := 2.96


func build(entry: Dictionary,id: String,frame: Transform3D,local_path: PackedVector3Array,
        local_out: Vector3,half_width: float) -> void:
    for point in local_path:
        _path.append(frame*point)
    _street = _path[-1]
    _out = frame.basis*local_out
    _half_width = half_width
    set_meta("official_id",String(entry.id))
    set_meta("official_kind",entry.get("kind",""))
    set_meta("official_latitude",entry["lat"])
    set_meta("official_longitude",entry["lon"])
    set_meta("modeled_geometry","original-authored-stair")
    _build_apron()
    _build_original_mouth(id,frame)


func walk_points() -> PackedVector3Array: return _path.duplicate()
func street_position() -> Vector3: return _street
func street_out() -> Vector3: return _out
func station_position() -> Vector3: return _path[0]
func station_out() -> Vector3: return (_path[1]-_path[0]).slide(Vector3.UP).normalized()


func street_hole() -> Array:
    var run := 6.72 if _half_width>1.0 else 10.74
    return [_street,_out,_half_width+.06,run]


func entered_from_street(before: Vector3,after: Vector3) -> bool:
    return _crossed(after,before)


func exited_to_street(before: Vector3,after: Vector3) -> bool:
    return _crossed(before,after)


func _crossed(inward: Vector3,outward: Vector3) -> bool:
    var a := (inward-_street).dot(_out)
    var b := (outward-_street).dot(_out)
    if a >= 0.0 or b<0.0 or b-a<.003:
        return false
    var through := inward.lerp(outward,-a/(b-a))-_street
    var across := Vector3.UP.cross(_out)
    return absf(through.dot(across)) < _half_width-.23 and absf(through.y)<HEIGHT_TOLERANCE


func _build_original_mouth(id: String,frame: Transform3D) -> void:
    var scene := load(String(Exact.STATIONS[id])) as PackedScene
    var shell := scene.instantiate() as Node3D
    var solid := StaticBody3D.new()
    solid.name = "AuthoredStreetMouth"
    solid.collision_layer = 1
    solid.collision_mask = 0
    add_child(solid)
    for name: String in Exact.STREET_ART[id]:
        var source := shell.find_child(name,true,false) as MeshInstance3D
        if source == null or source.mesh == null: continue
        var transform := source.transform
        var parent := source.get_parent() as Node3D
        while parent != null and parent != shell:
            transform = parent.transform*transform
            parent = parent.get_parent() as Node3D
        var mesh := MeshInstance3D.new()
        mesh.name = name
        mesh.mesh = source.mesh
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        solid.add_child(mesh)
        mesh.global_transform = frame*transform
    shell.free()


func _build_apron() -> void:
    var body := StaticBody3D.new()
    body.name = "StreetSillApron"
    body.collision_layer = 1
    body.collision_mask = 0
    add_child(body)
    body.global_transform = Transform3D(Basis(Vector3.UP.cross(_out),Vector3.UP,_out),
        _street+_out*(_apron*.5-.035)-Vector3.UP*.14)
    var size := Vector3(_half_width*2.0+.12,.28,_apron+.075)
    var shape := BoxShape3D.new()
    shape.size = size
    var collider := CollisionShape3D.new()
    collider.shape = shape
    body.add_child(collider)
    var box := BoxMesh.new()
    box.size = size
    var finish := StandardMaterial3D.new()
    finish.albedo_color = Color("#898984")
    finish.roughness = .93
    box.material = finish
    var mesh := MeshInstance3D.new()
    mesh.mesh = box
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(mesh)
