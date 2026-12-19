extends RefCounted

const DetailCar := preload("res://scripts/manhattan/network_detail_car.gd")

const FLOOR_Y := 1.11125
const PLATFORM_Y := 1.0922
const DOOR_X := 1.25
const DOOR_Z := [-4.8006, 0.0, 4.8006]
const AISLE_X := .72
const AISLE_Z := 6.32
const OPEN_FOR_PASSENGERS := .90
const WALKER_RADIUS := .26
const DOOR_HALF_WIDTH := DetailCar.DOOR_HALF_WIDTH
const WALK_CLEAR_Z := DOOR_HALF_WIDTH-WALKER_RADIUS
const WALK_FLOOR_MARGIN := .21
const THRESHOLD_X := DOOR_X+.34

enum Threshold { NONE, BOARD, ALIGHT, CLIMB_UP, CLIMB_OVER }
const THRESHOLD_SPEED := 2.68
const CLIMB_SPEED := 1.90

var threshold := Threshold.NONE
var _threshold_landing := Vector3.ZERO

var train_id := ""
var route := ""
var car_index := -1
var floor_local := Vector3.ZERO
var last_station_id := ""
var car_heading := 0.0


func is_aboard() -> bool:
    return not train_id.is_empty()


func board(entry: Dictionary) -> void:
    train_id = entry.id
    route = entry.route
    car_index = entry.car_index
    floor_local = Vector3(entry.side*AISLE_X,FLOOR_Y,entry.local_z)
    var pose: Transform3D = entry.pose
    car_heading = heading_yaw(-pose.basis.z)



func transitioning() -> bool:
    return threshold != Threshold.NONE


func begin_boarding(entry: Dictionary) -> void:
    board(entry)
    threshold = Threshold.BOARD


func begin_alighting(landing: Vector3) -> void:
    threshold = Threshold.ALIGHT
    _threshold_landing = landing


func begin_climbing(landing: Vector3) -> void:
    threshold = Threshold.CLIMB_UP
    _threshold_landing = landing


func advance_threshold(feet: Vector3, pose: Transform3D, delta: float) -> Vector3:
    var target := _threshold_landing
    var speed := THRESHOLD_SPEED
    match threshold:
        Threshold.BOARD: target = world_floor(pose)
        Threshold.CLIMB_UP:
            target = Vector3(feet.x,_threshold_landing.y,feet.z)
            speed = CLIMB_SPEED
        Threshold.CLIMB_OVER: speed = CLIMB_SPEED
        Threshold.NONE: return feet
    var next := feet.move_toward(target,speed*clampf(delta,0.0,.06))
    if next == target:
        threshold = Threshold.CLIMB_OVER if threshold == Threshold.CLIMB_UP else Threshold.NONE
    return next

func clear() -> void:
    threshold = Threshold.NONE
    train_id = ""
    route = ""
    car_index = -1
    last_station_id = ""


func walk(displacement: Vector3) -> void:
    floor_local.x = clampf(floor_local.x+displacement.x,-AISLE_X,AISLE_X)
    floor_local.z = clampf(floor_local.z+displacement.z,-AISLE_Z,AISLE_Z)


func world_floor(pose: Transform3D) -> Vector3:
    return pose*floor_local


static func heading_yaw(heading: Vector3) -> float:
    return atan2(-heading.x,-heading.z)


static func platform_coordinates(world: Vector3, platform: Dictionary) -> Vector3:
    var convert: Callable = platform.get("to_coordinates",Callable())
    if convert.is_valid(): return convert.call(world)
    var frame: Transform3D = platform.frame
    return frame.affine_inverse()*world


static func _world_coordinates(local: Vector3, platform: Dictionary) -> Vector3:
    var convert: Callable = platform.get("from_coordinates",Callable())
    if convert.is_valid(): return convert.call(local)
    var frame: Transform3D = platform.frame
    return frame*local


static func _platform_basis(local_z: float, platform: Dictionary) -> Basis:
    var shape_basis: Callable = platform.get("basis_at",Callable())
    if shape_basis.is_valid(): return shape_basis.call(local_z)
    var frame: Transform3D = platform.frame
    return frame.basis


static func platform_side(pose: Transform3D, platform: Dictionary) -> int:
    if platform.is_empty(): return 0
    var left := platform_door_slots(pose,-1,platform).size()
    var right := platform_door_slots(pose,1,platform).size()
    if left == 0 and right == 0: return 0
    return -1 if left >= right else 1


