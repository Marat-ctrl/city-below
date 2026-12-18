extends Node3D

const SOURCE := preload("res://assets/trains/r62a.glb")
const LOD_MESHES := [
    preload("res://assets/trains/network_r62a_near.res"),
    preload("res://assets/trains/network_r62a_middle.res"),
    preload("res://assets/trains/network_r62a_far.res"),
]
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

void vertex() {
    route_slot = INSTANCE_CUSTOM.x;
    cab_end = INSTANCE_CUSTOM.y;
    vec2 px = UV * 2048.0;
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
    ALBEDO = paint * mix(0.17, 1.0, lamp);
    METALLIC = erm.b * 0.78;
    ROUGHNESS = max(0.26, erm.g);
    EMISSION = glow;
}
"""

static var _steel: ShaderMaterial
static var _glass: StandardMaterial3D
var _batches: Array[MultiMeshInstance3D] = []
var _previous_lod: Dictionary = {}


func _ready() -> void:
    _make_batches()
    clear()


func update_trains(rows: Array, viewer: Vector3, sample_pose: Callable = Callable()) -> void:
    if _batches.is_empty():
        return
    var candidates: Array[Dictionary] = []
    var limit := DRAW_METERS + CAR_PITCH * MAX_CARS
    for row: Dictionary in rows:
        var position: Vector3 = row["position"]
        if position.distance_squared_to(viewer) < limit * limit:
            candidates.append(row)
    candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        var pa: Vector3 = a["position"]
        var pb: Vector3 = b["position"]
        var first := pa.distance_squared_to(viewer)
        var second := pb.distance_squared_to(viewer)
        return String(a["id"]) < String(b["id"]) if is_equal_approx(first, second) else first < second)
    var used := [0, 0, 0]
    var bounds: Array[AABB] = [AABB(), AABB(), AABB()]
    var kept := {}
    var trains := 0
    var inverse := global_transform.affine_inverse()
    for row in candidates:
        if trains == MAX_TRAINS:
            break
        var id := String(row["id"])
        var count := clampi(int(row.get("cars", 4)), 1, MAX_CARS)
        var route_slot := _route_slot(String(row["route"]))
        var any_car := false
        for i in count:
            var pose := _car_pose(row, i, sample_pose)
            var distance := viewer.distance_to(pose.origin)
            if distance > DRAW_METERS:
                continue
            var end := 1.0 if i == 0 else -1.0 if i == count - 1 else 0.0
            if i > 0 and i == count - 1:
                pose.basis = pose.basis.rotated(pose.basis.y.normalized(), PI)
            var key := "%s/%d" % [id, i]
            var tier := _lod(distance, int(_previous_lod.get(key, -1)))
            if tier == 0 and used[0] >= NEAR_CAR_BUDGET:
                tier = 1
            if tier == 1 and used[1] >= MIDDLE_CAR_BUDGET:
                tier = 2
            var batch := _batches[tier].multimesh
            var slot: int = used[tier]
            var local_pose := inverse * pose
            var box := AABB(local_pose.origin - Vector3(8.2, 1.0, 8.2), Vector3(16.4, 5.6, 16.4))
            bounds[tier] = box if slot == 0 else bounds[tier].merge(box)
            batch.set_instance_transform(slot, local_pose)
            batch.set_instance_custom_data(slot, Color(float(route_slot), end, float(posmod(id.hash()+i, 10)), 1))
            used[tier] += 1
            kept[key] = tier
            any_car = true
        if any_car:
            trains += 1
    _previous_lod = kept
    for i in _batches.size():
        _batches[i].multimesh.custom_aabb = bounds[i]
        _batches[i].multimesh.visible_instance_count = used[i]
    set_meta("visible_trains", trains)
    set_meta("visible_cars", used[0] + used[1] + used[2])


func clear() -> void:
    for batch in _batches:
        batch.multimesh.visible_instance_count = 0
    _previous_lod.clear()
    set_meta("visible_trains", 0)
    set_meta("visible_cars", 0)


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


func _make_batches() -> void:
    _make_materials()
    var labels := ["NearRailcars", "MiddleRailcars", "FarRailcars"]
    for i in LOD_MESHES.size():
        var railcar := LOD_MESHES[i] as ArrayMesh
        railcar.surface_set_material(0, _steel)
        railcar.surface_set_material(1, _glass)
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_custom_data = true
        batch.mesh = railcar
        batch.instance_count = MAX_TRAINS * MAX_CARS
        batch.visible_instance_count = 0
        var node := MultiMeshInstance3D.new()
        node.name = labels[i]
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
    _steel.set_shader_parameter("badges", _make_route_atlas())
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
