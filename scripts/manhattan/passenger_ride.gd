extends RefCounted

const DetailCar := preload("res://scripts/manhattan/network_detail_car.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")

const FLOOR_Y := 1.11125
const PLATFORM_Y := 1.0922
const DOOR_X := 1.25
const DOOR_Z: Array[float] = [-4.8006, 0.0, 4.8006]
const AISLE_X := .72
const AISLE_Z := 6.32
const OPEN_FOR_PASSENGERS := .90
const WALKER_RADIUS := .26
const DOOR_HALF_WIDTH := DetailCar.DOOR_HALF_WIDTH
const WALK_FLOOR_MARGIN := .21
const LEGACY_STOCK := "R62A"
const SILL_GAP_MIN := .025
const SILL_GAP_MAX := .42
const SILL_LEVEL_TOLERANCE := .18
const LANDING_SKIN := .044
const END_WALL_CLEARANCE := WALKER_RADIUS+.05
const SHELL_SAMPLES := 23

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
var _aisle_half_width := AISLE_X
var _aisle_limits := Vector2(-AISLE_Z,AISLE_Z)


func is_aboard() -> bool:
    return not train_id.is_empty()


func board(entry: Dictionary) -> void:
    train_id = entry.id
    route = entry.route
    car_index = entry.car_index
    var model_id := String(entry.get("model_id",LEGACY_STOCK))
    var stock := Stock.get_profile(model_id)
    _aisle_half_width = _aisle_width(model_id,stock)
    _aisle_limits = _interior_limits(model_id,stock,String(entry.get("car_kind","B")),
        bool(entry.get("cab_reversed",false)))
    floor_local = Vector3(entry.side*_aisle_half_width,_floor_height(model_id,stock),
        clampf(float(entry.local_z),_aisle_limits.x,_aisle_limits.y))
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
    floor_local.x = clampf(floor_local.x+displacement.x,-_aisle_half_width,_aisle_half_width)
    floor_local.z = clampf(floor_local.z+displacement.z,_aisle_limits.x,_aisle_limits.y)


func world_floor(pose: Transform3D) -> Vector3:
    return pose*floor_local


static func heading_yaw(heading: Vector3) -> float:
    return atan2(-heading.x,-heading.z)


static func _floor_height(model_id: String, stock: Dictionary) -> float:
    return FLOOR_Y if model_id == LEGACY_STOCK else float(stock.floor_y)


static func _sill_x(model_id: String, stock: Dictionary) -> float:
    return DOOR_X if model_id == LEGACY_STOCK else float(stock.threshold_x)


static func _aisle_width(model_id: String, stock: Dictionary) -> float:
    return AISLE_X if model_id == LEGACY_STOCK else float(stock.aisle_half_width)


static func _walk_clear_z(model_id: String, stock: Dictionary) -> float:
    return (DOOR_HALF_WIDTH if model_id == LEGACY_STOCK else float(stock.door_half_width))-WALKER_RADIUS


static func _interior_limits(model_id: String, stock: Dictionary, kind: String, reversed: bool) -> Vector2:
    if model_id == LEGACY_STOCK: return Vector2(-AISLE_Z,AISLE_Z)
    var limit := float(stock.half_length)-END_WALL_CLEARANCE
    if kind != "A": return Vector2(-limit,limit)
    # Ends and the cab partition stop walking until a runtime gangway actually has a deck.
    var cab_limit := float(stock.cab_partition_z)+END_WALL_CLEARANCE
    return Vector2(-limit,-cab_limit) if reversed else Vector2(cab_limit,limit)


static func hull_blocks_step(from: Vector3, to: Vector3, radius: float, platform_side: int,
        door_slots: Array[float], model_id := LEGACY_STOCK) -> bool:
    var stock := Stock.get_profile(model_id)
    if model_id == LEGACY_STOCK or String(stock.get("id","")) != model_id:
        return DetailCar.hull_blocks_step(from,to,radius,platform_side,door_slots)
    return DetailCar.hull_blocks_step(from,to,radius,platform_side,door_slots,
        maxf(float(stock.half_width),float(stock.threshold_x)),float(stock.half_length),
        float(stock.floor_y),float(stock.car_height),float(stock.door_half_width),
        float(stock.door_height),SILL_LEVEL_TOLERANCE)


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


