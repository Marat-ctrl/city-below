extends Node3D
## MTA records anchor the point outdoors. The walk between anchors is a game layout.

const Passage := preload("res://scripts/manhattan/transfer_kit.gd")
const PUBLIC_TYPES := ["stair", "stair/escalator", "escalator", "elevator", "station house", "easement - street"]
const WALKABLE_STREET_TYPES := ["elevator", "stair", "stair/escalator", "escalator", "station house",
    "easement - street", "walkway", "ramp", "stair/ramp", "stair/ramp/walkway", "overpass"]
const DECK_LENGTH := 4.1
const DECK_WIDTH := 3.8
const RAIL_HEIGHT := 1.12
const END_RAIL_Z := DECK_LENGTH - .074
const STREET_COLOR := Color("#89949a")
const HANDRAIL := Color("#5c7075")
const MARK := Color("#72dce3")
const PORTAL_MASONRY := Color("#8d8d83")
const CONCRETE := Color("#747774")
const ASPHALT := Color("#4d5153")
const CURB := Color("#8a8c83")

var stage_offset := Vector3.ZERO
var _source_street := Vector3.ZERO
var _walk := PackedVector3Array()
var _passage: Node3D
var _deck: Node3D

static func nearest(station: Dictionary, entries: Array, project: Callable, limit := 6) -> Array[Dictionary]:
    var matches: Array[Dictionary] = []
    var fallback: Array[Dictionary] = []
    var result: Array[Dictionary] = []
    var station_geo := _geo(station)
    var complex_id := _id(station.get("complex",""))
    var stop_id := _id(station.get("id",""))
    if limit <= 0 or not project.is_valid() or not station_geo.is_finite():
        return result
    var center := _project(project, station)
    if not center.is_finite() or (complex_id.is_empty() and stop_id.is_empty()):
        return result
    for value in entries:
        if not value is Dictionary:
            continue
        var item: Dictionary = value
        var item_complex := _id(item.get("complex",""))
        var item_stop := _id(item.get("stop_id",""))
        var same_complex := not complex_id.is_empty() and item_complex == complex_id
        var same_stop := not stop_id.is_empty() and item_stop == stop_id and (complex_id.is_empty() or item_complex.is_empty())
        if not same_complex and not same_stop:
            continue
        if not _is_public(item):
            continue
        var geo := _geo(item)
        if not geo.is_finite():
            continue
        var point := _project(project, item)
        if not point.is_finite():
            continue
        var option := item.duplicate()
        option["point"] = point
        option["distance_m"] = Vector2(point.x - center.x, point.z - center.z).length()
        if same_complex:
            matches.append(option)
        else:
            fallback.append(option)
    if matches.is_empty():
        matches = fallback
    matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if is_equal_approx(a["distance_m"], b["distance_m"]):
            return str(a.get("id","")) < str(b.get("id",""))
        return a["distance_m"] < b["distance_m"])
    var visited: Dictionary[String, bool] = {}
    for option in matches:
        var anchor := "%.6f/%.6f/%s" % [float(option["lat"]),float(option["lon"]),option.get("kind","")]
        if visited.has(anchor):
            continue
        visited[anchor] = true
        result.append(option)
        if result.size() == limit:
            break
    return result

static func can_model_street_walk(entry: Dictionary, allow_one_way := false) -> bool:
    var kind := str(entry.get("kind","")).strip_edges().to_lower()
    var enters: bool = entry.get("entry_allowed",false) == true
    var leaves: bool = entry.get("exit_allowed",false) == true
    return kind in WALKABLE_STREET_TYPES and _geo(entry).is_finite() \
        and ((enters and leaves) or (allow_one_way and (enters or leaves))) \
        and str(entry.get("restricted","")).to_lower() not in ["yes","true","1"]