static func platform_door_slots(pose: Transform3D, side: int, platform: Dictionary) -> Array[float]:
    var slots: Array[float] = []
    if platform.is_empty() or side == 0: return slots
    for z: float in DOOR_Z:
        if doorway_landing(pose,side,z,platform).is_finite(): slots.append(z)
    return slots


static func doorway_landing(pose: Transform3D, side: int, z: float, platform: Dictionary) -> Vector3:
    var sill := platform_coordinates(pose*Vector3(side*DOOR_X,FLOOR_Y,z),platform)
    var outward := _platform_basis(sill.z,platform).inverse()*(pose.basis.x*side)
    var floor_y := float(platform.get("floor_y",PLATFORM_Y))
    if absf(sill.y-floor_y) > .34 or absf(outward.x) < .64:
        return Vector3.INF
    if platform.has("platform_spans"):
        for span: Vector2 in platform.platform_spans:
            var inward := signf(outward.x)
            var edge := span.x if inward>0.0 else span.y
            var gap := (edge-sill.x)*inward
            if gap<-.36 or gap>.64: continue
            var local := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
            if not _over_platform(local,platform,.26): continue
            local.y = floor_y+.044
            return _world_coordinates(local,platform)
        return Vector3.INF
    var flank := signf(sill.x)
    if is_zero_approx(flank):
        return Vector3.INF
    for face: Vector2 in _boardable_edges(platform):
        if outward.x*flank*face.y < .64: continue
        # Reject large gaps and doors noticeably behind the platform edge.
        var gap := (face.x-absf(sill.x))*face.y
        if gap < -.36 or gap > .64: continue
        var local := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
        if not _over_platform(local,platform,.26): continue
        local.y = floor_y+.044
        return _world_coordinates(local,platform)
    return Vector3.INF


static func _boardable_edges(platform: Dictionary) -> Array[Vector2]:
    var form := String(platform.form)
    var edge := float(platform.edge)
    if form == "island": return [Vector2(edge,-1.0)]
    if form == "mixed": return [Vector2(edge,1.0),Vector2(float(platform.island_edge),-1.0)]
    if form == "dual": return [Vector2(edge,1.0),Vector2(float(platform.outer),-1.0)]
    return [Vector2(edge,1.0)]


static func _over_platform(local: Vector3, platform: Dictionary, margin: float) -> bool:
    var lengthwise := local.z+signf(local.x)*float(platform.get("stagger_m",0.0))
    if absf(lengthwise) > float(platform.half_length)-margin: return false
    # Platform margins may be relaxed for the walking threshold, but the
    # passenger capsule must never enter a stair opening or its guard wall.
    if platform.has("stair_bounds"):
        for well: Rect2 in platform.stair_bounds:
            if well.grow(WALKER_RADIUS).has_point(Vector2(local.x,local.z)): return false
    if platform.has("platform_spans"):
        for span: Vector2 in platform.platform_spans:
            if local.x>=span.x+margin and local.x<=span.y-margin: return true
        return false
    var width := absf(local.x)
    if platform.form == "island":
        return width <= float(platform.edge)-margin
    if platform.form == "mixed" and width<=float(platform.island_edge)-margin:
        return true
    return width >= float(platform.edge)+margin and width <= float(platform.outer)-margin


static func is_on_platform(feet: Vector3, platform: Dictionary, margin := -.06) -> bool:
    if platform.is_empty(): return false
    var local := platform_coordinates(feet,platform)
    return absf(local.y-float(platform.get("floor_y",PLATFORM_Y))) <= .32 and _over_platform(local,platform,margin)


static func _open_slots(car: Dictionary) -> Array:
    return car.get("slots",DOOR_Z)


func boarding_point(cars: Array, platform: Dictionary, feet: Vector3) -> Dictionary:
    if not is_on_platform(feet,platform): return {}
    var nearest: Dictionary = {}
    var best := 1.58 * 1.58
    for car: Dictionary in cars:
        if not car.get("boards",false) or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        for z: float in _open_slots(car):
            var landing := doorway_landing(car.pose,car.side,z,platform)
            var distance := landing.distance_squared_to(feet)
            if distance < best:
                best = distance
                nearest = _choice(car,z,landing)
    return nearest