static func platform_side(pose: Transform3D, platform: Dictionary, model_id := LEGACY_STOCK,
        kind := "B", reversed := false) -> int:
    if platform.is_empty(): return 0
    var left := platform_door_slots(pose,-1,platform,model_id,kind,reversed).size()
    var right := platform_door_slots(pose,1,platform,model_id,kind,reversed).size()
    if left == 0 and right == 0: return 0
    return -1 if left >= right else 1


# The platform-facing side can be visible even when no doorway is safe to walk
# through. Keep this separate from landing, boarding and capsule collision.
static func platform_visual_side(pose: Transform3D, platform: Dictionary, model_id := LEGACY_STOCK) -> int:
    var stock := Stock.get_profile(model_id)
    if platform.is_empty() or stock.is_empty(): return 0
    var best_gap := 1.25
    var best_side := 0
    var deck_y := float(platform.get("floor_y",PLATFORM_Y))
    for side: int in [-1,1]:
        var sill := platform_coordinates(pose*Vector3(side*_sill_x(model_id,stock),_floor_height(model_id,stock),0),platform)
        if absf(sill.y-deck_y) > .72: continue
        if absf(sill.z+signf(sill.x)*float(platform.get("stagger_m",0.0))) > float(platform.half_length)+3.0: continue
        var outward := _platform_basis(sill.z,platform).inverse()*(pose.basis.x*side)
        if absf(outward.x) < .64: continue
        var nearest := INF
        if platform.has("platform_spans"):
            for span: Vector2 in platform.platform_spans:
                var edge := span.x if outward.x > 0 else span.y
                nearest = minf(nearest,absf(edge-sill.x))
        else:
            var flank := signf(sill.x)
            for face: Vector2 in _boardable_edges(platform):
                if outward.x*flank*face.y < .64: continue
                nearest = minf(nearest,absf(face.x-absf(sill.x)))
        if nearest >= best_gap: continue
        best_gap = nearest
        best_side = side
    return best_side


static func platform_door_slots(pose: Transform3D, side: int, platform: Dictionary,
        model_id := LEGACY_STOCK, kind := "B", reversed := false) -> Array[float]:
    var slots: Array[float] = []
    if platform.is_empty() or absi(side) != 1: return slots
    for z: float in Stock.door_slots(model_id,kind,reversed,side):
        if doorway_landing(pose,side,z,platform,model_id).is_finite(): slots.append(z)
    return slots


static func formation_fits_platform(poses: Array[Transform3D], platform: Dictionary, model_id: String) -> bool:
    if platform.is_empty() or model_id == LEGACY_STOCK: return false
    var count := Stock.consist_count(model_id)
    if count == 0 or (poses.size() != count and not (model_id == "R211A" and poses.size() == 5)):
        return false
    for side: int in [-1,1]:
        if _formation_fits_side(poses,platform,model_id,side):
            var stock := Stock.get_profile(model_id)
            for pose in poses:
                if not _shell_clears_platform(pose,platform,stock): return false
            return true
    return false