static func direct_walk_entries(station: Dictionary, entries: Array, project: Callable,
        limit := 1) -> Array[Dictionary]:
    var candidates: Array[Dictionary] = []
    if limit <= 0 or not project.is_valid():
        return candidates
    var center := _project(project,station)
    if not center.is_finite():
        return candidates
    var stop := _id(station.get("id",""))
    var complex := _id(station.get("complex",""))
    for entry: Variant in entries:
        if not entry is Dictionary or not can_model_street_walk(entry):
            continue
        var own_stop := not stop.is_empty() and _id(entry.get("stop_id","")) == stop
        var shared_complex := not complex.is_empty() and _id(entry.get("complex","")) == complex
        if not own_stop and not shared_complex: continue
        var pin := _project(project,entry)
        if not pin.is_finite(): continue
        var option: Dictionary = entry.duplicate()
        option["point"] = pin
        option["distance_m"] = Vector2(center.x-pin.x,center.z-pin.z).length()
        option["same_constituent"] = own_stop
        candidates.append(option)
    candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        if a["same_constituent"] != b["same_constituent"]:
            return a["same_constituent"]
        if is_equal_approx(a["distance_m"],b["distance_m"]):
            return String(a["id"]) < String(b["id"])
        return a["distance_m"] < b["distance_m"]
    )
    var walks: Array[Dictionary] = []
    var anchors := {}
    for option: Dictionary in candidates:
        var anchor := "%.7f/%.7f/%s" % [float(option["lat"]),float(option["lon"]),option["kind"]]
        if anchors.has(anchor): continue
        anchors[anchor] = true
        walks.append(option)
        if walks.size() == limit: break
    return walks


static func label_for(entry: Dictionary) -> String:
    var name := str(entry.get("name","")).strip_edges()
    var kind := _kind_label(str(entry.get("kind","")))
    var description := name + " · " + kind if not name.is_empty() else kind
    if entry.has("distance_m"):
        description += " · %d м по прямой" % roundi(float(entry["distance_m"]))
    return description

func build(from: Vector3, entry: Dictionary, street_y: float, offset := Vector3.ZERO) -> bool:
    _clear()
    var geo := _geo(entry)
    var point: Variant = entry.get("point")
    if not is_inside_tree() or not _is_public(entry) or not geo.is_finite() or not point is Vector3:
        return false
    var projected: Vector3 = point
    if not is_finite(street_y) or not from.is_finite() or not projected.is_finite() or not offset.is_finite():
        return false
    stage_offset = offset
    _source_street = Vector3(projected.x, street_y, projected.z)
    var street := _source_street + stage_offset
    var start := from + stage_offset
    if start.distance_squared_to(street) < 0.0004:
        start += Vector3.BACK * 1.8
    set_meta("layout", "Схема выхода: схематическая геометрия, не обмеры")
    set_meta("entrance_id", str(entry.get("id","")))
    _passage = Passage.new()
    _passage.name = "SchematicPublicPassage"
    add_child(_passage)
    var street_name := String(entry.get("name","")).strip_edges()
    _passage.build(start,street,"Public exit","street",Vector3.ZERO,Vector3.ZERO,{"street_name":street_name})
    _walk = _passage.walk_points()
    if _walk.size() < 2:
        _clear()
        return false

    var heading := _walk[-1] - _walk[-2]
    heading.y = 0.0
    heading = heading.normalized()
    if heading.is_zero_approx():
        heading = Vector3.FORWARD
    _build_deck(street, heading, entry)
    _walk.append(street + heading * (DECK_LENGTH - 0.75))
    return true

func walk_points() -> PackedVector3Array:
    return _walk.duplicate()

func source_street_position() -> Vector3:
    return _source_street

func physical_street_position() -> Vector3:
    return _source_street + stage_offset

func _clear() -> void:
    for old in [_passage, _deck]:
        if is_instance_valid(old):
            remove_child(old)
            old.queue_free()
    var marker := get_node_or_null("StreetPublicPoint")
    if marker != null:
        remove_child(marker)
        marker.queue_free()
    _passage = null
    _deck = null
    _walk.clear()

