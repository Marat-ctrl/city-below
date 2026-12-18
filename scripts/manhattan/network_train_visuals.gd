extends Node3D

const SOURCE := preload("res://assets/trains/r62a.glb")
const DetailCar := preload("res://scripts/manhattan/network_detail_car.gd")
const DETAIL_CARS := 10
const DETAIL_METERS := 48.0
const CLOSE_HULL_METERS := 11.5
const CLOSE_PLATFORM_METERS := 16.0
const LIT_CARS := 3
const SALOON_VIEW_METERS := 15.0
const LOD_MESHES := [
    [
        preload("res://assets/trains/network_r62a_near.res"),
        preload("res://assets/trains/network_r62a_middle.res"),
        preload("res://assets/trains/network_r62a_far.res"),
    ],
    [
        preload("res://assets/trains/network_r62a_b_near.res"),
        preload("res://assets/trains/network_r62a_b_middle.res"),
        preload("res://assets/trains/network_r62a_b_far.res"),
    ],
]
const LOD_TIERS := 3
enum Wagon { A, B, A_REVERSED }
const MAX_TRAINS := 6
const MAX_CARS := 10
const NEAR_CAR_BUDGET := 10
const MIDDLE_CAR_BUDGET := 24
const CAR_PITCH := 15.6464
const NEAR_METERS := 72.0
const MIDDLE_METERS := 207.0
const DRAW_METERS := 1050.0
const LOD_MARGIN := 8.0
const ROUTES := "1234567ABCDEFGJLMNQRSWZ"
const EXPRESS_ROUTES := ["6X", "7X", "FX"]
const ROUTE_COLORS := [
    "ee352e", "ee352e", "ee352e", "00933c", "00933c", "00933c", "b933ad",
    "0039a6", "ff6319", "0039a6", "ff6319", "0039a6", "ff6319", "6cbe45",
    "996633", "a7a9ac", "ff6319", "fccc0a", "fccc0a", "fccc0a", "808183", "fccc0a", "996633",
]
const GLYPHS := {
    "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31],
    "3": [30, 1, 1, 14, 1, 1, 30], "4": [2, 6, 10, 18, 31, 2, 2],
    "5": [31, 16, 16, 30, 1, 1, 30], "6": [14, 16, 16, 30, 17, 17, 14],
    "7": [31, 1, 2, 4, 8, 8, 8], "A": [14, 17, 17, 31, 17, 17, 17],
    "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
    "D": [30, 17, 17, 17, 17, 17, 30], "E": [31, 16, 16, 30, 16, 16, 31],
    "F": [31, 16, 16, 30, 16, 16, 16], "G": [14, 17, 16, 23, 17, 17, 15],
    "J": [7, 2, 2, 2, 18, 18, 12], "L": [16, 16, 16, 16, 16, 16, 31],
    "M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 25, 21, 19, 19, 17],
    "Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17],
    "S": [15, 16, 16, 14, 1, 1, 30], "W": [17, 17, 17, 21, 21, 27, 17],
    "Z": [31, 1, 2, 4, 8, 16, 31],
}
const SKIN_CODE := """
shader_type spatial;
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap;
uniform sampler2D erm_atlas : filter_linear_mipmap;
uniform sampler2D badges : source_color, filter_linear_mipmap, repeat_disable;
varying flat float route_slot;
varying flat float cab_end;
varying flat int steel_finish;
varying float body_height;

void vertex() {
    route_slot = INSTANCE_CUSTOM.x;
    cab_end = INSTANCE_CUSTOM.y;
    vec2 px = UV * 2048.0;
    body_height = VERTEX.y;
    steel_finish = 0;
    if (px.x < 1024.0 && px.y > 256.0 && px.y < 768.0) steel_finish = 1;
    if (px.x >= 1280.0 && px.x < 1408.0 && px.y < 256.0) steel_finish = 2;
    if (px.x > 1024.0 && px.x < 1280.0 && px.y > 688.0 && px.y < 800.0) {
        float number = INSTANCE_CUSTOM.z;
        UV += vec2(floor(number / 5.0) * 256.0, -mod(number, 5.0) * 112.0) / 2048.0;
    }
}

vec4 route_circle(vec2 uv) {
    vec2 safe_uv = clamp(uv, vec2(0.015), vec2(0.985));
    vec2 tile = vec2(mod(route_slot, 8.0), floor(route_slot / 8.0));
    return texture(badges, (tile + safe_uv) / vec2(8.0, 4.0));
}

void fragment() {
    vec3 paint = texture(albedo_atlas, UV).rgb;
    vec3 erm = texture(erm_atlas, UV).rgb;
    vec2 px = UV * 2048.0;
    float lamp = 1.0;
    if (px.y < 128.0 && px.x > 1920.0) lamp = max(0.0, cab_end);
    if (px.y > 128.0 && px.y < 256.0 && px.x > 1792.0 && px.x < 1920.0) lamp = max(0.0, -cab_end);
    vec3 glow = paint * erm.r * lamp * 1.35;
    bool face_card = UV.x < 0.0;
    bool original_bullet = px.x > 1024.0 && px.x < 1408.0 && px.y > 1216.0 && px.y < 1792.0;
    bool side = px.x > 1024.0 && px.y > 1792.0;
    if (face_card || original_bullet || side) {
        vec2 circle_uv;
        if (face_card) {
            circle_uv = (UV + vec2(0.5)) * vec2(1.2, 1.23) + 0.5;
        } else if (original_bullet) {
            vec2 p = (px - vec2(1024.0,1216.0)) / vec2(384.0,576.0);
            circle_uv = (p - vec2(0.50)) * vec2(1.20,1.80) + 0.5;
        } else {
            vec2 p = (px - vec2(1024.0,1792.0)) / vec2(1024.0,256.0);
            circle_uv = (p - vec2(0.132,0.503)) * vec2(4.25,1.0625) + 0.5;
        }
        vec4 circle = route_circle(circle_uv);
        paint = mix(vec3(0.012,0.014,0.017), circle.rgb, circle.a);
        glow = circle.rgb * circle.a * (0.48 + 0.24*abs(cab_end));
        erm = vec3(0.0,0.62,0.0);
    }
    float metallic = erm.b * 0.78;
    float rough = max(0.26, erm.g);
    float occlusion = 1.0;
    // The distance meshes use the same steel and roof finish as the
    // detailed cars, with average wear instead of two extra texture reads.
    if (!(face_card || original_bullet || side) && steel_finish == 1) {
        float skirt = 1.0 - smoothstep(0.98, 1.64, body_height);
        float crown = smoothstep(2.84, 3.17, body_height);
        float dust = 0.15 + 0.095*skirt + 0.17*crown;
        paint *= vec3(1.028, 1.012, 0.997) * (1.07 - dust);
        metallic = 0.91 - 0.29*dust;
        rough = 0.208 + 0.19*dust;
        occlusion = 1.0 - 0.47 * (skirt + crown);
    } else if (!(face_card || original_bullet || side) && steel_finish == 2) {
        float roof = smoothstep(3.12, 3.24, body_height);
        float grime = 0.215 + 0.255*roof;
        paint *= 1.08 - grime;
        rough = 0.17 + 0.31*grime;
        metallic = 0.84 - 0.18*grime;
        occlusion = 1.0 - 0.44*roof;
    }
    if (metallic > 0.35) {
        vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
        float overhead = smoothstep(-0.49,0.64,reflected.y);
        vec3 neutral = mix(vec3(0.11,0.13,0.14),vec3(0.35,0.38,0.39),overhead);
        RADIANCE = vec4(neutral,0.75);
    }
    ALBEDO = paint * mix(0.17, 1.0, lamp);
    METALLIC = metallic;
    ROUGHNESS = rough;
    AO = occlusion;
    AO_LIGHT_AFFECT = 0.92;
    EMISSION = glow;
}
"""

