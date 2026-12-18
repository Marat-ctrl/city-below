extends Node3D

const PLATFORM_Y := 1.0922
const EDGE_GAP := 1.43
const PLATFORM_WIDTH := 3.25
const THROUGH_DEFAULT := 1.905
const LEGACY_TRIMS := [
    Color("#56706b"), Color("#466d73"), Color("#844e42"), Color("#758354"),
    Color("#686d83"), Color("#7d5c4b"), Color("#5b7660"), Color("#9a704d"),
]
const TILE_SHADER := """
shader_type spatial;
varying vec3 metric;
varying vec4 tint;
void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}
void fragment() {
    vec2 p = vec2(metric.x + metric.z, metric.y) / vec2(0.1524);
    vec2 joint = abs(fract(p + 0.5) - 0.5);
    float pixel = max(fwidth(p.x), fwidth(p.y));
    float grout = smoothstep(0.009, 0.030 + min(pixel * 0.43, 0.08), min(joint.x, joint.y));
    float tone = fract(sin(dot(floor(p + 0.5), vec2(72.217, 29.45))) * 43758.5453);
    float resolved = 1.0 - smoothstep(0.16, 0.72, pixel);
    ALBEDO = tint.rgb * mix(0.941, mix(0.50, 0.93 + tone * 0.10, grout), resolved);
    ROUGHNESS = 0.42;
}
"""
const FLOOR_SHADER := """
shader_type spatial;
varying vec3 metric;
varying vec4 tint;
void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}
void fragment() {
    vec2 p = metric.xz / vec2(0.4572, 0.6096);
    p.y += mod(floor(p.x), 2.0) * 0.5;
    vec2 joint = abs(fract(p + 0.5) - 0.5);
    float pixel = max(fwidth(p.x), fwidth(p.y));
    float seam = smoothstep(0.007, 0.023 + min(pixel * 0.46, 0.09), min(joint.x, joint.y));
    float tone = fract(sin(dot(floor(p + 0.5), vec2(33.19, 41.34))) * 6373.21);
    float resolved = 1.0 - smoothstep(0.18, 0.78, pixel);
    ALBEDO = tint.rgb * mix(0.933, mix(0.57, 0.88 + tone * 0.17, seam), resolved);
    ROUGHNESS = 0.83;
}
"""

static var _meshes: Dictionary = {}
var _geometry: Node3D
var _body: StaticBody3D
var _batches: Dictionary = {}
var _offset := THROUGH_DEFAULT
var _length := 160.0
var _name := ""
var _form := "side"
var _style := "cut_cover"
var _walls := 0.0
var _accent := Color("#586e65")
var _panels := Color("#e4dccb")
var _stone := Color("#877e70")
var _steel := Color("#344644")
var _concrete := Color("#6f6d64")
var _lanes: Array[Vector2] = []
var _lamp_origins := PackedVector3Array()


func build(station: Dictionary, profile: Dictionary) -> void:
    if is_instance_valid(_geometry):
        remove_child(_geometry)
        _geometry.queue_free()
    _geometry = Node3D.new()
    _geometry.name = "UndergroundKit"
    add_child(_geometry)
    _body = StaticBody3D.new()
    _body.name = "PublicAreaCollision"
    _geometry.add_child(_body)
    _batches.clear()
    _lanes.clear()
    _lamp_origins.clear()

    _name = str(station.get("name", "Unknown station"))
    _form = str(profile.get("form", "side")).to_lower()
    if _form not in ["side", "island", "dual", "mixed"]:
        _form = "side"
    var default_offset := 3.65 if _form in ["island", "mixed"] else THROUGH_DEFAULT
    _offset = maxf(THROUGH_DEFAULT, float(station.get("offset", default_offset)))
    _length = clampf(float(station.get("platform_m", profile.get("platform_m", 160.0))), 145.0, 187.0)
    var station_id := str(station.get("id", "0"))
    _choose_finish(profile, station_id)
    _plan_platforms()
    var count := clampi(int(profile.get("tracks", 2)), 2, 4)
    var scenery := _scenery_axes(count)
    for rail_x in scenery:
        _scenic_track(rail_x)
    _walls = _offset + EDGE_GAP + PLATFORM_WIDTH + .24
    if _form == "island":
        _walls = _offset + EDGE_GAP + 1.12
    for rail_x in scenery:
        _walls = maxf(_walls, absf(rail_x) + 1.83)
    _ceilings()
    for hand in [-1, 1]:
        _wall(hand)
    for i in _lanes.size():
        _platform(_lanes[i], i)
    _finish_batches()
    set_meta("station_id", station_id)
    set_meta("platform_form", _form)
    set_meta("platform_length_m", _length)
    set_meta("scenic_track_count", scenery.size())
    set_meta("construction", _style)