func _build_deck(street: Vector3, heading: Vector3, entry: Dictionary) -> void:
    _deck = Node3D.new()
    _deck.name = "SchematicStreetLanding"
    add_child(_deck)
    var basis := Basis(Vector3.UP, atan2(heading.x, heading.z))
    _deck.global_transform = Transform3D(basis, street)
    _build_pavement()
    _build_mouth()
    _box(_deck, Vector3(0, -.13, DECK_LENGTH * .5 - .014),
        Vector3(DECK_WIDTH, .255, DECK_LENGTH + .030), STREET_COLOR, true)
    for i in 4:
        _box(_deck, Vector3(0, .002, (i + 1) * .79),
            Vector3(DECK_WIDTH - .2, .007, .02), Color("#697981"), false)
    _build_guardrails()
    for x in [-1.12, 1.12]:
        _box(_deck,Vector3(x,.69,END_RAIL_Z),Vector3(.080,1.42,.080),HANDRAIL,false)
    _box(_deck, Vector3(0, 1.43, END_RAIL_Z),
        Vector3(2.84, .63, .075), Color("#213843"), false)
    var street_name := String(entry.get("name","")).strip_edges()
    _deck_sign("EXIT",Vector3(0,1.53,DECK_LENGTH-.118),.0042,2.62)
    if not street_name.is_empty():
        _deck_sign(street_name,Vector3(0,1.30,DECK_LENGTH-.118),.0028,2.62)
    var light := OmniLight3D.new()
    light.position = Vector3(0, 3.65, 1.8)
    light.omni_range = 4.8
    light.light_energy = .33
    light.light_specular = .11
    light.light_color = Color("#e0ecf2")
    light.shadow_enabled = false
    _deck.add_child(light)

    var marker := Node3D.new()
    marker.name = "StreetPublicPoint"
    marker.set_meta("official_latitude", entry["lat"])
    marker.set_meta("official_longitude", entry["lon"])
    marker.set_meta("official_kind",entry.get("kind",""))
    marker.set_meta("note","Координаты MTA; высота и проход в игре условны")
    add_child(marker)
    marker.global_position = street
    var ring := MeshInstance3D.new()
    var circle := TorusMesh.new()
    circle.inner_radius = .20
    circle.outer_radius = .31
    circle.rings = 16
    circle.ring_segments = 10
    circle.material = _material(MARK, true)
    ring.mesh = circle
    ring.position.y = .07
    ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    marker.add_child(ring)

func _build_guardrails() -> void:
    var end := DECK_WIDTH * .5 - .11
    for side: int in [-1,1]:
        var x := side * end
        var mid_z := DECK_LENGTH * .5
        _box(_deck,Vector3(x,RAIL_HEIGHT-.044,mid_z),
            Vector3(.076,.088,DECK_LENGTH),HANDRAIL,false)
        _box(_deck,Vector3(x,.23,mid_z),
            Vector3(.077,.38,DECK_LENGTH),HANDRAIL,false)
        for z in [.10,DECK_LENGTH*.51,END_RAIL_Z]:
            _box(_deck,Vector3(x,RAIL_HEIGHT*.5,z),
                Vector3(.073,RAIL_HEIGHT,.072),HANDRAIL,false)
        _collider(_deck,Vector3(x,RAIL_HEIGHT*.5,mid_z),
            Vector3(.082,RAIL_HEIGHT,DECK_LENGTH))
    var span := 2.0 * end + .073
    _box(_deck,Vector3(0,.43,END_RAIL_Z),Vector3(span,.86,.09),HANDRAIL,false)
    _box(_deck,Vector3(0,RAIL_HEIGHT-.044,END_RAIL_Z),
        Vector3(span,.088,.09),HANDRAIL,false)
    _box(_deck,Vector3(0,RAIL_HEIGHT*.5,END_RAIL_Z),
        Vector3(.073,RAIL_HEIGHT,.072),HANDRAIL,false)
    # The street beyond this rail is scenery; T opens the walkable street view.
    _collider(_deck,Vector3(0,RAIL_HEIGHT*.5,END_RAIL_Z),
        Vector3(span,RAIL_HEIGHT,.095))

func _build_pavement() -> void:
    var pavement := Node3D.new()
    pavement.name = "LocalPavement"
    _deck.add_child(pavement)
    # The fallback stops at the portal plane. Rear shoulders leave the shaft clear.
    _box(pavement,Vector3(0,-1.45,49.99),Vector3(162.0,2.20,100.0),ASPHALT,false)
    _box(pavement,Vector3(0,-.252,4.62),Vector3(147.0,.30,9.30),CONCRETE,false)
    _box(pavement,Vector3(0,-.223,9.26),Vector3(147.0,.26,.23),CURB,false)
    _box(pavement,Vector3(0,-.366,18.49),Vector3(155.0,.30,18.48),ASPHALT,false)
    _box(pavement,Vector3(0,-.235,34.97),Vector3(149.0,.35,14.49),CONCRETE,false)
    _box(pavement,Vector3(0,-.222,27.73),Vector3(149.0,.27,.24),CURB,false)
    for side: float in [-1.0,1.0]:
        _box(pavement,Vector3(side*39.92,-.281,-1.14),Vector3(76.0,.36,2.34),CONCRETE,false)
        _box(pavement,Vector3(side*2.85,.470,-.20),Vector3(2.26,1.10,.28),PORTAL_MASONRY,false)
        _box(pavement,Vector3(side*2.85,1.033,-.20),Vector3(2.30,.065,.34),CURB,false)
        for step in range(1,15):
            var x := step*2.4
            _box(pavement,Vector3(side*x,-.100,4.62),Vector3(.018,.004,9.16),
                Color("#606461"),false)
    for stripe in range(-13,14):
        _box(pavement,Vector3(stripe*4.9,-.212,18.8),Vector3(2.46,.008,.10),
            Color("#8c855c"),false)