static var _steel: ShaderMaterial
static var _glass: StandardMaterial3D
static var _detail_skin: ShaderMaterial
static var _detail_glass: ShaderMaterial
var _source: Node3D
var _detailed: Dictionary = {}
var _spares: Dictionary = {true: [], false: []}
var _door_cars: Array[Dictionary] = []
var _open_sides: Dictionary = {}
var _visible_consists: Array[String] = []
var _poses: Dictionary = {}
var _passenger_id := ""
var _passenger_car := -1
var _batches: Array[MultiMeshInstance3D] = []
var _previous_lod: Dictionary = {}


func _ready() -> void:
    _make_batches()
    clear()


func _exit_tree() -> void:
    if is_instance_valid(_source):
        _source.free()


func pin_passenger(train_id: String, car_index: int) -> void:
    _passenger_id = train_id
    _passenger_car = car_index


func clear_passenger() -> void:
    pin_passenger("", -1)


func can_display_detailed(train_id: String, car_index: int) -> bool:
    return _detailed.has(_key(train_id, car_index))


func car_pose(train_id: String, car_index: int) -> Transform3D:
    return _poses.get(_key(train_id, car_index), Transform3D.IDENTITY)


func boardable_cars() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for row in _door_cars:
        if bool(row.boards):
            result.append(row)
    return result


