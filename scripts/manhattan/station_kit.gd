extends Node3D

const Rock := preload("res://scripts/manhattan/rockefeller_station.gd")
var _rock := false
const Stillwell := preload("res://scripts/manhattan/stillwell.gd")
## Public station templates. Real names/services, illustrative architecture.

const BrightonLocal := preload("res://scripts/manhattan/brighton_local_headhouse.gd")
const Lenox145 := preload("res://scripts/manhattan/lenox_145_public_access.gd")
const Newkirk := preload("res://scripts/manhattan/newkirk_headhouse.gd")
const ChambersMezzanine := preload("res://scripts/manhattan/chambers_mezzanine.gd")
const LineOneArt := preload("res://scripts/manhattan/line_one_station_art.gd")
const VarickArt := preload("res://scripts/manhattan/varick_station_art.gd")
const GreenwichArt := preload("res://scripts/manhattan/greenwich_station_art.gd")
const ChelseaArt := preload("res://scripts/manhattan/chelsea_station_art.gd")
const PennArt := preload("res://scripts/manhattan/penn_approach_station_art.gd")
const MidtownArt := preload("res://scripts/manhattan/midtown_station_art.gd")
const TimesSquareArt := preload("res://scripts/manhattan/times_square_station_art.gd")
const EarlyIrtArt := preload("res://scripts/manhattan/original_irt_station_art.gd")
const WestFourth := preload("res://scripts/manhattan/west_fourth_mezzanine.gd")
const East53 := preload("res://scripts/manhattan/east_fifty_third.gd")
const HoytCore := preload("res://scripts/manhattan/hoyt_public_core.gd")
const CulverLocal := preload("res://scripts/manhattan/culver_local_platforms.gd")
const ChurchAv := preload("res://scripts/manhattan/church_av_public.gd")
const BryantGalleries := preload("res://scripts/manhattan/bryant_park_galleries.gd")
const City := preload("res://scripts/manhattan/city_scope.gd")

const TRACK_X := 1.905
const PLATFORM_Y := 1.0922
const TIMES_SQUARE_SHUTTLE_TRACK_OFFSET := 28.0 * .3048 * .5 + 1.43
const ARCHER_TOP_Z := -29.0
const ARCHER_BOTTOM_Z := -55.0
const ARCHER_SHAFT_EDGE := 1.53
const ARCHER_MEZZANINE_RISE := 3.489325 # MTA public escalator asset inventory ES434 and ES435.
const ARCHER_EXIT_Z := -18.0
const ARCHER_EXIT_HALF := 1.26
const ARCHER_EXIT_RUN := 10.02
const JAMAICA_BRANCH_X := 11.60
const JAMAICA_SHAFT_TOP_Z := -31.0
const JAMAICA_SHAFT_BOTTOM_Z := -65.0



const TRACK_SLAB_TOP := -.48
const TRACK_SLAB_THICKNESS := .28
const EDGE_X := TRACK_X + 1.43
# Track-center to curb in the modeled straight F berths, not a field measurement.
const INNER_COPING_GAPS := {"D17":1.604,"D18":1.604,"D19":1.604,"F22":1.604,"F23":1.604}
const WALL_X := 6.63
const OUTER_TRACK_X := WALL_X + 1.42
const PASSAGE_Z := -18.0
const PASSAGE_WIDTH := 2.52
const LANDING_X := 14.38
const LANDING_RISE := 1.17
const CORTLANDT_WEST_Z := 76.0
const CORTLANDT_OUTDOOR_STAIRS := ["row-ma73~3htz.pk28","row-hfs7_e66a~57ic"]
const FIXTURE_LIGHT_COUNT := 8
const FIXTURE_CULL_DISTANCE := 22.0
const SHADOW_REACH := 11.0
const SHADOW_SWITCH_MARGIN := 5.3
const DETAIL_CELL := 32.0
const DETAIL_CULL_DISTANCE := 59.0
const BOARD_CULL_DISTANCE := 94.0
const BOARD_FONT_SIZE := 48
const BADGE_ROW_PITCH := .205
const EXPRESS_MARKERS := ["6X", "7X", "FX"]
const SHADOW_BATCHES := ["column", "metal_column", "furniture", EarlyIrtArt.IRON, TimesSquareArt.PLATFORM_STEEL]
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
var _newkirk_headhouse := false
var _brighton_public_z := INF
var _lenox_145_sills := {}
var _open_four_tracks := false
var _subway_four_tracks := false
var _raised_passage := false
var _carroll_tracks := false
var _pelham_tracks := false
var _willets_center := NAN
var _flushing_flyover := 0.0
var _flushing_flyover_x := 0.0
var _four_track_widths := Vector2.ZERO
var _platform_shift := 0.0
var _edge_x := EDGE_X
var _inner_coping_x := NAN
var _wall_x := WALL_X
var _landing_x := LANDING_X
var _track_offset := 1.905
var _island_coping_clearance := 1.43
var _island_mezzanine := false
var _public_platform_curve: CulverLocal.Section
var _curved_batches: Dictionary[String,SurfaceTool] = {}
var _bypass_offset := 0.0
var _continuous_band := true
var _crosswalk := false
var _archer_deck := 0
var _jamaica_mezzanine := false
var _west_fourth_lower := false
var _west_fourth_upper := false
var _east_53_irt := false
var _east_53_ind := false
var _bryant_galleries: Dictionary = {}
var _connector_open := true
var _column_free := false
var _length := 167.0
var _stagger := 0.0
var _tint := Color("#587366")
var _stone := Color("#847d73")
var _finish := Color("#e5ddcb")
var _times_finish: Dictionary = {}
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
    var id := _configure_boarding_geometry(station,profile)
    _choose_palette(station, profile, id)

    if _stop_id == "D43":
        _form = "terminal"
        _crosswalk = true
        Stillwell.build(self)
    elif _church_deck()!=null:
        _church_passenger_decks()
    else:
        if _style == "elevated":
            _elevated()
        else:
            _roof()
            _track_tray(int(profile.get("tracks", 4)))
        if _form == "island":
            _island()
            for side in [-1,1]:
                _wall_segment(side, -_length*.5, _length*.5, 2.104, 4.208)
                if _style == "modern":
                    _box("large_tile", Vector3(side * (_arc_half_span() - .15), 4.432, 0),
                        Vector3(.071, .482, _length), _finish)
        else:
            for side in [-1, 1]:
                _platform(side)
                if _style != "elevated" and _form != "dual":
                    _liner(side)
            if _form == "mixed":
                _island(_bypass_offset)
            elif _form == "dual":
                if _pelham_tracks:
                    _landing = Vector3((_edge_x+_wall_x)*.5,PLATFORM_Y,passage_z(_stop_id))
                    if _style!="elevated": _pelham_station_wall()
                elif not _open_four_tracks:
                    _outer_tracks(int(profile.get("tracks",4)),bool(profile.get("running_outer_tracks",false)))
            elif _connector_open and not _raised_passage:
                _concourse()
            else:
                _landing = Vector3.INF
    if is_finite(_willets_center): _willets_island()
    if _flushing_flyover>0.0: _flushing_upper_tracks()
    if _crosswalk: _platform_subway()
    if not _bryant_galleries.is_empty(): BryantGalleries.build(self,_bryant_galleries)
    if _form=="side" and _bypass_offset>0.0 and _four_track_widths.x==0.0: _bypass_partition()
    if _rock:
        Rock.build(self,profile.rock_doors)
        _landing=Vector3.INF
    elif _raised_passage: _mezzanine_over_tracks()
    if _times_two_levels():
        var lower := _landing
        _mezzanine_over_tracks()
        set_meta("times_upper",_landing)
        _landing = lower
    if _west_fourth_lower:
        WestFourth.build_lower(self,PLATFORM_Y)
        _landing = Vector3.INF
    if _east_53_ind:
        East53.build_ind(self,PLATFORM_Y,profile.get("east_53_side_exit",{}))
        _landing = East53.street_mouth(PLATFORM_Y)
    if _crosswalk and _stop_id == LineOneArt.CHAMBERS:
        ChambersMezzanine.build(self,PLATFORM_Y)
    if _stop_id == "138" and _connector_open and _crosswalk and _length*.5>CORTLANDT_WEST_Z+2.0:
        _cortlandt_west_landing()
    if _archer_deck > 0:
        _archer_shaft_guards()
        _archer_mezzanine()
    if _stop_id != "D43" and _church_deck()==null:
        _add_platform_markers()
        _add_public_fixtures()
    _commit_batches()
    _box_shapes.clear()
    if _public_platform_curve != null:
        for i in _fixture_points.size():
            _fixture_points[i] = _public_platform_curve.bend(_fixture_points[i])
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
    if id == LineOneArt.WTC:
        set_meta("station_art","cortlandt_marble_and_steel")
    elif id == LineOneArt.CHAMBERS:
        set_meta("station_art","chambers_steel_and_faience")
    elif id == VarickArt.FRANKLIN:
        set_meta("station_art","franklin_terrazzo_and_tiles")
    elif id == VarickArt.CANAL:
        set_meta("station_art","canal_glazed_tile_and_chapel")
    elif id == GreenwichArt.HOUSTON:
        set_meta("station_art","houston_h_tiles")
    elif id == GreenwichArt.STONEWALL:
        set_meta("station_art","stonewall_heritage_tiles")
    elif id == ChelseaArt.FOURTEENTH:
        set_meta("station_art","fourteenth_trackside_faience")
    elif id == ChelseaArt.EIGHTEENTH:
        set_meta("station_art","eighteenth_two_tile_eras")
    elif id == PennArt.TWENTY_THIRD:
        set_meta("station_art","twenty_third_olive_and_terracotta")
    elif id == PennArt.TWENTY_EIGHTH:
        set_meta("station_art","twenty_eighth_hexagonal_faience")
    elif id == MidtownArt.PENN:
        set_meta("station_art","penn_faience_and_floor_grid")
    elif not _times_finish.is_empty():
        set_meta("station_art",_times_finish.art)
    elif id == EarlyIrtArt.FIFTIETH:
        set_meta("station_art","fiftieth_blue_ceramic_and_iron")
    elif id == EarlyIrtArt.COLUMBUS:
        set_meta("station_art","columbus_roman_brick_and_ships")
    elif has_meta("station_art"):
        remove_meta("station_art")



func _configure_boarding_geometry(station: Dictionary, profile: Dictionary) -> String:
    _name = str(station.get("name", station.get("stop_name", "Station")))
    var id := str(station.get("id", station.get("stop_id", "")))
    _stop_id = id
    _rock = profile.has("rock_doors")
    _routes = _normalize_routes(station.get("routes", profile.get("routes", [])))
    _style = _choose_style(station, profile, id)
    _setting = _deck_setting(station, profile)
    _form = str(profile.get("form", "side"))
    _newkirk_headhouse = bool(profile.get("newkirk_headhouse",false))
    _brighton_public_z = float(profile.get("brighton_local_street",INF))
    _lenox_145_sills = profile.get("lenox_145_sills",{})
    var culver := bool(profile.get("culver_tracks",false))
    _open_four_tracks = bool(profile.get("brighton_tracks",false)) or (culver and _style=="elevated")
    _four_track_widths = profile.get("four_track_widths",Vector2.ZERO)
    _subway_four_tracks = bool(profile.get("fourth_tracks",false)) or (culver and _style!="elevated") or _four_track_widths.x>0.0
    _carroll_tracks = culver and id=="F21"
    _pelham_tracks = bool(profile.get("pelham_tracks",profile.get("reversible_center",false)))
    _willets_center = float(profile.get("willets_center",NAN))
    _flushing_flyover = float(profile.get("flushing_flyover",0.0))
    _flushing_flyover_x = float(profile.get("flushing_flyover_x",0.0))
    _platform_shift = float(profile.get("platform_shift",0.0))
    _edge_x = EDGE_X+_platform_shift
    _wall_x = WALL_X+_platform_shift
    _landing_x = LANDING_X if _subway_four_tracks or culver else LANDING_X+_platform_shift
    _track_offset = float(profile.get("through_offset",1.905))
    _island_coping_clearance = float(profile.get("island_coping_clearance_m",1.43))
    _island_mezzanine = bool(profile.get("island_mezzanine",false))
    _public_platform_curve = profile.get("public_platform_curve")
    _bypass_offset = float(profile.get("bypass_offset",0.0))
    if _four_track_widths.x>0.0:
        if _form=="dual":
            _track_offset = _four_track_widths.x
            _edge_x = _four_track_widths.x+1.43
            _wall_x = _four_track_widths.y-1.43
            _platform_shift = (_wall_x+_edge_x)*.5-5.28
        else:
            _track_offset = _four_track_widths.y
            _bypass_offset = _four_track_widths.x
            _landing_x = LANDING_X+_platform_shift
    if _hoyt_core():
        _edge_x = HoytCore.INNER_EDGE
        _wall_x = HoytCore.OUTER_EDGE
        _platform_shift = (_wall_x+_edge_x)*.5-5.28
    if _pelham_tracks and _form=="dual":
        _edge_x = 1.43
        _wall_x = _track_offset-1.43
        _platform_shift = (_wall_x+_edge_x)*.5-5.28
    _continuous_band = bool(profile.get("continuous_band",true))
    _connector_open = bool(profile.get("connector_open",true))
    _column_free = bool(profile.get("column_free",false))
    if _form == "island" and _track_offset < 3.4:
        _form = "side"
    if _style == "elevated" and not (_open_four_tracks or _pelham_tracks):
        _form = "side"
    var requested_coping := float(profile.get("inner_coping_gap_m",NAN))
    var can_move_inner_face := _form in ["side","dual"] and (_style!="elevated" or (culver and _form=="side"))
    var has_inner_coping := is_finite(requested_coping) and can_move_inner_face
    _inner_coping_x = _track_offset+requested_coping if has_inner_coping else NAN
    set_meta("stair_bounds",[])
    _raised_passage = (_island_mezzanine or bool(profile.get("public_mezzanine",false)) \
        or (_subway_four_tracks and id!=MidtownArt.TIMES and (_form=="dual" or _carroll_tracks))) and _connector_open
    _west_fourth_lower = bool(profile.get("west_fourth_mezzanine",false)) and _stop_id==WestFourth.LOWER
    _west_fourth_upper = bool(profile.get("west_fourth_mezzanine",false)) and _stop_id==WestFourth.UPPER
    _east_53_irt = bool(profile.get("east_53_mezzanine",false)) and _stop_id==East53.LOCAL
    _east_53_ind = bool(profile.get("east_53_mezzanine",false)) and _stop_id==East53.IND
    _bryant_galleries = profile.get("bryant_galleries",{}) if _stop_id==BryantGalleries.STATION else {}
    _crosswalk = _connector_open and profile.get("city_walk",false) and not _raised_passage and not _west_fourth_lower \
        and not _east_53_ind and not profile.get("no_platform_crossover",false)
    _archer_deck = int(profile.get("archer_deck",0))
    _jamaica_mezzanine = bool(profile.get("jamaica_mezzanine",false))
    var nominal := 166.0 if _is_numbered() else 182.0
    _length = clampf(float(profile.get("platform_m", profile.get("length", station.get("platform_m", nominal)))), 100.0 if id=="902" else 145.0, 187.0)
    _stagger = float(profile.get("platform_stagger_m",0.0))
    return id


