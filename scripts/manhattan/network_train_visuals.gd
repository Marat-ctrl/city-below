extends Node3D

const SOURCE := preload("res://assets/trains/r62a.glb")
const DetailCar := preload("res://scripts/manhattan/network_detail_car.gd")
const AuthoredCar := preload("res://scripts/manhattan/network_authored_car.gd")
const AuthoredLOD := preload("res://scripts/manhattan/network_authored_lod.gd")
const Stock := preload("res://scripts/manhattan/network_stock_profile.gd")
const PassengerRide := preload("res://scripts/manhattan/passenger_ride.gd")
const AUTHORED_DETAIL_METERS := 26.0
const AUTHORED_DETAIL_TARGET := 4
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
const MAX_CARS := 11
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
var _spares: Dictionary = {}
var _stock_scenes: Dictionary = {}
var _authored_batches: Dictionary = {}
var _display_provider: Callable
var _bogie_sampler: Callable
var _door_cars: Array[Dictionary] = []
var _open_sides: Dictionary = {}
var _visible_consists: Array[String] = []
var _poses: Dictionary = {}
var _pose_profiles: Dictionary = {}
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


func set_authored_display(provider: Callable) -> void:
    # The provider returns a stable key plus overrides by native material name.
    _display_provider = provider


func set_bogie_sampler(sample: Callable) -> void:
    _bogie_sampler = sample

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
        var profile: Dictionary = _pose_profiles.get(key,{})
        var reach := float(profile.get("half_length",DetailCar.BODY_HALF_LENGTH))+2.6
        if pose.origin.distance_squared_to(from) > reach*reach:
            continue
        var inverse := pose.affine_inverse()
        var doorway: Dictionary = _open_sides.get(key,{}) if allow_open_doors else {}
        var slots: Array[float] = []
        if not doorway.is_empty(): slots = doorway.slots
        var model_id := String(profile.get("id",Stock.LEGACY))
        if PassengerRide.hull_blocks_step(inverse*from,inverse*to,radius,int(doorway.get("side",0)),slots,model_id):
            return true
    return false