func lamp_origins() -> PackedVector3Array:
    return _lamp_origins


func walk_spawn(side: int = 1) -> Vector3:
    var hand := -1 if side < 0 else 1
    var outer := _offset + EDGE_GAP + PLATFORM_WIDTH * .5
    if _form in ["island", "mixed"] and _offset - EDGE_GAP >= 1.15:
        return Vector3(hand * minf(1.12, (_offset - EDGE_GAP) * .55), PLATFORM_Y + .024, 0)
    return Vector3(hand * outer, PLATFORM_Y + .024, 0)


func _choose_finish(profile: Dictionary, station_id: String) -> void:
    var hint := str(profile.get("finish", profile.get("style", ""))).to_lower()
    var district := _name.to_lower()
    _style = "cut_cover"
    if hint in ["modern", "contemporary", "rebuilt"] or district.begins_with("wtc"):
        _style = "modern"
    elif hint in ["deep", "vault", "vaulted"] or station_id in ["112", "111"] or district.begins_with("168 st") or district.begins_with("181 st"):
        _style = "vault"
    elif station_id == "110" or district.begins_with("191 st"):
        _style = "deep"
    var index := posmod(station_id.to_int() if station_id.is_valid_int() else _name.hash(), LEGACY_TRIMS.size())
    var tint: Variant = profile.get("color", profile.get("colour", profile.get("accent", LEGACY_TRIMS[index])))
    _accent = tint if tint is Color else Color.from_string(str(tint), LEGACY_TRIMS[index])
    _panels = Color("#e4dccb")
    _stone = Color("#877e70")
    _steel = _accent.darkened(.44)
    _concrete = Color("#746e61")
    if _style == "modern":
        _panels = Color("#e8e6df")
        _stone = Color("#827d77")
        _steel = Color("#72787a")
        _concrete = Color("#666972")
    elif _style in ["deep", "vault"]:
        _panels = Color("#dfd4be")
        _stone = Color("#928674")
        _concrete = Color("#9a8a74")


func _plan_platforms() -> void:
    var edge := _offset + EDGE_GAP
    var island := _offset - EDGE_GAP
    if _form in ["island", "mixed"] and island >= 1.15:
        _lanes.append(Vector2(-island, island))
        if _form == "mixed":
            _lanes.append(Vector2(-edge - PLATFORM_WIDTH, -edge))
    else:
        _lanes.append(Vector2(-edge - PLATFORM_WIDTH, -edge))
        _lanes.append(Vector2(edge, edge + PLATFORM_WIDTH))


func _scenery_axes(track_count: int) -> Array[float]:
    var result: Array[float] = []
    if track_count <= 2:
        return result
    var flank := _offset + EDGE_GAP + PLATFORM_WIDTH + EDGE_GAP
    if _form == "dual":
        result.append(flank)
        if track_count == 4:
            result.append(-flank)
    elif _form == "island" or _form == "mixed":
        if track_count == 4 or _form == "mixed":
            result.append(flank)
        if track_count == 4:
            result.append(-flank)
    elif _offset >= 3.60:
        if track_count == 3:
            result.append(0.0)
        else:
            result.append_array([-0.95, 0.95])
    return result


func _scenic_track(x: float) -> void:
    # Unpowered scenery is not part of the driving alignment or collision.
    var span := _length + 2.0
    _box("work", Vector3(x, -.33, 0), Vector3(2.62, .15, span), Color("#403e3a"))
    for side in [-1, 1]:
        _box("metal", Vector3(x + side * .7175, -.082, 0), Vector3(.068, .164, span), Color("#777471"))
        _box("work", Vector3(x + side * .7175, -.183, 0), Vector3(.112, .050, span), Color("#494542"))
    for i in range(-floori(_length / 1.22), floori(_length / 1.22) + 1):
        _box("work", Vector3(x, -.222, i * .61), Vector3(2.51, .056, .18), Color("#625e55"))


