extends RefCounted

const FLOOR_Y := 1.11125
const PLATFORM_Y := 1.0922
const DOOR_X := 1.25
const DOOR_Z := [-4.8006, 0.0, 4.8006]
const AISLE_X := .72
const AISLE_Z := 6.32
const OPEN_FOR_PASSENGERS := .86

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


func clear() -> void:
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


static func platform_side(pose: Transform3D, platform: Dictionary) -> int:
    if platform.is_empty(): return 0
    for z: float in DOOR_Z:
        for side in [-1,1]:
            if doorway_landing(pose,side,z,platform).is_finite():
                return side
    return 0


static func doorway_landing(pose: Transform3D, side: int, z: float, platform: Dictionary) -> Vector3:
    var frame: Transform3D = platform.frame
    var local := frame.affine_inverse()*(pose*Vector3(side*DOOR_X,FLOOR_Y,z))
    var outward := frame.basis.inverse()*(pose.basis.x*side)
    if absf(local.y-PLATFORM_Y) > .34 or absf(outward.x) < .64:
        return Vector3.INF
    var flank := signf(local.x)
    if is_zero_approx(flank):
        return Vector3.INF
    var inward := -1.0 if platform.form == "island" else 1.0
    var edge: float = platform.edge
    if outward.x*flank*inward < .64:
        return Vector3.INF
    # Reject large gaps and doors noticeably behind the platform edge.
    var gap := (edge-absf(local.x))*inward
    if gap < -.36 or gap > .64:
        return Vector3.INF
    var step := maxf(.38,gap+.35)
    local += outward*(step/absf(outward.x))
    if not _over_platform(local,platform,.26):
        return Vector3.INF
    local.y = PLATFORM_Y+.044
    return frame*local


static func _over_platform(local: Vector3, platform: Dictionary, margin: float) -> bool:
    if absf(local.z) > float(platform.half_length)-margin: return false
    var width := absf(local.x)
    if platform.form == "island":
        return width <= float(platform.edge)-margin
    return width >= float(platform.edge)+margin and width <= float(platform.outer)-margin


static func is_on_platform(feet: Vector3, platform: Dictionary) -> bool:
    if platform.is_empty(): return false
    var frame: Transform3D = platform.frame
    var local := frame.affine_inverse()*feet
    return absf(local.y-PLATFORM_Y) <= .32 and _over_platform(local,platform,-.06)


func boarding_point(cars: Array, platform: Dictionary, feet: Vector3) -> Dictionary:
    if not is_on_platform(feet,platform): return {}
    var nearest: Dictionary = {}
    var best := 1.58 * 1.58
    for car: Dictionary in cars:
        if not car.get("boards",false) or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        for z: float in DOOR_Z:
            var landing := doorway_landing(car.pose,car.side,z,platform)
            var distance := landing.distance_squared_to(feet)
            if distance < best:
                best = distance
                nearest = _choice(car,z,landing)
    return nearest


func alighting_point(cars: Array, platform: Dictionary) -> Dictionary:
    if platform.is_empty(): return {}
    var nearest: Dictionary = {}
    var best := 1.34*1.34
    for car: Dictionary in cars:
        if car.id != train_id or int(car.car_index) != car_index or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        for z: float in DOOR_Z:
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