func update_trains(rows: Array, viewer: Vector3, sample_pose: Callable = Callable(),
        platform_center := Vector3.INF, platform_id := "", door_side: Callable = Callable(), delta := -1.0,
        door_slots: Callable = Callable(), visual_side: Callable = Callable()) -> void:
    if _batches.is_empty():
        return
    var pinned_key := _key(_passenger_id,_passenger_car)
    var candidates := _nearby_consists(rows,viewer,sample_pose,pinned_key)
    var visible: Array[Dictionary] = []
    var visible_consists: Array[String] = []
    _poses.clear()
    _pose_profiles.clear()
    _door_cars.clear()
    _open_sides.clear()
    for candidate in candidates:
        if visible_consists.size() == MAX_TRAINS:
            break
        for car: Dictionary in candidate.cars:
            var key := String(car.id)
            _poses[key] = car.pose
            _pose_profiles[key] = car.profile
            car.detail_door = _platform_door(car,platform_center,platform_id,door_side,door_slots,visual_side) \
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
        var authored := String(car.model_id) != Stock.LEGACY
        if authored:
            tier = maxi(1,tier)
        if tier == 0 and tier_totals[0] >= NEAR_CAR_BUDGET:
            tier = 1
        if tier == 1 and tier_totals[1] >= MIDDLE_CAR_BUDGET:
            tier = 2
        var batch_index := _authored_batch(car,tier) if authored else tier + (LOD_TIERS if kind == Wagon.B else 0)
        if batch_index < 0: continue
        if used.size() < _batches.size():
            used.resize(_batches.size())
            bounds.resize(_batches.size())
        var batch := _batches[batch_index].multimesh
        var slot := used[batch_index]
        var local_pose := inverse*pose
        var length := 0.7+float(car.profile.half_length)
        var box := AABB(local_pose.origin-Vector3(length,1.0,length),Vector3(2.0*length,5.6,2.0*length))
        bounds[batch_index] = box if slot == 0 else bounds[batch_index].merge(box)
        batch.set_instance_transform(slot,local_pose)
        if not authored:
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
    for row: Dictionary in rows:
        var id := String(row.id)
        var model_id := String(row.get("model_id",Stock.LEGACY))
        var profile := Stock.get_profile(model_id)
        if profile.is_empty(): continue
        var count := clampi(int(row.get("cars",4)),1,MAX_CARS)
        var limit := DRAW_METERS + float(profile.car_pitch) * count
        var head: Vector3 = row.position
        if id != _passenger_id and head.distance_squared_to(viewer) >= limit * limit:
            continue
        var display: Dictionary = _display_provider.call(row) \
            if model_id != Stock.LEGACY and _display_provider.is_valid() else {}
        var route_slot := _route_slot(String(row.route))
        var direction := int(row.get("direction",1))
        var nearest := INF
        var cars: Array[Dictionary] = []
        for i in count:
            var travel_pose := _car_pose(row,i,sample_pose,float(profile.car_pitch))
            var distance := _distance_to_surface(viewer,travel_pose,profile)
            var samples: Array = row.get("car_samples",[])
            var sample: Dictionary = samples[i] if i < samples.size() else {}
            var physical_index := int(sample.get("car_index",count-1-i if direction < 0 else i))
            var key := _key(id,physical_index)
            if distance > DRAW_METERS and key != pinned_key:
                continue
            var canonical_pose := travel_pose
            if direction < 0:
                canonical_pose.basis = canonical_pose.basis.rotated(canonical_pose.basis.y.normalized(),PI)
            var kind := formation_at(physical_index,count)
            var role := "B" if kind == Wagon.B else "A"
            if model_id != Stock.LEGACY:
                role = String(sample.get("car_kind",Stock.car_kind(model_id,physical_index)))
                var reversed := bool(sample.get("cab_reversed",Stock.cab_reversed(model_id,physical_index)))
                kind = Wagon.B if role != "A" else Wagon.A_REVERSED if reversed else Wagon.A
            cars.append({"id":key,"train":row,"pose":canonical_pose,
                "physical_index":physical_index,"travel_index":i,"kind":kind,"role":role,
                "distance":distance,"route_slot":route_slot,"model_id":model_id,"profile":profile,
                "display":display,"serial":int(sample.get("serial",0)),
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
        else:
            var reach := DETAIL_METERS if car.model_id == Stock.LEGACY else AUTHORED_DETAIL_METERS
            if distance <= reach + (LOD_MARGIN if _detailed.has(key) else 0.0):
                preferred.append(car)
    preferred.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        var first := float(a.distance) - (3.0 if _detailed.has(a.id) else 0.0)
        var second := float(b.distance) - (3.0 if _detailed.has(b.id) else 0.0)
        return String(a.id) < String(b.id) if is_equal_approx(first,second) else first < second)
    # The normal budget applies outside arm's reach. No distant mesh can take
    # a real car away from a player inspecting the hull or approaching a door.
    var authored_count := 0
    for car: Dictionary in visible:
        if slots.has(car.id) and car.model_id != Stock.LEGACY:
            authored_count += 1
    for car: Dictionary in preferred:
        if slots.size() >= DETAIL_CARS: break
        if car.model_id != Stock.LEGACY:
            if authored_count >= AUTHORED_DETAIL_TARGET: continue
            authored_count += 1
        slots[car.id] = true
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
        door_side: Callable, door_slots: Callable, visual_side: Callable) -> Dictionary:
    var row: Dictionary = car.train
    var station := String(row.get("station_id",""))
    if station.is_empty() or not bool(row.get("dwell",false)) or bool(row.get("turnaround",false)) \
            or absf(float(row.get("speed",0.0))) >= .05 or float(row.get("departs_in",2.0)) <= .95:
        return {}
    var interactive := station == platform_id
    var pose: Transform3D = car.pose
    var side := 0
    if interactive and door_side.is_valid():
        var args := [row,pose]
        if door_side.get_argument_count() >= 3: args.append(car.physical_index)
        side = clampi(int(door_side.callv(args)),-1,1)
    elif interactive and platform_center.is_finite():
        side = int(signf(pose.basis.x.dot(platform_center-pose.origin)))
    var interactive_side := side
    if side == 0 and visual_side.is_valid():
        side = clampi(int(visual_side.call(row,pose)),-1,1)
    if side == 0:
        return {}
    var type := String(car.role)
    var visible_slots: Array[float] = Stock.door_slots(car.model_id,type,int(car.kind) == Wagon.A_REVERSED,side)
    var safe_slots: Array[float] = []
    if interactive and (interactive_side == side or door_slots.is_valid()):
        if door_slots.is_valid():
            var args := [row,pose,side]
            if door_slots.get_argument_count() >= 4: args.append(car.physical_index)
            safe_slots.assign(door_slots.callv(args))
        else:
            safe_slots = visible_slots.duplicate()
    if visible_slots.is_empty():
        return {}
    # Some callers only provide the strict boarding gate (existing fixtures and
    # walkthroughs). A visual provider is the opt-in to show the full door cycle.
    if not visual_side.is_valid():
        if safe_slots.is_empty(): return {}
        visible_slots = safe_slots
    return {"side":side,"slots":safe_slots,"visible_slots":visible_slots}