func _ceilings() -> void:
    var depth := _length + 2.5
    if _style == "vault":
        var points: Array[Vector2] = []
        for i in 15:
            var x := lerpf(-_walls, _walls, i / 14.0)
            points.append(Vector2(x, 3.99 + 3.02 * sqrt(maxf(0, 1.0 - pow(x / _walls, 2)))))
        for i in points.size() - 1:
            var inner := points[i].lerp(points[i + 1], .5)
            var cross := points[i + 1] - points[i]
            _box("work", Vector3(inner.x, inner.y, 0), Vector3(cross.length() + .028, .25, depth),
                _concrete.lightened(.25), cross.angle())
            for rib in range(-floori(_length / 18.288), floori(_length / 18.288) + 1):
                _box("work", Vector3(inner.x, inner.y - .133, rib * 9.144),
                    Vector3(cross.length() + .04, .073, .16), _concrete.darkened(.33), cross.angle())
        return

    var y := 4.46 if _style == "modern" else 4.10 if _style == "deep" else 3.98
    _box("work", Vector3(0, y + .131, 0), Vector3(_walls * 2.06, .26, depth), _concrete)
    if _style != "modern":
        for j in range(-floori(_length / 9.754), floori(_length / 9.754) + 1):
            var z := j * 4.877
            _box("steel", Vector3(0, y - .09, z), Vector3(_walls * 2.0, .184, .172), _steel)
            _box("steel", Vector3(0, y - .195, z), Vector3(_walls * 2.0, .025, .29), _steel.lightened(.13))
            if j % 3 == 1 and _form == "side" and _offset < 2.20:
                _column(0, z, -.37, y - .18, true)


func _wall(hand: int) -> void:
    var x := _walls * hand
    var modern := _style == "modern"
    var wall_top := 4.45 if modern else 4.03
    var tall := wall_top - PLATFORM_Y
    var depth := _length + 2.0
    _box("work", Vector3(x + hand * .068, (wall_top - .16) / 2, 0),
        Vector3(.23, wall_top + .16, depth), _stone.darkened(.28), 0.0, true)
    _box("ceramic", Vector3(x - hand * .057, PLATFORM_Y + tall / 2, 0),
        Vector3(.022, tall, depth), _panels)
    _box("work", Vector3(x - hand * .076, PLATFORM_Y + .121, 0),
        Vector3(.028, .237, depth), _stone.darkened(.35))
    var band := wall_top - .56
    _box("work", Vector3(x - hand * .075, band, 0), Vector3(.033, .10 if modern else .237, depth),
        _accent.lightened(.38) if modern else _accent)
    if not modern:
        for y in [band - .135, band + .135]:
            _box("work", Vector3(x - hand * .086, y, 0), Vector3(.032, .029, depth), Color("#b29a71"))
        for i in range(-floori(_length / 8.13), floori(_length / 8.13) + 1):
            var z := i * 4.065
            _box("work", Vector3(x - hand * .101, band, z), Vector3(.035, .142, .221), _accent.darkened(.26))
            for dy in [-1, 0, 1]:
                var w := .105 if dy == 0 else .055
                _box("work", Vector3(x - hand * .122, band + dy * .036, z),
                    Vector3(.021, .030, w), Color("#dac990"))
    for z in [-_length * .34, _length * .025, _length * .37]:
        _nameboard(x - hand * .117, 2.37 if modern else 2.63, z, -hand, modern)
    for z in [-_length * .25, _length * .25]:
        _box("metal", Vector3(x - hand * .096, PLATFORM_Y + 1.26, z),
            Vector3(.048, 1.041, .702), Color("#89867a"))
        _box("work", Vector3(x - hand * .126, PLATFORM_Y + 1.26, z),
            Vector3(.018, .935, .603), Color("#303d41"))
        for i in 4:
            _box("work", Vector3(x - hand * .139, PLATFORM_Y + 1.59 - i * .072, z),
                Vector3(.012, .014, .47 - i * .035), Color("#a6afa8"))