static func platform_service_issues(poses: Array[Transform3D], deck: Dictionary, model_id: String) -> Dictionary:
    if deck.is_empty() or poses.is_empty():
        return {"passenger_paths":{"reason":"missing_boarding_geometry"}}
    var stock := Stock.get_profile(model_id)
    if stock.is_empty() or model_id == LEGACY_STOCK:
        return {"passenger_paths":{"reason":"missing_car_geometry"}}
    if poses.size() != Stock.consist_count(model_id) and not (model_id == "R211A" and poses.size() == 5):
        return {"passenger_paths":{"reason":"incomplete_formation"}}
    var findings := {}
    var shell_hits: Array[int] = []
    var sill_hits: Array[int] = []
    var groups := {}
    var nominal := 0
    for index in poses.size():
        var pose := poses[index]
        if not _shell_clears_platform(pose,deck,stock): shell_hits.append(index+1)
        var kind := Stock.car_kind(model_id,index)
        var reversed := Stock.cab_reversed(model_id,index)
        var has_sill_hit := false
        for side: int in [-1,1]:
            var bays := Stock.door_slots(model_id,kind,reversed,side)
            if side == 1: nominal += bays.size()
            for bay in bays:
                if _sill_cuts_deck(pose,deck,stock,side,bay): has_sill_hit = true
                var landing := doorway_landing(pose,side,bay,deck,model_id)
                if not landing.is_finite(): continue
                var strip := _platform_strip(platform_coordinates(landing,deck).x,deck)
                var key := Vector2i(side,strip)
                if not groups.has(key): groups[key] = {"cars":{},"apertures":0}
                var per_car: Dictionary = groups[key].cars
                per_car[index+1] = int(per_car.get(index+1,0))+1
                groups[key].apertures += 1
        if has_sill_hit: sill_hits.append(index+1)
    if not shell_hits.is_empty() or not sill_hits.is_empty():
        findings["solid"] = {"reason":"train_intersects_deck","shell_cars":shell_hits,"sill_cars":sill_hits}
    # Every car needs a door on the same side and platform, not the opposite track.
    var best := {"cars":{},"apertures":0}
    for group: Dictionary in groups.values():
        if group.cars.size() > best.cars.size() or (group.cars.size() == best.cars.size() and group.apertures > best.apertures):
            best = group
    if best.cars.size() < poses.size():
        var stranded: Array[int] = []
        for i in range(1,poses.size()+1):
            if not best.cars.has(i): stranded.append(i)
        findings["passenger_paths"] = {"reason":"no_working_door_on_common_deck","cars":stranded,
            "working_apertures":best.apertures,"nominal_apertures":nominal}
    elif not formation_fits_platform(poses,deck,model_id) and not findings.has("solid"):
        var partial: Array[int] = []
        for i in range(1,poses.size()+1):
            var kind := Stock.car_kind(model_id,i-1)
            if int(best.cars[i]) < Stock.door_slots(model_id,kind,Stock.cab_reversed(model_id,i-1),1).size():
                partial.append(i)
        findings["warnings"] = {"reason":"partial_door_clearance","cars":partial,
            "lane_edge_only":partial.is_empty(),"working_apertures":best.apertures,"nominal_apertures":nominal}
    return findings


static func platform_service_allowed(issues: Dictionary) -> bool:
    return not issues.has("solid") and not issues.has("passenger_paths")


static func _sill_cuts_deck(pose: Transform3D, deck: Dictionary, stock: Dictionary, side: int, bay: float) -> bool:
    var deck_y := float(deck.get("floor_y",PLATFORM_Y))
    var floor_y := float(stock.floor_y)
    var x := side*float(stock.threshold_x)
    var edge := float(stock.door_half_width)*.98
    for z: float in [bay-edge,bay,bay+edge]:
        var sill := platform_coordinates(pose*Vector3(x,floor_y,z),deck)
        var bottom := platform_coordinates(pose*Vector3(x,floor_y-.04,z),deck)
        if minf(sill.y,bottom.y) > deck_y+.02 or maxf(sill.y,bottom.y) < deck_y-.50: continue
        var point := sill if bottom.y > sill.y else bottom
        if _over_platform(point,deck,0.0,false): return true
    return false


static func _shell_clears_platform(pose: Transform3D, platform: Dictionary, stock: Dictionary) -> bool:
    var half_width := float(stock.half_width)
    var half_length := float(stock.half_length)
    var floor_y := float(stock.floor_y)
    var deck_y := float(platform.get("floor_y",PLATFORM_Y))
    # The low side skin, not the wider door tread or the gear below it.
    for side: int in [-1,1]:
        for sample in SHELL_SAMPLES:
            var z := lerpf(-half_length,half_length,float(sample)/(SHELL_SAMPLES-1))
            var low := platform_coordinates(pose*Vector3(side*half_width,floor_y-.075,z),platform)
            var high := platform_coordinates(pose*Vector3(side*half_width,floor_y+.17,z),platform)
            if not low.is_finite() or not high.is_finite(): return false
            if minf(low.y,high.y) > deck_y+.02 or maxf(low.y,high.y) < deck_y-.50: continue
            if _over_platform(low,platform,0.0,false) or _over_platform(high,platform,0.0,false):
                return false
    return true