func reset_after_time_warp() -> void:
    _visible_consists.clear()
    _poses.clear()
    _pose_profiles.clear()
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
    _pose_profiles.clear()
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
    var role := String(car.role)
    var stock := String(car.model_id)
    var is_authored := stock != Stock.LEGACY
    var state: Dictionary = _detailed.get(key,{})
    if not state.is_empty() and (state.stock != stock or state.role != role):
        _release_detail(key)
        state = {}
    var promoted := state.is_empty()
    if promoted:
        var node := _borrow_detail(car.profile,role)
        if node == null: return
        if is_authored:
            node.prepare(int(car.serial),reversed)
        else:
            node.show_car(index,reversed,int(car.route_slot),float(car.lamp))
        state = {"node":node,"role":role,"stock":stock}
        _detailed[key] = state
    var detail: Node3D = state.node
    var pose: Transform3D = car.pose
    var door: Dictionary = car.detail_door
    var side := int(door.get("side",0))
    var open_delta := delta
    if promoted and side != 0:
        open_delta = maxf(delta,clampf(float(row.get("dwell_elapsed",0.0)),0.0,DetailCar.DOOR_SECONDS))
    if is_authored:
        var display: Dictionary = car.display
        var display_key := String(display.get("key",""))
        if not state.has("display_key") or String(state.display_key) != display_key:
            detail.set_display_materials(display.get("materials",{}))
            state["display_key"] = display_key
        detail.position_car(pose,float(car.lamp),side,side != 0,open_delta,door.get("visible_slots",[]))
    else:
        detail.position_car(pose,float(car.lamp),side,side != 0,open_delta)
    var train_id := String(row.id)
    var size: Dictionary = car.profile
    var running_gear := _bogie_sampler if is_authored else sample_pose
    if bool(row.get("holds_running_gear",false)):
        var trucks := held_truck_poses(row,int(car.travel_index))
        if trucks.size() == 2:
            detail.follow_track(trucks[0],trucks[1],int(row.get("direction",1)))
        else:
            detail.reset_trucks()
    elif running_gear.is_valid():
        var offset := float(car.travel_index)*float(size.car_pitch)
        var span := DetailCar.HALF_TRUCK_SPACING if not is_authored else float(size.half_truck_span)
        var forward_truck: Transform3D = running_gear.call(train_id,offset-span)
        var trailing_truck: Transform3D = running_gear.call(train_id,offset+span)
        detail.follow_track(forward_truck,trailing_truck,int(row.get("direction",1)))
    else:
        detail.reset_trucks()
    if not is_authored:
        var preceding := _coupler_anchor(train_id,index-1,DetailCar.HALF_LINK_SPACING)
        var following := _coupler_anchor(train_id,index+1,-DetailCar.HALF_LINK_SPACING)
        detail.follow_couplers(preceding,following)
    detail.set_saloon_lit(lit)
    if side != 0 and detail.opening >= .9 and not door.get("slots",[]).is_empty():
        if bool(row.get("boards",true)):
            _open_sides[key] = door
        _door_cars.append({"id":String(row.id),"route":String(row.route),"car_index":index,
            "model_id":stock,"car_kind":role,"cab_reversed":reversed,
            "pose":pose,"side":side,"slots":door.slots,"opening":detail.opening,
            "boards":bool(row.get("boards",true)),"exit_only":bool(row.get("exit_only",false))})


