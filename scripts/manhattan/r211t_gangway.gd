extends RefCounted

const MODEL := "R211T"
const CAR_COUNT := 5
# Matches r211t_gangway.py: tread starts inside each steel end.
const FLOOR_Y := 1.1557
const TREAD_Z := 8.9625
const HALF_WIDTH := .44
const CAB_Z := 7.20
const WALKER_RADIUS := .26
const CLEAR_X := HALF_WIDTH-WALKER_RADIUS
const AISLE_X := .72
const SHOULDERS_Z := TREAD_Z-WALKER_RADIUS-.02
const SECTIONS := 8
# Game limits for the flexible deck; not NYCT equipment tolerances.
const MAX_YAW := deg_to_rad(13.5)
const MAX_PITCH := deg_to_rad(6.0)
const MAX_ROLL := deg_to_rad(5.0)
const MIN_GAP := .25
const MAX_GAP := .75
const MAX_SKEW := .16
const MAX_GRADE := .22

var car_index := -1
var joint_index := -1
var _x := 0.0
var _z := 0.0
var _progress := 0.0


static func fit(poses: Array[Transform3D], index: int, model_id := MODEL) -> Dictionary:
    if model_id != MODEL or poses.size() != CAR_COUNT or index < 0 or index >= CAR_COUNT-1:
        return {}
    var first := poses[index]
    var second := poses[index+1]
    if not first.is_finite() or not second.is_finite(): return {}
    if not _is_car_basis(first.basis) or not _is_car_basis(second.basis): return {}
    var relative := (first.basis.transposed()*second.basis).get_euler()
    if absf(relative.x) > MAX_PITCH or absf(relative.y) > MAX_YAW or absf(relative.z) > MAX_ROLL:
        return {}
    var along := (first.basis.z+second.basis.z).normalized()
    var right := (first.basis.x+second.basis.x).normalized()
    var up := along.cross(right).normalized()
    var near := first*Vector3(0,FLOOR_Y,TREAD_Z)
    var far := second*Vector3(0,FLOOR_Y,-TREAD_Z)
    var span := far-near
    var run := span.dot(along)
    if run < MIN_GAP or run > MAX_GAP or absf(span.dot(right)) > MAX_SKEW:
        return {}
    for side: float in [-1,1]:
        var edge := span+side*HALF_WIDTH*(second.basis.x-first.basis.x)
        var forward := edge.dot(along)
        if forward < MIN_GAP*.7 or forward > MAX_GAP*1.1 or absf(edge.dot(up)) > forward*MAX_GRADE:
            return {}
    return {"near_left":near-first.basis.x*HALF_WIDTH,"near_right":near+first.basis.x*HALF_WIDTH,
        "far_left":far-second.basis.x*HALF_WIDTH,"far_right":far+second.basis.x*HALF_WIDTH}


static func _is_car_basis(frame: Basis) -> bool:
    return is_equal_approx(frame.determinant(),1.0) and frame.is_equal_approx(frame.orthonormalized())


static func _edge(joint: Dictionary, t: float, right: bool) -> Vector3:
    var a: Vector3 = joint.near_right if right else joint.near_left
    var b: Vector3 = joint.far_right if right else joint.far_left
    return a.lerp(b,t)


static func floor_at(joint: Dictionary, t: float, across: float) -> Vector3:
    if joint.is_empty() or not is_finite(t) or not is_finite(across) or absf(across) > HALF_WIDTH:
        return Vector3.INF
    var section := clampf(t,0.0,1.0)*SECTIONS
    var index := mini(floori(section),SECTIONS-1)
    var within := section-index
    var x := (across+HALF_WIDTH)/(2.0*HALF_WIDTH)
    var first := float(index)/SECTIONS
    var last := float(index+1)/SECTIONS
    var left := _edge(joint,first,false)
    var right := _edge(joint,last,true)
    # Same triangles as the deck, including the small twist between car ends.
    if within <= x:
        return left*(1.0-x)+_edge(joint,first,true)*(x-within)+right*within
    return left*(1.0-within)+right*x+_edge(joint,last,false)*(within-x)


static func deck_triangles(joint: Dictionary) -> PackedVector3Array:
    var vertices := PackedVector3Array()
    if joint.is_empty(): return vertices
    for i in SECTIONS:
        var first := float(i)/SECTIONS
        var last := float(i+1)/SECTIONS
        var near_left := _edge(joint,first,false)
        var far_right := _edge(joint,last,true)
        vertices.append_array([near_left,_edge(joint,first,true),far_right,
            near_left,far_right,_edge(joint,last,false)])
    return vertices