static func _formation_fits_side(poses: Array[Transform3D], platform: Dictionary, model_id: String,
        side: int) -> bool:
    var platform_strip := -100
    var lane_edge := _walk_clear_z(model_id,Stock.get_profile(model_id))*.9
    for index in poses.size():
        var kind := Stock.car_kind(model_id,index)
        var reversed := Stock.cab_reversed(model_id,index)
        for z: float in Stock.door_slots(model_id,kind,reversed,side):
            for lane: float in [z-lane_edge,z,z+lane_edge]:
                var landing := doorway_landing(poses[index],side,lane,platform,model_id)
                if not landing.is_finite(): return false
                var across := platform_coordinates(landing,platform).x
                var strip := _platform_strip(across,platform)
                if platform_strip != -100 and platform_strip != strip: return false
                platform_strip = strip
    return platform_strip != -100


static func _platform_strip(across: float, platform: Dictionary) -> int:
    if platform.has("platform_spans"):
        for index in platform.platform_spans.size():
            var span: Vector2 = platform.platform_spans[index]
            if across >= span.x and across <= span.y: return index
    if platform.form == "island" or (platform.form == "mixed" and absf(across) <= float(platform.island_edge)):
        return 0
    return int(signf(across))


static func doorway_landing(pose: Transform3D, side: int, z: float, platform: Dictionary,
        model_id := LEGACY_STOCK) -> Vector3:
    var stock := Stock.get_profile(model_id)
    if platform.is_empty() or stock.is_empty() or absi(side) != 1: return Vector3.INF
    var legacy := model_id == LEGACY_STOCK
    var sill := platform_coordinates(pose*Vector3(side*_sill_x(model_id,stock),_floor_height(model_id,stock),z),platform)
    var outward := _platform_basis(sill.z,platform).inverse()*(pose.basis.x*side)
    var floor_y := float(platform.get("floor_y",PLATFORM_Y))
    var step_y := floor_y-sill.y
    if absf(step_y) > (.34 if legacy else SILL_LEVEL_TOLERANCE) or absf(outward.x) < .64:
        return Vector3.INF
    if not legacy and maxf(0.0,step_y+LANDING_SKIN)+DetailCar.WALKER_HEIGHT > float(stock.door_height):
        return Vector3.INF
    if platform.has("platform_spans"):
        for span: Vector2 in platform.platform_spans:
            var inward := signf(outward.x)
            var edge := span.x if inward>0.0 else span.y
            var gap := (edge-sill.x)*inward
            if not _can_clear_gap(gap,legacy): continue
            var local := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
            if not _over_platform(local,platform,.26): continue
            if not legacy and _crosses_platform_stair(sill,local,platform): continue
            local.y = floor_y+LANDING_SKIN
            return _world_coordinates(local,platform)
        return Vector3.INF
    var flank := signf(sill.x)
    if is_zero_approx(flank):
        return Vector3.INF
    for face: Vector2 in _boardable_edges(platform):
        if outward.x*flank*face.y < .64: continue
        # Reject large gaps and doors noticeably behind the platform edge.
        var gap := (face.x-absf(sill.x))*face.y
        if not _can_clear_gap(gap,legacy): continue
        var local := sill+outward*(maxf(.38,gap+.35)/absf(outward.x))
        if not _over_platform(local,platform,.26): continue
        if not legacy and _crosses_platform_stair(sill,local,platform): continue
        local.y = floor_y+LANDING_SKIN
        return _world_coordinates(local,platform)
    return Vector3.INF


static func _can_clear_gap(gap: float, legacy: bool) -> bool:
    return gap >= (-.36 if legacy else SILL_GAP_MIN) and gap <= (.64 if legacy else SILL_GAP_MAX)


static func _crosses_platform_stair(sill: Vector3, landing: Vector3, platform: Dictionary) -> bool:
    if not platform.has("stair_bounds"): return false
    var from := Vector2(sill.x,sill.z)
    var to := Vector2(landing.x,landing.z)
    for well: Rect2 in platform.stair_bounds:
        var bound := well.grow(WALKER_RADIUS)
        if bound.has_point(from) or bound.has_point(to): return true
        var corners := [bound.position,Vector2(bound.end.x,bound.position.y),bound.end,
            Vector2(bound.position.x,bound.end.y)]
        for i in corners.size():
            if Geometry2D.segment_intersects_segment(from,to,corners[i],corners[(i+1)%corners.size()]) != null:
                return true
    return false