func _deck_sign(copy: String, at: Vector3, scale: float, fit: float) -> void:
    var sign := Label3D.new()
    sign.text = copy
    sign.position = at
    sign.rotation.y = PI
    sign.font_size = 50
    var font := ThemeDB.get_fallback_font()
    sign.font = font
    var pixels := font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1.0,50).x
    sign.pixel_size = minf(scale,fit/maxf(pixels,1.0))
    sign.modulate = Color("#fff9e7")
    sign.outline_size = 0
    sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _deck.add_child(sign)


func _build_mouth() -> void:
    var width := Passage.HALF_WIDTH
    var height := Passage.HEIGHT
    for side: float in [-1.0,1.0]:
        var x := side*(width+.157)
        _box(_deck,Vector3(x,height*.50-.12,-.13),Vector3(.326,height+.34,.38),
            PORTAL_MASONRY,false)
        _box(_deck,Vector3(side*(x*side-.127),height*.51,-.103),Vector3(.054,height-.031,.36),
            Color("#465b51"),false)
        _box(_deck,Vector3(side*(width+.28),-.104,.22),Vector3(.72,.23,.66),
            PORTAL_MASONRY,false)
    _box(_deck,Vector3(0,height+.066,-.138),Vector3(2.0*width+.66,.20,.42),
        PORTAL_MASONRY,false)
    _box(_deck,Vector3(0,height-.024,.090),Vector3(width*2.0,.063,.095),Color("#465b51"),false)
    for x in [-width*.59,width*.59]:
        _box(_deck,Vector3(x,height-.079,.081),Vector3(.244,.037,.103),Color("#e6dfc7"),false)
    _box(_deck,Vector3(0,-.022,.146),Vector3(2.0*width,.034,.34),Color("#9a988b"),false)


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid: bool) -> void:
    var visual := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    box.material = _material(color)
    visual.mesh = box
    visual.position = at
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    if solid:
        _collider(parent,at,size)

func _collider(parent: Node3D, at: Vector3, size: Vector3) -> void:
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    body.position = at
    parent.add_child(body)
    var shape := BoxShape3D.new()
    shape.size = size
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)

func _material(color: Color, emissive := false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = .86
    if emissive:
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    return material

static func _project(project: Callable, record: Dictionary) -> Vector3:
    var world: Variant = project.call(_number(record.get("lat")),_number(record.get("lon")))
    return world if world is Vector3 else Vector3(INF, INF, INF)

static func _geo(record: Dictionary) -> Vector2:
    var lat := _number(record.get("lat"))
    var lon := _number(record.get("lon"))
    if not is_finite(lat) or not is_finite(lon) or absf(lat) > 90.0 or absf(lon) > 180.0:
        return Vector2(INF, INF)
    return Vector2(lat,lon)

static func _number(value: Variant) -> float:
    if value is int or value is float:
        return float(value)
    if value is String and value.is_valid_float():
        return value.to_float()
    return INF

static func _id(value: Variant) -> String:
    if value == null:
        return ""
    if value is float and is_finite(value) and is_equal_approx(value, roundf(value)):
        value = int(value)
    var text := str(value).strip_edges()
    return "" if text in ["0","null","<null>"] else text

static func _is_public(entry: Dictionary) -> bool:
    var kind := str(entry.get("kind","")).strip_edges().to_lower()
    if kind not in PUBLIC_TYPES:
        return false
    var exit_flag := str(entry.get("exit","")).to_lower()
    var public_flag := str(entry.get("public","")).to_lower()
    var restricted := str(entry.get("restricted","")).to_lower()
    return exit_flag not in ["no","false","0"] and public_flag not in ["no","false","0"] and restricted not in ["yes","true","1"]

static func _kind_label(kind: String) -> String:
    match kind.to_lower():
        "stair":
            return "Лестница"
        "escalator":
            return "Эскалатор"
        "stair/escalator":
            return "Лестница и эскалатор"
        "elevator":
            return "Лифт"
        "station house":
            return "Вестибюль"
        "easement - street":
            return "Доступ с улицы"
        _:
            return "Вход MTA"