func _platform(lane: Vector2, index: int) -> void:
    var left := lane.x
    var right := lane.y
    var width := right - left
    var x := (left + right) / 2
    var central := left < 0 and right > 0
    var modern := _style == "modern"
    var platform_color := _stone.lightened(.19 if modern else .11)
    _box("work", Vector3(x, PLATFORM_Y - .309, 0), Vector3(width, .618, _length), _stone.darkened(.22), 0.0, true)
    _box("paving", Vector3(x, PLATFORM_Y - .012, 0), Vector3(width - .018, .026, _length - .025), platform_color)
    var has_outer_rail := _form == "dual"
    var edges: Array[float] = []
    if central or has_outer_rail:
        edges.append_array([left, right])
    else:
        edges.append(left if x > 0 else right)
    for edge in edges:
        var toward := signf(x - edge)
        _box("work", Vector3(edge + toward * .296, PLATFORM_Y + .004, 0),
            Vector3(.584, .014, _length - .016), Color("#d6aa27"))
        _box("work", Vector3(edge + toward * .056, PLATFORM_Y + .010, 0),
            Vector3(.084, .008, _length - .010), Color("#eac142"))
        _box("work", Vector3(edge - toward * .008, PLATFORM_Y - .186, 0),
            Vector3(.028, .080, _length - .02), Color("#3b3632"))
    var ceiling := 4.45 if modern else 3.99
    var post_x := 0.0 if central else x + signf(x) * .44
    if _style == "vault":
        ceiling += 3.02 * sqrt(maxf(0, 1.0 - pow(post_x / _walls, 2)))
    else:
        for j in range(-floori(_length / 12.192), floori(_length / 12.192) + 1):
            _column(post_x, j * 6.096 + 2.51, PLATFORM_Y, ceiling - .19, not modern)
    var lamp_y := minf(4.28 if modern else 3.74, ceiling - .25)
    for j in range(-floori(_length / 10.65), floori(_length / 10.65) + 1):
        var z := j * 5.325
        var lamp_x := x if not central else .73
        if _style == "vault":
            lamp_x = x - signf(x) * .24
        _box("metal", Vector3(lamp_x, lamp_y + .054, z), Vector3(.286, .094, 1.82), Color("#74797b"))
        _box("diffuser", Vector3(lamp_x, lamp_y, z), Vector3(.219, .028, 1.71), Color("#fff4d6"))
        _lamp_origins.append(Vector3(lamp_x, lamp_y - .105, z))
    if central or has_outer_rail:
        for z in [-_length * .30, 1.7, _length * .30]:
            for hand in [-1, 1]:
                _nameboard(post_x + hand * .22, 2.50, z, hand, true, true)
    for r in [-.34, -.15, .22, .39]:
        var z := _length * float(r) + index * .74
        var along_wall := (right - .64) if x > 0 else (left + .64)
        var furniture_x := post_x if central or has_outer_rail else along_wall
        _bench(furniture_x, z, -1 if central or x < 0 else 1)
        _bin(furniture_x, z + 1.83)
    for z in [-_length * .19, _length * .32, _length * .19]:
        _help_point(post_x + (.35 if central else 0.0), z, 1 if x <= 0 else -1)


func _column(x: float, z: float, bottom: float, top: float, historic: bool) -> void:
    var height := top - bottom
    var y := (top + bottom) / 2
    if historic:
        _box("steel", Vector3(x, y, z), Vector3(.131, height, .316), _steel, 0.0, true)
        for hand in [-1, 1]:
            _box("steel", Vector3(x + hand * .114, y, z), Vector3(.063, height, .316), _steel)
    else:
        _box("ceramic", Vector3(x, y, z), Vector3(.378, height, .407), _panels, 0.0, true)
    for p in [bottom + .069, top - .065]:
        _box("steel", Vector3(x, p, z), Vector3(.430, .129, .439), _steel)


func _bench(x: float, z: float, side: int) -> void:
    var y := PLATFORM_Y
    _box("work", Vector3(x, y + .426, z), Vector3(.412, .084, 1.786), Color("#6b5343"), 0.0, true)
    _box("work", Vector3(x + side * .183, y + .684, z), Vector3(.064, .390, 1.720), Color("#76594a"))
    for dz in [-.641, .641]:
        _box("metal", Vector3(x, y + .191, z + dz), Vector3(.244, .381, .050), _steel)
        _box("metal", Vector3(x, y + .545, z + dz), Vector3(.429, .041, .053), _steel)


