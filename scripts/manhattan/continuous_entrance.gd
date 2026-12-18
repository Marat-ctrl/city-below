extends Node3D
## The MTA record fixes the doorway point and type, not the stair path or its direction.

const PublicExit := preload("res://scripts/manhattan/public_exit.gd")
const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const FLOOR_TOLERANCE := .34
const CLEARANCE := .30
const APRON := 3.35
const SIGN_WIDTH := 2.56
const CONCRETE := Color("#858881")
const PAINT := Color("#3d5349")
const STEEL := Color("#a3a8a0")
const LIGHT := Color("#e8e2c7")

var _station := Vector3.ZERO
var _station_out := Vector3.ZERO
var _street := Vector3.ZERO
var _street_out := Vector3.ZERO
var _path := PackedVector3Array()
var _street_hole_depth := 0.0


func build(station_mouth: Vector3, station_heading: Vector3, entry: Dictionary,
        street_y: float, keepouts: Array = [], rail_blocked: Callable = Callable()) -> bool:
    if not is_inside_tree() or not PublicExit.can_model_street_walk(entry):
        return false
    var projected: Variant = entry.get("point")
    if not projected is Vector3 or not projected.is_finite() or not is_finite(street_y) \
            or not station_mouth.is_finite() or not station_heading.is_finite():
        return false
    _station = station_mouth
    _station_out = _flat(station_heading)
    _street = Vector3(projected.x,street_y,projected.z)
    var proposed: Vector3 = entry.get("street_in",_station-_street)
    _street_out = -_flat(proposed)
    if _station_out.is_zero_approx(): return false
    if _street_out.is_zero_approx(): _street_out = -_station_out
    var kind := String(entry["kind"])
    var flight := "stairs"
    if kind.to_lower() == "escalator": flight = "escalator"
    if kind.to_lower() in ["ramp","walkway","overpass"]: flight = ""
    var station_name := str(entry.get("station_name",entry.get("name",""))).strip_edges()
    var headings := [_street_out]
    if not entry.has("street_in"):
        for turn: float in [PI*.5,-PI*.5,PI]:
            headings.append(_street_out.rotated(Vector3.UP,turn))
    for heading: Vector3 in headings:
        var route := Passage.new()
        route.name = "PublicStreetPassage"
        add_child(route)
        route.global_position = _street
        _street_hole_depth = route.build_public_walk(_station,_station_out,_street,
            heading,flight,station_name,keepouts,rail_blocked)
        _path = route.walk_points()
        if not _path.is_empty():
            _street_out = heading
            break
        remove_child(route)
        route.queue_free()
    if _path.is_empty(): return false
    set_meta("official_id",str(entry.get("id","")))
    set_meta("official_kind",kind)
    set_meta("official_latitude",entry["lat"])
    set_meta("official_longitude",entry["lon"])
    set_meta("modeled_geometry","schematic")
    set_meta("step_free_verified",false)
    _build_street_mouth(station_name,kind)
    return true


func walk_points() -> PackedVector3Array:
    return _path.duplicate()


func street_position() -> Vector3:
    return _street


func street_out() -> Vector3:
    return _street_out


func station_position() -> Vector3:
    return _station


func station_out() -> Vector3:
    return _station_out


func street_hole() -> Array:
    if _street_hole_depth <= .001: return []
    return [_street,_street_out,Passage.HALF_WIDTH+.041,_street_hole_depth]


func entered_from_street(before: Vector3, after: Vector3) -> bool:
    return _crossed_street_plane(after,before)


func exited_to_street(before: Vector3, after: Vector3) -> bool:
    return _crossed_street_plane(before,after)


func includes(world: Vector3) -> bool:
    for i in range(1,_path.size()):
        var from := _path[i-1]
        var to := _path[i]
        var span := to-from
        var t := clampf((world-from).dot(span)/maxf(span.length_squared(),.001),0.0,1.0)
        var above := world-from.lerp(to,t)
        if Vector2(above.x,above.z).length_squared() < pow(Passage.HALF_WIDTH+.31,2) \
                and above.y > -.42 and above.y < 2.75:
            return true
    return false