func preview_boarding_geometry(station: Dictionary, profile: Dictionary, frame: Transform3D) -> Dictionary:
    _configure_boarding_geometry(station, profile)
    if _stop_id == "D43":
        _form = "terminal"
        _crosswalk = true
    if _crosswalk:
        _store_stair_bounds()
    return _boarding_geometry(frame)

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
    fixture_tint = _times_finish.get("light",fixture_tint)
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


func boarding_geometry() -> Dictionary:
    return _boarding_geometry(global_transform)


func _boarding_geometry(frame: Transform3D) -> Dictionary:
    var edge := _track_offset-_island_coping_clearance if _form=="island" else _boarding_inner_edge()
    var geometry := {"stair_bounds":get_meta("stair_bounds",[]),"frame":frame,
        "form":_form,"edge":edge,
        "island_edge":maxf(0.0,_bypass_offset-1.43),"outer":_wall_x,"half_length":.5*_length}
    if _stagger>0.0: geometry["stagger_m"] = _stagger
    if is_finite(_willets_center):
        geometry["platform_spans"] = [Vector2(-_wall_x,-_edge_x),_willets_edges()]
    if _stop_id=="D43": geometry["platform_spans"] = Stillwell.decks()
    if _church_deck()!=null: geometry["platform_spans"] = _church_deck().spans
    if _hoyt_core():
        geometry["platform_spans"] = [Vector2(-_wall_x,-_edge_x),Vector2(_edge_x,_wall_x)]
    if _public_platform_curve != null:
        geometry["to_coordinates"] = _public_platform_curve.world_to_flat.bind(frame)
        geometry["from_coordinates"] = _public_platform_curve.flat_to_world.bind(frame)
        geometry["basis_at"] = _public_platform_curve.world_basis.bind(frame)
    return geometry


func walk_spawn(side: int = 1) -> Vector3:
    if _stop_id=="D43": return Vector3(4.85,PLATFORM_Y+.024,66.0)
    if _church_deck()!=null:
        var span: Vector2 = _church_deck().spans[0 if side<0 else 1]
        return _public_platform_curve.bend(Vector3((span.x+span.y)*.5,PLATFORM_Y+.024,0))
    var flank := -1.0 if side<0 else 1.0
    var flat := Vector3(-.69,PLATFORM_Y+.024,0) if _form=="island" else \
        Vector3(flank*(_edge_x+_wall_x)*.5,PLATFORM_Y+.024,_platform_center_z(flank))
    return _curve_pose(flat,Basis.IDENTITY).origin


func spawn_local() -> Vector3:
    return walk_spawn()


func transfer_landing() -> Vector3:
    if not _landing.is_finite(): return _landing
    return _curve_pose(_landing,Basis.IDENTITY).origin


func east_53_transfer_mouth() -> Vector3:
    return East53.transfer_mouth(_east_53_irt,SUBWAY_FLOOR,PLATFORM_Y)


func east_53_walk_points(side: int) -> PackedVector3Array:
    return East53.walk_points(_east_53_irt,side,PLATFORM_Y,SUBWAY_FLOOR,HALL_HALF,RUN)


func west_fourth_transfer_mouth() -> Vector3:
    return WestFourth.transfer_mouth(_west_fourth_upper,SUBWAY_FLOOR)


func west_fourth_walk_points(side: int) -> PackedVector3Array:
    return WestFourth.walk_points(_west_fourth_upper,side,PLATFORM_Y,SUBWAY_FLOOR,_hall_z(),RUN)


func archer_z_sign() -> float:
    return jamaica_z_sign(global_basis) if _jamaica_mezzanine else 1.0


static func jamaica_z_sign(frame: Basis) -> float:
    return 1.0 if frame.z.x>=0.0 else -1.0


func archer_transfer_landing() -> Vector3:
    if _jamaica_mezzanine:
        var facing := archer_z_sign()
        if _archer_deck > 0:
            return Vector3(JAMAICA_BRANCH_X,PLATFORM_Y+City.JAMAICA_E_TO_MEZZANINE,(ARCHER_EXIT_Z-ARCHER_EXIT_HALF)*facing)
        return Vector3(0,PLATFORM_Y,JAMAICA_SHAFT_BOTTOM_Z*facing)
    return Vector3(0,PLATFORM_Y,ARCHER_TOP_Z if _archer_deck > 0 else ARCHER_BOTTOM_Z)


func _archer_shaft_guards() -> void:
    var aperture := _archer_aperture()
    var span := aperture.size.y
    var rails := Color("#6a747a")
    var z := aperture.get_center().y
    for side: float in [-1,1]:
        var x := side*(ARCHER_SHAFT_EDGE+.064)
        _box("metal",Vector3(x,PLATFORM_Y+.485,z),Vector3(.138,.97,span),rails,true)
    _box("metal",Vector3(0,PLATFORM_Y+.485,aperture.position.y-.066),
        Vector3(ARCHER_SHAFT_EDGE*2+.24,.97,.132),rails,true)
    if _jamaica_mezzanine:
        _box("metal",Vector3(0,PLATFORM_Y+.485,aperture.end.y+.066),
            Vector3(ARCHER_SHAFT_EDGE*2+.24,.97,.132),rails,true)


func _shaft_slab(kind: String, at: Vector3, size: Vector3, tint: Color, solid: bool,
        aperture: Rect2) -> void:
    var low := at-size*.5
    var high := at+size*.5
    var near := maxf(low.z,aperture.position.y)
    var far := minf(high.z,aperture.end.y)
    if far <= near or high.x <= aperture.position.x or low.x >= aperture.end.x:
        _box(kind,at,size,tint,solid)
        return
    var spans := [Rect2(low.x,low.z,size.x,near-low.z),Rect2(low.x,far,size.x,high.z-far),
        Rect2(low.x,near,aperture.position.x-low.x,far-near),
        Rect2(aperture.end.x,near,high.x-aperture.end.x,far-near)]
    for plank: Rect2 in spans:
        if plank.size.x < .003 or plank.size.y < .003: continue
        var mid := plank.get_center()
        _box(kind,Vector3(mid.x,at.y,mid.y),Vector3(plank.size.x,size.y,plank.size.y),tint,solid)


func _archer_aperture() -> Rect2:
    var facing := archer_z_sign()
    var start := JAMAICA_SHAFT_BOTTOM_Z*facing if _jamaica_mezzanine else ARCHER_BOTTOM_Z
    var finish := JAMAICA_SHAFT_TOP_Z*facing if _jamaica_mezzanine else ARCHER_TOP_Z
    return Rect2(-ARCHER_SHAFT_EDGE,minf(start,finish),ARCHER_SHAFT_EDGE*2,absf(finish-start))


func _station_slab(kind: String, at: Vector3, size: Vector3, tint: Color, solid: bool) -> void:
    if _archer_deck > 0:
        _shaft_slab(kind,at,size,tint,solid,_archer_aperture())
    else:
        _box(kind,at,size,tint,solid)


func _ceiling_slab(kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    if _rock:
        Rock.ceiling(self,kind,at,size,tint)
    elif not _bryant_galleries.is_empty():
        BryantGalleries.ceiling(self,_bryant_galleries,kind,at,size,tint)
    elif _raised_passage or _times_two_levels():
        if _has_times_square_mezzanine_liner():
            _times_square_mezzanine_soffit(kind,at,size,tint)
        else:
            var z := _mezzanine_z()-HALL_HALF-.13
            _shaft_slab(kind,at,size,tint,false,Rect2(-_wall_x-.55,z,2.0*_wall_x+1.10,2.0*HALL_HALF+RUN+.26))
    elif _east_53_ind:
        East53.ceiling(self,kind,at,size,tint)
    elif _west_fourth_lower:
        WestFourth.lower_ceiling(self,kind,at,size,tint)
    elif _archer_deck < 0:
        _shaft_slab(kind,at,size,tint,false,_archer_aperture())
    elif _archer_deck > 0:
        var facing := archer_z_sign()
        var a := (ARCHER_EXIT_Z-.16)*facing
        var b := (ARCHER_EXIT_Z+ARCHER_EXIT_RUN+1.70)*facing
        var cut := Rect2(-ARCHER_EXIT_HALF-.13,minf(a,b),2*ARCHER_EXIT_HALF+.26,absf(b-a))
        if _jamaica_mezzanine:
            var shaft := _archer_aperture()
            var split := (JAMAICA_SHAFT_TOP_Z+ARCHER_EXIT_Z)*facing*.5
            _clip_ceiling(kind,at,size,tint,-INF,split,shaft if facing>0 else cut)
            _clip_ceiling(kind,at,size,tint,split,INF,cut if facing>0 else shaft)
        else:
            _shaft_slab(kind,at,size,tint,false,cut)
    else:
        _box(kind,at,size,tint)


func _clip_ceiling(kind: String, at: Vector3, size: Vector3, tint: Color,
        from: float, to: float, opening: Rect2) -> void:
    var low := maxf(at.z-size.z*.5,from)
    var high := minf(at.z+size.z*.5,to)
    if high-low<=.002: return
    _shaft_slab(kind,Vector3(at.x,at.y,(low+high)*.5),Vector3(size.x,size.y,high-low),tint,false,opening)


static func archer_street_landing(jamaica := false, facing := 1.0) -> Vector3:
    var rise := City.JAMAICA_E_TO_MEZZANINE if jamaica else ARCHER_MEZZANINE_RISE
    return Vector3(LANDING_X,PLATFORM_Y+rise,ARCHER_EXIT_Z*facing)


func _archer_mezzanine() -> void:
    var facing := archer_z_sign()
    _landing = archer_street_landing(_jamaica_mezzanine,facing)
    var high := _landing.y
    var rise := high-PLATFORM_Y
    var upper_z := (ARCHER_EXIT_Z+ARCHER_EXIT_HALF)*facing
    var lower_z := upper_z+ARCHER_EXIT_RUN*facing
    var width := ARCHER_EXIT_HALF*2.0
    var step_count := ceili(rise/.16)
    for step in step_count:
        var t := (float(step)+.5)/step_count
        var at := Vector3(0,lerpf(high,PLATFORM_Y,t),lerpf(upper_z,lower_z,t))
        _box("structure",at-Vector3.UP*.083,Vector3(width,.166,ARCHER_EXIT_RUN/step_count+.005),_stone)
        _box("metal",at+Vector3(0,.006,ARCHER_EXIT_RUN/step_count*.36*facing),Vector3(width-.11,.010,.030),Color("#cba64a"))
    var angle := atan2(rise,ARCHER_EXIT_RUN)*facing
    var basis := Basis(Vector3.RIGHT,angle)
    var ramp := Vector3(0,(high+PLATFORM_Y)*.5,(upper_z+lower_z)*.5)
    _solid(ramp-basis.y*.072,Vector3(width,.144,Vector2(ARCHER_EXIT_RUN,rise).length()+.03))
    (_physics.get_child(-1) as CollisionShape3D).basis = basis
    var landing_x := LANDING_X
    var span := landing_x+ARCHER_EXIT_HALF
    var middle := (landing_x-ARCHER_EXIT_HALF)*.5
    _box("floor",Vector3(middle,high-.115,_landing.z),Vector3(span,.23,width),_stone,true)
    _box("structure",Vector3(middle,high+2.67,_landing.z),Vector3(span,.162,width+.26),_stone)
    var far_wall := (ARCHER_EXIT_Z-ARCHER_EXIT_HALF-.055)*facing
    if _jamaica_mezzanine:
        # Keep a separate doorway from the same paid hall for J/Z and the street.
        var left := JAMAICA_BRANCH_X-1.49
        var right := JAMAICA_BRANCH_X+1.49
        _box("tile",Vector3((left-ARCHER_EXIT_HALF)*.5,high+1.29,far_wall),
            Vector3(left+ARCHER_EXIT_HALF,2.58,.11),_finish,true)
        _box("tile",Vector3((right+landing_x)*.5,high+1.29,far_wall),
            Vector3(landing_x-right,2.58,.11),_finish,true)
    else:
        _box("tile",Vector3(middle,high+1.29,far_wall),Vector3(span,2.58,.11),_finish,true)
    _box("tile",Vector3((landing_x+ARCHER_EXIT_HALF)*.5,high+1.29,upper_z+.055*facing),
        Vector3(landing_x-ARCHER_EXIT_HALF,2.58,.11),_finish,true)
    for side: float in [-1,1]:
        var x := side*(ARCHER_EXIT_HALF+.047)
        var height := high-PLATFORM_Y+2.50
        _box("tile",Vector3(x,PLATFORM_Y+height*.5,(upper_z+lower_z)*.5),
            Vector3(.094,height,ARCHER_EXIT_RUN),_finish,true)
        _box("metal",Vector3(x-side*.088,ramp.y+.922,ramp.z),Vector3(.048,.052,ARCHER_EXIT_RUN),_girder)
    for x: float in [1.12,4.52,8.94,12.62]:
        _box("diffuser",Vector3(x,high+2.56,_landing.z),Vector3(.66,.035,.23),Color("#fff5df"))
        _fixture_points.append(Vector3(x,high+2.37,_landing.z))



func _platform_center_z(side: float) -> float:
    return -side*_stagger


func _shell_length() -> float:
    return _length+2.0*_stagger


static func four_track_landing(id: String, outer: float, stagger: float) -> Vector3:
    var z := 0.0 if stagger>0.0 else passage_z(id)
    return Vector3(outer+1.72+3.51+.96,PLATFORM_Y+LANDING_RISE,z)


func _times_two_levels() -> bool:
    return _stop_id==MidtownArt.TIMES and _crosswalk and _four_track_widths.x>0.0


func _mezzanine_z() -> float:
    if _times_two_levels(): return -48.0
    if _church_deck()!=null: return _church_deck().landing(0).z
    return four_track_landing(_stop_id,_four_track_widths.y,_stagger).z


var times_cabs: Array[Node3D] = []

# Paired platform lifts beside the paid stair heads. The shaft dimensions
# and offsets are game fits. The cabin opens on opposite sides at each stop.
func _times_cab(x: float,z: float,high: float) -> void:
    var cabin := Node3D.new()
    cabin.name = "PlatformLift"+str(times_cabs.size()+1)
    add_child(cabin)
    times_cabs.append(cabin)
    cabin.position = Vector3(x,PLATFORM_Y,z+HALL_HALF+1.)
    var rise := high-PLATFORM_Y
    var shell := cabin.position
    for side: float in [-1,1]:
        _box("metal",shell+Vector3(side*.84,(rise+2.42)*.5,0),Vector3(.09,rise+2.42,2.),Color("#79848b"),true)
    _box("tile",shell+Vector3(0,rise*.5,-.97),Vector3(1.62,rise,.06),_finish,true)
    _box("metal",shell+Vector3(0,2.4+rise*.5,.97),Vector3(1.62,rise,.06),_girder,true)
    _box("wayfinding",shell+Vector3(0,2.21,1.),Vector3(1.69,.34,.07),Color("#16191c"))
    _label(shell+Vector3(0,2.21,1.05),Basis.IDENTITY,"Elevator ↑",.004,Color.WHITE,36,"LiftSign")
    var floor_body := AnimatableBody3D.new()
    floor_body.sync_to_physics = false
    cabin.add_child(floor_body)
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.61,.08,2.)
    col.shape = shape
    col.position.y = -.04
    floor_body.add_child(col)
    for h: float in [-.04,2.39]:
        var plate := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = shape.size
        plate.mesh = mesh
        plate.position.y = h
        cabin.add_child(plate)


