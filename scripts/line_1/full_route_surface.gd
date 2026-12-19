extends Node3D
## Surface station kit for the Line 1 preview. Trackbed and rails are built by the route.
## Architectural references (not engineering dimensions):
## Dyckman: https://s3.amazonaws.com/NARAprodstorage/lz/electronic-records/rg-079/NPS_NY/04001021.pdf#page=4
## 125 St: https://www.loc.gov/pictures/item/2018701069/ and
## https://www.nyc.gov/assets/planning/download/pdf/applicants/env-review/west_harlem/07_feis.pdf#page=15
## 242 St: https://www.nyc.gov/html/bxcb8/downloads/pdf/traffic/dot_presentation_broadway_april_2017.pdf#page=1

const PLATFORM_Y := 1.09
const CAR_MARGIN := 1.429
const COLORS := {
    "deck": Color("#858480"), "skirt": Color("#535a58"), "edge": Color("#dca625"),
    "stone": Color("#7a756b"), "coping": Color("#9a9487"), "steel": Color("#48554c"),
    "iron": Color("#26332d"), "rivets": Color("#6a7266"), "stairs": Color("#6f7169"),
    "roof": Color("#646d65"), "seam": Color("#4f5750"), "red_roof": Color("#7a3d38"),
    "cream": Color("#c6b997"), "wood": Color("#775844"), "frame": Color("#8c9189"),
    "glass": Color("#6c8181"), "board": Color("#161a1b"), "light": Color("#fff0cc"),
    "line": Color("#c62837")
}
var _boxes: Dictionary = {}
var _body: StaticBody3D
var _spawn := Vector3.ZERO
var _accent := Color("#48554c")
var _lamp_origins := PackedVector3Array()

func build(station: Dictionary, profile: Dictionary) -> void:
    _lamp_origins.clear()
    var raw_offset: float = float(station.get("offset", 1.905))
    var offset := maxf(1.905, raw_offset)
    var station_id := str(station.get("id", ""))
    var station_name := str(station.get("name", ""))
    var environment := str(profile.get("environment", "elevated")).to_lower()
    var landmark := str(profile.get("landmark", "")).to_lower()
    var cut := station_id == "109" or "dyckman" in station_name.to_lower() or "cut" in environment
    var valley := station_id == "116" or "valley" in landmark
    var terminal := station_id == "101" or "242" in station_name
    var form := str(profile.get("form", "side")).to_lower()
    var has_island := form in ["island", "dual", "mixed"] and offset - CAR_MARGIN >= 1.0
    var has_side := not has_island or form == "mixed"
    var half_length := clampf(float(profile.get("length", 173.0 if terminal else 157.0)) * 0.5, 60.0, 102.0)
    var outer := offset + CAR_MARGIN + 3.86
    var interior := offset - CAR_MARGIN
    var color_hint: Variant = profile.get("color")
    if color_hint is Color:
        _accent = color_hint.darkened(.19)
    elif color_hint is String:
        _accent = Color.from_string(color_hint, COLORS.steel).darkened(.10)
    if terminal:
        _accent = Color("#526456")

    _body = StaticBody3D.new()
    _body.name = "WalkablePlatforms"
    add_child(_body)
    _spawn = Vector3(offset + CAR_MARGIN + 1.62, PLATFORM_Y, 12)

    if has_side:
        for side in [-1, 1]:
            var edge: float = side * (offset + CAR_MARGIN)
            var guard: float = side * outer
            _platform(minf(edge, guard), maxf(edge, guard), half_length, [edge])
            var center: float = (edge + guard) * .5
            var covered := 37.0 if terminal else 29.0 if cut else 35.0
            var center_z := -4.0 if cut else -7.0 if valley else 0.0
            var stair_z := -19.0 if cut else 16.5 if valley else -8.0
            _canopy(center, 3.94, center_z, covered, terminal)
            _outer_guard(guard, half_length, center_z, covered, stair_z, cut or terminal, side)
            _furniture(center, guard, center_z, covered, half_length, station_name, side)
            _stair(Vector3(guard + side * .02, PLATFORM_Y, stair_z), Vector3(side, 0, 0),
                2.02, 3.35 if cut else 5.66, station_name)
            _end_guard(edge, guard, half_length)

    if has_island:
        # Where the route can actually fit a third roadway, the two platforms
        # flank it. On a two-road track alignment use a single walkable island.
        var three_roads := form == "dual" and int(profile.get("tracks", 2)) >= 3 and interior > 2.75
        if three_roads:
            var inner := 1.429
            for side in [-1, 1]:
                var left := minf(side * inner, side * interior)
                var right := maxf(side * inner, side * interior)
                _island(left, right, half_length, station_name, false)
            _spawn.x = (inner + interior) * .5
        else:
            _island(-interior, interior, half_length, station_name, terminal)
            _spawn.x = 0

    if cut:
        _dyckman_cut(outer, half_length, offset)
    if valley:
        _valley_arch(outer)
    elif not cut:
        _viaduct(outer if has_side else offset + 2.10, half_length)
    _commit()