func _bin(x: float, z: float) -> void:
    var y := PLATFORM_Y
    _box("steel", Vector3(x, y + .381, z), Vector3(.420, .758, .391), Color("#454847"), 0.0, true)
    _box("steel", Vector3(x, y + .773, z), Vector3(.467, .095, .438), Color("#666864"))
    _box("work", Vector3(x, y + .824, z), Vector3(.258, .017, .218), Color("#282c2c"))


func _help_point(x: float, z: float, side: int) -> void:
    var y := PLATFORM_Y
    _box("metal", Vector3(x, y + 1.04, z), Vector3(.132, 2.08, .163), Color("#9c9b91"), 0.0, true)
    _box("diffuser", Vector3(x, y + 2.062, z), Vector3(.136, .204, .169), Color("#55beed"))
    _box("work", Vector3(x + side * .083, y + 1.35, z), Vector3(.062, .464, .211), Color("#c2c3ba"))
    for dy in [-.072, .078]:
        _box("work", Vector3(x + side * .12, y + 1.35 + dy, z), Vector3(.026, .041, .042),
            Color("#a43c36") if dy > 0 else Color("#396e6b"))


func _nameboard(x: float, y: float, z: float, side: int, modern: bool, suspended := false) -> void:
    var width := clampf(_name.length() * .117 + .44, 1.48, 3.58)
    var frame := Color("#333a3e") if modern else _accent.darkened(.36)
    _box("work", Vector3(x, y, z), Vector3(.053, .41, width + .08), frame)
    var face := Color("#232729") if modern else _accent.darkened(.48)
    _box("work", Vector3(x + side * .031, y, z), Vector3(.017, .332, width), face)
    if suspended:
        for dz in [-.39, .39]:
            _box("steel", Vector3(x, y + .71, z + width * dz), Vector3(.028, 1.08, .026), _steel)
    elif not modern:
        for dz in [-.474, .474]:
            _box("work", Vector3(x + side * .046, y, z + width * dz),
                Vector3(.015, .304, .021), Color("#cbb37d"))
    var label := Label3D.new()
    label.name = "StationName"
    label.text = _name
    label.position = Vector3(x + side * .047, y, z)
    label.rotation.y = side * PI / 2.0
    label.font_size = 46
    label.pixel_size = .0039 if _name.length() < 30 else .00335
    label.outline_size = 0
    label.modulate = Color("#f1ead8")
    label.shaded = true
    label.double_sided = false
    _geometry.add_child(label)


func _box(kind: String, at: Vector3, size: Vector3, tint: Color, roll := 0.0, solid := false) -> void:
    if not _batches.has(kind):
        _batches[kind] = [[], []]
    var rotate_basis := Basis(Vector3.BACK, roll)
    var transform_box := Transform3D(rotate_basis.scaled_local(size), at)
    _batches[kind][0].append(transform_box)
    _batches[kind][1].append(tint)
    if solid:
        var part := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        part.shape = shape
        part.transform = Transform3D(rotate_basis, at)
        _body.add_child(part)


func _finish_batches() -> void:
    for kind: String in _batches:
        var pack: Array = _batches[kind]
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = _unit_mesh(kind)
        batch.instance_count = pack[0].size()
        for i in batch.instance_count:
            batch.set_instance_transform(i, pack[0][i])
            batch.set_instance_color(i, pack[1][i])
        var render := MultiMeshInstance3D.new()
        render.name = kind.capitalize()
        render.multimesh = batch
        render.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "steel"
            else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
        _geometry.add_child(render)


static func _unit_mesh(kind: String) -> BoxMesh:
    if _meshes.has(kind):
        return _meshes[kind] as BoxMesh
    var mesh := BoxMesh.new()
    if kind == "ceramic" or kind == "paving":
        var pattern := Shader.new()
        pattern.code = TILE_SHADER if kind == "ceramic" else FLOOR_SHADER
        var matte := ShaderMaterial.new()
        matte.shader = pattern
        mesh.material = matte
    else:
        var surface := StandardMaterial3D.new()
        surface.vertex_color_use_as_albedo = true
        surface.roughness = .69 if kind in ["work", "steel"] else .38
        surface.metallic = .53 if kind == "metal" else .10 if kind == "steel" else 0.0
        if kind == "diffuser":
            surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            surface.emission_enabled = true
            surface.emission = Color("#d5caac")
            surface.emission_energy_multiplier = .22
        mesh.material = surface
    _meshes[kind] = mesh
    return mesh