func ride_times_lift(body: CharacterBody3D,delta: float) -> bool:
    if times_cabs.is_empty(): return false
    var p := to_local(body.global_position)
    for cab in times_cabs:
        var dz := p.z-cab.position.z
        if absf(p.x-cab.position.x)>.79 or absf(dz)>2.1: continue
        if not cab.has_meta("destination"):
            if absf(dz)>.93:
                cab.remove_meta("occupied")
                var level := PLATFORM_Y if dz>0 else 4.77
                if absf(p.y-level)<.25: cab.position.y = level
                continue
            if absf(dz)>.15 or absf(p.y-cab.position.y)>.18 or cab.has_meta("occupied"): continue
            cab.set_meta("destination",4.77 if cab.position.y<3 else PLATFORM_Y)
            cab.set_meta("occupied",true)
        var goal: float = cab.get_meta("destination")
        cab.position.y = move_toward(cab.position.y,goal,1.55*delta)
        body.global_position.y = cab.global_position.y+.015
        body.velocity = Vector3.ZERO
        if is_equal_approx(cab.position.y,goal): cab.remove_meta("destination")
        return true
    return false


func _mezzanine_over_tracks() -> void:
    const HIGH := 4.77
    var east := _four_track_widths.y+1.72 if _four_track_widths.x>0.0 else 9.91
    var exit_stair_end := east+3.51 if _four_track_widths.x>0.0 else (13.69 if _carroll_tracks else 13.42)
    var landing_x := four_track_landing(_stop_id,_four_track_widths.y,_stagger).x if _four_track_widths.x>0.0 else LANDING_X
    var berth := (_edge_x+_wall_x)*.5
    var z := _mezzanine_z()
    var hall_width := 2.0*HALL_HALF
    var finish_y := PLATFORM_Y+LANDING_RISE
    _landing = Vector3(landing_x,finish_y,z)
    set_meta("public_mezzanine_height_m",HIGH)
    var stair_centres := [0.0] if _island_mezzanine else [-berth,berth]
    var church := _church_deck()
    if church!=null:
        east = church.outer_margin(1)-.37
        landing_x = church.landing(finish_y).x
        exit_stair_end = landing_x-.96
        _landing = church.landing(finish_y)
        stair_centres = church.spans.map(func(span: Vector2) -> float: return (span.x+span.y)*.5)
    var west := float(stair_centres[0])-WELL_HALF-.14
    _box("floor",Vector3((west+east)*.5,HIGH-.106,z),Vector3(east-west+.025,.212,hall_width),_stone,true)
    _box("floor",Vector3((exit_stair_end+landing_x)*.5,finish_y-.106,z),
        Vector3(landing_x-exit_stair_end+.023,.212,hall_width),_stone,true)
    var top := HIGH+2.52
    for x: float in stair_centres:
        var stair_head := Vector3(x,HIGH,z+HALL_HALF)
        # The southbound island is the one staggered toward world south, regardless of the kit's heading.
        var is_port_authority_downtown := _stop_id==TimesSquareArt.PORT_AUTHORITY and x*global_basis.z.z<0.0
        _mezzanine_stair(Vector3(x,PLATFORM_Y,z+HALL_HALF+RUN),stair_head,2.0*WELL_HALF,is_port_authority_downtown)
        if _times_two_levels():
            _times_stair_board(Vector3(x,PLATFORM_Y+2.32,z+HALL_HALF+RUN+.25),"Broadway  S",["N","Q","R","W","S"])
        elif _stop_id==TimesSquareArt.FLUSHING:
            _times_stair_board(Vector3(x,PLATFORM_Y+2.32,z+HALL_HALF+RUN+.25),"Port Authority",["A","C","E"])
        if church!=null:
            _church_stair_sill(stair_head)
        if is_port_authority_downtown:
            TimesSquareArt.port_authority_downtown_sign(self,stair_head,top,west)
    _mezzanine_stair(Vector3(exit_stair_end,finish_y,z),Vector3(east,HIGH,z),hall_width)
    _box("structure",Vector3((west+landing_x)*.5,top+.11,z),
        Vector3(landing_x-west+.12,.22,hall_width+.18),_stone)
    _box("tile",Vector3((west+landing_x)*.5,(HIGH+top)*.5,z-HALL_HALF-.06),
        Vector3(landing_x-west,top-HIGH,.12),_finish,true)
    var gaps := PackedVector2Array()
    var cursor := west
    for x: float in stair_centres:
        gaps.append(Vector2(cursor,x-WELL_HALF))
        cursor = x+WELL_HALF
    gaps.append(Vector2(cursor,east))
    if _has_times_square_mezzanine_liner() or (_stop_id=="725" and _island_mezzanine):
        for x: float in stair_centres:
            var lift_x := 1.94 if is_zero_approx(x) else x-signf(x)*1.94
            _times_cab(lift_x,z,HIGH)
            var remaining := PackedVector2Array()
            for gap in gaps:
                if gap.x<lift_x-.89: remaining.append(Vector2(gap.x,minf(gap.y,lift_x-.89)))
                if gap.y>lift_x+.89: remaining.append(Vector2(maxf(gap.x,lift_x+.89),gap.y))
            gaps = remaining
    for span in gaps:
        _box("metal",Vector3((span.x+span.y)*.5,HIGH+.51,z+HALL_HALF+.05),
            Vector3(span.y-span.x,1.02,.1),_girder,true)
    for x: float in [-3.8,0.0,3.8,7.6,11.3]:
        _box("diffuser",Vector3(x,top-.037,z),Vector3(.93,.048,.22),Color("#fff1d2"))
        _fixture_points.append(Vector3(x,top-.20,z))
    _box("tile",Vector3(west-.06,HIGH+1.15,z),Vector3(.12,2.30,hall_width),_finish,true)
    if _has_times_square_mezzanine_liner():
        _times_square_mezzanine_liner(west,east,z,top)
    if _times_two_levels():
        _sign(Vector3(east-.3,HIGH+2.1,z),-1,"Broadway  S",["N","Q","R","W","S"],false)
    else:
        _sign(Vector3(east-.3,HIGH+1.95,z),-1,"Exit / Transfer",[],false)


func _times_stair_board(at: Vector3, title: String, routes: Array) -> void:
    var size := _board_size(title,routes.size(),2.65,true)
    _place_board(at,Basis.IDENTITY,size,false)
    _board_face(at,Basis.IDENTITY,title,routes,size,true)


func _church_stair_sill(head: Vector3) -> void:
    # Fit the sloped landing tongue across the join between the rotated slab and stair.
    var low := head+Vector3(0,-.067,.14)
    var high := head+Vector3(0,.026,-.55)
    var along := (high-low).normalized()
    var across := Vector3.LEFT
    var basis := Basis(across,along.cross(across),along)
    var middle := (low+high)*.5-basis.y*.033
    var size := Vector3(2.0*WELL_HALF,.066,low.distance_to(high))
    _instance("floor",middle,basis.scaled_local(size),_stone)
    _solid(middle,size)
    (_physics.get_child(-1) as CollisionShape3D).basis = _curve_pose(middle,basis).basis


func _has_times_square_mezzanine_liner() -> bool:
    return _times_two_levels() or _stop_id in [TimesSquareArt.PORT_AUTHORITY,TimesSquareArt.BROADWAY] and _four_track_widths.x>0.0


func _times_square_stair_span(z: float) -> Vector2:
    return Vector2(z+HALL_HALF-.13,z+HALL_HALF+RUN+.13)