func door_cars() -> Array[Dictionary]:
    return _door_cars


func visible_consist_ids() -> Array[String]:
    return _visible_consists.duplicate()


func blocks_walking_step(from: Vector3, to: Vector3, radius := .26, allow_open_doors := true) -> bool:
    for key in _poses:
        var pose: Transform3D = _poses[key]
        if pose.origin.distance_squared_to(from) > 101.0:
            continue
        var inverse := pose.affine_inverse()
        var doorway: Dictionary = _open_sides.get(key,{}) if allow_open_doors else {}
        var slots: Array[float] = []
        if not doorway.is_empty(): slots = doorway.slots
        if DetailCar.hull_blocks_step(inverse * from,inverse * to,radius,int(doorway.get("side",0)),slots):
            return true
    return false


func update_trains(rows: Array, viewer: Vector3, sample_pose: Callable = Callable(),
        platform_center := Vector3.INF, platform_id := "", door_side: Callable = Callable(), delta := -1.0,
        door_slots: Callable = Callable()) -> void:
    if _batches.is_empty():
        return
    var pinned_key := _key(_passenger_id,_passenger_car)
    var candidates := _nearby_consists(rows,viewer,sample_pose,pinned_key)
    var visible: Array[Dictionary] = []
    var visible_consists: Array[String] = []
    _poses.clear()
    _door_cars.clear()
    _open_sides.clear()
    for candidate in candidates:
        if visible_consists.size() == MAX_TRAINS:
            break
        for car: Dictionary in candidate.cars:
            var key := String(car.id)
            _poses[key] = car.pose
            car.detail_door = _platform_door(car,platform_center,platform_id,door_side,door_slots) \
                if key == pinned_key or float(car.distance) < DETAIL_METERS + LOD_MARGIN else {}
            visible.append(car)
        visible_consists.append(candidate.id)
    _visible_consists = visible_consists
    var detail_slots := _detail_selection(visible,pinned_key)
    var lit := _saloon_selection(visible,detail_slots,pinned_key)
    for key in _detailed.keys():
        if not detail_slots.has(key):
            _release_detail(key)
    var used := PackedInt32Array()
    var bounds: Array[AABB] = []
    used.resize(_batches.size())
    bounds.resize(_batches.size())
    var tier_totals := PackedInt32Array([0,0,0])
    var kept := {}
    var inverse := global_transform.affine_inverse()
    var visual_delta := get_process_delta_time() if delta < 0.0 else delta
    for car in visible:
        var key := String(car.id)
        if detail_slots.has(key):
            _update_detail(car,visual_delta,lit.has(key),sample_pose)
            continue
        var pose: Transform3D = car.pose
        var kind := int(car.kind)
        if kind == Wagon.A_REVERSED:
            pose.basis = pose.basis.rotated(pose.basis.y.normalized(),PI)
        var tier := _lod(float(car.distance),int(_previous_lod.get(key,-1)))
        if tier == 0 and tier_totals[0] >= NEAR_CAR_BUDGET:
            tier = 1
        if tier == 1 and tier_totals[1] >= MIDDLE_CAR_BUDGET:
            tier = 2
        var batch_index := tier + (LOD_TIERS if kind == Wagon.B else 0)
        var batch := _batches[batch_index].multimesh
        var slot := used[batch_index]
        var local_pose := inverse*pose
        var box := AABB(local_pose.origin-Vector3(8.2,1.0,8.2),Vector3(16.4,5.6,16.4))
        bounds[batch_index] = box if slot == 0 else bounds[batch_index].merge(box)
        batch.set_instance_transform(slot,local_pose)
        batch.set_instance_custom_data(slot,Color(float(car.route_slot),float(car.lamp),float(car.physical_index),1))
        used[batch_index] += 1
        tier_totals[tier] += 1
        kept[key] = tier
    _previous_lod = kept
    for i in _batches.size():
        _batches[i].multimesh.custom_aabb = bounds[i]
        _batches[i].multimesh.visible_instance_count = used[i]
    set_meta("visible_trains", _visible_consists.size())
    set_meta("visible_cars", tier_totals[0] + tier_totals[1] + tier_totals[2] + _detailed.size())
    set_meta("detailed_cars", _detailed.size())