func lamp_origins() -> PackedVector3Array:
    return _lamp_origins

func spawn_local() -> Vector3:
    return _spawn

func _platform(left: float, right: float, half_length: float, edges: Array) -> void:
    var width := right - left
    var center := (right + left) * .5
    _box("deck", Vector3(center, PLATFORM_Y - .17, 0), Vector3(width, .34, 2 * half_length))
    _solid(Vector3(center, PLATFORM_Y - .17, 0), Vector3(width, .34, 2 * half_length))
    _box("skirt", Vector3(center, PLATFORM_Y - .41, 0), Vector3(width, .15, 2 * half_length))
    for edge_variant in edges:
        var edge: float = edge_variant
        var inside := signf(center - edge)
        _box("edge", Vector3(edge + .275 * inside, PLATFORM_Y + .003, 0), Vector3(.54, .006, 2 * half_length))
        _box("cream", Vector3(edge + .019 * inside, PLATFORM_Y - .079, 0), Vector3(.036, .15, 2 * half_length))
        # Shallow transverse joints communicate separate field-cast platform bays.
        for station_z in range(-floori(half_length / 3.05), floori(half_length / 3.05) + 1):
            _box("skirt", Vector3(edge + .279 * inside, PLATFORM_Y + .007, station_z * 3.05),
                Vector3(.51, .003, .013))

func _island(left: float, right: float, half_length: float, station_name: String, terminal: bool) -> void:
    var center := (right + left) * .5
    var width := right - left
    _platform(left, right, half_length, [left, right])
    _canopy(center, width, 0, 38.0 if terminal else 32.0, terminal)
    for z_at in [-21.0, 9.0, 23.0]:
        var face := 1 if z_at > 0 else -1
        var board_width := minf(width * .83, 2.55)
        _station_board(Vector3(center, 3.88, z_at), Vector2(board_width, .32), station_name, face, true)
        for side in [-1, 1]:
            _box("iron", Vector3(center + board_width * .315 * side, 4.165, z_at),
                Vector3(.042, .35, .042))
    if width >= 3.0:
        _bench(center, -25.0, false)
        _bench(center, 28.0, false)
    _guard_bar(left + .20, right - .20, -half_length + .09)
    _guard_bar(left + .20, right - .20, half_length - .09)
    if terminal:
        _terminal_fascia(center, width, -half_length + 4.5)

func _canopy(center: float, width: float, center_z: float, half_roof: float, terminal: bool) -> void:
    var half_width := width * .52
    var roof_mat := "red_roof" if terminal else "roof"
    for side in [-1, 1]:
        var fascia_x: float = center + side * half_width
        var eave_height := 4.03
        var ridge_height := 4.58 if terminal else 4.37
        var hip := Vector3(fascia_x, eave_height, center_z)
        var ridge := Vector3(center, ridge_height, center_z)
        _beam(roof_mat, Vector3(hip.x, hip.y, center_z - half_roof),
            Vector3(hip.x, hip.y, center_z + half_roof), .104, .11)
        var slope := atan2((eave_height - ridge_height) * side, half_width)
        var slope_width := hip.distance_to(ridge)
        _box(roof_mat, (hip + ridge) * .5, Vector3(slope_width + .06, .075, 2 * half_roof),
            Basis(Vector3.BACK, slope))
        _box("cream" if terminal else "iron", Vector3(fascia_x, eave_height - .044, center_z),
            Vector3(.08, .165, 2 * half_roof))
        for joint in range(-floori(half_roof / 1.4), floori(half_roof / 1.4) + 1):
            var z_at := center_z + joint * 1.4
            var start := Vector3(fascia_x, eave_height + .054, z_at)
            var end := Vector3(center, ridge_height + .052, z_at)
            _beam("seam" if not terminal else "red_roof", start, end, .026, .024)
        for bay in range(-floori(half_roof / 6.10), floori(half_roof / 6.10) + 1):
            var z_at := center_z + bay * 6.10
            var x: float = center + side * (half_width - .28)
            _box("steel", Vector3(x, 2.60, z_at), Vector3(.138, 3.02, .138))
            _box("rivets", Vector3(x, PLATFORM_Y + .034, z_at), Vector3(.254, .070, .262))
            _box("rivets", Vector3(x, 3.92, z_at), Vector3(.254, .080, .262))
            _beam("steel", Vector3(x, 3.37, z_at), Vector3(x - side * .52, 4.115, z_at), .073, .049)
            _beam("iron", Vector3(x, 3.54, z_at), Vector3(x, 4.02, z_at + .65), .061, .053)
            _beam("iron", Vector3(x, 3.54, z_at), Vector3(x, 4.02, z_at - .65), .061, .053)
    _box("seam", Vector3(center, (4.62 if terminal else 4.41), center_z), Vector3(.09, .09, 2 * half_roof))
    for light_idx in range(-floori(half_roof / 5.95), floori(half_roof / 5.95) + 1):
        var z_at := center_z + light_idx * 5.95
        _box("iron", Vector3(center, 4.055, z_at), Vector3(.18, .12, 1.88))
        _box("light", Vector3(center, 3.988, z_at), Vector3(.112, .044, 1.80))
        _lamp_origins.append(Vector3(center, 3.88, z_at))

