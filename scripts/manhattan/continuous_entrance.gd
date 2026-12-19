extends Node3D
## The MTA record fixes the doorway point and type, not the stair path or its direction.

const StreetArt := preload("res://scripts/manhattan/street_entrance_art.gd")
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
var _route: Node3D


func build(station_mouth: Vector3, station_heading: Vector3, entry: Dictionary,
        street_y: float, keepouts: Array = [], rail_blocked: Callable = Callable(),
        ground_at: Callable = Callable()) -> bool:
    var exit_only: bool = not entry.get("entry_allowed",false) and entry.get("exit_allowed",false)
    var entry_only: bool = entry.get("entry_allowed",false) and not entry.get("exit_allowed",false)
    if not is_inside_tree() or not PublicExit.can_model_street_walk(entry,exit_only or entry_only):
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
    var flight := "lift" if kind == "Elevator" else "stairs"
    if kind.to_lower() == "escalator": flight = "escalator"
    if kind.to_lower() in ["ramp","walkway","overpass"]: flight = ""
    var station_name := str(entry.get("station_name",entry.get("name",""))).strip_edges()
    var headings := [_street_out]
    if not entry.has("street_in"):
        for turn: float in [PI*.5,-PI*.5,PI]:
            headings.append(_street_out.rotated(Vector3.UP,turn))
    for heading: Vector3 in headings:
        var route := preload("res://scripts/manhattan/street_passage.gd").new()
        if str(entry.get("complex",""))=="611":
            if flight=="lift": route.set_meta("plaza_lift",true)
            route.fare_bank = 10 if str(entry.get("stop_id",""))=="902" else 3
        route.steps = not flight.is_empty()
        route.name = "PublicStreetPassage"
        add_child(route)
        route.global_position = _street
        if entry.get("rockefeller",false):
            _street_hole_depth=route.rock_walk(_station,_station_out,_street,heading,flight=="lift")
        elif entry.get("straight_stair",false):
            _street_hole_depth = route.build_straight_stair(_station,_street,heading,keepouts,rail_blocked)
        else:
            _street_hole_depth = route.build_public_walk(_station,_station_out,_street,
                heading,flight,station_name,keepouts,rail_blocked)
        _path = route.walk_points()
        if not _path.is_empty():
            _route = route
            _street_out = heading
            break
        remove_child(route)
        route.queue_free()
    if _path.is_empty(): return false
    if flight == "lift":
        _build_lift()
        station_name = "Elevator • "+station_name
    set_meta("entry_only",entry_only)
    set_meta("exit_only",exit_only)
    set_meta("official_id",str(entry.get("id","")))
    set_meta("official_kind",kind)
    set_meta("official_latitude",entry["lat"])
    set_meta("official_longitude",entry["lon"])
    set_meta("modeled_geometry","schematic")
    set_meta("step_free_verified",false)
    _build_street_mouth(station_name,kind,entry,ground_at)
    return true


func set_interior_visible(enabled: bool) -> void:
    if _route!=null: _route.set_enclosed_visible(enabled)
    var peek := get_node_or_null("StreetApproachPeek") as Node3D
    if peek!=null: peek.visible = not enabled


func limit_public_opening(open_depth: float) -> void:
    _street_hole_depth = minf(_street_hole_depth,open_depth)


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
    return not get_meta("exit_only",false) and _crossed_street_plane(after,before)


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


func _build_street_mouth(station_name: String, kind: String, entry: Dictionary, ground_at: Callable) -> void:
    var mouth := Node3D.new()
    mouth.name = "StreetEntranceMouth"
    add_child(mouth)
    var across := Vector3.UP.cross(_street_out)
    mouth.global_transform = Transform3D(Basis(across,Vector3.UP,_street_out),_street)
    var width := Passage.HALF_WIDTH
    _box(mouth,Vector3(0,-.116,APRON*.5-.025),Vector3(width*2.0,.22,APRON+.05),CONCRETE,true,false)
    _box(mouth,Vector3(0,-.006,.41),Vector3(width*1.94,.008,.075),STEEL,false)
    var art := StreetArt.style(entry)
    if not art.is_empty():
        set_meta("street_finish",art)
        var frontage := StreetArt.new()
        frontage.build(mouth,art,width,_street_hole_depth,entry.get("id","") == "row-fjn7.seie~xpcm",ground_at)
        return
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


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid: bool, draw := true) -> void:
    if draw:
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


# The public record locates the lift but does not specify the shaft or
# intermediate levels. A through-car connects the two ends of the passage.
var _car: Node3D
var _landing_y := 0.0
var _target_y := 0.0
var _moving := false
var _occupied := false

func _build_lift() -> void:
    var shaft := Node3D.new()
    shaft.name = "StreetLift"
    add_child(shaft)
    shaft.global_transform = Transform3D(Basis(Vector3.UP.cross(_street_out),Vector3.UP,_street_out),_street-_street_out*2.15)
    _landing_y = _path[-3].y-_street.y
    var height := absf(_landing_y)+2.55
    var mid := _landing_y*.5+1.275
    for side: float in [-1,1]:
        _box(shaft,Vector3(side*1.48,mid,0),Vector3(.1,height,2.6),STEEL,true)
    _box(shaft,Vector3(0,mid+height*.5,0),Vector3(3.0,.12,2.6),PAINT,true)
    # Back and front of the shaft are sealed except at the corresponding sill.
    var rise := absf(_landing_y)
    if rise > .01:
        _box(shaft,Vector3(0,mid+signf(_landing_y)*1.275,1.31),Vector3(2.94,rise,.08),PAINT,true)
        _box(shaft,Vector3(0,mid-signf(_landing_y)*1.275,-1.31),Vector3(2.94,rise,.08),PAINT,true)
    _car = Node3D.new()
    _car.name = "Cabin"
    shaft.add_child(_car)
    _box(_car,Vector3(0,-.08,0),Vector3(2.9,.16,2.62),CONCRETE,true)
    _box(_car,Vector3(0,2.4,0),Vector3(2.88,.08,2.57),LIGHT,true)
    for side: float in [-1,1]:
        _box(_car,Vector3(side*1.38,1.2,0),Vector3(.09,2.4,2.58),STEEL,true)
        _box(_car,Vector3(side*1.29,.94,0),Vector3(.07,.07,2.5),PAINT,false)
        _box(_car,Vector3(side*1.325,1.36,.41),Vector3(.04,.31,.16),PAINT,false)
        _box(_car,Vector3(side*1.3,1.39,.41),Vector3(.03,.065,.065),LIGHT,false)


func lift_step(body: CharacterBody3D, delta: float) -> bool:
    if _car == null: return false
    var local := _car.to_local(body.global_position)
    if not _moving:
        if absf(local.x)>1.38 or absf(local.z)>4.8: return false
        if absf(local.z)>1.35:
            _occupied = false
            var approach := 0.0 if local.z>0 else _landing_y
            if absf(body.global_position.y-_street.y-approach)<.35: _car.position.y = approach
            return false
        if _occupied or absf(local.z)>.14 or absf(local.y)>.15: return false
        _occupied = true
        _moving = true
        _target_y = _landing_y if is_zero_approx(_car.position.y) else 0.0
    var before := _car.position.y
    _car.position.y = move_toward(before,_target_y,1.7*delta)
    body.global_position.y += _car.position.y-before
    body.velocity = Vector3.ZERO
    _moving = not is_equal_approx(_car.position.y,_target_y)
    return true