static func _boardable_edges(platform: Dictionary) -> Array[Vector2]:
    var form := String(platform.form)
    var edge := float(platform.edge)
    if form == "island": return [Vector2(edge,-1.0)]
    if form == "mixed": return [Vector2(edge,1.0),Vector2(float(platform.island_edge),-1.0)]
    if form == "dual": return [Vector2(edge,1.0),Vector2(float(platform.outer),-1.0)]
    return [Vector2(edge,1.0)]


static func _over_platform(local: Vector3, platform: Dictionary, margin: float,
        check_stairs := true) -> bool:
    var lengthwise := local.z+signf(local.x)*float(platform.get("stagger_m",0.0))
    if absf(lengthwise) > float(platform.half_length)-margin: return false
    # Platform margins may be relaxed for the walking threshold, but the
    # passenger capsule must never enter a stair opening or its guard wall.
    if check_stairs and platform.has("stair_bounds"):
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


static func _open_slots(car: Dictionary, model_id: String) -> Array[float]:
    if model_id == LEGACY_STOCK:
        var slots: Array[float] = []
        slots.assign(car.get("slots",DOOR_Z))
        return slots
    var native := Stock.door_slots(model_id,String(car.get("car_kind","")),
        bool(car.get("cab_reversed",false)),int(car.side))
    var slots: Array[float] = []
    for z: float in car.get("slots",native):
        for original: float in native:
            if is_equal_approx(z,original):
                slots.append(original)
                break
    return slots


func boarding_point(cars: Array, platform: Dictionary, feet: Vector3) -> Dictionary:
    if not is_on_platform(feet,platform): return {}
    var nearest: Dictionary = {}
    var best := 1.58 * 1.58
    for car: Dictionary in cars:
        if not car.get("boards",false) or float(car.opening) < OPEN_FOR_PASSENGERS:
            continue
        var model_id := String(car.get("model_id",LEGACY_STOCK))
        for z: float in _open_slots(car,model_id):
            var landing := doorway_landing(car.pose,car.side,z,platform,model_id)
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
        var model_id := String(car.get("model_id",LEGACY_STOCK))
        var stock := Stock.get_profile(model_id)
        if stock.is_empty(): continue
        var sill_x := _sill_x(model_id,stock)
        var clear_z := _walk_clear_z(model_id,stock)
        var lateral := -step.x*side
        var from := local.x*side
        if lateral <= .00005 or from < sill_x-.25:
            continue
        for z: float in _open_slots(car,model_id):
            var landing := doorway_landing(pose,side,z,platform,model_id)
            if not landing.is_finite(): continue
            # Cross just before the platform stops supporting the capsule.
            var reach := maxf(sill_x+.34,side*(to_car*landing).x-.17)
            var across := (from-reach)/lateral
            if across > 1.0: continue
            across = maxf(0.0,across)
            var through := local.z+step.z*across
            var lane_error := absf(through-z)
            if lane_error > clear_z or across > first_crossing \
                    or (is_equal_approx(across,first_crossing) and lane_error >= closest_lane):
                continue
            var lane := doorway_landing(pose,side,through,platform,model_id)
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
        var model_id := String(car.get("model_id",LEGACY_STOCK))
        var stock := Stock.get_profile(model_id)
        if stock.is_empty(): continue
        var clear_z := _walk_clear_z(model_id,stock)
        var across := clampf((_aisle_half_width-floor_local.x*side)/lateral,0.0,2.0)
        if across > 1.0: continue
        var through := floor_local.z+motion.z*across
        for z: float in _open_slots(car,model_id):
            if absf(through-z) > clear_z: continue
            var landing := doorway_landing(car.pose,side,through,platform,model_id)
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
        var model_id := String(car.get("model_id",LEGACY_STOCK))
        for z: float in _open_slots(car,model_id):
            var distance := floor_local.distance_squared_to(Vector3(car.side*_aisle_half_width,floor_local.y,z))
            if distance >= best: continue
            var landing := doorway_landing(car.pose,car.side,z,platform,model_id)
            if not landing.is_finite(): continue
            best = distance
            nearest = _choice(car,z,landing)
    return nearest


static func _choice(car: Dictionary, z: float, landing: Vector3) -> Dictionary:
    return {"id":car.id,"route":car.route,"car_index":car.car_index,"pose":car.pose,
        "side":car.side,"local_z":z,"landing":landing,"model_id":car.get("model_id",LEGACY_STOCK),
        "car_kind":car.get("car_kind","B"),"cab_reversed":car.get("cab_reversed",false)}