static func held_truck_poses(row: Dictionary, travel_index: int) -> Array[Transform3D]:
    var no_poses: Array[Transform3D] = []
    if not bool(row.get("holds_running_gear",false)): return no_poses
    var samples: Array = row.get("car_samples",[])
    if travel_index < 0 or travel_index >= samples.size(): return no_poses
    var sample: Dictionary = samples[travel_index]
    var invalid := Transform3D(Basis.IDENTITY,Vector3.INF)
    var front: Transform3D = sample.get("held_front_truck",invalid)
    var rear: Transform3D = sample.get("held_rear_truck",invalid)
    if not front.is_finite() or not rear.is_finite(): return no_poses
    return [front,rear]


func _borrow_detail(profile: Dictionary, role: String) -> Node3D:
    var cab := role == "A"
    var model_id := String(profile.id)
    var pool: Array = _spares.get(_pool_key(model_id,role),[])
    if not pool.is_empty():
        return pool.pop_back()
    if model_id != Stock.LEGACY:
        var source := _stock_scene(profile,role)
        if source == null: return null
        var authored := AuthoredCar.new()
        add_child(authored,true)
        authored.configure(source,profile,cab)
        return authored
    if not is_instance_valid(_source):
        _source = SOURCE.instantiate()
    var detail := DetailCar.new()
    detail.name = "FullR62A"
    add_child(detail,true)
    detail.configure(_source.get_node("CarA" if cab else "CarB"),_detail_skin,_detail_glass)
    return detail


func _release_detail(key: String) -> void:
    var state: Dictionary = _detailed[key]
    var node: Node3D = state.node
    node.visible = false
    node.set_saloon_lit(false)
    var bucket := _pool_key(state.stock,state.role)
    if not _spares.has(bucket): _spares[bucket] = []
    _spares[bucket].append(node)
    _detailed.erase(key)


func _pool_key(stock: String, role: String) -> String:
    return stock+role


func _stock_scene(profile: Dictionary, role: String, suffix := "") -> PackedScene:
    var stem := "-cab" if role == "A" else "-c-car" if role == "C" else "-intermediate"
    var path: String = profile.asset_prefix + stem + suffix + ".glb"
    if not _stock_scenes.has(path):
        _stock_scenes[path] = load(path) if ResourceLoader.exists(path) else null
    return _stock_scenes[path]


func _authored_batch(car: Dictionary, tier: int) -> int:
    var display: Dictionary = car.display
    var role := String(car.role)
    var key := "%s/%d/%s" % [_pool_key(car.model_id,role),tier,String(display.get("key",""))]
    if _authored_batches.has(key): return int(_authored_batches[key])
    var scene := _stock_scene(car.profile,role,"-mid" if tier == 1 else "-lod")
    if scene == null: return -1
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = AuthoredLOD.bake(scene,display.get("materials",{}),tier == 1)
    batch.instance_count = MAX_TRAINS*MAX_CARS
    batch.visible_instance_count = 0
    var node := MultiMeshInstance3D.new()
    node.name = "Stock"+_pool_key(car.model_id,role)+("Mid" if tier == 1 else "Far")
    node.set_meta("model_id",car.model_id)
    node.multimesh = batch
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node,true)
    var index := _batches.size()
    _batches.append(node)
    _authored_batches[key] = index
    return index


static func _distance_to_surface(point: Vector3, pose: Transform3D, profile: Dictionary) -> float:
    var local := pose.affine_inverse() * point
    var bounds := Vector3(profile.half_width,0.5*float(profile.car_height),profile.half_length)
    return ((local-Vector3.UP*bounds.y).abs()-bounds).max(Vector3.ZERO).length()


func _key(id: String, car_index: int) -> String:
    return "%s/%d" % [id, car_index]


func _car_pose(row: Dictionary, index: int, sample_pose: Callable, pitch := CAR_PITCH) -> Transform3D:
    var samples: Array = row.get("car_samples", [])
    if index < samples.size():
        var sample: Dictionary = samples[index]
        return Transform3D(sample["basis"], sample["position"])
    if sample_pose.is_valid():
        var sampled: Transform3D = sample_pose.call(String(row["id"]), float(index) * pitch)
        return sampled
    var basis: Basis = row["basis"]
    var position: Vector3 = row["position"]
    return Transform3D(basis, position + basis.z * (float(index) * pitch))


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