func walking_entry(cars: Array, platform: Dictionary, feet: Vector3, motion: Vector3) -> Dictionary:
    if motion.length_squared() < .000001 or not is_on_platform(feet,platform,-WALK_FLOOR_MARGIN):
        return {}
    var first_crossing := 2.0
    var closest_lane := INF
    var entry: Dictionary = {}
    for car: Dictionary in cars:
        if not car.get("boards",false) or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        var pose: Transform3D = car.pose
        var to_car := pose.affine_inverse()
        var local := to_car*feet
        var step := to_car.basis*motion
        var side := int(car.side)
        var lateral := -step.x*side
        var from := local.x*side
        if lateral <= .00005 or from < DOOR_X-.25:
            continue
        for z: float in _open_slots(car):
            var landing := doorway_landing(pose,side,z,platform)
            if not landing.is_finite(): continue
            # Cross just before the platform stops supporting the capsule.
            var reach := maxf(THRESHOLD_X,side*(to_car*landing).x-.17)
            var across := (from-reach)/lateral
            if across > 1.0: continue
            across = maxf(0.0,across)
            var through := local.z+step.z*across
            var lane_error := absf(through-z)
            if lane_error > WALK_CLEAR_Z or across > first_crossing                     or (is_equal_approx(across,first_crossing) and lane_error >= closest_lane): continue
            var lane := doorway_landing(pose,side,through,platform)
            if not lane.is_finite(): continue
            first_crossing = across
            closest_lane = lane_error
            entry = _choice(car,through,lane)
    return entry


func walking_exit(cars: Array, platform: Dictionary, motion: Vector3) -> Dictionary:
    if not is_aboard() or platform.is_empty() or motion.length_squared() < .000001:
        return {}
    for car: Dictionary in cars:
        if car.id != train_id or int(car.car_index) != car_index or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        var side := int(car.side)
        var lateral := motion.x*side
        if lateral <= .00005: continue
        var across := clampf((AISLE_X-floor_local.x*side)/lateral,0.0,2.0)
        if across > 1.0: continue
        var through := floor_local.z+motion.z*across
        for z: float in _open_slots(car):
            if absf(through-z) > WALK_CLEAR_Z: continue
            var landing := doorway_landing(car.pose,side,through,platform)
            if landing.is_finite():
                return _choice(car,through,landing)
    return {}


static func track_return_point(feet: Vector3, platform: Dictionary) -> Vector3:
    if platform.is_empty(): return Vector3.INF
    var local := platform_coordinates(feet,platform)
    var floor_y := float(platform.get("floor_y",PLATFORM_Y))
    if local.y < floor_y-2.15 or local.y > floor_y-.48 or absf(local.z) > float(platform.half_length)-.65:
        return Vector3.INF
    if platform.has("platform_spans"):
        for span: Vector2 in platform.platform_spans:
            if local.x < span.x-.94 or local.x > span.y+.94: continue
            var landing := Vector3(clampf(local.x,span.x+.46,span.y-.46),floor_y+.05,local.z)
            if _over_platform(landing,platform,WALKER_RADIUS):
                return _world_coordinates(landing,platform)
        return Vector3.INF
    var x := absf(local.x)
    if is_zero_approx(local.x): return Vector3.INF
    for face: Vector2 in _boardable_edges(platform):
        var gap := (face.x-x)*face.y
        if gap < -.10 or gap > .94: continue
        local.x = signf(local.x)*(face.x+face.y*.46)
        local.y = floor_y+.05
        if not _over_platform(local,platform,WALKER_RADIUS): continue
        return _world_coordinates(local,platform)
    return Vector3.INF


func alighting_point(cars: Array, platform: Dictionary) -> Dictionary:
    if platform.is_empty(): return {}
    var nearest: Dictionary = {}
    var best := 1.34*1.34
    for car: Dictionary in cars:
        if car.id != train_id or int(car.car_index) != car_index or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        for z: float in _open_slots(car):
            var distance := floor_local.distance_squared_to(Vector3(car.side*AISLE_X,FLOOR_Y,z))
            if distance >= best: continue
            var landing := doorway_landing(car.pose,car.side,z,platform)
            if not landing.is_finite(): continue
            best = distance
            nearest = _choice(car,z,landing)
    return nearest


static func _choice(car: Dictionary, z: float, landing: Vector3) -> Dictionary:
    return {"id":car.id,"route":car.route,"car_index":car.car_index,"pose":car.pose,
        "side":car.side,"local_z":z,"landing":landing}