func _outer_guard(x: float, half_length: float, center_z: float, half_roof: float,
        stair_z: float, ornamental: bool, side: int) -> void:
    for segment: Vector2 in [Vector2(-half_length, stair_z - 1.13), Vector2(stair_z + 1.13, half_length)]:
        var center := (segment.x + segment.y) * .5
        var length := segment.y - segment.x
        _solid(Vector3(x, PLATFORM_Y + .61, center), Vector3(.083, 1.22, length))
        for y in [.12, .73, 1.16]:
            _box("iron", Vector3(x, PLATFORM_Y + y, center), Vector3(.072, .056, length))
    for i in range(-floori(half_length / 1.22), floori(half_length / 1.22) + 1):
        var z_at := i * 1.22
        if absf(z_at - stair_z) < 1.73:
            continue
        if absf(z_at - center_z) < half_roof:
            _box("cream", Vector3(x, PLATFORM_Y + .54, z_at), Vector3(.052, 1.00, 1.21))
            _box("iron", Vector3(x + side * .035, PLATFORM_Y + .52, z_at), Vector3(.033, .96, .038))
            if posmod(i, 3) == 0:
                _box("glass", Vector3(x, PLATFORM_Y + 1.52, z_at), Vector3(.046, .72, 1.04))
                _box("frame", Vector3(x, PLATFORM_Y + 1.89, z_at), Vector3(.065, .041, 1.11))
                for edge in [-.542, .542]:
                    _box("steel", Vector3(x, PLATFORM_Y + 1.48, z_at + edge), Vector3(.07, .844, .052))
        else:
            for gap in [-.40, -.20, .0, .20, .40]:
                _box("steel", Vector3(x, PLATFORM_Y + .60, z_at + gap), Vector3(.037, 1.10, .032))
            if ornamental:
                _beam("iron", Vector3(x, 1.88, z_at - .23), Vector3(x, 2.04, z_at), .021, .021)
                _beam("iron", Vector3(x, 2.04, z_at), Vector3(x, 1.88, z_at + .23), .021, .021)
    for light_z in [-half_length + 8, -half_length + 22, half_length - 22, half_length - 8]:
        var arm := -side * .43
        _box("steel", Vector3(x, PLATFORM_Y + 1.51, light_z), Vector3(.084, 3.04, .084))
        _beam("steel", Vector3(x, 4.05, light_z), Vector3(x + arm, 4.24, light_z), .038, .052)
        _box("board", Vector3(x + arm, 4.19, light_z), Vector3(.35, .158, .24))
        _box("light", Vector3(x + arm, 4.096, light_z), Vector3(.239, .030, .16))
        _lamp_origins.append(Vector3(x + arm, 3.99, light_z))