func _times_square_mezzanine_soffit(kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    # The upper hall is already above this slab. Only the two flights need a hole in it.
    var stair_span := _times_square_stair_span(_mezzanine_z())
    var berth := (_edge_x+_wall_x)*.50
    var cut := WELL_HALF+.15
    for side: float in [-1,1]:
        var aperture := Rect2(side*(berth-.97)-cut-.97,stair_span.x,cut*2.0+1.94,stair_span.y-stair_span.x)
        _shaft_slab(kind,at+Vector3.RIGHT*side*size.x*.25,Vector3(size.x*.50,size.y,size.z),tint,false,aperture)


func _times_square_mezzanine_liner(west: float, east: float, z: float, soffit: float) -> void:
    # Dress the visible space over the stair run without creating a room or a new walking surface.
    var stair_end := _times_square_stair_span(z).y
    var roof_start := z+HALL_HALF+.09
    var roof_end := stair_end+.12
    var span := east-west+.24
    var middle := (west+east)*.50
    _box("structure",Vector3(middle,soffit+.11,(roof_start+roof_end)*.50),
        Vector3(span,.22,roof_end-roof_start),_stone)
    var lower_roof := 4.10
    var lining_height := soffit-lower_roof
    var wall_y := lower_roof+lining_height*.50
    var wall_start := z+HALL_HALF
    var lining := _finish.darkened(.25)
    for x: float in [west-.06,east+.06]:
        _box("structure",Vector3(x,wall_y,(wall_start+roof_end)*.50),
            Vector3(.12,lining_height,roof_end-wall_start),lining)
    _box("structure",Vector3(middle,wall_y,stair_end+.06),Vector3(span,lining_height,.12),lining)
    _box("tile",Vector3(west-.06,soffit-.11,z),Vector3(.12,.22,2.0*HALL_HALF),_finish)
    for offset: float in [1.50,3.98,6.45,8.92]:
        _box("structure",Vector3(middle,soffit-.06,z+offset),Vector3(east-west,.12,.19),_finish.darkened(.16))


func _mezzanine_stair(low: Vector3, high: Vector3, width: float, is_port_authority_downtown := false) -> void:
    var incline := high-low
    var forward := Vector3(incline.x,0.0,incline.z).normalized()
    var across := Vector3.UP.cross(forward)
    var distance := Vector2(incline.x,incline.z).length()
    var steps := ceili(incline.y/.164)
    var horizontal := Basis(across,Vector3.UP,forward)
    for i in steps:
        var foot := low.lerp(high,(float(i)+.5)/steps)
        _instance("structure",foot-Vector3.UP*.082,horizontal.scaled_local(Vector3(width,.164,distance/steps+.005)),_stone)
        _instance("metal",foot-forward*(distance/steps*.39)+Vector3.UP*.006,
            horizontal.scaled_local(Vector3(width-.08,.012,.034)),Color("#cba64a"))
    var along := incline.normalized()
    var ramp := Basis(across,along.cross(across),along)
    _solid((low+high)*.5-ramp.y*.07,Vector3(width,.14,incline.length()+.017))
    (_physics.get_child(-1) as CollisionShape3D).basis = _curve_pose((low+high)*.5,ramp).basis
    for side: float in [-1.0,1.0]:
        var x := across*side*(width*.5+.047)
        var at := (low+high)*.5+x+Vector3.UP*.49
        _solid(at,Vector3(.094,1.03,incline.length()))
        (_physics.get_child(-1) as CollisionShape3D).basis = _curve_pose((low+high)*.5,ramp).basis
        if is_port_authority_downtown:
            TimesSquareArt.port_authority_stair_rail(self,low+x,high+x,ramp)
        else:
            _instance("metal",at+Vector3.UP*.47,ramp.scaled_local(Vector3(.092,.065,incline.length())),_girder)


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
    elif id == LineOneArt.WTC:
        _stone = Color("#90908e")
        _girder = Color("#71787a")
    elif id == LineOneArt.CHAMBERS:
        _stone = Color("#797674")
        _finish = Color("#dcd7c8")
        _girder = LineOneArt.CHAMBERS_STEEL
    elif id == VarickArt.FRANKLIN:
        _stone = Color("#908473")
        _girder = VarickArt.FRANKLIN_STEEL
    elif id == VarickArt.CANAL:
        _stone = Color("#8c8375")
        _girder = VarickArt.CANAL_STEEL
    elif id == GreenwichArt.HOUSTON:
        _girder = GreenwichArt.HOUSTON_STEEL
        _stone = Color("#89877e")
    elif id == GreenwichArt.STONEWALL:
        _girder = GreenwichArt.STONEWALL_STEEL
        _stone = Color("#81776d")
    elif id == ChelseaArt.FOURTEENTH:
        _girder = ChelseaArt.FOURTEENTH_STEEL
        _finish = Color("#e0d9ce")
    elif id == ChelseaArt.EIGHTEENTH:
        _girder = ChelseaArt.EIGHTEENTH_STEEL
        _stone = Color("#918c80")
    elif id == PennArt.TWENTY_EIGHTH:
        _girder = PennArt.TWENTY_EIGHTH_STEEL
        _stone = Color("#85827e")
    elif id == MidtownArt.PENN:
        _girder = MidtownArt.PENN_STEEL
        _stone = Color("#a49b88")
    elif id == MidtownArt.TIMES:
        _girder = MidtownArt.TIMES_STEEL
        _finish = Color("#deddd0")
    elif id == EarlyIrtArt.FIFTIETH:
        _girder = EarlyIrtArt.FIFTIETH_STEEL
        _stone = Color("#88867d")
    elif id == EarlyIrtArt.COLUMBUS:
        _girder = EarlyIrtArt.COLUMBUS_STEEL
        _stone = Color("#928d81")
    _times_finish = TimesSquareArt.palette(id)
    _girder = _times_finish.get("girder",_girder)
    _stone = _times_finish.get("stone",_stone)
    _finish = _times_finish.get("finish",_finish)


# The same openings are cut in the finish, structural slab and collision.
const TIMES_LOWER_X := 18.5
const SUBWAY_FLOOR := -3.2
const WELL_HALF := .78
const RUN := 9.0
const HALL_HALF := 1.21

static func passage_z(id: String) -> float:
    # Keep the modeled Shuttle landing beside the widened Broadway approach, not over it.
    if id=="902": return -12.0
    if id=="629-45": return 48.0
    return 24.0 if id in ["229","M22","R17","415"] else PASSAGE_Z


func _hall_z() -> float:
    if _stop_id=="D43": return Stillwell.MOUTH.z
    if _east_53_irt: return East53.LOCAL_HALL_Z
    return -36.0 if _form == "side" else passage_z(_stop_id)

func _stair_centres() -> Array:
    if _stop_id=="D43": return Stillwell.CENTRES
    var offset := 5.28+_platform_shift
    if is_finite(_willets_center):
        var edges := _willets_edges()
        return [-offset,(edges.x+edges.y)*.5,offset]
    if _form=="mixed": return [-offset,0.0,offset]
    return [0.0] if _form == "island" else [-offset,offset]

func _deck(kind: String, at: Vector3, size: Vector3, tint: Color, solid := false) -> void:
    if not _crosswalk:
        _station_slab(kind,at,size,tint,solid)
        return
    var low := at-size*.5
    var high := at+size*.5
    var first := _hall_z()-HALL_HALF
    var last := _hall_z()+HALL_HALF+RUN
    for span in [Vector2(low.z,first),Vector2(last,high.z)]:
        _station_slab(kind,Vector3(at.x,at.y,(span.x+span.y)*.5),Vector3(size.x,size.y,span.y-span.x),tint,solid)
    var left := low.x
    for x: float in _stair_centres()+[high.x+WELL_HALF]:
        if x+WELL_HALF <= low.x: continue
        var right := minf(x-WELL_HALF,high.x)
        if right > left+.001:
            _station_slab(kind,Vector3((left+right)*.5,at.y,(first+last)*.5),Vector3(right-left,size.y,last-first),tint,solid)
        left = x+WELL_HALF

func _store_stair_bounds() -> void:
    var z := _hall_z()
    set_meta("stair_bounds",_stair_centres().map(func(x: float) -> Rect2:
        return Rect2(x-WELL_HALF-.08,z-HALL_HALF-.1,2*WELL_HALF+.16,RUN+2*HALL_HALF+.1)))


func _platform_subway() -> void:
    var z := _hall_z()
    var y := Stillwell.MOUTH.y if _stop_id=="D43" else SUBWAY_FLOOR
    var centres := _stair_centres()
    _store_stair_bounds()
    var left := East53.LOCAL_MOUTH_X if _east_53_irt else float(centres[0])-WELL_HALF
    var right := LANDING_X if _form != "side" else float(centres[-1])+WELL_HALF
    if _times_two_levels(): right = TIMES_LOWER_X
    if _stop_id=="D43": right = Stillwell.MOUTH.x
    if _form != "side": _landing = Vector3(right,y,z)
    _box("floor",Vector3((left+right)*.5,y-.1,z),Vector3(right-left,.2,HALL_HALF*2),_stone,true)
    if not _east_53_irt:
        _box("tile",Vector3(left-.05,y+1.16,z),Vector3(.1,2.32,HALL_HALF*2),_finish,true)
    if _form == "side":
        _box("tile",Vector3(right+.05,y+1.16,z),Vector3(.1,2.32,HALL_HALF*2),_finish,true)
    var cursor := left
    for x: float in centres+[right+WELL_HALF]:
        var width := x-WELL_HALF-cursor
        if width > .01:
            var mid := cursor+width*.5
            for side: float in [-1,1]:
                var wall_z := z+side*(HALL_HALF+.05)
                if _west_fourth_upper and side<0:
                    WestFourth.upper_wall(self,y,wall_z,cursor,cursor+width)
                else:
                    _box("tile",Vector3(mid,y+1.16,wall_z),Vector3(width,2.32,.1),_finish,true)
            _box("structure",Vector3(mid,y+2.35,z),Vector3(width,.1,2*HALL_HALF),_stone,true)
            _box("diffuser",Vector3(mid,y+2.27,z),Vector3(width*.83,.04,.22),Color.WHITE)
            _fixture_points.append(Vector3(mid,y+2.1,z))
        cursor = x+WELL_HALF
    for x: float in centres:
        var start := z+HALL_HALF
        var end := start+RUN
        var rise := PLATFORM_Y-y
        var height := rise+1.06
        _box("tile",Vector3(x,y+height*.5,z-HALL_HALF-.05),Vector3(2*WELL_HALF,height,.1),_finish,true)
        for hand: float in [-1,1]:
            var px := x+hand*(WELL_HALF+.04)
            _box("tile",Vector3(px,y+height*.5,start+RUN*.5),Vector3(.08,height,RUN),_finish,true)
            _box("tile",Vector3(px,y+(height+2.3)*.5,z),Vector3(.08,height-2.3,2*HALL_HALF),_finish,true)
            _box("metal",Vector3(px,PLATFORM_Y+1.08,z+RUN*.5),Vector3(.11,.07,RUN+2*HALL_HALF),_girder)
        for i in 30:
            var t := (i+.5)/30.0
            _box("structure",Vector3(x,y+rise*t-.085,start+RUN*t),Vector3(2*WELL_HALF,.17,RUN/30.0+.003),_stone)
            _box("metal",Vector3(x,y+rise*t+.005,start+RUN*t-.13),Vector3(1.48,.01,.035),Color("#ecc453"))
        var angle := -atan2(rise,RUN)
        var basis := Basis(Vector3.RIGHT,angle)
        _solid(Vector3(x,(PLATFORM_Y+y)*.5,(start+end)*.5)-basis.y*.075,
            Vector3(2*WELL_HALF,.15,Vector2(RUN,rise).length()+.02))
        var ramp := _physics.get_child(-1) as CollisionShape3D
        ramp.basis = basis
        var label := "Exit / Transfer" if _form != "side" else "Other platform"
        var center := Vector3(x,PLATFORM_Y+2.18,end)
        if _times_two_levels():
            _times_stair_board(center+Vector3.UP*.14,"41 St / Exit",["7","A","C","E"])
            continue
        var size := _board_size(label,0,1.96,true)
        _place_board(center,Basis.IDENTITY,size,false)
        _board_face(center,Basis.IDENTITY,label,[],size,true)

func _hoyt_core() -> bool:
    return _stop_id==HoytCore.STATION and _public_platform_curve is HoytCore.Deck


func _boarding_inner_edge() -> float:
    return _inner_coping_x if is_finite(_inner_coping_x) else _edge_x


func _platform(side: int) -> void:
    var center_z := _platform_center_z(side)
    var exact_inner := is_finite(_inner_coping_x)
    var face := _boarding_inner_edge()
    var slab_x := (_edge_x+_wall_x)*.5
    var slab_width := _wall_x-_edge_x+.08
    var floor_x := slab_x
    var floor_width := slab_width-.032
    if exact_inner:
        # Keep the far edge and the established stair anchors. The rail-side face has no slab overhang.
        slab_width = _wall_x+.04-face
        floor_width = _wall_x+.024-face
        slab_x = face+slab_width*.5
        floor_x = face+floor_width*.5
    if _hoyt_core():
        slab_width = _wall_x-face
        floor_width = slab_width
        slab_x = face+slab_width*.5
        floor_x = slab_x
    var lamp_y := 4.34 if _style == "modern" else 4.57 if _style == "vault" else 3.78
    if _stop_id == LineOneArt.WTC: lamp_y = 4.306
    var outer := _wall_x * side
    var inside := face * side
    _deck("structure", Vector3(side*slab_x,PLATFORM_Y-.25,center_z),
        Vector3(slab_width,.5,_length),_stone.darkened(.30),true)
    var surface := "franklin_terrazzo" if _stop_id == VarickArt.FRANKLIN else "floor"
    if _stop_id == MidtownArt.PENN: surface = MidtownArt.PENN_FLOOR
    surface = TimesSquareArt.floor_kind(_stop_id,surface)
    _deck(surface, Vector3(side*floor_x,PLATFORM_Y-.015,center_z),
        Vector3(floor_width,.032,_length-.018),_stone.lightened(.06))
    var tactile_offset := .282 if exact_inner else .287
    var coping_offset := .040 if exact_inner else .054
    _box("tactile",Vector3(inside+side*tactile_offset,PLATFORM_Y+.006,center_z),
        Vector3(.564,.017,_length-.018),Color("#d5af38"))
    _box("structure",Vector3(inside+side*coping_offset,PLATFORM_Y+.011,center_z),
        Vector3(.080,.012,_length-.018),Color("#efd051"))
    if (_open_four_tracks or _pelham_tracks or _four_track_widths.x>0.0) and _form=="dual":
        _box("tactile",Vector3(outer-side*.287,PLATFORM_Y+.006,center_z),
            Vector3(.564,.017,_length-.018),Color("#d5af38"))
    var lamp_x := outer - side * .86
    var lamp_len := 2.24 if _style in ["modern", "vault"] else 1.68
    if _style in ["modern", "vault"]:
        _box("structure", Vector3(lamp_x, lamp_y + .084, center_z),
            Vector3(.299, .148, _length - 2.0), _girder)
    for j in range(-floori(_length / 11.0), floori(_length / 11.0) + 1):
        var z := center_z+j*5.5
        if _west_fourth_lower and WestFourth.stair_clear(z): continue
        if BryantGalleries.overlaps_stair(_bryant_galleries,z,1.3): continue
        if _newkirk_headhouse and _newkirk_stair_span(z,1.3): continue
        if absf(z-_brighton_public_z)<BrightonLocal.CLEARANCE: continue
        if _style == "elevated" and absf(z) > 30.5:
            continue
        _detail_box("metal", Vector3(lamp_x, lamp_y + .054, z), Vector3(.271, .071, lamp_len + .082), Color("#929b9b"))
        _box("diffuser", Vector3(lamp_x, lamp_y + .007, z), Vector3(.212, .028, lamp_len),
            _times_finish.get("diffuser",Color("#e7dbc2")))
        if j % 2 == 0 and _style in ["modern", "vault"]:
            _fixture_hanger(lamp_x, lamp_y + .151, z)
        _fixture_points.append(Vector3(lamp_x - side * .039, lamp_y - .19, z))
    if _style != "vault":
        for j in range(-floori(_length / 12.2), floori(_length / 12.2) + 1):
            var z := center_z+6.096*j+2.45
            if _crosswalk and _hall_z()-2 < z and z < _hall_z()+12: continue
            if _west_fourth_lower and WestFourth.stair_clear(z): continue
            if BryantGalleries.overlaps_stair(_bryant_galleries,z,.45): continue
            if _connector_open and side > 0 and absf(z - passage_z(_stop_id)) < 2.4:
                continue
            if _newkirk_headhouse and _newkirk_stair_span(z,.45): continue
            if absf(z-_brighton_public_z)<BrightonLocal.CLEARANCE: continue
            if _lenox_aperture(side,z,.34): continue
            if _style == "elevated" and absf(z) > 29.7:
                continue
            var cy := (lamp_y + PLATFORM_Y) * .5
            var h := lamp_y - PLATFORM_Y + .22
            var px := outer - side * .48
            var column_position := Vector3(px,cy,z)
            if TimesSquareArt.uses_flanged_columns(_stop_id):
                var envelope := Vector3(.30,h,.263)
                _solid(column_position,envelope)
                TimesSquareArt.platform_column(self,_stop_id,column_position,envelope,j,PLATFORM_Y,_girder)
                continue
            var round_iron := EarlyIrtArt.supports(_stop_id)
            if round_iron:
                _solid(column_position,Vector3(.30,h,.263))
                EarlyIrtArt.column(self,_stop_id,side,column_position,h,PLATFORM_Y,lamp_y,j,_girder)
            else:
                var column_size := Vector3(.30,h,.263)
                _box("column",column_position,column_size,_girder,true)
                TimesSquareArt.column(self,_stop_id,column_position,column_size,j,PLATFORM_Y)
            GreenwichArt.column_face(self,_stop_id,side,px,cy,z,j)
            ChelseaArt.column_plate(self,_stop_id,side,px,cy,z,j)
            MidtownArt.column_sign(self,_stop_id,side,px,cy,z,j)
            PennArt.column_number(self,_stop_id,side,px,cy,z,j)
            if round_iron: continue
            for y in [PLATFORM_Y + .061, lamp_y - .065]:
                _detail_box("metal", Vector3(px, y, z), Vector3(.351, .117, .32), _girder.lightened(.15))
            if j % 2 == 0 and _style in ["bmt", "irt", "ind"]:
                for lip in [-1, 1]:
                    _detail_box("structure", Vector3(px, cy, z + lip * .130), Vector3(.346, h, .039), _girder)
    for offset: float in [-_length * .29, _length * .254, _length * .23, _length * .067, _length * .18, _length * .34]:
        var z := center_z+offset
        if _west_fourth_lower and WestFourth.stair_clear(z): continue
        if _connector_open and side > 0 and absf(z - passage_z(_stop_id)) < 3.4:
            continue
        if offset < 0 and offset > -_length * .24:
            _litter(outer - side * .59, z)
        else:
            _seat(outer - side * .58, z, side)
    for z in [-_length * .408, _length * .417]:
        var px := outer - side * .59
        _help_point(px, center_z+z, side)
    if _stop_id == LineOneArt.CHAMBERS:
        LineOneArt.chambers_plenum(self,side,_edge_x,_length)
        # Side platform kits assume a wall behind these boards. These are islands.
        return
    if VarickArt.supports(_stop_id):
        VarickArt.canopy(self,_stop_id,side,EDGE_X,WALL_X,_length)
        return
    if (_stop_id == ChelseaArt.FOURTEENTH and _form == "dual") or PennArt.supports(_stop_id):
        return
    var sign_x := outer - side * (.35 if _style == "elevated" else .135)
    var identity_y := 2.57 if _style != "vault" else 2.91
    var sign_z := -6.80 if _newkirk_headhouse else center_z+5.25
    var stopping: Array = ["2","3","4"] if _form=="mixed" else _routes
    _sign(Vector3(sign_x, identity_y, sign_z), -side, _name, stopping, _style in ["irt", "bmt", "ind"])
    for z in [-_length * .35, _length * .35]:
        _sign(Vector3(sign_x, identity_y, center_z+z), -side, _name, [], _style in ["irt", "bmt", "ind"])



func _church_deck() -> ChurchAv.Deck:
    return _public_platform_curve as ChurchAv.Deck


func _church_passenger_decks() -> void:
    var church := _church_deck()
    for span: Vector2 in church.spans:
        var middle := (span.x+span.y)*.5
        var width := span.y-span.x
        _box("structure",Vector3(middle,PLATFORM_Y-.249,0),Vector3(width,.498,_length),_stone.darkened(.29),true)
        _box("floor",Vector3(middle,PLATFORM_Y-.012,0),Vector3(width-.034,.026,_length-.023),_stone.lightened(.06))
        for x: float in [span.x+.29,span.y-.29]:
            _box("tactile",Vector3(x,PLATFORM_Y+.009,0),Vector3(.57,.016,_length-.03),Color("#d5af38"))
        for z: float in [-72,-48,-24,-4,40,64]:
            _box("metal_column",Vector3(middle,2.52,z),Vector3(.24,2.83,.24),_girder,true)
            _box("diffuser",Vector3(middle+.52,3.55,z),Vector3(.23,.079,2.4),Color("#ede3cc"))
            _fixture_points.append(Vector3(middle+.52,3.34,z))
        for side in [-1,1]:
            _sign(Vector3(middle+side*.12,2.54,-6.14),side,_name,_routes,false)
        _seat(middle-.22,-30.2,1)
        _help_point(middle+.21,48.4,1)
    var west := church.outer_margin(-1)
    var east := church.outer_margin(1)
    var width := east-west
    var centre := (east+west)*.5
    _box("structure",Vector3(centre,TRACK_SLAB_TOP-TRACK_SLAB_THICKNESS*.5,0),
        Vector3(width,TRACK_SLAB_THICKNESS,_length+.21),_stone.darkened(.40),true)
    for x: float in [west,east]:
        _box("tile",Vector3(x,1.99,0),Vector3(.17,4.14,_length),_finish,true)
        _box("structure",Vector3(x+signf(centre-x)*.095,2.94,0),Vector3(.031,.248,_length),_tint)
    var hall_z := _mezzanine_z()
    for span: Vector2 in [Vector2(-_length*.5,hall_z-HALL_HALF-.13),
            Vector2(hall_z+HALL_HALF+RUN+.18,_length*.5)]:
        _box("structure",Vector3(centre,4.14,(span.x+span.y)*.5),
            Vector3(width,.22,span.y-span.x),_stone)
    # The upper ceiling covers the cross-passage and stair flights, not the walking openings.
    _box("structure",Vector3(centre,7.40,hall_z+RUN*.5),Vector3(width,.18,RUN+2.0*HALL_HALF+.4),_stone)


func _island(track_offset := NAN) -> void:
    var edge := (track_offset if is_finite(track_offset) else _track_offset) - _island_coping_clearance
    var yellow := Color("#d5af38")
    _landing = Vector3(0,PLATFORM_Y,passage_z(_stop_id))
    _deck("structure",Vector3(0,PLATFORM_Y-.249,0),Vector3(edge*2,.498,_length),_stone.darkened(.29),true)
    _deck(TimesSquareArt.floor_kind(_stop_id,"floor"),Vector3(0,PLATFORM_Y-.011,0),
        Vector3(edge*2-.034,.028,_length-.023),_stone.lightened(.06))
    TimesSquareArt.island_floor_marking(self,_stop_id,PLATFORM_Y,_length)
    for side: int in [-1,1]:
        _box("tactile",Vector3(side*(edge-.29),PLATFORM_Y+.008,0),Vector3(.57,.016,_length-.03),yellow)
        for j in range(-floori(_length/12.2),floori(_length/12.2)+1):
            var z := j*6.10+2.8
            if absf(z-passage_z(_stop_id))<2.9 or (_crosswalk and _hall_z()-3 < z and z < _hall_z()+13): continue
            if _island_mezzanine and _raised_passage and z>=_mezzanine_z()-HALL_HALF and z<=_mezzanine_z()+HALL_HALF+RUN+1.50: continue
            if _east_53_ind and z>East53.IND_START_Z-2.0 and z<East53.IND_HALL_Z+1.5: continue
            var shaft := _archer_aperture()
            if _archer_deck != 0 and z > shaft.position.y-3.5 and z < shaft.end.y+3.5: continue
            var hall_z := z*archer_z_sign()
            if _archer_deck > 0 and hall_z > ARCHER_EXIT_Z-2.0 and hall_z < ARCHER_EXIT_Z+ARCHER_EXIT_RUN+3.1: continue
            if not _column_free and side==1:
                var column_at := Vector3(.04,2.41,z+.12)
                var column_size := Vector3(.253,2.64,.261)
                _box("metal_column",column_at,column_size,_girder,j%2==0)
                TimesSquareArt.column(self,_stop_id,column_at,column_size,j,PLATFORM_Y)
            var fixture := Vector3(side * 1.275, 3.55, z)
            _box("diffuser", fixture, Vector3(.235, .069, 2.27), _times_finish.get("diffuser",Color("#e6dac6")))
            _detail_box("metal", fixture + Vector3.UP * .051, Vector3(.268, .058, 2.32), Color("#929b9b"))
            for mount_z in [-.66, .66]:
                _fixture_hanger(fixture.x, fixture.y + .078, z + mount_z)
            _fixture_points.append(fixture - Vector3.UP * .21)
        if not _jamaica_mezzanine:
            _sign(Vector3(.19*side,2.52,5.25),side,_name,["4","5"] if _form=="mixed" else _routes,false)
        elif _archer_deck < 0:
            _sign(Vector3(side*(_wall_x-.14),3.62,5.25),-side,_name,[],false)
    for z: float in [-39.4,-25.1,14.2,45.1]:
        var shaft := _archer_aperture()
        if _archer_deck != 0 and z > shaft.position.y-1.6 and z < shaft.end.y+4.0: continue
        _seat(.45,z,1)
    _help_point(.48,24.5,1)

func _bypass_partition() -> void:
    var between := (_track_offset+_bypass_offset)*.5
    for side: float in [-1,1]:
        _box("structure",Vector3(side*between,1.877,0.0),Vector3(.245,4.27,_length+.27),_stone.darkened(.37),true)


func _pelham_station_wall() -> void:
    for side: float in [-1,1]:
        _box("tile",Vector3(side*(_wall_x+2.91),2.05,0),Vector3(.17,4.10,_length),_finish,true)


func _outer_tracks(count: int, has_running_rails: bool) -> void:
    _landing = Vector3((EDGE_X+WALL_X)*.5,PLATFORM_Y,passage_z(_stop_id))
    var length := _shell_length()
    var width := _wall_x if _four_track_widths.x>0.0 else WALL_X
    var reserve := clampi(count-2,1,2)
    for i in reserve:
        var side := 1 if i == 0 else -1
        var center := (width+1.42)*side
        var outer := (width+3.65 if _hoyt_core() else width+2.91)*side
        _box("structure",Vector3(center,-.33,0),Vector3(2.61,.146,length),Color("#57534e"),true)
        if not _subway_four_tracks and not has_running_rails:
            for lip: int in [-1,1]:
                _box("metal",Vector3(center+lip*.752425,-.086,0),Vector3(.06985,.172,length),Color("#777973"))
            for j in range(-floori(length/1.82),floori(length/1.82)+1):
                _box("structure",Vector3(center,-.21,j*.91),Vector3(2.39,.06,.22),Color("#58514b"))
        var is_times_wall := TimesSquareArt.wall(self,_stop_id,side,outer-side*.09,
            Vector2(-length*.5,length*.5),4.12)
        _box("structure" if is_times_wall else "tile",Vector3(outer,2.06,0),Vector3(.18,4.12,length),_finish,true)
        if _stop_id == LineOneArt.CHAMBERS:
            LineOneArt.chambers_wall(self,side,outer,length)
        elif _west_fourth_upper or _west_fourth_lower:
            WestFourth.track_wall(self,side,outer,length)
        elif _stop_id == ChelseaArt.FOURTEENTH:
            ChelseaArt.fourteenth_wall(self,side,outer,length)
        elif _stop_id == MidtownArt.TIMES:
            MidtownArt.times_track_wall(self,side,outer,length)
        if _four_track_widths.x==0.0:
            _box("structure",Vector3(side*(width-.24),PLATFORM_Y+.007,0),Vector3(.48,.014,length-.03),Color("#cba841"))
        var arched := _style in ["modern", "vault"]
        _box("structure", Vector3(side * (width + 1.45), 4.09, 0),
            Vector3(3.10, .23, length), _concrete_finish())
        if arched:
            # Downstand at the joint between the curved hall and the outer-track slab.
            var high := 4.78 if _style == "modern" else 4.38
            _box("structure", Vector3(side * (width + .047), (high + 4.075) * .5, 0),
                Vector3(.228, high - 4.075, length), _concrete_finish())
    if reserve == 1: _liner(-1)

func _track_tray(count: int) -> void:
    const THROAT_HEIGHT := 4.10
    const THROAT_LENGTH := 21.0
    const RUNNING_HALF_WIDTH := 1.51
    const OUTER_HALF_WIDTH := 1.42
    const SILL := -.53

    var length := _shell_length()
    var reach := _wall_x + (3.68 if _hoyt_core() else 2.98 if _form == "dual" else .18)
    var bed := Color("#494540")
    var liner := bed.darkened(.24)
    var portals: Array[Vector2] = [
        Vector2(-_track_offset, RUNNING_HALF_WIDTH),
        Vector2(_track_offset, RUNNING_HALF_WIDTH),
    ]
    if _bypass_offset>0.0:
        portals.insert(1,Vector2(-_bypass_offset,RUNNING_HALF_WIDTH))
        portals.insert(2,Vector2(_bypass_offset,RUNNING_HALF_WIDTH))
    if _pelham_tracks:
        portals.insert(1,Vector2(0.0,RUNNING_HALF_WIDTH))
    elif _form == "dual":
        var outer := _four_track_widths.y if _four_track_widths.x>0.0 else OUTER_TRACK_X
        portals.append(Vector2(outer, OUTER_HALF_WIDTH))
        if clampi(count - 2, 1, 2) == 2:
            portals.push_front(Vector2(-outer, OUTER_HALF_WIDTH))
    elif _subway_four_tracks and _bypass_offset<=0.0:
        portals.insert(1,Vector2(-TRACK_X,RUNNING_HALF_WIDTH))
        portals.insert(2,Vector2(TRACK_X,RUNNING_HALF_WIDTH))

    if _hoyt_core():
        for i in portals.size(): portals[i].y = 1.71
    if _carroll_tracks:
        # The lower express pair rises beneath this deck; a full-width slab would intersect it.
        var span := length+2.0*THROAT_LENGTH
        var edge := 3.46
        for side: float in [-1.0,1.0]:
            _box("structure",Vector3(side*(reach+edge)*.5,TRACK_SLAB_TOP-TRACK_SLAB_THICKNESS*.5,0),
                Vector3(reach-edge,TRACK_SLAB_THICKNESS,span),bed,true)
        _box("structure",Vector3(0,-6.14,0),Vector3(2.0*edge,.20,span),bed.darkened(.22),true)
    else:
        _track_floor(reach, length + THROAT_LENGTH*2.0, bed)
    for side: int in [-1, 1]:
        var wall_x := _wall_x + (3.65 if _hoyt_core() else 2.91 if _form == "dual" and (side > 0 or count >= 4 or _pelham_tracks) else 0.0)
        _box("structure", Vector3(side * wall_x, -.229, 0),
            Vector3(.18, .552, length + .205), bed, true)
    for end: int in [-1, 1]:
        var z := end * (length * .5 + THROAT_LENGTH * .5)
        _box("structure", Vector3(0, THROAT_HEIGHT + .139, z),
            Vector3(reach * 2.0, .278, THROAT_LENGTH + .235), liner)
        for side: int in [-1, 1]:
            _box("structure", Vector3(side * (reach - .067), 1.924, z),
                Vector3(.212, 4.908, THROAT_LENGTH + .217), liner, true)

        # Opaque returns narrow the open view to the train openings and join the two roof heights.
        var front := end * (length * .5 + .18)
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
    _deck("structure",Vector3(0,TRACK_SLAB_TOP-TRACK_SLAB_THICKNESS*.5,0),
        Vector3(half_width*2.0,TRACK_SLAB_THICKNESS,length),tint,true)


func _throat_return(left: float, right: float, low: float, high: float, z: float, tint: Color) -> void:
    if right > left:
        _box("structure", Vector3((left + right) * .5, (low + high) * .5, z),
            Vector3(right - left, high - low, .208), tint, true)


func _concrete_finish() -> Color:
    return Color("#686762")

func _wall_segment(side: int, a: float, b: float, y: float, span: float) -> void:
    var x := _wall_x * side
    var z := (a + b) * .5
    var band := 2.36 if _style == "vault" else span - .55
    _box("structure", Vector3(x + side * .041, y, z), Vector3(.163, span, b - a), _finish.darkened(.27), true)
    if TimesSquareArt.wall(self,_stop_id,side,x-side*.045,Vector2(a,b),span):
        return
    if _stop_id == LineOneArt.WTC:
        LineOneArt.wtc_wall(self,side,x,y,span,a,b)
        return
    if VarickArt.supports(_stop_id):
        VarickArt.wall(self,_stop_id,side,x,y,span,a,b,PLATFORM_Y)
        return
    if GreenwichArt.supports(_stop_id):
        GreenwichArt.wall(self,_stop_id,side,x,y,span,a,b,PLATFORM_Y)
        return
    if _stop_id == ChelseaArt.EIGHTEENTH:
        ChelseaArt.eighteenth_facing(self,side,x,y,span,a,b,PLATFORM_Y,_length)
        return
    if PennArt.supports(_stop_id):
        PennArt.wall(self,_stop_id,side,x,y,span,a,b,PLATFORM_Y,_length)
        return
    if _stop_id == MidtownArt.PENN:
        MidtownArt.penn_wall(self,side,x,y,span,a,b,PLATFORM_Y)
        return
    if _stop_id == EarlyIrtArt.FIFTIETH:
        EarlyIrtArt.wall_fiftieth(self,side,x,y,span,a,b,PLATFORM_Y)
        return
    if _stop_id == EarlyIrtArt.COLUMBUS:
        EarlyIrtArt.wall_columbus(self,side,x,y,span,a,b,PLATFORM_Y)
        return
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


func _lenox_aperture(side: int,z: float,margin: float) -> bool:
    if _lenox_145_sills.size()!=Lenox145.STAIRS.size(): return false
    var width := Lenox145.WEST_ARCH_WIDTH if side<0 else Lenox145.EAST_ARCH_WIDTH
    return Lenox145.portal_centres(side,_lenox_145_sills).any(func(at: float) -> bool:
        return absf(at-z)<width*.5+margin)


func _liner(side: int) -> void:
    var top := 4.67 if _style == "modern" else 4.25 if _style == "vault" else 4.12
    var depth := _length * .5
    if _lenox_145_sills.size()==Lenox145.STAIRS.size():
        var width := Lenox145.WEST_ARCH_WIDTH if side<0 else Lenox145.EAST_ARCH_WIDTH
        var cursor := -depth
        var head := PLATFORM_Y+2.133
        for at: float in Lenox145.portal_centres(side,_lenox_145_sills):
            _wall_segment(side,cursor,at-width*.5,top*.5,top)
            _box("tile",Vector3(side*_wall_x,(head+top)*.5,at),Vector3(.203,top-head,width),_finish,true)
            cursor = at+width*.5
        _wall_segment(side,cursor,depth,top*.5,top)
        return
    var street_gate := side < 0 and _stop_id == "138" and _connector_open \
        and _crosswalk and depth > CORTLANDT_WEST_Z+2.0
    if street_gate:
        var near := CORTLANDT_WEST_Z-PASSAGE_WIDTH*.5
        var far := CORTLANDT_WEST_Z+PASSAGE_WIDTH*.5
        _wall_segment(side,-depth,near,top*.5,top)
        _wall_segment(side,far,depth,top*.5,top)
        var head := PLATFORM_Y+2.28
        _box("large_tile",Vector3(-WALL_X,(head+top)*.5,CORTLANDT_WEST_Z),
            Vector3(.209,top-head,PASSAGE_WIDTH+.03),_finish,true)
        return
    if side < 0 or not _connector_open or _raised_passage:
        _wall_segment(side, -depth, depth, top * .5, top)
        return
    var front := passage_z(_stop_id) - PASSAGE_WIDTH * .5
    var back := passage_z(_stop_id) + PASSAGE_WIDTH * .5
    _wall_segment(side, -depth, front, top * .5, top)
    _wall_segment(side, back, depth, top * .5, top)
    var low := PLATFORM_Y + 2.20
    _box("tile", Vector3(_wall_x, (low + top) * .5, passage_z(_stop_id)),
        Vector3(.209, top - low, PASSAGE_WIDTH + .03), _finish, true)


func _arc_half_span() -> float:
    return (_wall_x if _stop_id in ["902","725"] else WALL_X) + .12


func _arc_height(x: float) -> float:
    var rise := 2.79 if _style == "vault" else 1.67
    var base_y := 4.07 if _style == "vault" else 4.49
    return base_y + rise * sqrt(maxf(0.0, 1.0 - pow(x / _arc_half_span(), 2)))


func _fixture_hanger(x: float, bottom: float, z: float) -> void:
    var top := 4.01
    if _stop_id == LineOneArt.WTC:
        top = LineOneArt.WTC_CEILING-.072
    elif _stop_id == TimesSquareArt.SHUTTLE:
        top = TimesSquareArt.shuttle_hanger_top(x)
    elif _style in ["modern", "vault"]:
        var half_span := _arc_half_span()
        var step := half_span / 7.0
        var index := (x + half_span) / step
        var x0 := floorf(index) * step - half_span
        top = lerpf(_arc_height(x0), _arc_height(x0 + step), index - floorf(index)) - .029
    if top > bottom:
        _detail_box("metal", Vector3(x, (top + bottom) * .5, z), Vector3(.052, top - bottom, .052), _girder)


func _roof() -> void:
    var length := _shell_length()+1.25
    var span_width := _wall_x+3.68 if _hoyt_core() else _wall_x+2.98 if (_pelham_tracks or _four_track_widths.x>0.0) and _form=="dual" else _wall_x
    if _stop_id == LineOneArt.WTC:
        LineOneArt.wtc_roof(self,length,WALL_X,EDGE_X)
        return
    if _stop_id == TimesSquareArt.SHUTTLE:
        TimesSquareArt.shuttle_roof(self,_wall_x,_track_offset-1.43,length)
        return
    if _style in ["modern", "vault"]:
        var points: Array[Vector2] = []
        var half_span := _arc_half_span()
        for n in 15:
            var x := lerpf(-half_span, half_span, n / 14.0)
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
    if _stop_id == LineOneArt.CHAMBERS and _crosswalk:
        var start := ChambersMezzanine.STAIR_TOP
        var finish := ChambersMezzanine.STAIR_BOTTOM
        for span: Vector2 in [Vector2(-length*.5,start),Vector2(finish,length*.5)]:
            _box("structure",Vector3(0,4.101,(span.x+span.y)*.5),
                Vector3(WALL_X*2.1,.24,span.y-span.x),Color("#686762"))
        var rail := ChambersMezzanine.STAIR_X
        var well := ChambersMezzanine.STAIR_HALF+.08
        for span: Vector2 in [Vector2(-WALL_X*1.05,-rail-well),Vector2(-rail+well,rail-well),
                Vector2(rail+well,WALL_X*1.05)]:
            _box("structure",Vector3((span.x+span.y)*.5,4.101,(start+finish)*.5),
                Vector3(span.y-span.x,.24,finish-start),Color("#686762"))
    else:
        _ceiling_slab("structure", Vector3(0, 4.101, 0), Vector3(span_width * 2.1, .24, length), Color("#686762"))
    var ribs := floori(_shell_length()/9.75)
    for i in range(-ribs,ribs+1):
        var z := i * 4.877
        if _stop_id == LineOneArt.CHAMBERS and _crosswalk \
                and z >= ChambersMezzanine.STAIR_TOP-.14 and z <= ChambersMezzanine.STAIR_BOTTOM+.14:
            continue
        _ceiling_slab("structure", Vector3(0, 3.936, z), Vector3(span_width * 2.03, .183, .144), _girder)
        if not _rock and _archer_deck == 0 and not _raised_passage and not _times_two_levels() and not _west_fourth_lower and not _east_53_ind and _bryant_galleries.is_empty():
            _detail_box("metal", Vector3(0, 3.834, z), Vector3(_wall_x * 2.03, .028, .267), _girder.lightened(.107))
        else:
            _ceiling_slab("metal", Vector3(0, 3.834, z), Vector3(_wall_x * 2.03, .028, .267), _girder.lightened(.107))
        if i % 3 == 1:
            if _pelham_tracks:
                for side: float in [-1,1]:
                    _box("column",Vector3(side*_track_offset*.5,1.781,z),Vector3(.19,4.081,.287),_girder,true)
            elif _form != "island":
                _box("column",Vector3(0,1.781,z),Vector3(.226,4.081,.287),_girder,true)


func _newkirk_stair_span(z: float,padding: float) -> bool:
    return z>Newkirk.STAIR_TOP-padding and z<Newkirk.STAIR_BOTTOM+padding


func _elevated() -> void:
    var has_outer_tracks := (_open_four_tracks or _pelham_tracks) and _form=="dual"
    var inner_face := _boarding_inner_edge()
    _track_floor(_wall_x+2.94 if has_outer_tracks else inner_face+.11,_length,Color("#4f5049"))
    var outer := _wall_x
    for side in [-1, 1]:
        var px := float(side) * (_edge_x + outer) * .5
        _end_guards(side)
        var canopy := [Vector2(-31.0,31.0)]
        if _newkirk_headhouse:
            canopy = [Vector2(-31.0,Newkirk.STAIR_TOP-2.5),Vector2(Newkirk.STAIR_BOTTOM+1.25,31.0)]
        if is_finite(_brighton_public_z):
            var low := clampf(_brighton_public_z-BrightonLocal.CLEARANCE,-31.0,31.0)
            var high := clampf(_brighton_public_z+BrightonLocal.CLEARANCE,-31.0,31.0)
            canopy = [Vector2(-31.0,low),Vector2(high,31.0)]
        for span: Vector2 in canopy:
            if span.y-span.x<=.01: continue
            var z := (span.x+span.y)*.5
            var length := span.y-span.x
            _box("structure",Vector3(px,4.13,z),Vector3(_wall_x-_edge_x+.54,.146,length),_girder)
            for x_offset: float in [-1.284,0,1.284]:
                _box("metal",Vector3(px+x_offset,4.198,z),Vector3(.043,.054,length+.10),_girder.lightened(.16))
        _box("structure", Vector3(side * (inner_face + .24), .566, 0), Vector3(.24, .394, _length), _girder)
        if _setting == "viaduct":
            _box("metal", Vector3(side * (_edge_x + .51), -.445, 0),
                Vector3(.26, .68, _length), _girder.darkened(.21))
        var breaks: Array[Vector2] = [Vector2(-_length * .5, _length * .5)]
        if _connector_open and side > 0 and not has_outer_tracks:
            breaks = [Vector2(-_length * .5, passage_z(_stop_id) - PASSAGE_WIDTH * .5),
                Vector2(passage_z(_stop_id) + PASSAGE_WIDTH * .5, _length * .5)]
        var retaining_edge := outer+2.91 if has_outer_tracks else outer
        for span in breaks:
            var length := span.y - span.x
            var z := (span.x + span.y) * .5
            _solid(Vector3(side * retaining_edge, PLATFORM_Y + .535, z), Vector3(.115, 1.07, length))
            if _setting == "viaduct":
                _box("structure", Vector3(side * retaining_edge, PLATFORM_Y + .53, z),
                    Vector3(.115, 1.06, length), _girder)
                _box("metal", Vector3(side * (retaining_edge - .05), PLATFORM_Y + .325, z),
                    Vector3(.031, .056, length), _girder.lightened(.11))
            elif _setting == "cut":
                var taller := _newkirk_headhouse or is_finite(_brighton_public_z)
                var top := Newkirk.PLAZA_GRADE-.17 if taller else PLATFORM_Y+1.26
                var foot := PLATFORM_Y-1.66
                _box("brick",Vector3(side*retaining_edge,(top+foot)*.5,z),
                    Vector3(.272 if taller else .172,top-foot,length),_finish.darkened(.10))
                if taller:
                    for elevation: float in [3.13,5.29,Newkirk.PLAZA_GRADE-.24]:
                        _box("structure",Vector3(side*retaining_edge,elevation,z),
                            Vector3(.323,.212,length),_finish.darkened(.14))
                    for bay in range(ceili(span.x/8),floori(span.y/8)+1):
                        _box("structure",Vector3(side*(retaining_edge-.11),(top+foot)*.5,bay*8.0),
                            Vector3(.28,top-foot,.29),_finish.darkened(.08))
            else:
                _box("structure", Vector3(side * retaining_edge, PLATFORM_Y - .20, z),
                    Vector3(.142, .51, length), _finish.darkened(.22))
                _box("fence", Vector3(side * (retaining_edge + .034), PLATFORM_Y + .537, z),
                    Vector3(.035, 1.08, length), _girder.lightened(.21))
            _box("metal", Vector3(side * retaining_edge, PLATFORM_Y + 1.1, z),
                Vector3(.16, .084, length), _girder.lightened(.134))
            if _setting != "viaduct":
                for i in range(ceili(span.x/3.05), floori(span.y/3.05)+1):
                    _detail_box("metal", Vector3(side * retaining_edge, PLATFORM_Y + .535, i*3.05),
                        Vector3(.126, 1.08, .083), _girder)
        if _setting == "viaduct":
            for z in [-65.8, -43.9, -22.0, 0, 22.0, 43.9, 65.8]:
                var support: float = side * (_edge_x + .57)
                _box("structure", Vector3(support, -4.26, z),
                    Vector3(.50, 8.16, .537), _girder.darkened(.12))
                _box("structure", Vector3(px, -.245, z),
                    Vector3(outer - _edge_x + .16, .474, .469), _girder)
                var end := Vector3(support + side * 1.35, -.42, z - .05)
                var foot := Vector3(support, -2.52, z - .05)
                var vector := end - foot
                _box("structure", (foot + end) * .5, Vector3(vector.length(), .192, .173),
                    _girder, false, atan2(vector.y, vector.x))


func _willets_edges() -> Vector2:
    return Vector2(_willets_center+1.43,_track_offset-1.43)

func _willets_island() -> void:
    var edges := _willets_edges()
    var width := edges.y-edges.x
    var x := (edges.x+edges.y)*.5
    _deck("structure",Vector3(x,PLATFORM_Y-.25,0),Vector3(width,.50,_length),_stone.darkened(.30),true)
    _deck("floor",Vector3(x,PLATFORM_Y-.015,0),Vector3(width-.035,.032,_length-.02),_stone.lightened(.06))
    for edge: int in [-1,1]:
        var at := edges.x if edge<0 else edges.y
        _box("tactile",Vector3(at-edge*.287,PLATFORM_Y+.007,0),Vector3(.564,.017,_length-.018),Color("#d5af38"))
    _box("structure",Vector3(x,4.14,0),Vector3(width+.22,.15,74.0),_girder)
    for z: float in [-32.0,-21.0,-10.0,10.0,21.0,32.0]:
        if _crosswalk and z>_hall_z()-3.0 and z<_hall_z()+RUN+3.0: continue
        _box("metal_column",Vector3(x,2.60,z),Vector3(.23,3.05,.23),_girder,true)
        _box("diffuser",Vector3(x+.91,3.94,z),Vector3(.21,.045,2.05),Color("#e9e3cb"))
        _fixture_points.append(Vector3(x+.91,3.65,z))
    for z: float in [-21.0,21.0]:
        _sign(Vector3(x,2.71,z),1,_name,["7","7X"],false)
    for z: float in [-_length*.5+.09,_length*.5-.09]:
        _box("metal",Vector3(x,PLATFORM_Y+.92,z),Vector3(width,.083,.08),_girder,true)

func _flushing_upper_tracks() -> void:
    var deck_y := _flushing_flyover-.57
    var steel := Color("#3d4945")
    _box("structure",Vector3(_flushing_flyover_x,deck_y,0),Vector3(2.72,.45,_length+.27),steel,true)
    for side: float in [-1.0,1.0]:
        var x := _flushing_flyover_x+side*1.50
        for y: float in [deck_y,deck_y+1.19]:
            _box("metal",Vector3(x,y,0),Vector3(.17,.18,_length+.27),steel)
        for z: float in [-71.0,-51.0,-31.0,-11.0,11.0,31.0,51.0,71.0]:
            _box("metal",Vector3(x,deck_y+.59,z),Vector3(.17,1.19,.18),steel)
        for i in range(-9,9):
            var a := Vector3(x,deck_y,i*8.0)
            var b := Vector3(x,deck_y+1.19,(i+1)*8.0)
            if absi(i)%2==0:
                a.y += 1.19
                b.y -= 1.19
            var delta := b-a
            var axis := delta.normalized()
            var basis := Basis(Vector3.RIGHT,axis,Vector3.RIGHT.cross(axis))
            _instance("metal",(a+b)*.5,basis.scaled_local(Vector3(.104,delta.length(),.119)),steel)
        for z: float in [-65.8,-43.9,-22.0,0.0,22.0,43.9,65.8]:
            _box("structure",Vector3(_flushing_flyover_x+side*2.39,(deck_y-.27)*.5,z),Vector3(.30,deck_y+.27,.32),steel,true)
            _box("structure",Vector3(_flushing_flyover_x+side*1.22,deck_y-.32,z),Vector3(2.43,.31,.25),steel)

func _end_guards(side: int) -> void:
    var inner := side*(_boarding_inner_edge()+.098)
    var outer := side*(_wall_x-.033)
    var span := absf(outer-inner)
    var finish := _girder.lightened(.095)
    for end: int in [-1,1]:
        var z := _platform_center_z(side)+end*(_length*.5-.092)
        var x := (inner+outer)*.5
        for height: float in [.467,.901]:
            _box("metal",Vector3(x,PLATFORM_Y+height,z),Vector3(span,.077,.081),finish,true)
        for post: float in [inner,x,outer]:
            _box("metal",Vector3(post,PLATFORM_Y+.48,z),Vector3(.089,.96,.091),_girder)


func _cortlandt_west_landing() -> void:
    # Both Cortlandt Way stairs serve the southbound platform at this end.
    # The shared branch here is an in-game layout, not a measured passage.
    var width := _landing_x-_wall_x
    var x := -(_landing_x+_wall_x)*.5
    var y := PLATFORM_Y
    var z := CORTLANDT_WEST_Z
    _box("floor",Vector3(x,y-.096,z),Vector3(width+.048,.192,PASSAGE_WIDTH),_stone,true)
    for side: float in [-1.0,1.0]:
        var edge := z+side*(PASSAGE_WIDTH*.5+.065)
        _box("large_tile",Vector3(x,y+1.24,edge),Vector3(width,2.48,.131),_finish,true)
        _box("metal",Vector3(x,y+.92,edge-side*.106),Vector3(width-.23,.056,.067),Color("#a0aba9"))
    _box("structure",Vector3(x,y+2.56,z),Vector3(width+.059,.177,PASSAGE_WIDTH+.262),_stone,true)
    for position: float in [-8.44,-11.69,-13.35]:
        _box("diffuser",Vector3(position,y+2.457,z),Vector3(.91,.046,.257),Color("#eee9dd"))
        _fixture_points.append(Vector3(position,y+2.30,z))
    _sign(Vector3(-_wall_x+.105,y+2.42,z),1,"Exit   Cortlandt Way",[],false)


func _concourse() -> void:
    var direction := -1.0 if _style == "elevated" else 1.0
    var finish_y := PLATFORM_Y + direction * LANDING_RISE
    _landing = Vector3(_landing_x, finish_y, passage_z(_stop_id))
    var p0 := _wall_x + .36
    var p1 := p0 + 3.04
    var end_x := _landing_x
    var access := PASSAGE_WIDTH
    _box("structure", Vector3((_wall_x+p0) * .5, PLATFORM_Y - .095, passage_z(_stop_id)),
        Vector3(p0-_wall_x + .04, .19, access), _stone, true)
    _box("structure", Vector3((p1+end_x) * .5, finish_y - .122, passage_z(_stop_id)),
        Vector3(end_x-p1 + .02, .244, access), _stone, true)
    for i in 12:
        var x := p0 + (p1 - p0) * (float(i) + .5) / 12.0
        var y := PLATFORM_Y + direction * LANDING_RISE * (float(i) + .5) / 12.0
        _box("metal", Vector3(x, y - .077, passage_z(_stop_id)),
            Vector3((p1-p0)/12.0 + .003, .154, access - .042), _stone.lightened(.18))
        _box("structure", Vector3(x+.084, y+.002, passage_z(_stop_id)),
            Vector3(.023, .014, access - .064), Color("#d5b74d"))
    var angle := atan2(finish_y - PLATFORM_Y, p1-p0)
    var normal := Vector3(-sin(angle), cos(angle), 0)
    var center := Vector3((p0+p1)*.5, (PLATFORM_Y+finish_y)*.5, passage_z(_stop_id)) - normal * .065
    _solid(center, Vector3(Vector2(p1-p0, finish_y-PLATFORM_Y).length() + .014, .130, access), angle)
    var base := minf(PLATFORM_Y, finish_y) - .14
    var ceiling := maxf(PLATFORM_Y, finish_y) + 2.56
    for hand in [-1, 1]:
        var z := passage_z(_stop_id) + float(hand) * (access * .5 + .068)
        _box("tile", Vector3((_wall_x+end_x)*.5, (base+ceiling)*.5, z),
            Vector3(end_x-_wall_x, ceiling-base, .152), _finish, true)
        _box("metal", Vector3((p0+p1)*.5, (PLATFORM_Y+finish_y)*.5 + .916, z - hand * .138),
            Vector3(Vector2(p1-p0, LANDING_RISE).length(), .046, .053), Color("#8c918e"), false, angle)
    # The +X face stays open so the route can join its connector at this datum.
    for side in [-1, 1]:
        _box("tile", Vector3(end_x - .039, finish_y + 1.16, passage_z(_stop_id) + float(side) * (access * .5 - .067)),
            Vector3(.121, 2.32, .134), _finish, true)
    _box("tile", Vector3(end_x - .039, finish_y + 2.429, passage_z(_stop_id)),
        Vector3(.121, .224, access), _finish, true)
    _box("structure", Vector3((_wall_x+end_x)*.5, ceiling+.063, passage_z(_stop_id)),
        Vector3(end_x-_wall_x+.16, .163, access+.252), _stone)
    for dx in [1.12, 3.81, 6.08]:
        if _wall_x+dx>end_x-.35: continue
        _box("diffuser", Vector3(_wall_x + dx, ceiling - .029, passage_z(_stop_id)),
            Vector3(.574, .039, .359), Color("#fff4db"))
        _fixture_points.append(Vector3(_wall_x + dx, ceiling - .19, passage_z(_stop_id)))
    var direction_label := "Exit  •  Transfer" if _routes.size() > 1 else "Exit"
    _sign(Vector3(_wall_x - .143, PLATFORM_Y + 1.885, passage_z(_stop_id)), -1, direction_label, [], false)
    _sign(Vector3(end_x - .112, finish_y + 2.38, passage_z(_stop_id)), -1, _name, [], false)


func _seat(x: float, z: float, side: int) -> void:
    var renewed := _stop_id == ChelseaArt.EIGHTEENTH
    _box("furniture", Vector3(x, PLATFORM_Y+.439, z), Vector3(.438, .086, 1.64),
        Color("#956e48") if renewed else Color("#785b46"),true)
    _box("furniture", Vector3(x+side*.184, PLATFORM_Y+.685, z), Vector3(.066, .399, 1.56),
        Color("#9b7550") if renewed else Color("#7e624b"))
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
            if (_crosswalk and z<0) or (_archer_deck>0 and z*archer_z_sign()<0): continue
            var face := Basis(Vector3.UP, PI if z > 0 else 0.0)
            var center := Vector3(0, PLATFORM_Y + 1.59, z)
            _notice_supports(center,face)
            _notice(center,face,"Platform safety","Stand behind the yellow strip")
        return
    for side: int in [-1, 1]:
        var x := side * (_wall_x - (.43 if _form == "dual" else .195))
        var face := Basis(Vector3.UP, -side * PI * .5)
        var notice_positions := [-8.67,11.40] if _stop_id == PennArt.TWENTY_EIGHTH else [-5.90,8.28]
        for z: float in notice_positions:
            var y := PLATFORM_Y + 1.69
            var center := Vector3(x, y, _platform_center_z(side)+z)
            var no_wall := _style == "elevated" or _form == "dual"
            if no_wall:
                _notice_supports(center,face)
            var info := "Staten Island Ferry connection" if _stop_id == "S31" else "Station information"
            _notice(center, face, _name if z > 0 else "Platform safety", info if z > 0 else "Stand behind the yellow strip")
        if _style == "elevated":
            for z in [-25.8, 24.9]:
                _windscreen(side, z)
        elif _form != "dual" and _stop_id != LineOneArt.WTC:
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
    var x := side * (_wall_x - .21)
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
    var x := side * (_wall_x - .122)
    var y := 3.338 if _style in ["vault","modern"] else 3.365
    if PennArt.supports(_stop_id): y = 3.918
    if _stop_id == MidtownArt.PENN: y = 3.932
    if EarlyIrtArt.supports(_stop_id): y = 4.474 if _stop_id == EarlyIrtArt.FIFTIETH else 3.913
    var spans: Array[Vector2] = [Vector2(left,right)]
    if _connector_open and side > 0:
        spans = [Vector2(left,passage_z(_stop_id) - PASSAGE_WIDTH*.6),Vector2(passage_z(_stop_id) + PASSAGE_WIDTH*.6,right)]
    for span in spans:
        var z := (span.x+span.y)*.5
        var distance := span.y-span.x
        _box("metal",Vector3(x,y,z),Vector3(.067,.043,distance),_girder.lightened(.19))
        for i in range(ceili(span.x/4.11), floori(span.y/4.11)+1):
            _detail_box("metal",Vector3(x,y,i*4.11),Vector3(.083,.108,.073),_girder.lightened(.23))


# Facing passengers along the island, place each service above its boarding edge.
func _times_edge_boards() -> void:
    if _four_track_widths.x<=0.0 or _stop_id not in ["127","R16","A27"]: return
    var local: Array = {"127":["1"],"R16":["N","R","W"],"A27":["C","E"]}[_stop_id]
    var express: Array = {"127":["2","3"],"R16":["Q"],"A27":["A"]}[_stop_id]
    for side: float in [-1,1]:
        var direction := "Uptown" if side*global_basis.x.x>0 else "Downtown"
        for inner: bool in [true,false]:
            var x := side*(_edge_x+1.54 if inner else _wall_x-1.82)
            var title := direction+(" Express" if inner else " Local")
            var bullets := express if inner else local
            var size := _board_size(title,bullets.size(),2.42,true)
            for offset: float in [-30.5,31.0]:
                var z := _platform_center_z(side)+offset
                var at := Vector3(x,3.44,z)
                _place_board(at,Basis.IDENTITY,size,false)
                for yaw: float in [0.,PI]:
                    _board_face(at,Basis(Vector3.UP,yaw),title,bullets,size,true)
                for end: float in [-.35,.35]:
                    _fixture_hanger(x+size.x*end,at.y+size.y*.5,z)


func _add_platform_markers() -> void:
    _times_edge_boards()
    var platforms := [0.0] if _form == "island" else [-(_edge_x + _wall_x)*.5, (_edge_x + _wall_x)*.5]
    if _form=="mixed": platforms.append(0.0)
    var marker_y := 3.65 if _style in ["modern", "vault"] else 3.57
    if _stop_id == TimesSquareArt.SHUTTLE: marker_y = 3.51
    for x: float in platforms:
        var stopping: Array = (["4","5"] if is_zero_approx(x) else ["2","3","4"]) if _form=="mixed" else _routes
        for offset: float in [-11.7,11.7]:
            var z := _platform_center_z(signf(x))+offset
            if _rock: z = -17. if offset<0 else 31.
            # Keep hanging signs outside the stair flights and lift shafts.
            if _stop_id in ["725","127","R16"] and offset<0.: z = -23.5
            if _stop_id=="902" and offset<0.: z = -23.5
            var backplate := _board_size(_name, stopping.size(), 3.02, true)
            var height := marker_y
            if _stop_id == TimesSquareArt.PORT_AUTHORITY:
                height = minf(marker_y,3.79-backplate.y*.5)
            var center := Vector3(x, height, z)
            _place_board(center, Basis.IDENTITY, backplate, false)
            _board_face(center, Basis.IDENTITY, _name, stopping, backplate, true)
            _board_face(center, Basis(Vector3.UP, PI), _name, stopping, backplate, true)
            for end: float in [-.30, .30]:
                _fixture_hanger(x + end * backplate.x, height + backplate.y * .5, z)
            _platform_sign_count += 1


func _sign(center: Vector3, side: int, text: String, bullets: Array, historic: bool) -> void:
    var face := Basis(Vector3.UP, float(side) * PI * .5)
    var board := _board_size(text, bullets.size(), 3.40, false)
    _place_board(center, face, board, historic)
    _board_face(center, face, text, bullets, board, false)


func _board_size(text: String, routes: int, limit: float, overhead: bool, rows := 1) -> Vector2:
    var target_scale := .0053 if overhead else .0046
    var name_width := _board_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BOARD_FONT_SIZE).x * target_scale
    var wants_wrap := name_width > limit - .22 and text.contains(" ")
    var height := .46 if routes == 0 else .63
    if wants_wrap:
        height += .17
    var columns := ceili(float(routes)/rows)
    var width := clampf(maxf(name_width + .23, columns * .245 + .19), 1.05, limit)
    return Vector2(width,height+(rows-1)*BADGE_ROW_PITCH)