func _nearby_consists(rows: Array, viewer: Vector3, sample_pose: Callable, pinned_key: String) -> Array[Dictionary]:
    var candidates: Array[Dictionary] = []
    var limit := DRAW_METERS + CAR_PITCH * MAX_CARS
    for row: Dictionary in rows:
        var id := String(row.id)
        var head: Vector3 = row.position
        if id != _passenger_id and head.distance_squared_to(viewer) >= limit * limit:
            continue
        var count := clampi(int(row.get("cars",4)),1,MAX_CARS)
        var route_slot := _route_slot(String(row.route))
        var direction := int(row.get("direction",1))
        var nearest := INF
        var cars: Array[Dictionary] = []
        for i in count:
            var travel_pose := _car_pose(row,i,sample_pose)
            var distance := DetailCar.distance_to_surface(viewer,travel_pose)
            var physical_index := count-1-i if direction < 0 else i
            var key := _key(id,physical_index)
            if distance > DRAW_METERS and key != pinned_key:
                continue
            var canonical_pose := travel_pose
            if direction < 0:
                canonical_pose.basis = canonical_pose.basis.rotated(canonical_pose.basis.y.normalized(),PI)
            cars.append({"id":key,"train":row,"pose":canonical_pose,
                "physical_index":physical_index,"travel_index":i,"kind":formation_at(physical_index,count),
                "distance":distance,"route_slot":route_slot,
                "lamp":1.0 if i == 0 else -1.0 if i == count - 1 else 0.0})
            nearest = minf(nearest,distance)
        if not cars.is_empty():
            candidates.append({"id":id,"nearest":nearest,"cars":cars})
    candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        if (a.id == _passenger_id) != (b.id == _passenger_id):
            return a.id == _passenger_id
        var first := float(a.nearest)
        var second := float(b.nearest)
        if first > CLOSE_HULL_METERS and second > CLOSE_HULL_METERS:
            if a.id in _visible_consists: first -= 5.0
            if b.id in _visible_consists: second -= 5.0
        return String(a.id) < String(b.id) if is_equal_approx(first,second) else first < second)
    return candidates


func _detail_selection(visible: Array[Dictionary], pinned_key: String) -> Dictionary:
    var slots := {}
    var preferred: Array[Dictionary] = []
    if not _passenger_id.is_empty() and _detailed.has(pinned_key):
        slots[pinned_key] = true
    for car in visible:
        var key := String(car.id)
        var distance := float(car.distance)
        if key == pinned_key or distance <= CLOSE_HULL_METERS \
                or (distance <= CLOSE_PLATFORM_METERS and not car.detail_door.is_empty()):
            slots[key] = true
        elif distance <= DETAIL_METERS + (LOD_MARGIN if _detailed.has(key) else 0.0):
            preferred.append(car)
    preferred.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        var first := float(a.distance) - (3.0 if _detailed.has(a.id) else 0.0)
        var second := float(b.distance) - (3.0 if _detailed.has(b.id) else 0.0)
        return String(a.id) < String(b.id) if is_equal_approx(first,second) else first < second)
    # The normal budget applies outside arm's reach. No distant mesh can take
    # a real car away from a player inspecting the hull or approaching a door.
    for i in mini(preferred.size(),maxi(0,DETAIL_CARS - slots.size())):
        slots[preferred[i].id] = true
    return slots