func _furniture(center: float, guard: float, center_z: float, covered: float, half_length: float,
        station_name: String, side: int) -> void:
    for board_z in [-half_length + 13, center_z - covered * .57, center_z + covered * .57, half_length - 13]:
        _station_board(Vector3(guard - side * .135, PLATFORM_Y + 1.67, board_z),
            Vector2(2.75, .38), station_name, -side, false)
        for bracket in [-.88, .88]:
            _box("iron", Vector3(guard - side * .084, PLATFORM_Y + 1.31, board_z + bracket),
                Vector3(.135, .46, .06))
        if absf(board_z - center_z) < covered:
            _bench(guard - side * .55, board_z + 3.35, true)
            _box("iron", Vector3(guard - side * .42, PLATFORM_Y + .43, board_z - 1.92),
                Vector3(.46, .86, .46))
            _box("skirt", Vector3(guard - side * .42, PLATFORM_Y + .879, board_z - 1.92),
                Vector3(.5, .046, .5))
    _box("board", Vector3(center, 3.63, center_z), Vector3(1.48, .32, .058))
    _label("Exit", Vector3(center, 3.63, center_z + .032), 0.0, .18, Color("#ffdfd0"))

func _bench(x: float, z: float, length_along_z: bool) -> void:
    var long_axis := Vector3.BACK if length_along_z else Vector3.RIGHT
    var short_axis := Vector3.RIGHT if length_along_z else Vector3.BACK
    var basis := Basis.IDENTITY if length_along_z else Basis(Vector3.UP, PI * .5)
    var center := Vector3(x, PLATFORM_Y, z)
    for end in [-.88, .88]:
        _box("iron", center + long_axis * end + Vector3.UP * .225, Vector3(.42, .45, .108), basis)
    for plank in [-.14, 0.0, .14]:
        _box("wood", center + short_axis * plank + Vector3.UP * .46, Vector3(.127, .055, 2.12), basis)

func _station_board(center: Vector3, size: Vector2, station_name: String, face: int, across: bool) -> void:
    var heading := (0.0 if face > 0 else PI) if across else face * PI / 2.0
    var y_axis := Basis(Vector3.UP, heading)
    var normal: Vector3 = y_axis.z
    var right: Vector3 = y_axis.x
    _box("board", center, Vector3(size.x, size.y, .053), y_axis)
    _box("frame", center + Vector3.UP * (size.y * .5 - .028) + normal * .029,
        Vector3(size.x - .048, .010, .007), y_axis)
    var text_scale := minf(.213, (size.x - .49) / (maxi(9, station_name.length()) * .47))
    _label(station_name, center - right * .12 + normal * .036, heading, text_scale, Color("#f5f4ec"))
    var disk := center + right * (size.x * .5 - .15) + normal * .034
    var badge := MeshInstance3D.new()
    var circle := CylinderMesh.new()
    circle.top_radius = size.y * .305
    circle.bottom_radius = size.y * .305
    circle.height = .014
    circle.radial_segments = 14
    circle.rings = 0
    circle.material = _material("line")
    badge.mesh = circle
    badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(badge)
    badge.transform = Transform3D(y_axis * Basis(Vector3.RIGHT, PI * .5), disk)
    _label("1", disk + normal * .012, heading, size.y * .49, Color("#fff8ef"))

func _label(copy: String, point: Vector3, yaw: float, height: float, color: Color) -> void:
    var text := Label3D.new()
    text.text = copy
    text.font_size = 60
    text.pixel_size = height / 60.0
    text.modulate = color
    text.outline_size = 0
    text.double_sided = false
    text.position = point
    text.rotation.y = yaw
    add_child(text)

func _end_guard(edge: float, guard: float, half_length: float) -> void:
    var inner := edge + signf(guard - edge) * .70
    _guard_bar(inner, guard, -half_length + .07)
    _guard_bar(inner, guard, half_length - .07)

func _guard_bar(from_x: float, to_x: float, z: float) -> void:
    var mid := (from_x + to_x) * .5
    var span := absf(to_x - from_x)
    _solid(Vector3(mid, PLATFORM_Y + .55, z), Vector3(span, 1.10, .075))
    for height in [.15, .60, 1.05]:
        _box("iron", Vector3(mid, PLATFORM_Y + height, z), Vector3(span, .055, .055))
    for i in range(1 + ceili(span / .20)):
        _box("steel", Vector3(minf(from_x, to_x) + minf(i * .20, span), PLATFORM_Y + .552, z),
            Vector3(.037, 1.10, .037))