func _place_board(center: Vector3, face: Basis, board: Vector2, historic: bool) -> void:
    var finish := Color("#27322c") if historic else Color("#191c20")
    _instance("wayfinding", center, face.scaled_local(Vector3(board.x, board.y, .056)), finish)
    if historic:
        for edge: float in [-1, 1]:
            _instance("wayfinding", center + face * Vector3(0, edge * (board.y*.5 - .024), .034),
                face.scaled_local(Vector3(board.x - .035, .023, .019)), _tint.lightened(.39))


func _board_face(center: Vector3, face: Basis, text: String, routes: Array, board: Vector2, overhead: bool, rows := 1) -> void:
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
    var title_y := (.152 if rows>1 else .104) if not routes.is_empty() else 0.0
    var label := _label(center + face * Vector3(0, title_y, .043), face, wrapped, glyph_scale,
        Color("#fffdf8"), BOARD_FONT_SIZE, "PlatformMarker" if overhead else "StationBoard")
    label.set_meta("station_text", text)
    if routes.is_empty():
        return
    var columns := ceili(float(routes.size())/rows)
    for i in routes.size():
        var row := floori(float(i)/columns)
        var count := mini(columns,routes.size()-row*columns)
        var step := minf(.246,(board.x-.17)/count)
        var marker := minf(.196,step-.025)
        var code: String = routes[i]
        var offset := (i-row*columns-(count-1)*.5)*step
        var y := -.5*board.y+.137+(rows-1-row)*BADGE_ROW_PITCH
        _route_badge(center+face*Vector3(offset,y,.047),face,code,marker)


