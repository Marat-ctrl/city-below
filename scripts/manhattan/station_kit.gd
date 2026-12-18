extends Node3D
## Public station templates. Real names/services, illustrative architecture.

const TRACK_X := 1.905
const PLATFORM_Y := 1.0922
const TRACK_SLAB_TOP := -.48
const TRACK_SLAB_THICKNESS := .28
const EDGE_X := TRACK_X + 1.43
const WALL_X := 6.63
const PASSAGE_Z := -18.0
const PASSAGE_WIDTH := 2.52
const LANDING_X := 14.38
const LANDING_RISE := 1.17
const FIXTURE_LIGHT_COUNT := 8
const FIXTURE_CULL_DISTANCE := 22.0
const SHADOW_REACH := 11.0
const SHADOW_SWITCH_MARGIN := 5.3
const DETAIL_CELL := 32.0
const DETAIL_CULL_DISTANCE := 59.0
const BOARD_CULL_DISTANCE := 94.0
const BOARD_FONT_SIZE := 48
const EXPRESS_MARKERS := ["6X", "7X", "FX"]
const SHADOW_BATCHES := ["column", "metal_column", "furniture"]
const ROUTE_COLORS := {
    "1": "ee352e", "2": "ee352e", "3": "ee352e",
    "4": "00933c", "5": "00933c", "6": "00933c",
    "7": "b933ad", "A": "0039a6", "C": "0039a6", "E": "0039a6",
    "B": "ff6319", "D": "ff6319", "F": "ff6319", "M": "ff6319",
    "G": "6cbe45", "J": "996633", "Z": "996633", "L": "a7a9ac",
    "N": "fccc0a", "Q": "fccc0a", "R": "fccc0a", "W": "fccc0a",
    "S": "808183", "6X": "00933c", "7X": "b933ad", "FX": "ff6319", "SI": "08179c",
}
const DARK_TEXT := ["N", "Q", "R", "W", "L", "G"]
const LEGACY_TINTS := [Color("#576d62"), Color("#70644b"), Color("#7a5754"), Color("#606d7c")]
const SURFACE_SHADER := """
shader_type spatial;
varying vec3 metric;
varying vec4 tint;
varying float edge_distance;
uniform vec2 tile_size = vec2(0.1524);
uniform bool floor_tiles = false;
uniform bool stagger = false;
void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
    edge_distance = (0.5 - abs(VERTEX.x)) * length(MODEL_MATRIX[0].xyz);
}
void fragment() {
    vec2 p = (floor_tiles ? metric.xz : vec2(metric.x + metric.z, metric.y)) / tile_size;
    if (stagger) p.x += mod(floor(p.y), 2.0) * 0.5;
    vec2 edges = abs(fract(p + 0.5) - 0.5);
    float px = max(fwidth(p.x), fwidth(p.y));
    float seam = smoothstep(0.008, 0.024 + min(px * 0.42, 0.08), min(edges.x, edges.y));
    float tile = fract(sin(dot(floor(p + 0.5), vec2(71.13, 28.31))) * 5438.55);
    float clear = 1.0 - smoothstep(0.18, 0.82, px);
    float contact = floor_tiles ? mix(0.76, 1.0, smoothstep(0.015, 0.38, edge_distance)) : 1.0;
    ALBEDO = tint.rgb * mix(0.94, mix(0.56, 0.92 + tile * 0.10, seam), clear) * contact;
    ROUGHNESS = floor_tiles ? 0.89 : 0.41;
}
"""

const TACTILE_SHADER := """
shader_type spatial;
varying vec2 metric;
varying vec4 tint;
void vertex() {
    metric = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}
void fragment() {
    vec2 grid = metric / .061;
    vec2 p = fract(grid + .5) - .5;
    float aa = max(fwidth(grid.x), fwidth(grid.y));
    float spacing = max(.025, min(.11, aa * .42));
    float stud = 1.0 - smoothstep(.239 - spacing, .239 + spacing, length(p));
    float relief = stud * clamp(.5 - dot(p, vec2(.8, .9)), 0.0, 1.0);
    float seam_distance = abs(fract((metric.y + .305) / .610 + .5) - .5);
    float grout = smoothstep(.004, .011, seam_distance);
    float sharp = 1.0 - smoothstep(.14, .74, aa);
    vec3 surface = tint.rgb * mix(.97, (.86 + stud * .14 + relief * .22) * mix(.55, 1., grout), sharp);
    ALBEDO = surface;
    ROUGHNESS = .83;
}
"""