func _saloon_selection(visible: Array[Dictionary], detail_slots: Dictionary, pinned_key: String) -> Dictionary:
    var lit := {}
    if not _passenger_id.is_empty() and detail_slots.has(pinned_key):
        lit[pinned_key] = true
    var candidates: Array[Dictionary] = []
    for car in visible:
        if car.id != pinned_key and detail_slots.has(car.id) and float(car.distance) < SALOON_VIEW_METERS:
            candidates.append(car)
    candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        return String(a.id) < String(b.id) if is_equal_approx(a.distance,b.distance) else a.distance < b.distance)
    for i in mini(candidates.size(),LIT_CARS-lit.size()):
        lit[candidates[i].id] = true
    return lit


func _platform_door(car: Dictionary, platform_center: Vector3, platform_id: String,
        door_side: Callable, door_slots: Callable) -> Dictionary:
    var row: Dictionary = car.train
    if platform_id.is_empty() or String(row.get("station_id","")) != platform_id \
            or not bool(row.get("dwell",false)) or bool(row.get("turnaround",false)) \
            or absf(float(row.get("speed",0.0))) >= .05 or float(row.get("departs_in",2.0)) <= .95:
        return {}
    var pose: Transform3D = car.pose
    var side := 0
    if door_side.is_valid():
        side = clampi(int(door_side.call(row,pose)),-1,1)
    elif platform_center.is_finite():
        side = int(signf(pose.basis.x.dot(platform_center-pose.origin)))
    if side == 0:
        return {}
    var slots: Array[float] = DetailCar.DOOR_BAYS
    if door_slots.is_valid():
        slots = []
        slots.assign(door_slots.call(row,pose,side))
    return {"side":side,"slots":slots} if not slots.is_empty() else {}


func reset_after_time_warp() -> void:
    _visible_consists.clear()
    _poses.clear()
    _door_cars.clear()
    _open_sides.clear()
    for state: Dictionary in _detailed.values():
        state.node.reset_motion()


func clear() -> void:
    _visible_consists.clear()
    for batch in _batches:
        batch.multimesh.visible_instance_count = 0
    for key in _detailed.keys():
        _release_detail(key)
    _previous_lod.clear()
    _poses.clear()
    _door_cars.clear()
    _open_sides.clear()
    set_meta("visible_trains", 0)
    set_meta("visible_cars", 0)
    set_meta("detailed_cars", 0)


func _update_detail(car: Dictionary, delta: float, lit: bool, sample_pose: Callable) -> void:
    var key := String(car.id)
    var row: Dictionary = car.train
    var index := int(car.physical_index)
    var kind := int(car.kind)
    var reversed := kind == Wagon.A_REVERSED
    var cab := kind != Wagon.B
    var state: Dictionary = _detailed.get(key,{})
    var promoted := state.is_empty()
    if promoted:
        var node := _borrow_detail(cab)
        node.show_car(index,reversed,int(car.route_slot),float(car.lamp))
        state = {"node": node, "cab": cab}
        _detailed[key] = state
    var detail: Node3D = state.node
    var pose: Transform3D = car.pose
    var door: Dictionary = car.detail_door
    var side := int(door.get("side",0))
    var open_delta := delta
    if promoted and side != 0:
        open_delta = maxf(delta,clampf(float(row.get("dwell_elapsed",0.0)),0.0,DetailCar.DOOR_SECONDS))
    detail.position_car(pose,float(car.lamp),side,side != 0,open_delta)
    var train_id := String(row.id)
    if sample_pose.is_valid():
        var offset := float(car.travel_index)*CAR_PITCH
        var forward_truck: Transform3D = sample_pose.call(train_id,offset-DetailCar.HALF_TRUCK_SPACING)
        var trailing_truck: Transform3D = sample_pose.call(train_id,offset+DetailCar.HALF_TRUCK_SPACING)
        detail.follow_track(forward_truck,trailing_truck,int(row.get("direction",1)))
    else:
        detail.reset_trucks()
    var preceding: Vector3 = _coupler_anchor(train_id,index-1,DetailCar.HALF_LINK_SPACING)
    var following: Vector3 = _coupler_anchor(train_id,index+1,-DetailCar.HALF_LINK_SPACING)
    detail.follow_couplers(preceding,following)
    detail.set_saloon_lit(lit)
    if side != 0 and detail.opening >= .9:
        if bool(row.get("boards",true)):
            _open_sides[key] = door
        _door_cars.append({"id":String(row.id),"route":String(row.route),"car_index":index,
            "pose":pose,"side":side,"slots":door.slots,"opening":detail.opening,
            "boards":bool(row.get("boards",true)),"exit_only":bool(row.get("exit_only",false))})