func _route_badge(location: Vector3, face: Basis, code: String, diameter: float) -> void:
    var word := "SIR" if code == "SI" else code
    var shape := face * Basis(Vector3.RIGHT, PI * .5)
    var dimensions := Vector3(diameter, .020, diameter)
    var kind := "badge"
    if code in EXPRESS_MARKERS:
        kind = "express_badge"
        shape = face * Basis(Vector3.BACK, PI * .25)
        dimensions = Vector3(diameter*.71, diameter*.71, .020)
        word = code.left(1)
    _instance(kind, location, shape.scaled_local(dimensions), Color(ROUTE_COLORS[code]))
    var text_size := 27 if code == "SI" else 34
    var text_scale := diameter / 54.0 if code == "SI" else diameter / 42.0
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
    label.transform = _curve_pose(at,face)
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


func _curve_pose(at: Vector3, basis: Basis) -> Transform3D:
    if _public_platform_curve == null: return Transform3D(basis,at)
    return Transform3D(_public_platform_curve.yaw_frame(at.z)*basis,_public_platform_curve.bend(at))


func _solid(at: Vector3, size: Vector3, roll: float = 0.0) -> void:
    var part := CollisionShape3D.new()
    if not _box_shapes.has(size):
        var box := BoxShape3D.new()
        box.size = size
        _box_shapes[size] = box
    part.shape = _box_shapes[size]
    part.transform = _curve_pose(at,Basis(Vector3.BACK,roll))
    _physics.add_child(part)