const FENCE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying vec2 lattice;
varying vec4 tint;
void vertex() {
    lattice = VERTEX.zy * vec2(length(MODEL_MATRIX[2].xyz), length(MODEL_MATRIX[1].xyz));
    tint = COLOR;
}
void fragment() {
    vec2 pattern = vec2(lattice.x + lattice.y, lattice.x - lattice.y) / .113;
    vec2 line = abs(fract(pattern + .5) - .5);
    float coverage = 1.0 - smoothstep(.035,.10, min(line.x,line.y));
    ALPHA = coverage;
    ALPHA_SCISSOR_THRESHOLD = .52;
    ALBEDO = tint.rgb;
    ROUGHNESS = .7;
}
"""

static var _bases: Dictionary = {}
static var _surface_shader: Shader
var _kit: Node3D
var _physics: StaticBody3D
var _batches: Dictionary = {}
var _box_shapes: Dictionary[Vector3, BoxShape3D] = {}
var _platform_sign_count := 0
var _name := ""
var _stop_id := ""
var _routes: Array[String] = []
var _style := "irt"
var _setting := "subway"
var _form := "side"
var _track_offset := 1.905
var _continuous_band := true
var _connector_open := true
var _column_free := false
var _length := 167.0
var _tint := Color("#587366")
var _stone := Color("#847d73")
var _finish := Color("#e5ddcb")
var _girder := Color("#3c4c48")
var _label_count := 0
var _landing := Vector3(LANDING_X, PLATFORM_Y + LANDING_RISE, PASSAGE_Z)
var _fixture_points: Array[Vector3] = []
var _fixture_lights: Array[OmniLight3D] = []
var _shadow_light: SpotLight3D
var _shadow_anchor := Vector3.INF
var _lighting_active := true
var _last_light_view := Vector3.INF
var _last_light_forward := Vector3.ZERO


func build(station: Dictionary, profile: Dictionary = {}) -> void:
    if is_instance_valid(_kit):
        remove_child(_kit)
        _kit.queue_free()
    _kit = Node3D.new()
    _kit.name = "PublicStation"
    add_child(_kit)
    _physics = StaticBody3D.new()
    _physics.name = "StationCollision"
    _kit.add_child(_physics)
    _batches.clear()
    _box_shapes.clear()
    _platform_sign_count = 0
    _fixture_points.clear()
    _fixture_lights.clear()
    _shadow_light = null
    _shadow_anchor = Vector3.INF
    _last_light_view = Vector3.INF
    _label_count = 0
    _name = str(station.get("name", station.get("stop_name", "Station")))
    var id := str(station.get("id", station.get("stop_id", "")))
    _stop_id = id
    _routes = _normalize_routes(station.get("routes", profile.get("routes", [])))
    _style = _choose_style(station, profile, id)
    _setting = _deck_setting(station, profile)
    _form = str(profile.get("form", "side"))
    _track_offset = float(profile.get("through_offset",1.905))
    _continuous_band = bool(profile.get("continuous_band",true))
    _connector_open = bool(profile.get("connector_open",true))
    _column_free = bool(profile.get("column_free",false))
    if _form == "island" and _track_offset < 3.4:
        _form = "side"
    if _style == "elevated":
        _form = "side"
    var nominal := 166.0 if _is_numbered() else 182.0
    _length = clampf(float(profile.get("platform_m", profile.get("length", station.get("platform_m", nominal)))), 145.0, 187.0)
    _choose_palette(station, profile, id)

    if _style == "elevated":
        _elevated()
        if _stop_id == "D43":
            _stillwell_train_shed()
    else:
        _roof()
        _track_tray(int(profile.get("tracks", 4)))
    if _form == "island":
        _island()
        for side in [-1,1]:
            _wall_segment(side, -_length*.5, _length*.5, 2.104, 4.208)
            if _style == "modern":
                _box("large_tile", Vector3(side * (WALL_X - .030), 4.432, 0),
                    Vector3(.071, .482, _length), _finish)
    else:
        for side in [-1, 1]:
            _platform(side)
            if _style != "elevated" and _form != "dual":
                _liner(side)
        if _form == "dual":
            _outer_tracks(int(profile.get("tracks",4)))
        elif _connector_open:
            _concourse()
        else:
            _landing = Vector3.INF
    _add_platform_markers()
    _add_public_fixtures()
    _commit_batches()
    _box_shapes.clear()
    _make_lighting()
    set_meta("station_id", id)
    set_meta("station_name", _name)
    set_meta("station_routes", _routes.duplicate())
    set_meta("station_style", _style)
    set_meta("station_form", _form)
    set_meta("station_setting", _setting)
    set_meta("station_finish_palette", _girder.to_html(false))
    set_meta("platform_length_m", _length)
    set_meta("station_sign_count", _platform_sign_count)


func _process(_delta: float) -> void:
    if is_visible_in_tree():
        var camera := get_viewport().get_camera_3d()
        if camera:
            update_lighting(camera.global_position)


func set_lighting_active(active: bool) -> void:
    if _lighting_active == active:
        return
    _lighting_active = active
    _shadow_anchor = Vector3.INF
    _last_light_view = Vector3.INF
    set_process(active)
    if not active:
        for lamp in _fixture_lights:
            lamp.hide()
        if _shadow_light:
            _shadow_light.hide()


func update_lighting(viewer_world: Vector3) -> void:
    if not _lighting_active or _fixture_lights.is_empty() or not is_visible_in_tree():
        return
    var viewer := to_local(viewer_world)
    var camera := get_viewport().get_camera_3d()
    var forward := global_basis.inverse() * -camera.global_basis.z if camera else Vector3.ZERO
    if viewer.distance_squared_to(_last_light_view) < .36 and forward.distance_squared_to(_last_light_forward) < .10:
        return
    _last_light_view = viewer
    _last_light_forward = forward
    var nearby: Array[Vector3] = []
    for point in _fixture_points:
        if point.distance_squared_to(viewer) < FIXTURE_CULL_DISTANCE * FIXTURE_CULL_DISTANCE:
            nearby.append(point)
    nearby.sort_custom(func(a: Vector3, b: Vector3) -> bool:
        return a.distance_squared_to(viewer) < b.distance_squared_to(viewer))
    var shadow_source := _update_shadow_pool(viewer, forward, nearby) if _shadow_light else -1
    for i in _fixture_lights.size():
        var lamp := _fixture_lights[i]
        lamp.visible = i < nearby.size()
        if lamp.visible:
            lamp.position = nearby[i]
            var fill := .56 if _style == "elevated" else .42
            lamp.light_energy = lamp.get_meta("fixture_power") * (fill if i == shadow_source else 1.0)


func _update_shadow_pool(viewer: Vector3, forward: Vector3, nearby: Array[Vector3]) -> int:
    var focus := viewer + Vector3(forward.x, 0, forward.z)*3.35
    var best := INF
    var chosen := -1
    var retained := -1
    for i in mini(nearby.size(),FIXTURE_LIGHT_COUNT):
        var point := nearby[i]
        if point.distance_squared_to(viewer) >= SHADOW_REACH*SHADOW_REACH:
            continue
        var distance := point.distance_squared_to(focus)
        if distance < best:
            best = distance
            chosen = i
        if _shadow_anchor.is_finite() and point.is_equal_approx(_shadow_anchor):
            retained = i
    if chosen < 0:
        _shadow_light.hide()
        _shadow_anchor = Vector3.INF
        return -1
    if retained >= 0 and nearby[retained].distance_squared_to(focus) <= best + SHADOW_SWITCH_MARGIN:
        chosen = retained
    _shadow_anchor = nearby[chosen]
    _shadow_light.visible = true
    var side := signf(_shadow_anchor.x)
    _shadow_light.position = _shadow_anchor + Vector3(side*.112,-.083,0)
    _shadow_light.basis = Basis.looking_at(Vector3(-side*.215,-1,0),Vector3.BACK)
    return chosen


func _make_lighting() -> void:
    var fixture_tint := Color("#fff1dc")
    var fixture_power := 1.14
    var fixture_range := 7.45
    match _style:
        "modern":
            fixture_tint = Color("#f5f5ed")
            fixture_power = 1.22
        "vault":
            fixture_power = 1.37
            fixture_range = 8.35
        "elevated":
            fixture_tint = Color("#f0edd8")
            fixture_power = .57
            fixture_range = 5.8
    for i in FIXTURE_LIGHT_COUNT:
        var lamp := OmniLight3D.new()
        lamp.light_color = fixture_tint
        lamp.set_meta("fixture_power", fixture_power)
        lamp.light_specular = .22
        lamp.omni_range = fixture_range
        lamp.omni_attenuation = .94
        lamp.distance_fade_enabled = true
        lamp.distance_fade_begin = 10.0
        lamp.distance_fade_length = 12.0
        lamp.hide()
        _kit.add_child(lamp)
        _fixture_lights.append(lamp)
    # Reuse one narrow cone near the active camera; never enable a global sun shadow here.
    var sheltered := _style == "elevated"
    _shadow_light = SpotLight3D.new()
    _shadow_light.name = "PlatformFixtureShadow"
    _shadow_light.spot_angle = 57.0
    _shadow_light.spot_range = 5.40 if sheltered else 5.80
    _shadow_light.spot_attenuation = .74
    _shadow_light.spot_angle_attenuation = .82
    _shadow_light.light_color = fixture_tint
    _shadow_light.light_energy = .58 if sheltered else 1.40
    _shadow_light.light_specular = .11
    _shadow_light.shadow_enabled = true
    _shadow_light.shadow_bias = .030
    _shadow_light.shadow_normal_bias = .38
    _shadow_light.shadow_opacity = .58 if sheltered else .78
    _shadow_light.distance_fade_enabled = true
    _shadow_light.distance_fade_begin = 6.7
    _shadow_light.distance_fade_length = 4.3
    _shadow_light.distance_fade_shadow = SHADOW_REACH
    _shadow_light.hide()
    _kit.add_child(_shadow_light)
    set_process(_lighting_active)


func walk_spawn(side: int = 1) -> Vector3:
    if _form == "island": return Vector3(-.69,PLATFORM_Y+.024,0)
    return Vector3((-1 if side < 0 else 1) * (EDGE_X + WALL_X) * .5, PLATFORM_Y + .024, 0)


func spawn_local() -> Vector3:
    return walk_spawn()


func transfer_landing() -> Vector3:
    return _landing


func _normalize_routes(raw: Variant) -> Array[String]:
    var items: Array = []
    if raw is Array or raw is PackedStringArray:
        items.assign(raw)
    elif raw != null:
        var text := str(raw).replace(",", " ").replace("/", " ").replace(";", " ").replace("|", " ")
        items.assign(text.split(" ", false))
    var routes: Array[String] = []
    for item in items:
        var code := str(item.get("id", item.get("route", item.get("route_id", ""))) if item is Dictionary else item).strip_edges().to_upper()
        if code in ["GS", "FS", "H"]:
            code = "S"
        if code in ROUTE_COLORS and code not in routes:
            routes.append(code)
    return routes


func _is_numbered() -> bool:
    if _routes.is_empty():
        return false
    for route in _routes:
        if route.trim_suffix("X").is_valid_int():
            return true
    return false


func _choose_style(station: Dictionary, profile: Dictionary, id: String) -> String:
    var env := str(profile.get("environment", station.get("environment", ""))).to_lower()
    var hint := str(profile.get("style", profile.get("finish", station.get("style", "")))).to_lower()
    var name := _name.to_lower()
    if env in ["elevated", "open", "surface", "viaduct"] or hint in ["elevated", "open", "surface"]:
        return "elevated"
    if hint in ["modern", "second_avenue", "contemporary", "rebuilt"] or name.begins_with("wtc") or "hudson yards" in name:
        return "modern"
    if id in ["Q02", "Q03"] or ("Q" in _routes and (name.begins_with("72 st") or name.begins_with("86 st") or name.begins_with("96 st"))):
        return "modern"
    if hint in ["vault", "vaulted", "deep"] or id in ["110", "111", "112"]:
        return "vault"
    if name.begins_with("168 st") or name.begins_with("181 st") or name.begins_with("190 st") or name.begins_with("191 st"):
        return "vault"
    if hint in ["irt", "bmt", "ind"]:
        return hint
    for route in _routes:
        if route in ["A", "B", "C", "D", "E", "F", "M"]:
            return "ind"
    return "irt" if _is_numbered() else "bmt"


func _deck_setting(station: Dictionary, profile: Dictionary) -> String:
    if _style != "elevated":
        return "subway"
    var evidence: Dictionary = station.get("city_evidence", {})
    var kind := str(evidence.get("structure", evidence.get("environment", ""))).replace("_", " ").to_lower()
    var environment := str(profile.get("environment", station.get("environment", ""))).replace("_", " ").to_lower()
    if kind == "open cut" or environment == "open cut":
        return "cut"
    if kind in ["at grade", "embankment", "surface"] or environment in ["open", "surface", "at grade"]:
        return "surface"
    return "viaduct"


func _choose_palette(station: Dictionary, profile: Dictionary, id: String) -> void:
    var fallback: Color = LEGACY_TINTS[posmod(id.hash(), LEGACY_TINTS.size())]
    if _style == "ind":
        fallback = Color(ROUTE_COLORS.get(_routes[0] if not _routes.is_empty() else "A", "52667b")).darkened(.28)
    var green_tiles := _name.to_lower().begins_with("w 4 st") or _name.to_lower().begins_with("west 4")
    if green_tiles and _style == "ind":
        fallback = Color("#42735b")
    var raw: Variant = profile.get("color", profile.get("accent", fallback if green_tiles else station.get("color", fallback)))
    _tint = raw if raw is Color else Color.from_string(str(raw), fallback)
    _stone = Color("#81796d")
    _finish = Color("#e6ddca")
    _girder = _tint.darkened(.48)
    if _style == "modern":
        _stone = Color("#8b8785")
        _finish = Color("#ebeae5")
        _girder = Color("#767d80")
    elif _style == "ind":
        _stone = Color("#8b847c")
        _finish = Color("#e5e1d8")
    elif _style == "vault":
        _finish = Color("#eaddc2")
        _stone = Color("#827665")
    elif _style == "elevated":
        match _setting:
            "cut":
                _girder = Color("#535553")
                _stone = Color("#878478")
                _finish = Color("#b2a898")
            "surface":
                _girder = Color("#3d535e")
                _stone = Color("#8b8578")
                _finish = Color("#9a9e97")
            _:
                _girder = Color("#475c50")
                _stone = Color("#7f8179")
    if _stop_id == "D43":
        _girder = Color("#496381")


func _platform(side: int) -> void:
    var x := (EDGE_X + WALL_X) * .5 * side
    var width := WALL_X - EDGE_X + .08
    var lamp_y := 4.34 if _style == "modern" else 4.57 if _style == "vault" else 3.78
    var outer := WALL_X * side
    var inside := EDGE_X * side
    _box("structure", Vector3(x, PLATFORM_Y - .25, 0), Vector3(width, .5, _length), _stone.darkened(.30), true)
    _box("floor", Vector3(x, PLATFORM_Y - .015, 0), Vector3(width - .032, .032, _length - .018), _stone.lightened(.06))
    _box("tactile", Vector3(inside + side * .287, PLATFORM_Y + .006, 0),
        Vector3(.564, .017, _length - .018), Color("#d5af38"))
    _box("structure", Vector3(inside + side * .054, PLATFORM_Y + .011, 0),
        Vector3(.080, .012, _length - .018), Color("#efd051"))
    var lamp_x := outer - side * .86
    var lamp_len := 2.24 if _style in ["modern", "vault"] else 1.68
    if _style in ["modern", "vault"]:
        _box("structure", Vector3(lamp_x, lamp_y + .084, 0),
            Vector3(.299, .148, _length - 2.0), _girder)
    for j in range(-floori(_length / 11.0), floori(_length / 11.0) + 1):
        var z := j * 5.5
        if _style == "elevated" and absf(z) > 30.5:
            continue
        _detail_box("metal", Vector3(lamp_x, lamp_y + .054, z), Vector3(.271, .071, lamp_len + .082), Color("#929b9b"))
        _box("diffuser", Vector3(lamp_x, lamp_y + .007, z), Vector3(.212, .028, lamp_len), Color("#e7dbc2"))
        if (j % 2 == 0 and _style in ["modern", "vault"]) or _stop_id == "D43":
            _fixture_hanger(lamp_x, lamp_y + (.109 if _stop_id == "D43" else .151), z)
        _fixture_points.append(Vector3(lamp_x - side * .039, lamp_y - .19, z))
    if _style != "vault":
        for j in range(-floori(_length / 12.2), floori(_length / 12.2) + 1):
            var z := 6.096 * j + 2.45
            if _connector_open and side > 0 and absf(z - PASSAGE_Z) < 2.4:
                continue
            if _style == "elevated" and absf(z) > 29.7:
                continue
            var cy := (lamp_y + PLATFORM_Y) * .5
            var h := lamp_y - PLATFORM_Y + .22
            var px := outer - side * .48
            _box("column", Vector3(px, cy, z), Vector3(.30, h, .263), _girder, true)
            if _stop_id == "D43":
                var base := cy + h*.5
                var cap := _stillwell_shed_height(px) - .095
                _box("structure",Vector3(px,(base+cap)*.5,z),Vector3(.247,cap-base,.222),_girder)
            for y in [PLATFORM_Y + .061, lamp_y - .065]:
                _detail_box("metal", Vector3(px, y, z), Vector3(.351, .117, .32), _girder.lightened(.15))
            if j % 2 == 0 and _style in ["bmt", "irt", "ind"]:
                for lip in [-1, 1]:
                    _detail_box("structure", Vector3(px, cy, z + lip * .130), Vector3(.346, h, .039), _girder)
    for z in [-_length * .29, _length * .254, _length * .23, _length * .067, _length * .18, _length * .34]:
        if _connector_open and side > 0 and absf(z - PASSAGE_Z) < 3.4:
            continue
        if z < 0 and z > -_length * .24:
            _litter(outer - side * .59, z)
        else:
            _seat(outer - side * .58, z, side)
    for z in [-_length * .408, _length * .417]:
        var px := outer - side * .59
        _help_point(px, z, side)
    var sign_x := outer - side * (.35 if _style == "elevated" else .135)
    var identity_y := 2.57 if _style != "vault" else 2.91
    _sign(Vector3(sign_x, identity_y, 5.25), -side, _name, _routes, _style in ["irt", "bmt", "ind"])
    for z in [-_length * .35, _length * .35]:
        _sign(Vector3(sign_x, identity_y, z), -side, _name, [], _style in ["irt", "bmt", "ind"])


func _island() -> void:
    var edge := _track_offset - 1.43
    var yellow := Color("#d5af38")
    _landing = Vector3(0,PLATFORM_Y,PASSAGE_Z)
    _box("structure",Vector3(0,PLATFORM_Y-.249,0),Vector3(edge*2,.498,_length),_stone.darkened(.29),true)
    _box("floor",Vector3(0,PLATFORM_Y-.011,0),Vector3(edge*2-.034,.028,_length-.023),_stone.lightened(.06))
    for side: int in [-1,1]:
        _box("tactile",Vector3(side*(edge-.29),PLATFORM_Y+.008,0),Vector3(.57,.016,_length-.03),yellow)
        for j in range(-floori(_length/12.2),floori(_length/12.2)+1):
            var z := j*6.10+2.8
            if absf(z-PASSAGE_Z)<2.9: continue
            if not _column_free and side==1:
                _box("metal_column",Vector3(.04,2.41,z+.12),Vector3(.253,2.64,.261),_girder,j%2==0)
            var fixture := Vector3(side * 1.275, 3.55, z)
            _box("diffuser", fixture, Vector3(.235, .069, 2.27), Color("#e6dac6"))
            _detail_box("metal", fixture + Vector3.UP * .051, Vector3(.268, .058, 2.32), Color("#929b9b"))
            for mount_z in [-.66, .66]:
                _fixture_hanger(fixture.x, fixture.y + .078, z + mount_z)
            _fixture_points.append(fixture - Vector3.UP * .21)
        _sign(Vector3(.19*side,2.52,5.25),side,_name,_routes,false)
    for z: float in [-39.4,-25.1,14.2,45.1]:
        _seat(.45,z,1)
    _help_point(.48,24.5,1)

func _outer_tracks(count: int) -> void:
    _landing = Vector3((EDGE_X+WALL_X)*.5,PLATFORM_Y,PASSAGE_Z)
    var reserve := clampi(count-2,1,2)
    for i in reserve:
        var side := 1 if i == 0 else -1
        var center := (WALL_X+1.42)*side
        var outer := (WALL_X+2.91)*side
        _box("structure",Vector3(center,-.33,0),Vector3(2.61,.146,_length),Color("#57534e"),true)
        for lip: int in [-1,1]:
            _box("metal",Vector3(center+lip*.752425,-.086,0),Vector3(.06985,.172,_length),Color("#777973"))
        for j in range(-floori(_length/1.82),floori(_length/1.82)+1):
            _box("structure",Vector3(center,-.21,j*.91),Vector3(2.39,.06,.22),Color("#58514b"))
        _box("tile",Vector3(outer,2.06,0),Vector3(.18,4.12,_length),_finish,true)
        _box("structure",Vector3(side*(WALL_X-.24),PLATFORM_Y+.007,0),Vector3(.48,.014,_length-.03),Color("#cba841"))
        var arched := _style in ["modern", "vault"]
        _box("structure", Vector3(side * (WALL_X + 1.45), 4.09, 0),
            Vector3(3.10, .23, _length), _concrete_finish())
        if arched:
            # Downstand at the joint between the curved hall and the outer-track slab.
            var high := 4.78 if _style == "modern" else 4.38
            _box("structure", Vector3(side * (WALL_X + .047), (high + 4.075) * .5, 0),
                Vector3(.228, high - 4.075, _length), _concrete_finish())
    if reserve == 1: _liner(-1)

func _track_tray(count: int) -> void:
    const THROAT_HEIGHT := 4.10
    const THROAT_LENGTH := 21.0
    const RUNNING_HALF_WIDTH := 1.51
    const OUTER_HALF_WIDTH := 1.42
    const SILL := -.53

    var reach := WALL_X + (2.98 if _form == "dual" else .18)
    var bed := Color("#494540")
    var liner := bed.darkened(.24)
    var portals: Array[Vector2] = [
        Vector2(-_track_offset, RUNNING_HALF_WIDTH),
        Vector2(_track_offset, RUNNING_HALF_WIDTH),
    ]
    if _form == "dual":
        var outer := WALL_X + 1.42
        portals.append(Vector2(outer, OUTER_HALF_WIDTH))
        if clampi(count - 2, 1, 2) == 2:
            portals.push_front(Vector2(-outer, OUTER_HALF_WIDTH))

    _track_floor(reach, _length + THROAT_LENGTH*2.0, bed)
    for side: int in [-1, 1]:
        var wall_x := WALL_X + (2.91 if _form == "dual" and (side > 0 or count >= 4) else 0.0)
        _box("structure", Vector3(side * wall_x, -.229, 0),
            Vector3(.18, .552, _length + .205), bed, true)
    for end: int in [-1, 1]:
        var z := end * (_length * .5 + THROAT_LENGTH * .5)
        _box("structure", Vector3(0, THROAT_HEIGHT + .139, z),
            Vector3(reach * 2.0, .278, THROAT_LENGTH + .235), liner)
        for side: int in [-1, 1]:
            _box("structure", Vector3(side * (reach - .067), 1.924, z),
                Vector3(.212, 4.908, THROAT_LENGTH + .217), liner, true)

        # Opaque returns narrow the open view to the train openings and join the two roof heights.
        var front := end * (_length * .5 + .18)
        var top := 6.94 if _style == "vault" else 6.29 if _style == "modern" else 4.27
        _box("structure", Vector3(0, (top + THROAT_HEIGHT) * .5, front),
            Vector3(reach * 2.0, top - THROAT_HEIGHT, .21), liner)
        var left := -reach
        for portal in portals:
            var right := portal.x - portal.y
            _throat_return(left, right, SILL, THROAT_HEIGHT + .011, front, liner)
            left = portal.x + portal.y
        _throat_return(left, reach, SILL, THROAT_HEIGHT + .011, front, liner)


func _track_floor(half_width: float, length: float, tint: Color) -> void:
    # Render the same slab the player lands on; railhead and platform datums stay untouched.
    _box("structure",Vector3(0,TRACK_SLAB_TOP-TRACK_SLAB_THICKNESS*.5,0),
        Vector3(half_width*2.0,TRACK_SLAB_THICKNESS,length),tint,true)


func _throat_return(left: float, right: float, low: float, high: float, z: float, tint: Color) -> void:
    if right > left:
        _box("structure", Vector3((left + right) * .5, (low + high) * .5, z),
            Vector3(right - left, high - low, .208), tint, true)


func _concrete_finish() -> Color:
    return Color("#686762")

func _wall_segment(side: int, a: float, b: float, y: float, span: float) -> void:
    var x := WALL_X * side
    var z := (a + b) * .5
    var band := 2.36 if _style == "vault" else span - .55
    _box("structure", Vector3(x + side * .041, y, z), Vector3(.163, span, b - a), _finish.darkened(.27), true)
    if _style == "vault":
        _box("tile", Vector3(x - side * .047, (PLATFORM_Y + band) / 2.0, z),
            Vector3(.026, band - PLATFORM_Y, b - a), _finish)
        _box("brick", Vector3(x - side * .047, (band + span - .28) / 2.0, z),
            Vector3(.026, span - .28 - band, b - a), Color("#b6a68d"))
    else:
        _box("large_tile" if _style == "modern" else "tile", Vector3(x - side * .047, y, z),
            Vector3(.026, span - .024, b - a), _finish)
    _box("structure", Vector3(x - side * .075, PLATFORM_Y + .105, z),
        Vector3(.032, .205, b - a), _stone.darkened(.31))
    var band_height := .084 if _style == "modern" else .28 if _style == "ind" else .177
    _box("structure", Vector3(x - side * .068, band, z),
        Vector3(.028, band_height, b - a), _tint)
    if _style != "modern":
        for hand in [-1, 1]:
            _box("structure", Vector3(x - side * .084, band + hand * (band_height * .5 + .022), z),
                Vector3(.028, .041, b - a), Color("#383930") if _style == "ind" else Color("#b19466"))
        if _style != "ind":
            for i in range(ceili(a / 6.3), floori(b / 6.3) + 1):
                var s := i * 6.3
                if s < a + .13 or s > b - .13:
                    continue
                _box("structure", Vector3(x - side * .086, band, s), Vector3(.023, .119, .209), _tint.darkened(.24))
                for dy in [-.036, 0, .036]:
                    _box("structure", Vector3(x - side * .101, band + dy, s),
                        Vector3(.018, .025, .107 if dy == 0.0 else .056), Color("#d5c18a"))


func _liner(side: int) -> void:
    var top := 4.67 if _style == "modern" else 4.25 if _style == "vault" else 4.12
    var depth := _length * .5
    if side < 0 or not _connector_open:
        _wall_segment(side, -depth, depth, top * .5, top)
        return
    var front := PASSAGE_Z - PASSAGE_WIDTH * .5
    var back := PASSAGE_Z + PASSAGE_WIDTH * .5
    _wall_segment(side, -depth, front, top * .5, top)
    _wall_segment(side, back, depth, top * .5, top)
    var low := PLATFORM_Y + 2.20
    _box("tile", Vector3(WALL_X, (low + top) * .5, PASSAGE_Z),
        Vector3(.209, top - low, PASSAGE_WIDTH + .03), _finish, true)


func _arc_height(x: float) -> float:
    var rise := 2.79 if _style == "vault" else 1.67
    var base_y := 4.07 if _style == "vault" else 4.49
    return base_y + rise * sqrt(maxf(0.0, 1.0 - pow(x / (WALL_X + .12), 2)))


func _fixture_hanger(x: float, bottom: float, z: float) -> void:
    var top := 4.01
    if _stop_id == "D43":
        top = _stillwell_shed_height(x) - .085
    elif _style in ["modern", "vault"]:
        var half_span := WALL_X + .12
        var step := half_span / 7.0
        var index := (x + half_span) / step
        var x0 := floorf(index) * step - half_span
        top = lerpf(_arc_height(x0), _arc_height(x0 + step), index - floorf(index)) - .029
    if top > bottom:
        _detail_box("metal", Vector3(x, (top + bottom) * .5, z), Vector3(.052, top - bottom, .052), _girder)


func _roof() -> void:
    var length := _length + 1.25
    if _style in ["modern", "vault"]:
        var points: Array[Vector2] = []
        for n in 15:
            var x := lerpf(-WALL_X - .12, WALL_X + .12, n / 14.0)
            points.append(Vector2(x, _arc_height(x)))
        for i in points.size() - 1:
            var cross := points[i + 1] - points[i]
            var center := (points[i + 1] + points[i]) / 2.0
            _box("structure", Vector3(center.x, center.y, 0),
                Vector3(cross.length() + .022, .228, length), _finish.lightened(.06), false, cross.angle())
            if _style == "vault":
                for k in range(-floori(_length / 24.384), floori(_length / 24.384) + 1):
                    _box("structure", Vector3(center.x, center.y - .106, k * 12.192),
                        Vector3(cross.length() + .026, .048, .139), _girder.lightened(.20), false, cross.angle())
        return
    _box("structure", Vector3(0, 4.101, 0), Vector3(WALL_X * 2.1, .24, length), Color("#686762"))
    for i in range(-floori(_length / 9.75), floori(_length / 9.75) + 1):
        var z := i * 4.877
        _box("structure", Vector3(0, 3.936, z), Vector3(WALL_X * 2.03, .183, .144), _girder)
        _detail_box("metal", Vector3(0, 3.834, z), Vector3(WALL_X * 2.03, .028, .267), _girder.lightened(.107))
        if i % 3 == 1:
            if _form != "island": _box("column", Vector3(0, 1.781, z), Vector3(.226, 4.081, .287), _girder, true)


func _elevated() -> void:
    _track_floor(EDGE_X + .11,_length,Color("#4f5049"))
    var outer := WALL_X
    for side in [-1, 1]:
        var px := float(side) * (EDGE_X + outer) * .5
        _end_guards(side)
        if _stop_id != "D43":
            _box("structure", Vector3(px, 4.13, 0), Vector3(WALL_X - EDGE_X + .54, .146, 62), _girder)
            for x_offset in [-1.284, 0, 1.284]:
                _box("metal", Vector3(px + x_offset, 4.198, 0), Vector3(.043, .054, 62.1), _girder.lightened(.16))
        _box("structure", Vector3(side * (EDGE_X + .24), .566, 0), Vector3(.24, .394, _length), _girder)
        if _setting == "viaduct":
            _box("metal", Vector3(side * (EDGE_X + .51), -.445, 0),
                Vector3(.26, .68, _length), _girder.darkened(.21))
        var breaks: Array[Vector2] = [Vector2(-_length * .5, _length * .5)]
        if _connector_open and side > 0:
            breaks = [Vector2(-_length * .5, PASSAGE_Z - PASSAGE_WIDTH * .5),
                Vector2(PASSAGE_Z + PASSAGE_WIDTH * .5, _length * .5)]
        for span in breaks:
            var length := span.y - span.x
            var z := (span.x + span.y) * .5
            _solid(Vector3(side * outer, PLATFORM_Y + .535, z), Vector3(.115, 1.07, length))
            if _setting == "viaduct":
                _box("structure", Vector3(side * outer, PLATFORM_Y + .53, z),
                    Vector3(.115, 1.06, length), _girder)
                _box("metal", Vector3(side * (outer - .05), PLATFORM_Y + .325, z),
                    Vector3(.031, .056, length), _girder.lightened(.11))
            elif _setting == "cut":
                _box("brick", Vector3(side * outer, PLATFORM_Y - .20, z),
                    Vector3(.172, 2.92, length), _finish.darkened(.10))
            else:
                _box("structure", Vector3(side * outer, PLATFORM_Y - .20, z),
                    Vector3(.142, .51, length), _finish.darkened(.22))
                _box("fence", Vector3(side * (outer + .034), PLATFORM_Y + .537, z),
                    Vector3(.035, 1.08, length), _girder.lightened(.21))
            _box("metal", Vector3(side * outer, PLATFORM_Y + 1.1, z),
                Vector3(.16, .084, length), _girder.lightened(.134))
            if _setting != "viaduct":
                for i in range(ceili(span.x/3.05), floori(span.y/3.05)+1):
                    _detail_box("metal", Vector3(side * outer, PLATFORM_Y + .535, i*3.05),
                        Vector3(.126, 1.08, .083), _girder)
        if _setting == "viaduct":
            for z in [-65.8, -43.9, -22.0, 0, 22.0, 43.9, 65.8]:
                var support: float = side * (EDGE_X + .57)
                _box("structure", Vector3(support, -4.26, z),
                    Vector3(.50, 8.16, .537), _girder.darkened(.12))
                _box("structure", Vector3(px, -.245, z),
                    Vector3(outer - EDGE_X + .16, .474, .469), _girder)
                var end := Vector3(support + side * 1.35, -.42, z - .05)
                var foot := Vector3(support, -2.52, z - .05)
                var vector := end - foot
                _box("structure", (foot + end) * .5, Vector3(vector.length(), .192, .173),
                    _girder, false, atan2(vector.y, vector.x))


func _end_guards(side: int) -> void:
    var inner := side*(EDGE_X+.098)
    var outer := side*(WALL_X-.033)
    var span := absf(outer-inner)
    var finish := _girder.lightened(.095)
    for end: int in [-1,1]:
        var z := end*(_length*.5-.092)
        var x := (inner+outer)*.5
        for height: float in [.467,.901]:
            _box("metal",Vector3(x,PLATFORM_Y+height,z),Vector3(span,.077,.081),finish,true)
        for post: float in [inner,x,outer]:
            _box("metal",Vector3(post,PLATFORM_Y+.48,z),Vector3(.089,.96,.091),_girder)


func _stillwell_shed_height(x: float) -> float:
    return 4.92 + 2.19 * (1.0 - pow(x / 7.15, 2.0))


func _stillwell_train_shed() -> void:
    # The solar-glass shed is recognizable, but spans the existing two game tracks.
    const SPAN := 14.3
    const BAY := 8.6
    const CROSSWISE := 12
    var shell := Color("#d0d5d3")
    var points := PackedVector2Array()
    for i in CROSSWISE + 1:
        var ratio := i / float(CROSSWISE) * 2.0 - 1.0
        var x := ratio * SPAN*.5
        points.append(Vector2(x,_stillwell_shed_height(x)))
    for i in CROSSWISE:
        var chord := points[i+1] - points[i]
        var center := (points[i] + points[i+1]) * .5
        var glaze := Color("#698f9d") if i in [0,5,6,11] else Color("#37556b")
        _box("train_shed",Vector3(center.x,center.y,0),Vector3(chord.length()+.017,.041,BAY*14.0),
            glaze,false,chord.angle())
        var p := points[i]
        _box("structure",Vector3(p.x,p.y-.042,0),Vector3(.073,.073,BAY*14.0),shell.darkened(.12))
        for bay in range(-7,8):
            var width := .22 if bay % 2 == 0 else .077
            _box("structure",Vector3(center.x,center.y-.096,bay*BAY),
                Vector3(chord.length()+.08,width,width),shell,false,chord.angle())
    for side: int in [-1,1]:
        var x := side*(SPAN*.5-.158)
        var ground := PLATFORM_Y
        var roof := points[0].y
        for bay in range(-6,7,2):
            var z := bay*BAY
            if absf(z-PASSAGE_Z)<PASSAGE_WIDTH:
                continue
            _box("structure",Vector3(x,(ground+roof)*.5,z),
                Vector3(.148,roof-ground,.171),Color("#496381"))
            var a := Vector3(x,roof-.93,z)
            var b := Vector3(x - side*.98,roof+.44,z)
            var delta := b-a
            _box("structure",(a+b)*.5,Vector3(delta.length(),.082,.091),shell,false,atan2(delta.y,delta.x))


func _concourse() -> void:
    var direction := -1.0 if _style == "elevated" else 1.0
    var finish_y := PLATFORM_Y + direction * LANDING_RISE
    _landing = Vector3(LANDING_X, finish_y, PASSAGE_Z)
    var p0 := WALL_X + .36
    var p1 := p0 + 3.04
    var end_x := LANDING_X
    var access := PASSAGE_WIDTH
    _box("structure", Vector3((WALL_X+p0) * .5, PLATFORM_Y - .095, PASSAGE_Z),
        Vector3(p0-WALL_X + .04, .19, access), _stone, true)
    _box("structure", Vector3((p1+end_x) * .5, finish_y - .122, PASSAGE_Z),
        Vector3(end_x-p1 + .02, .244, access), _stone, true)
    for i in 12:
        var x := p0 + (p1 - p0) * (float(i) + .5) / 12.0
        var y := PLATFORM_Y + direction * LANDING_RISE * (float(i) + .5) / 12.0
        _box("metal", Vector3(x, y - .077, PASSAGE_Z),
            Vector3((p1-p0)/12.0 + .003, .154, access - .042), _stone.lightened(.18))
        _box("structure", Vector3(x+.084, y+.002, PASSAGE_Z),
            Vector3(.023, .014, access - .064), Color("#d5b74d"))
    var angle := atan2(finish_y - PLATFORM_Y, p1-p0)
    var normal := Vector3(-sin(angle), cos(angle), 0)
    var center := Vector3((p0+p1)*.5, (PLATFORM_Y+finish_y)*.5, PASSAGE_Z) - normal * .065
    _solid(center, Vector3(Vector2(p1-p0, finish_y-PLATFORM_Y).length() + .014, .130, access), angle)
    var base := minf(PLATFORM_Y, finish_y) - .14
    var ceiling := maxf(PLATFORM_Y, finish_y) + 2.56
    for hand in [-1, 1]:
        var z := PASSAGE_Z + float(hand) * (access * .5 + .068)
        _box("tile", Vector3((WALL_X+end_x)*.5, (base+ceiling)*.5, z),
            Vector3(end_x-WALL_X, ceiling-base, .152), _finish, true)
        _box("metal", Vector3((p0+p1)*.5, (PLATFORM_Y+finish_y)*.5 + .916, z - hand * .138),
            Vector3(Vector2(p1-p0, LANDING_RISE).length(), .046, .053), Color("#8c918e"), false, angle)
    # The +X face stays open so the route can join its connector at this datum.
    for side in [-1, 1]:
        _box("tile", Vector3(end_x - .039, finish_y + 1.16, PASSAGE_Z + float(side) * (access * .5 - .067)),
            Vector3(.121, 2.32, .134), _finish, true)
    _box("tile", Vector3(end_x - .039, finish_y + 2.429, PASSAGE_Z),
        Vector3(.121, .224, access), _finish, true)
    _box("structure", Vector3((WALL_X+end_x)*.5, ceiling+.063, PASSAGE_Z),
        Vector3(end_x-WALL_X+.16, .163, access+.252), _stone)
    for dx in [1.12, 3.81, 6.08]:
        _box("diffuser", Vector3(WALL_X + dx, ceiling - .029, PASSAGE_Z),
            Vector3(.574, .039, .359), Color("#fff4db"))
        _fixture_points.append(Vector3(WALL_X + dx, ceiling - .19, PASSAGE_Z))
    var direction_label := "Exit  •  Transfer" if _routes.size() > 1 else "Exit"
    _sign(Vector3(WALL_X - .143, PLATFORM_Y + 1.885, PASSAGE_Z), -1, direction_label, [], false)
    _sign(Vector3(end_x - .112, finish_y + 2.38, PASSAGE_Z), -1, _name, [], false)


func _seat(x: float, z: float, side: int) -> void:
    _box("furniture", Vector3(x, PLATFORM_Y+.439, z), Vector3(.438, .086, 1.64), Color("#785b46"), true)
    _box("furniture", Vector3(x+side*.184, PLATFORM_Y+.685, z), Vector3(.066, .399, 1.56), Color("#7e624b"))
    for dz in [-.58, .58]:
        _box("metal", Vector3(x, PLATFORM_Y+.197, z+dz), Vector3(.253, .392, .052), _girder)


func _litter(x: float, z: float) -> void:
    _box("furniture", Vector3(x, PLATFORM_Y+.381, z), Vector3(.405, .763, .414), Color("#474b4b"), true)
    _box("metal", Vector3(x, PLATFORM_Y+.781, z), Vector3(.458, .082, .459), Color("#646c6c"))
    _box("structure", Vector3(x, PLATFORM_Y+.827, z), Vector3(.266, .014, .231), Color("#252a2a"))


func _help_point(x: float, z: float, side: int) -> void:
    _box("metal", Vector3(x, PLATFORM_Y+1.027, z), Vector3(.129, 2.055, .156), Color("#8c9088"), true)
    _box("diffuser", Vector3(x, PLATFORM_Y+2.039, z), Vector3(.141, .209, .166), Color("#63c2eb"))
    _box("structure", Vector3(x-side*.084, PLATFORM_Y+1.30, z), Vector3(.068, .417, .245), Color("#bfbdac"))
    for dy in [-.092, .078]:
        _box("structure", Vector3(x-side*.127, PLATFORM_Y+1.30+dy, z),
            Vector3(.023, .043, .056), Color("#9b4b45") if dy > 0 else Color("#427673"))


func _add_public_fixtures() -> void:
    if _form == "island":
        for z in [-8.5, 8.5]:
            var face := Basis(Vector3.UP, PI if z > 0 else 0.0)
            var center := Vector3(0, PLATFORM_Y + 1.59, z)
            _notice_supports(center,face)
            _notice(center,face,"Platform safety","Stand behind the yellow strip")
        return
    for side: int in [-1, 1]:
        var x := side * (WALL_X - (.43 if _form == "dual" else .195))
        var face := Basis(Vector3.UP, -side * PI * .5)
        for z in [-5.90, 8.28]:
            var y := PLATFORM_Y + 1.69
            var center := Vector3(x, y, z)
            var no_wall := _style == "elevated" or _form == "dual"
            if no_wall:
                _notice_supports(center,face)
            var info := "Staten Island Ferry connection" if _stop_id == "S31" else "Station information"
            _notice(center, face, _name if z > 0 else "Platform safety", info if z > 0 else "Stand behind the yellow strip")
        if _style == "elevated":
            for z in [-25.8, 24.9]:
                _windscreen(side, z)
        elif _form != "dual":
            _wall_services(side)


func _notice_supports(center: Vector3, face: Basis) -> void:
    for side in [-.356, .356]:
        var foot := center + face * Vector3(side,-.81,-.068)
        _detail_box("metal",foot,Vector3(.080,1.56,.078),_girder)
        _detail_box("metal",foot + Vector3.DOWN * .752,Vector3(.129,.043,.125),_girder)


func _notice(center: Vector3, face: Basis, title: String, detail: String) -> void:
    _instance("metal",center,face.scaled_local(Vector3(.915,.648,.085)),Color("#505958"),true)
    _instance("structure",center + face * Vector3.BACK*.050,
        face.scaled_local(Vector3(.873,.595,.018)),Color("#323936"),true)
    _instance("wayfinding",center + face * Vector3(0,.179,.063),
        face.scaled_local(Vector3(.869,.211,.010)),Color("#182120"),true)
    _instance("wayfinding",center + face * Vector3(0,-.076,.063),
        face.scaled_local(Vector3(.819,.268,.012)),Color("#e9e5d7"),true)
    _notice_line(center + face * Vector3(0,.179,.079),face,title,.775,Color("#fffdf8"))
    _notice_line(center + face * Vector3(0,-.076,.079),face,detail,.752,Color("#24302b"))


func _notice_line(at: Vector3, face: Basis, text: String, width: float, color: Color) -> void:
    var font := _board_font()
    var pixels := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 31).x
    var line := _label(at,face,text,minf(.0039,width/maxf(pixels,1.0)),color,31,"FixtureNotice")
    line.outline_size = 0
    line.visibility_range_end = 24.0
    line.visibility_range_end_margin = 3.0


func _windscreen(side: int, z: float) -> void:
    var x := side * (WALL_X - .21)
    var center := Vector3(x,PLATFORM_Y+1.23,z)
    _detail_box("structure",center - Vector3.UP*.43,Vector3(.062,1.18,3.54),_girder.lightened(.17))
    for height in [-.99,.16,.81]:
        _detail_box("metal",center+Vector3.UP*height,Vector3(.132,.076,3.62),_girder.lightened(.19))
    for dz in [-1.77,0.0,1.77]:
        _detail_box("metal",center+Vector3.BACK*dz,Vector3(.132,1.84,.086),_girder)
    for dz in [-.886,.886]:
        _detail_box("windshield",center+Vector3(0,.495,dz),Vector3(.035,.59,1.69),
            Color("#7b999c"))


func _wall_services(side: int) -> void:
    var left := -_length*.5 + .52
    var right := _length*.5 - .52
    var x := side * (WALL_X - .122)
    var y := 3.338 if _style in ["vault","modern"] else 3.365
    var spans: Array[Vector2] = [Vector2(left,right)]
    if _connector_open and side > 0:
        spans = [Vector2(left,PASSAGE_Z - PASSAGE_WIDTH*.6),Vector2(PASSAGE_Z + PASSAGE_WIDTH*.6,right)]
    for span in spans:
        var z := (span.x+span.y)*.5
        var distance := span.y-span.x
        _box("metal",Vector3(x,y,z),Vector3(.067,.043,distance),_girder.lightened(.19))
        for i in range(ceili(span.x/4.11), floori(span.y/4.11)+1):
            _detail_box("metal",Vector3(x,y,i*4.11),Vector3(.083,.108,.073),_girder.lightened(.23))


func _add_platform_markers() -> void:
    var platforms := [0.0] if _form == "island" else [-(EDGE_X + WALL_X)*.5, (EDGE_X + WALL_X)*.5]
    var marker_y := 3.65 if _style in ["modern", "vault"] else 3.57
    for x: float in platforms:
        for z: float in [-11.7, 11.7]:
            var center := Vector3(x, marker_y, z)
            var backplate := _board_size(_name, _routes.size(), 3.02, true)
            _place_board(center, Basis.IDENTITY, backplate, false)
            _board_face(center, Basis.IDENTITY, _name, _routes, backplate, true)
            _board_face(center, Basis(Vector3.UP, PI), _name, _routes, backplate, true)
            for end: float in [-.30, .30]:
                _fixture_hanger(x + end * backplate.x, marker_y + backplate.y * .5, z)
            _platform_sign_count += 1


func _sign(center: Vector3, side: int, text: String, bullets: Array, historic: bool) -> void:
    var face := Basis(Vector3.UP, float(side) * PI * .5)
    var board := _board_size(text, bullets.size(), 3.40, false)
    _place_board(center, face, board, historic)
    _board_face(center, face, text, bullets, board, false)


func _board_size(text: String, routes: int, limit: float, overhead: bool) -> Vector2:
    var target_scale := .0053 if overhead else .0046
    var name_width := _board_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x * target_scale
    var wants_wrap := name_width > limit - .22 and text.contains(" ")
    var height := .46 if routes == 0 else .63
    if wants_wrap:
        height += .17
    var width := clampf(maxf(name_width + .23, float(routes) * .245 + .19), 1.05, limit)
    return Vector2(width, height)


func _place_board(center: Vector3, face: Basis, board: Vector2, historic: bool) -> void:
    var finish := Color("#27322c") if historic else Color("#191c20")
    _instance("wayfinding", center, face.scaled_local(Vector3(board.x, board.y, .056)), finish)
    if historic:
        for edge: float in [-1, 1]:
            _instance("wayfinding", center + face * Vector3(0, edge * (board.y*.5 - .024), .034),
                face.scaled_local(Vector3(board.x - .035, .023, .019)), _tint.lightened(.39))


func _board_face(center: Vector3, face: Basis, text: String, routes: Array, board: Vector2, overhead: bool) -> void:
    var glyph_scale := .0053 if overhead else .0046
    var usable := board.x - .23
    var size := _board_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x
    var wrapped := _wrap_sign(text) if size * glyph_scale > usable and text.contains(" ") else text
    var widest := 1.0
    for line in wrapped.split("\n"):
        var pixels := _board_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x
        widest = maxf(widest, pixels)
    if "\n" in wrapped:
        glyph_scale = minf(glyph_scale, .00465)
    glyph_scale = minf(glyph_scale, usable / widest)
    var title_y := .104 if not routes.is_empty() else 0.0
    var label := _label(center + face * Vector3(0, title_y, .043), face, wrapped, glyph_scale,
        Color("#fffdf8"), BOARD_FONT_SIZE, "PlatformMarker" if overhead else "StationBoard")
    label.set_meta("station_text", text)
    if routes.is_empty():
        return
    var step := minf(.246, (board.x - .17) / float(routes.size()))
    var marker := minf(.196, step - .025)
    for i in routes.size():
        var code: String = routes[i]
        var offset := (float(i) - float(routes.size() - 1) * .5) * step
        var location := center + face * Vector3(offset, -.5 * board.y + .137, .047)
        var word := "SIR" if code == "SI" else code
        var shape := face * Basis(Vector3.RIGHT, PI * .5)
        var dimensions := Vector3(marker, .020, marker)
        var kind := "badge"
        if code in EXPRESS_MARKERS:
            kind = "express_badge"
            shape = face * Basis(Vector3.BACK, PI * .25)
            dimensions = Vector3(marker*.71, marker*.71, .020)
            word = code.left(1)
        _instance(kind, location, shape.scaled_local(dimensions), Color(ROUTE_COLORS[code]))
        var text_size := 27 if code == "SI" else 34
        var text_scale := marker / 54.0 if code == "SI" else marker / 42.0
        var glyph := _label(location + face * Vector3.BACK * .017, face, word, text_scale,
            Color("#101317") if code in DARK_TEXT else Color.WHITE, text_size, "RouteBadge")
        glyph.set_meta("route_id", code)


func _wrap_sign(text: String) -> String:
    var words := text.split(" ", false)
    var best := text
    var narrowest := INF
    for cut in range(1, words.size()):
        var left := " ".join(words.slice(0, cut))
        var right := " ".join(words.slice(cut))
        var width := maxf(_board_font().get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x,
            _board_font().get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x)
        if width < narrowest:
            best = left + "\n" + right
            narrowest = width
    return best


static func _board_font() -> Font:
    return ThemeDB.get_fallback_font()


func _label(at: Vector3, face: Basis, value: String, scale: float, tint: Color, points: int, label_prefix: String) -> Label3D:
    var label := Label3D.new()
    label.name = "%s%03d" % [label_prefix, _label_count]
    _label_count += 1
    label.text = value
    label.transform = Transform3D(face, at)
    label.font = _board_font()
    label.font_size = points
    label.pixel_size = scale
    label.modulate = tint
    label.outline_size = 1
    label.outline_modulate = tint.darkened(.62)
    label.double_sided = false
    label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    label.visibility_range_end = BOARD_CULL_DISTANCE
    label.visibility_range_end_margin = 5.0
    _kit.add_child(label)
    return label


func _solid(at: Vector3, size: Vector3, roll: float = 0.0) -> void:
    var part := CollisionShape3D.new()
    if not _box_shapes.has(size):
        var box := BoxShape3D.new()
        box.size = size
        _box_shapes[size] = box
    part.shape = _box_shapes[size]
    part.transform = Transform3D(Basis(Vector3.BACK, roll), at)
    _physics.add_child(part)


func _box(kind: String, at: Vector3, size: Vector3, tint: Color, solid: bool = false, roll: float = 0.0) -> void:
    _instance(kind, at, Basis(Vector3.BACK, roll).scaled_local(size), tint)
    if solid:
        _solid(at, size, roll)


func _detail_box(kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    _instance(kind, at, Basis.IDENTITY.scaled_local(size), tint, true)


func _instance(kind: String, at: Vector3, frame: Basis, tint: Color, detail := false) -> void:
    var key := "%s@%d" % [kind, floori(at.z / DETAIL_CELL)] if detail else kind
    if not _batches.has(key):
        _batches[key] = [[], []]
    _batches[key][0].append(Transform3D(frame, at))
    _batches[key][1].append(tint)


func _commit_batches() -> void:
    var linear_rendering := RenderingServer.get_current_rendering_method() != "gl_compatibility"
    var detail_instances := 0
    var detail_batches := 0
    for key: String in _batches:
        var detail := key.contains("@")
        var kind := key.get_slice("@", 0)
        var pack: Array = _batches[key]
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.use_colors = true
        batch.mesh = _base_mesh(kind)
        batch.instance_count = pack[0].size()
        var lit := linear_rendering and kind != "diffuser"
        for i in batch.instance_count:
            batch.set_instance_transform(i, pack[0][i])
            var tint: Color = pack[1][i]
            batch.set_instance_color(i, tint.srgb_to_linear() if lit else tint)
        var obj := MultiMeshInstance3D.new()
        obj.name = "Detail%d%s" % [detail_batches, kind.capitalize()] if detail else kind.capitalize()
        obj.multimesh = batch
        obj.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not detail and kind in SHADOW_BATCHES
            else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
        if detail:
            obj.visibility_range_end = DETAIL_CULL_DISTANCE
            obj.visibility_range_end_margin = 7.0
            detail_instances += batch.instance_count
            detail_batches += 1
        elif kind in ["badge", "express_badge"]:
            obj.visibility_range_end = BOARD_CULL_DISTANCE + _length*.3
        _kit.add_child(obj)
    set_meta("station_detail_instances", detail_instances)
    set_meta("station_detail_batches", detail_batches)
    _batches.clear()


static func _base_mesh(kind: String) -> PrimitiveMesh:
    if _bases.has(kind):
        return _bases[kind] as PrimitiveMesh
    var mesh: PrimitiveMesh = CylinderMesh.new() if kind == "badge" else BoxMesh.new()
    if mesh is CylinderMesh:
        mesh.radial_segments = 20
        mesh.rings = 1
        mesh.top_radius = .5
        mesh.bottom_radius = .5
        mesh.height = 1.0
    if kind == "tactile":
        var material := ShaderMaterial.new()
        var shader := Shader.new()
        shader.code = TACTILE_SHADER
        material.shader = shader
        mesh.material = material
    elif kind == "fence":
        var material := ShaderMaterial.new()
        var shader := Shader.new()
        shader.code = FENCE_SHADER
        material.shader = shader
        mesh.material = material
    elif kind in ["windshield", "train_shed"]:
        var material := StandardMaterial3D.new()
        material.vertex_color_use_as_albedo = true
        material.albedo_color = Color(1.0,1.0,1.0,.61 if kind == "train_shed" else .48)
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
        material.roughness = .28
        mesh.material = material
    elif kind in ["tile", "large_tile", "brick", "floor"]:
        if _surface_shader == null:
            _surface_shader = Shader.new()
            _surface_shader.code = SURFACE_SHADER
        var surface := ShaderMaterial.new()
        surface.shader = _surface_shader
        var period := Vector2(.1524, .1524)
        if kind == "large_tile":
            period = Vector2(.6096, .3048)
        elif kind == "brick":
            period = Vector2(.2286, .0762)
        elif kind == "floor":
            period = Vector2(.4472, .6056)
        surface.set_shader_parameter("tile_size", period)
        surface.set_shader_parameter("floor_tiles", kind == "floor")
        surface.set_shader_parameter("stagger", kind in ["brick", "floor"])
        mesh.material = surface
    else:
        var surface := StandardMaterial3D.new()
        surface.vertex_color_use_as_albedo = true
        var is_metal := kind in ["metal", "metal_column"]
        surface.roughness = .39 if is_metal else .73
        surface.metallic = .56 if is_metal else .04
        if kind in ["diffuser", "badge", "express_badge", "wayfinding"]:
            surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mesh.material = surface
    _bases[kind] = mesh
    return mesh