func _stair(start: Vector3, direction: Vector3, width: float, drop: float, station_name: String) -> void:
    var lateral := Vector3.UP.cross(direction)
    var facing := atan2(direction.x, direction.z)
    var orientation := Basis(Vector3.UP, facing)
    var count := ceili(drop / .174)
    var actual_rise := drop / count
    var going := .28
    var run := going * count
    var foot := start + direction * run - Vector3.UP * drop
    var center := (start + foot) * .5
    var length := start.distance_to(foot)
    var pitch := atan2(drop, run)
    # Plane through nosing heights, with a half-step overlap at both ends.
    _solid(center - Vector3.UP * .085, Vector3(width, .145, length + .20),
        orientation * Basis(Vector3.RIGHT, pitch))
    for i in count:
        var point := start + direction * ((i + .5) * going) - Vector3.UP * ((i + .35) * actual_rise)
        _box("stairs", point, Vector3(width, .154, going + .015), orientation)
        _box("frame", point + Vector3.UP * .078, Vector3(width, .017, .071), orientation)
    for side in [-1, 1]:
        var delta: Vector3 = lateral * side * (width * .5 - .05)
        _beam("iron", start + delta - Vector3.UP * .17, foot + delta - Vector3.UP * .17, .17, .23)
        _beam("steel", start + delta + Vector3.UP * 1.10, foot + delta + Vector3.UP * 1.10, .058, .059)
        _beam("steel", start + delta + Vector3.UP * .72, foot + delta + Vector3.UP * .72, .040, .040)
        for i in range(0, count + 1, 3):
            var point := start.lerp(foot, float(i) / count) + delta + Vector3.UP * .55
            _box("steel", point, Vector3(.055, 1.10, .056), orientation)
        _solid(center + delta + Vector3.UP * .48,
            Vector3(.065, 1.02, length), orientation * Basis(Vector3.RIGHT, pitch))
    var landing := foot + direction * 1.18 - Vector3.UP * .12
    _box("deck", landing, Vector3(width + .35, .24, 2.50), orientation)
    _solid(landing, Vector3(width + .35, .24, 2.50), orientation)
    _solid(landing + direction * 1.22 + Vector3.UP * .70, Vector3(width + .35, 1.18, .08), orientation)
    for rail_y in [.30, .67, 1.06]:
        _box("iron", foot + direction * 2.39 + Vector3.UP * rail_y, Vector3(width + .35, .058, .07), orientation)
    for side in [-1, 1]:
        var edge: Vector3 = lateral * side * (width + .28) * .5
        var center_edge := foot + direction * 1.19 + edge
        _solid(center_edge + Vector3.UP * .59, Vector3(.083, 1.18, 2.44), orientation)
        _box("iron", center_edge + Vector3.UP * 1.09, Vector3(.054, .053, 2.44), orientation)
        for n in range(4):
            _box("steel", foot + edge + direction * (.64 + n * .57) + Vector3.UP * .54,
                Vector3(.055, 1.08, .056), orientation)
    _station_board(start + direction * .28 + Vector3.UP * 2.02, Vector2(1.74, .29), station_name,
        -1 if direction.x > 0 else 1, false)
    for side in [-1, 1]:
        _box("steel", start + direction * .15 + lateral * side * (width * .5) + Vector3.UP * 1.01,
            Vector3(.078, 2.08, .076))

func _dyckman_cut(outer: float, half_length: float, track_offset: float) -> void:
    # South is the dark portal and cut; north faces the open viaduct.
    for side in [-1, 1]:
        var x: float = (outer + .65) * side
        for station_z in range(28, ceili(half_length) + 4, 3):
            var height := lerpf(1.18, 6.4, smoothstep(28.0, half_length, float(station_z)))
            _box("stone", Vector3(x, height * .5 - .48, station_z), Vector3(.97, height, 3.015))
            _box("coping", Vector3(x, height - .44, station_z), Vector3(1.10, .121, 3.015))
            for row in range(1, ceili(height / .44)):
                _box("skirt", Vector3(x - side * .491, row * .44 - .46, station_z),
                    Vector3(.018, .023, 2.982))
        var jamb_x: float = side * (track_offset + 2.06)
        _box("coping", Vector3(jamb_x, 2.34, half_length + 1.03), Vector3(.66, 5.72, 1.23))
        for row in range(11):
            _box("stone", Vector3(jamb_x - side * .316, row * .41 + .10, half_length + .40),
                Vector3(.033, .382, .049))
    _box("stone", Vector3(0, 5.31, half_length + .90), Vector3(2 * (track_offset + 2.36), .91, 1.22))
    _box("coping", Vector3(0, 5.905, half_length + .90), Vector3(2 * (track_offset + 2.49), .21, 1.34))
    _viaduct(outer, half_length * .46)