func _box(kind: String, at: Vector3, size: Vector3, tint: Color, solid: bool = false, roll: float = 0.0) -> void:
    if _public_platform_curve != null and size.z >= 3.2 and kind not in ["diffuser","badge","express_badge"]:
        _curved_box(kind,at,size,tint,solid,roll)
        return
    _instance(kind, at, Basis(Vector3.BACK, roll).scaled_local(size), tint)
    if solid:
        _solid(at, size, roll)


func _detail_box(kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    _instance(kind, at, Basis.IDENTITY.scaled_local(size), tint, true)


func _instance(kind: String, at: Vector3, frame: Basis, tint: Color, detail := false) -> void:
    var key := "%s@%d" % [kind, floori(at.z / DETAIL_CELL)] if detail else kind
    if not _batches.has(key):
        _batches[key] = [[], []]
    _batches[key][0].append(_curve_pose(at,frame))
    _batches[key][1].append(tint)


func _curved_box(kind: String, at: Vector3, size: Vector3, tint: Color, solid: bool, roll: float) -> void:
    if not _curved_batches.has(kind):
        var builder := SurfaceTool.new()
        builder.begin(Mesh.PRIMITIVE_TRIANGLES)
        _curved_batches[kind] = builder
    var surface := _curved_batches[kind]
    var color := tint.srgb_to_linear() if RenderingServer.get_current_rendering_method()!="gl_compatibility" else tint
    var section := Basis(Vector3.BACK,roll)
    var corners := PackedVector3Array()
    for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
        corners.append(section*Vector3(corner.x*size.x*.5,corner.y*size.y*.5,0))
    var cuts := maxi(1,ceili(size.z/2.5))
    for i in cuts:
        var piece := PackedVector3Array()
        for edge: int in [i,i+1]:
            var z := lerpf(-size.z*.5,size.z*.5,float(edge)/float(cuts))
            for corner: Vector3 in corners:
                piece.append(_public_platform_curve.bend(at+corner+Vector3.BACK*z))
        for face: Array in [[0,3,7,4],[1,5,6,2],[0,4,5,1],[3,2,6,7]]:
            _curved_face(surface,piece,face,color)
        if i==0: _curved_face(surface,piece,[0,1,2,3],color)
        if i==cuts-1: _curved_face(surface,piece,[4,7,6,5],color)
        if solid:
            var shape := ConvexPolygonShape3D.new()
            shape.points = piece
            var collider := CollisionShape3D.new()
            collider.shape = shape
            _physics.add_child(collider)


func _curved_face(surface: SurfaceTool, corners: PackedVector3Array, face: Array, tint: Color) -> void:
    for indices: Array in [[face[0],face[1],face[2]],[face[0],face[2],face[3]]]:
        var a := corners[indices[0]]
        var b := corners[indices[1]]
        var c := corners[indices[2]]
        var normal := (c-a).cross(b-a).normalized()
        for vertex: Vector3 in [a,b,c]:
            surface.set_color(tint)
            surface.set_normal(normal)
            surface.add_vertex(vertex)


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
            obj.visibility_range_end = 32.0 if kind == TimesSquareArt.COLUMN_SPLICE else DETAIL_CULL_DISTANCE
            obj.visibility_range_end_margin = 7.0
            detail_instances += batch.instance_count
            detail_batches += 1
        elif kind in ["badge", "express_badge"]:
            obj.visibility_range_end = BOARD_CULL_DISTANCE + _length*.3
        _kit.add_child(obj)
    for kind: String in _curved_batches:
        var surface := _curved_batches[kind]
        surface.set_material(_base_mesh(kind).surface_get_material(0))
        var mesh := MeshInstance3D.new()
        mesh.name = "Curved"+kind.capitalize()
        mesh.mesh = surface.commit()
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _kit.add_child(mesh)
    _curved_batches.clear()
    set_meta("station_detail_instances", detail_instances)
    set_meta("station_detail_batches", detail_batches)
    _batches.clear()


static func _base_mesh(kind: String) -> Mesh:
    if _bases.has(kind):
        return _bases[kind] as Mesh
    var flanged_column := TimesSquareArt.column_mesh(kind)
    if flanged_column != null:
        _bases[kind] = flanged_column
        return flanged_column
    var shape_is_round := kind in ["badge","chambers_pipe",PennArt.HEX,EarlyIrtArt.IRON]
    var mesh: PrimitiveMesh = CylinderMesh.new() if shape_is_round else BoxMesh.new()
    if mesh is CylinderMesh:
        mesh.radial_segments = 6 if kind == PennArt.HEX else 12 if kind in ["chambers_pipe", EarlyIrtArt.IRON] else 20
        mesh.rings = 0 if kind == PennArt.HEX else 1
        mesh.top_radius = .5
        mesh.bottom_radius = .5
        mesh.height = 1.0
    var station_finish := LineOneArt.surface_material(kind)
    if station_finish == null: station_finish = VarickArt.surface_material(kind)
    if station_finish == null: station_finish = MidtownArt.surface_material(kind)
    if station_finish == null and kind in [EarlyIrtArt.FRAME,EarlyIrtArt.CARAVEL]:
        station_finish = VarickArt.surface_material("varick_glaze")
    if station_finish != null:
        mesh.material = station_finish
    elif kind == "tactile":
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
    elif kind == TimesSquareArt.FLUSHING_FLOOR:
        var surface := ShaderMaterial.new()
        surface.shader = preload("res://materials/flushing_platform_floor.gdshader")
        mesh.material = surface
    elif kind in ["tile", "large_tile", "brick", "floor", TimesSquareArt.FLOOR]:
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
        elif kind == TimesSquareArt.FLOOR:
            period = Vector2(.305,.305)
        surface.set_shader_parameter("tile_size", period)
        surface.set_shader_parameter("floor_tiles", kind in ["floor",TimesSquareArt.FLOOR])
        surface.set_shader_parameter("stagger", kind in ["brick", "floor"])
        mesh.material = surface
    else:
        var surface := StandardMaterial3D.new()
        surface.vertex_color_use_as_albedo = true
        var is_metal := kind in ["metal", "metal_column", EarlyIrtArt.IRON]
        surface.roughness = .39 if is_metal else .73
        surface.metallic = .56 if is_metal else .04
        if kind in ["diffuser", "badge", "express_badge", "wayfinding"]:
            surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mesh.material = surface
    _bases[kind] = mesh
    return mesh