func place(index: int, feet: Vector2) -> void:
    car_index = index
    joint_index = -1
    _x = clampf(feet.x,-AISLE_X,AISLE_X)
    var low := -CAB_Z+WALKER_RADIUS+.05 if index == 0 else -SHOULDERS_Z
    var high := CAB_Z-WALKER_RADIUS-.05 if index == CAR_COUNT-1 else SHOULDERS_Z
    _z = clampf(feet.y,low,high)
    # An aligned rider can also start inside a doorway approach already.
    if absf(_x) <= CLEAR_X:
        _z = clampf(feet.y,low if index == 0 else -TREAD_Z,
            high if index == CAR_COUNT-1 else TREAD_Z)


func is_crossing() -> bool:
    return joint_index >= 0


func world_feet(poses: Array[Transform3D]) -> Vector3:
    if is_crossing():
        return floor_at(fit(poses,joint_index),_progress,_x)
    if poses.size() != CAR_COUNT or car_index < 0 or car_index >= CAR_COUNT:
        return Vector3.INF
    return poses[car_index]*Vector3(_x,FLOOR_Y,_z)


func advance(poses: Array[Transform3D], step: Vector2) -> bool:
    if poses.size() != CAR_COUNT or car_index < 0 or car_index >= CAR_COUNT \
            or not step.is_finite() or step.length_squared() > MIN_GAP*MIN_GAP:
        return false
    if is_crossing():
        var joint := fit(poses,joint_index)
        if joint.is_empty(): return false
        _x = clampf(_x+step.x,-CLEAR_X,CLEAR_X)
        _advance_on_deck(joint,step.y)
    else:
        _advance_in_car(poses,step)
    return true


func _advance_in_car(poses: Array[Transform3D], step: Vector2) -> void:
    var lateral_limit := CLEAR_X if absf(_z) > SHOULDERS_Z else AISLE_X
    _x = clampf(_x+step.x,-lateral_limit,lateral_limit)
    if is_zero_approx(step.y): return
    var direction := signf(step.y)
    var seam := car_index if direction > 0 else car_index-1
    var target := _z+step.y
    if seam < 0 or seam >= CAR_COUNT-1:
        var cab_limit := CAB_Z-WALKER_RADIUS-.05
        _z = direction*minf(target*direction,cab_limit)
        return
    if target*direction < SHOULDERS_Z:
        _z = target
        return
    var joint := fit(poses,seam) if absf(_x) <= CLEAR_X else {}
    if joint.is_empty():
        # If the poses stopped fitting while approaching, stop without snapping backward.
        _z = direction*minf(target*direction,maxf(SHOULDERS_Z,direction*_z))
        return
    if target*direction <= TREAD_Z:
        _z = target
        return
    joint_index = seam
    _progress = 0.0 if direction > 0 else 1.0
    _advance_on_deck(joint,target-direction*TREAD_Z)


func _advance_on_deck(joint: Dictionary, distance: float) -> void:
    var across := (_x+HALF_WIDTH)/(2.0*HALF_WIDTH)
    var marks := PackedFloat64Array([0.0])
    var lengths := PackedFloat64Array([0.0])
    var start := floor_at(joint,0.0,_x)
    var at := 0.0
    for i in SECTIONS:
        for mark: float in [(i+across)/SECTIONS,float(i+1)/SECTIONS]:
            var end := floor_at(joint,mark,_x)
            var travelled := lengths[-1]+start.distance_to(end)
            if _progress >= marks[-1] and _progress <= mark:
                at = lerpf(lengths[-1],travelled,inverse_lerp(marks[-1],mark,_progress))
            marks.append(mark)
            lengths.append(travelled)
            start = end
    var next := at+distance
    if next >= 0.0 and next <= lengths[-1]:
        for i in range(1,lengths.size()):
            if next <= lengths[i]:
                _progress = lerpf(marks[i-1],marks[i],inverse_lerp(lengths[i-1],lengths[i],next))
                return
    if next > lengths[-1]:
        car_index = joint_index+1
        _z = -TREAD_Z+next-lengths[-1]
    else:
        car_index = joint_index
        _z = TREAD_Z+next
    joint_index = -1