func _borrow_detail(cab: bool) -> Node3D:
    var pool: Array = _spares[cab]
    if not pool.is_empty():
        return pool.pop_back()
    if not is_instance_valid(_source):
        _source = SOURCE.instantiate()
    var detail := DetailCar.new()
    detail.name = "FullR62A"
    add_child(detail, true)
    detail.configure(_source.get_node("CarA" if cab else "CarB"), _detail_skin, _detail_glass)
    return detail


func _release_detail(key: String) -> void:
    var state: Dictionary = _detailed[key]
    var node: Node3D = state.node
    node.visible = false
    node.set_saloon_lit(false)
    _spares[bool(state.cab)].append(node)
    _detailed.erase(key)


func _key(id: String, car_index: int) -> String:
    return "%s/%d" % [id, car_index]


func _car_pose(row: Dictionary, index: int, sample_pose: Callable) -> Transform3D:
    var samples: Array = row.get("car_samples", [])
    if index < samples.size():
        var sample: Dictionary = samples[index]
        return Transform3D(sample["basis"], sample["position"])
    if sample_pose.is_valid():
        var sampled: Transform3D = sample_pose.call(String(row["id"]), float(index) * CAR_PITCH)
        return sampled
    var basis: Basis = row["basis"]
    var position: Vector3 = row["position"]
    return Transform3D(basis, position + basis.z * (float(index) * CAR_PITCH))


func _lod(distance: float, previous: int) -> int:
    if previous == 0 and distance <= NEAR_METERS + LOD_MARGIN:
        return 0
    if previous == 2 and distance >= MIDDLE_METERS - LOD_MARGIN:
        return 2
    if previous == 1 and distance >= NEAR_METERS - LOD_MARGIN and distance <= MIDDLE_METERS + LOD_MARGIN:
        return 1
    return 0 if distance < NEAR_METERS else 1 if distance < MIDDLE_METERS else 2


static func formation_at(index: int, count: int) -> int:
    if index % 5 == 4 or (index == count - 1 and index > 0):
        return Wagon.A_REVERSED
    return Wagon.A if index % 5 == 0 else Wagon.B


func _coupler_anchor(train_id: String,index: int,end: float) -> Vector3:
    var key := _key(train_id,index)
    if not _poses.has(key):
        return Vector3.INF
    var pose: Transform3D = _poses[key]
    return pose*Vector3(0,DetailCar.COUPLER_HEIGHT,end)


func _make_batches() -> void:
    _make_materials()
    var labels := ["NearRailcars","MiddleRailcars","FarRailcars"]
    for type in LOD_MESHES.size():
        for tier in LOD_TIERS:
            var railcar := LOD_MESHES[type][tier] as ArrayMesh
            railcar.surface_set_material(0,_steel)
            railcar.surface_set_material(1,_glass)
            var batch := MultiMesh.new()
            batch.transform_format = MultiMesh.TRANSFORM_3D
            batch.use_custom_data = true
            batch.mesh = railcar
            batch.instance_count = MAX_TRAINS*MAX_CARS
            batch.visible_instance_count = 0
            var node := MultiMeshInstance3D.new()
            node.name = labels[tier]+("A" if type == 0 else "B")
            node.multimesh = batch
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(node)
            _batches.append(node)