func _terminal_fascia(center: float, width: float, z: float) -> void:
    var face := maxf(width, 1.5)
    for side in [-1, 1]:
        var x: float = center + (face * .5 - .13) * side
        _box("cream", Vector3(x, 2.535, z), Vector3(.24, 2.86, 1.42))
        _beam("red_roof", Vector3(x, 3.92, z), Vector3(center, 4.53, z), .147, .17)
    _box("cream", Vector3(center, 4.094, z - .018), Vector3(face, .39, .225))
    _station_board(Vector3(center, 3.83, z + .24), Vector2(minf(face, 2.9), .29),
        "Van Cortlandt Park", 1, true)

func _viaduct(outer: float, half_length: float) -> void:
    var spread := outer * .71
    var span := floori(half_length / 12.2)
    for bay in range(-span, span + 1):
        var z := bay * 12.2
        _box("iron", Vector3(0, -.85, z), Vector3(outer * 2, .61, .45))
        for side in [-1, 1]:
            var x: float = spread * side
            _box("steel", Vector3(x, -3.49, z), Vector3(.448, 5.56, .43))
            _box("rivets", Vector3(x, -1.31, z), Vector3(.55, .31, .54))
            _beam("iron", Vector3(x, -2.2, z), Vector3(0, -1.17, z), .14, .15)
    for side in [-1, 1]:
        _box("steel", Vector3(side * spread, -.64, 0), Vector3(.21, .76, half_length * 2))

func _valley_arch(outer: float) -> void:
    for side in [-1, 1]:
        var x: float = side * outer * .67
        for span in range(-6, 6):
            var a := span * 4.0
            var b := (span + 1) * 4.0
            var y0 := -1.68 - 7.4 * pow(absf(a / 24.0), 2)
            var y1 := -1.68 - 7.4 * pow(absf(b / 24.0), 2)
            _beam("steel", Vector3(x, y0, a), Vector3(x, y1, b), .29, .26)
            _beam("iron", Vector3(x, y0 - .50, a), Vector3(x, y1 - .50, b), .18, .19)
            _beam("steel", Vector3(x, y0 - .43, a), Vector3(x, -.85, b), .091, .11)
            if absf(a) > 1.0:
                _beam("steel", Vector3(x, y0, a), Vector3(x, -.81, a), .123, .111)
        for z in [-24.0, 24.0]:
            _box("stone", Vector3(x, -9.10, z), Vector3(1.75, 1.60, 1.77))
        _box("iron", Vector3(x, -.67, 0), Vector3(.29, .63, 63.0))
    for z in range(-24, 25, 8):
        _box("iron", Vector3(0, -.84, z), Vector3(outer * 1.51, .33, .28))

func _material(key: String) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = _accent if key == "steel" else COLORS[key]
    mat.roughness = .59 if key in ["steel", "iron", "frame", "glass"] else .87
    mat.metallic = .32 if key in ["steel", "rivets", "frame", "skirt", "iron"] else 0.0
    if key == "light":
        mat.emission_enabled = true
        mat.emission = COLORS.light
        mat.emission_energy_multiplier = 1.12
    return mat

func _box(key: String, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
    if not _boxes.has(key):
        _boxes[key] = []
    _boxes[key].append(Transform3D(basis.scaled_local(size), at))

func _beam(key: String, start: Vector3, end: Vector3, width: float, depth: float) -> void:
    var axis := end - start
    var length := axis.length()
    if length < .001:
        return
    var unit := axis / length
    var normal := Vector3.RIGHT if absf(unit.dot(Vector3.UP)) > .99 else Vector3.UP
    var right := normal.cross(unit).normalized()
    _box(key, (start + end) * .5, Vector3(width, depth, length),
        Basis(right, unit.cross(right).normalized(), unit))

func _solid(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
    var shape := BoxShape3D.new()
    shape.size = size
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.transform = Transform3D(basis, at)
    _body.add_child(collider)

func _commit() -> void:
    for key in _boxes:
        var shapes: Array = _boxes[key]
        var group := MultiMesh.new()
        group.transform_format = MultiMesh.TRANSFORM_3D
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        mesh.material = _material(key)
        group.mesh = mesh
        group.instance_count = shapes.size()
        for i in shapes.size():
            group.set_instance_transform(i, shapes[i])
        var instances := MultiMeshInstance3D.new()
        instances.name = key.capitalize()
        instances.multimesh = group
        instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(instances)
    _boxes.clear()