func _crossed_street_plane(inside: Vector3, outside: Vector3) -> bool:
    if _path.is_empty(): return false
    var a := (inside-_street).dot(_street_out)
    var b := (outside-_street).dot(_street_out)
    if a >= 0.0 or b < 0.0 or b-a < .003:
        return false
    var cross := inside.lerp(outside,-a/(b-a))-_street
    var across := Vector3.UP.cross(_street_out)
    return absf(cross.dot(across)) < Passage.HALF_WIDTH-CLEARANCE \
        and absf(cross.y) < FLOOR_TOLERANCE


func _flat(direction: Vector3) -> Vector3:
    return Vector3(direction.x,0.0,direction.z).normalized()


func _build_street_mouth(station_name: String, kind: String) -> void:
    var mouth := Node3D.new()
    mouth.name = "StreetEntranceMouth"
    add_child(mouth)
    var across := Vector3.UP.cross(_street_out)
    mouth.global_transform = Transform3D(Basis(across,Vector3.UP,_street_out),_street)
    var width := Passage.HALF_WIDTH
    _box(mouth,Vector3(0,-.116,APRON*.5-.025),Vector3(width*2.0,.22,APRON+.05),CONCRETE,true)
    _box(mouth,Vector3(0,-.006,.41),Vector3(width*1.94,.008,.075),STEEL,false)
    var housed := kind.to_lower() in ["station house","easement - street"]
    for side: float in [-1.0,1.0]:
        var x := side*(width+.071)
        _box(mouth,Vector3(x,.605,-.11),Vector3(.155,1.22,.31),PAINT,true)
        _box(mouth,Vector3(x,.55,.42),Vector3(.064,1.12,.071),PAINT,false)
        _box(mouth,Vector3(x,1.075,.23),Vector3(.083,.075,.49),STEEL,false)
        var post_x := side*(SIGN_WIDTH*.5+.005)
        _box(mouth,Vector3(post_x,1.17,-.064),Vector3(.089,2.38,.096),PAINT,false)
        _box(mouth,Vector3(post_x,2.53,-.075),Vector3(.19,.16,.18),LIGHT,false)
        if housed:
            _box(mouth,Vector3(side*(width+.18),1.25,-.61),Vector3(.29,2.53,1.37),CONCRETE,true)
    if housed:
        _box(mouth,Vector3(0,2.655,-.61),Vector3(width*2+.42,.24,1.44),CONCRETE,false)
    _box(mouth,Vector3(0,2.304,-.06),Vector3(SIGN_WIDTH,.372,.080),Color("#202729"),false)
    var label := Label3D.new()
    label.name = "StationEntranceSign"
    label.text = station_name if not station_name.is_empty() else "Subway"
    label.position = Vector3(0,2.304,-.012)
    label.font_size = 56
    var font := ThemeDB.get_fallback_font()
    var text_width := font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,56).x
    label.font = font
    label.pixel_size = minf(.0039,(SIGN_WIDTH-.20)/maxf(text_width,1.0))
    label.modulate = Color("#fff9e7")
    label.outline_size = 0
    label.double_sided = false
    label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    label.visibility_range_end = 48.0
    mouth.add_child(label)


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid: bool) -> void:
    var box := BoxMesh.new()
    box.size = size
    var finish := StandardMaterial3D.new()
    finish.albedo_color = color
    finish.roughness = .86
    box.material = finish
    var visual := MeshInstance3D.new()
    visual.mesh = box
    visual.position = at
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    if not solid: return
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    body.position = at
    var box_shape := BoxShape3D.new()
    box_shape.size = size
    var shape := CollisionShape3D.new()
    shape.shape = box_shape
    body.add_child(shape)
    parent.add_child(body)