static func _make_materials() -> void:
    if _steel:
        return
    var assembly := SOURCE.instantiate()
    var reference := assembly.get_node("CarA/A_Body") as MeshInstance3D
    var atlas := reference.mesh.surface_get_material(0) as ShaderMaterial
    var shader := Shader.new()
    shader.code = SKIN_CODE
    _steel = ShaderMaterial.new()
    _steel.shader = shader
    for key in ["albedo_atlas", "erm_atlas"]:
        _steel.set_shader_parameter(key, atlas.get_shader_parameter(key))
    var badges := _make_route_atlas()
    _steel.set_shader_parameter("badges", badges)
    _detail_skin = atlas.duplicate() as ShaderMaterial
    _detail_skin.set_shader_parameter("route_badges", badges)
    _detail_skin.set_shader_parameter("use_platform_reflection", false)
    _detail_glass = ShaderMaterial.new()
    _detail_glass.shader = preload("res://materials/r62a_glass.gdshader")
    for material in [_detail_skin, _detail_glass]:
        material.set_shader_parameter("patina", preload("res://materials/patina.png"))
        material.set_shader_parameter("platform_view", preload("res://materials/platform_reflection.png"))
        # The two baked platform reflections belong only to the route 1 demo.
        var offstage := Transform3D(Basis.IDENTITY, Vector3(0, 0, 1000000))
        material.set_shader_parameter("south_from_world", offstage)
        material.set_shader_parameter("rector_from_world", offstage)
    assembly.free()
    _glass = StandardMaterial3D.new()
    _glass.albedo_color = Color("#25363c")
    _glass.metallic = .31
    _glass.roughness = .19
    _glass.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _route_slot(route: String) -> int:
    var key := route.to_upper()
    if key == "SI": return ROUTES.length()+EXPRESS_ROUTES.size()
    var express := EXPRESS_ROUTES.find(key)
    if express >= 0:
        return ROUTES.length() + express
    if key in ["FS", "GS", "H"]:
        key = "S"
    return maxi(0, ROUTES.find(key))


static func _make_route_atlas() -> ImageTexture:
    var tile := 64
    var image := Image.create_empty(8 * tile, 4 * tile, false, Image.FORMAT_RGBA8)
    for i in ROUTES.length() + EXPRESS_ROUTES.size() + 1:
        var is_sir := i == ROUTES.length()+EXPRESS_ROUTES.size()
        var is_express := i >= ROUTES.length() and not is_sir
        var route := "S" if is_sir else String(EXPRESS_ROUTES[i - ROUTES.length()]).left(1) if is_express else ROUTES.substr(i, 1)
        var base := Color("#1a5689") if is_sir else Color(ROUTE_COLORS[ROUTES.find(route)])
        var spacing := 4.0 if is_sir else 5.0 if is_express else 6.0
        var text_color := Color("#16191b") if route in ["L", "N", "Q", "R", "W"] else Color("#fcfcfa")
        var glyph: Array = GLYPHS[route]
        var origin := Vector2i((i % 8) * tile, (i / 8) * tile)
        for y in tile:
            for x in tile:
                var xy := Vector2(x + .5, y + .5) - Vector2(32.0, 32.0)
                var stamp := base
                var column := floori((x - 32.0) / spacing + 2.5)
                var line := floori((y - 32.0) / spacing + 3.5)
                if column >= 0 and column < 5 and line >= 0 and line < 7:
                    if int(glyph[line]) & (1 << (4 - column)):
                        stamp = text_color
                if is_sir and line >= 0 and line < 7:
                    var sir_column := floori((x-32.0)/spacing+5.5)
                    var letter_i := [31,4,4,4,4,4,31]
                    var inked := false
                    if sir_column in range(0,5): inked = bool(int(glyph[line]) & (1 << (4-sir_column)))
                    elif sir_column in range(6,11): inked = bool(int(letter_i[line]) & (1 << (10-sir_column)))
                    stamp = text_color if inked else base
                var distance := absf(xy.x) + absf(xy.y) if is_express else xy.length()
                stamp.a = 1.0 - smoothstep(29.0, 30.8, distance)
                image.set_pixelv(origin + Vector2i(x, y), stamp)
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)
