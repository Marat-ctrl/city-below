extends CanvasLayer

const PANEL := Color("#17212b")
const BORDER := Color("#364754")
const TEXT := Color("#eef4fa")
const MUTED := Color("#a9b9c9")
const PLAYER := Color("#38e7e2")

class RouteInk:
    var color: Color
    var paths: Array[PackedVector2Array] = []

class StopDot:
    var id := ""
    var complex_id := ""
    var name := ""
    var point := Vector2.ZERO
    var routes := PackedStringArray()

class EntranceDot:
    var name := ""
    var kind := ""
    var point := Vector2.ZERO
    var accessible := false
    var ground := NAN

class TrainDot:
    var id := ""
    var route := ""
    var point := Vector2.ZERO
    var color := Color.WHITE

class TrainMarkers extends Control:
    var trains: Array[TrainDot] = []
    var project_point: Callable
    var radius := 5.2
    var named := false

    func _draw() -> void:
        if not project_point.is_valid():
            return
        var viewport := Rect2(Vector2.ZERO, size).grow(radius)
        var label_boxes: Array[Rect2] = []
        var font := ThemeDB.get_fallback_font()
        for train in trains:
            var at: Vector2 = project_point.call(train.point)
            if viewport.has_point(at):
                var diamond := PackedVector2Array([
                    at - Vector2(0, radius), at + Vector2(radius, 0),
                    at + Vector2(0, radius), at - Vector2(radius, 0)
                ])
                draw_colored_polygon(diamond, train.color)
                diamond.append(diamond[0])
                draw_polyline(diamond, Color("#f0f3f6"), 1.15, true)
                var label_at := at + Vector2(radius+3.0,-8)
                var plate := Rect2(label_at,Vector2(21 if train.route.length() > 1 else 14,15))
                if not named or train.route.is_empty() or label_boxes.size() >= 32: continue
                if not viewport.encloses(plate): continue
                var blocked := false
                for other in label_boxes:
                    if plate.grow(3).intersects(other):
                        blocked = true
                        break
                if blocked: continue
                label_boxes.append(plate)
                draw_rect(plate,Color("#17232c"))
                draw_string(font,label_at+Vector2(3,12),train.route,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)

class MinimapInk extends Node2D:
    # Map positions are kilometers; the view follows the player at a fixed scale.
    const PIXELS_PER_KM := 146.0

    var routes: Array[RouteInk] = []
    var stations: Array[StopDot] = []

    func _draw() -> void:
        for route in routes:
            for stroke in route.paths:
                var scaled := PackedVector2Array()
                scaled.resize(stroke.size())
                for i in stroke.size():
                    scaled[i] = stroke[i] * PIXELS_PER_KM
                draw_polyline(scaled, Color(route.color, 0.84), 1.9, true)
        for station in stations:
            var at := station.point * PIXELS_PER_KM
            draw_circle(at, 2.45, Color("#102031"), true, -1.0, true)
            draw_circle(at, 1.4, Color("#d0dbe4"), true, -1.0, true)

class MinimapChart extends Control:
    var ink := MinimapInk.new()
    var markers := TrainMarkers.new()
    var map_center := Vector2.ZERO
    var trains: Array[TrainDot] = []

    func _ready() -> void:
        clip_contents = true
        mouse_filter = MOUSE_FILTER_IGNORE
        add_child(ink)
        add_child(markers)
        markers.mouse_filter = MOUSE_FILTER_IGNORE
        markers.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
        markers.project_point = project
        markers.radius = 4.5
        markers.named = true
        var dot := PositionDot.new()
        add_child(dot)
        dot.mouse_filter = MOUSE_FILTER_IGNORE
        dot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
        dot.screen_position = size * 0.5
        dot.show_player = true
        resized.connect(func():
            dot.screen_position = size * 0.5
            dot.queue_redraw()
            _reposition()
        )

    func load_network(routes: Array[RouteInk], stations: Array[StopDot]) -> void:
        ink.routes = routes
        ink.stations = stations
        ink.queue_redraw()

    func set_trains(in_service: Array[TrainDot]) -> void:
        trains = in_service
        markers.trains = in_service
        if is_visible_in_tree():
            markers.queue_redraw()

    func center_at(point: Vector2) -> void:
        if map_center == point:
            return
        map_center = point
        _reposition()

    func _reposition() -> void:
        ink.position = project(Vector2.ZERO)
        markers.queue_redraw()

    func project(point: Vector2) -> Vector2:
        return (point - map_center) * MinimapInk.PIXELS_PER_KM + size * 0.5

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color("#10232e"))

class Minimap extends Control:
    const FRAME_SIZE := Vector2(196, 159)
    var chart := MinimapChart.new()

    func _ready() -> void:
        mouse_filter = MOUSE_FILTER_IGNORE
        size = FRAME_SIZE
        chart.position = Vector2(7, 27)
        chart.size = Vector2(182, 125)
        add_child(chart)

    func place(view_width: float, reserve_hud: bool) -> void:
        var hud_scale := clampf(view_width / 1280.0, 0.68, 1.35)
        position = Vector2(18, ceilf(133.0 * hud_scale) + 10.0 if reserve_hud else 18.0)

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), PANEL)
        draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), BORDER, false, 1.0)
        var font := ThemeDB.get_fallback_font()
        draw_string(font, Vector2(9, 18), "Мини-карта   M", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, TEXT)
        draw_string(font, Vector2(size.x - 26, 18), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, MUTED)

class PositionDot extends Control:
    var map_position := Vector2.ZERO
    var screen_position := Vector2.ZERO
    var show_player := false

    func _draw() -> void:
        if not show_player or not Rect2(Vector2.ZERO, size).has_point(screen_position):
            return
        draw_circle(screen_position, 13.0, Color(0.22, 0.91, 0.89, 0.24), true, -1.0, true)
        draw_circle(screen_position, 8.0, Color("#0e1920"), true, -1.0, true)
        draw_circle(screen_position, 6.0, PLAYER, true, -1.0, true)
        draw_circle(screen_position, 2.8, Color.WHITE, true, -1.0, true)

class MapSurface extends Control:
    signal station_info(text: String)
    signal entrance_info(text: String)

    const WATER := Color("#10232e")
    const GRID := Color("#173643")
    const FRAME := Color("#102031")
    const STATION := Color("#c0d0dd")
    const ENTRANCE := Color("#74cdd2")
    const GRID_CELL := 0.4
    const MIN_ENTRANCE_SCALE := 88.0

    var position_dot := PositionDot.new()
    var train_markers := TrainMarkers.new()
    var route_colors: Dictionary[String, Color] = {}
    var routes: Array[RouteInk] = []
    var stations: Array[StopDot] = []
    var entrances: Array[EntranceDot] = []
    var show_entrances := true
    var _entrance_cells: Dictionary[Vector2i, Array] = {}
    var _entrances_by_complex: Dictionary[String, Array] = {}
    var _entrances_by_stop: Dictionary[String, Array] = {}
    var _nearby: Array[EntranceDot] = []
    var zoom := 1.0
    var map_center := Vector2.ZERO
    var selected_index := -1
    var _bounds := Rect2(-1, -1, 2, 2)
    var _dragging := false
    var _anchor := Vector2.ZERO
    var _moved := false

    func _ready() -> void:
        clip_contents = true
        mouse_filter = Control.MOUSE_FILTER_STOP
        add_child(train_markers)
        train_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
        train_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        train_markers.project_point = project
        add_child(position_dot)
        position_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        position_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        resized.connect(_redraw)

    func load_network(line_data: Array, stop_data: Array) -> void:
        routes.clear()
        route_colors.clear()
        stations.clear()
        selected_index = -1
        _nearby.clear()
        var points := PackedVector2Array()
        for line: Dictionary in line_data:
            var ink := RouteInk.new()
            ink.color = Color.from_string(str(line.get("color", "#ee352e")), Color("#ee352e"))
            route_colors[str(line.get("id", ""))] = ink.color
            var paths: Array = line.get("paths", [line.get("shape", line.get("points", []))])
            for path in paths:
                var stroke := PackedVector2Array()
                for sample in path:
                    var geo := _read_geo(sample)
                    if geo.is_finite():
                        var location := geo_to_map(geo)
                        stroke.append(location)
                        points.append(location)
                if stroke.size() >= 2:
                    ink.paths.append(stroke)
            if not ink.paths.is_empty():
                routes.append(ink)
        for record: Dictionary in stop_data:
            var geo := _read_geo(record)
            if not geo.is_finite():
                continue
            var stop := StopDot.new()
            stop.id = _key(record.get("id", ""))
            stop.complex_id = _key(record.get("complex", ""))
            stop.name = str(record.get("name", record.get("id", "")))
            stop.point = geo_to_map(geo)
            for route in record.get("routes", []):
                stop.routes.append(str(route))
            stations.append(stop)
            points.append(stop.point)
        _bounds = Rect2(-1, -1, 2, 2)
        if not points.is_empty():
            _bounds = Rect2(points[0], Vector2.ZERO)
            for point in points:
                _bounds = _bounds.expand(point)
        fit_network()

    func load_entrances(entries: Array) -> void:
        entrances.clear()
        _entrance_cells.clear()
        _entrances_by_complex.clear()
        _entrances_by_stop.clear()
        for value in entries:
            if not value is Dictionary:
                continue
            var entry: Dictionary = value
            var geo := _read_geo(entry)
            if not geo.is_finite():
                continue
            var dot := EntranceDot.new()
            dot.point = geo_to_map(geo)
            dot.name = str(entry.get("name", "")).strip_edges()
            dot.kind = str(entry.get("kind", "")).strip_edges()
            dot.accessible = str(entry.get("accessible", "")).strip_edges().to_lower() in ["yes","true","1","1.0","y","ada"]
            dot.ground = float(entry.get("ground_navd88_m", NAN))
            entrances.append(dot)
            var key := _cell(dot.point)
            if not _entrance_cells.has(key):
                _entrance_cells[key] = []
            _entrance_cells[key].append(dot)
            var complex_id := _key(entry.get("complex", ""))
            var stop_id := _key(entry.get("stop_id", ""))
            if not complex_id.is_empty():
                if not _entrances_by_complex.has(complex_id):
                    _entrances_by_complex[complex_id] = []
                _entrances_by_complex[complex_id].append(dot)
            if not stop_id.is_empty():
                if not _entrances_by_stop.has(stop_id):
                    _entrances_by_stop[stop_id] = []
                _entrances_by_stop[stop_id].append(dot)
        _update_nearby()
        queue_redraw()

    func set_entrances_visible(enabled: bool) -> void:
        show_entrances = enabled
        queue_redraw()

    func nearest_entrances() -> Array[EntranceDot]:
        return _nearby

    func select_stop() -> StopDot:
        return stations[selected_index] if selected_index >= 0 else null

    func visible_entrances() -> Array[EntranceDot]:
        var visible: Array[EntranceDot] = []
        if not show_entrances or _scale() < MIN_ENTRANCE_SCALE or _entrance_cells.is_empty():
            return visible
        var first := unproject(Vector2(-6, -6))
        var last := unproject(size + Vector2(6, 6))
        var view := Rect2(first, last - first)
        var from_cell := _cell(first)
        var to_cell := _cell(last)
        for x in range(from_cell.x, to_cell.x + 1):
            for y in range(from_cell.y, to_cell.y + 1):
                var bin := Vector2i(x, y)
                if _entrance_cells.has(bin):
                    for dot: EntranceDot in _entrance_cells[bin]:
                        if view.has_point(dot.point):
                            visible.append(dot)
        return visible

    func _update_nearby() -> void:
        _nearby.clear()
        var stop := select_stop()
        if stop == null:
            return
        var matching: Array = _entrances_by_complex.get(stop.complex_id, [])
        if matching.is_empty():
            matching = _entrances_by_stop.get(stop.id, [])
        _nearby.assign(matching)
        _nearby.sort_custom(func(a: EntranceDot, b: EntranceDot) -> bool:
            return a.point.distance_squared_to(stop.point) < b.point.distance_squared_to(stop.point))
        _nearby.resize(mini(4, _nearby.size()))

    func _cell(point: Vector2) -> Vector2i:
        return Vector2i((point / GRID_CELL).floor())

    static func _key(value: Variant) -> String:
        if value == null:
            return ""
        var text := str(value).strip_edges()
        return "" if text in ["0","0.0","<null>"] else text

    static func entrance_kind(raw: String) -> String:
        var lower := raw.to_lower()
        if "elevat" in lower or "лифт" in lower:
            return "Лифт"
        if "escal" in lower and ("stair" in lower or "step" in lower):
            return "Лестница и эскалатор"
        if "escal" in lower:
            return "Эскалатор"
        if "stair" in lower or "step" in lower:
            return "Лестница"
        return raw if not raw.is_empty() else "Вход"

    func entrance_caption(dot: EntranceDot) -> String:
        var kind := entrance_kind(dot.kind)
        var title := dot.name + "   ·   " + kind if not dot.name.is_empty() else kind
        if dot.accessible:
            title += "   ·   ADA"
        if is_finite(dot.ground):
            title += "   ·   Рельеф %.0f м NAVD88" % dot.ground
        return title

    func set_player(geo: Vector2) -> void:
        var valid := geo.is_finite()
        if not valid:
            if position_dot.show_player:
                position_dot.show_player = false
                position_dot.queue_redraw()
            return
        var point := geo_to_map(geo)
        if not position_dot.show_player or not point.is_equal_approx(position_dot.map_position):
            position_dot.map_position = point
            position_dot.show_player = true
            _redraw_player()

    func fit_network() -> void:
        map_center = _bounds.get_center()
        zoom = 1.0
        _redraw()

    func center_on_player() -> void:
        if position_dot.show_player:
            map_center = position_dot.map_position
            _redraw()

    func zoom_at(target: Vector2, factor: float) -> void:
        var anchored := unproject(target)
        zoom = clampf(zoom * factor, 0.65, 16.0)
        map_center = anchored - (target - size * 0.5) / _scale()
        _redraw()

    func project(point: Vector2) -> Vector2:
        return (point - map_center) * _scale() + size * 0.5

    func unproject(screen: Vector2) -> Vector2:
        return (screen - size * 0.5) / _scale() + map_center

    static func geo_to_map(geo: Vector2) -> Vector2:
        # Local equirectangular map in kilometers. North is up.
        return Vector2((geo.y + 74.0) * 84.44, (40.75 - geo.x) * 111.32)

    static func _read_geo(value: Variant) -> Vector2:
        var point := Vector2(INF, INF)
        if value is Vector2:
            point = value
        elif value is Dictionary:
            point.x = _number_or_inf(value.get("lat", value.get("latitude", INF)))
            point.y = _number_or_inf(value.get("lon", value.get("longitude", INF)))
        elif value is Array and value.size() >= 2:
            point = Vector2(_number_or_inf(value[0]), _number_or_inf(value[1]))
        if absf(point.x) > 90.0 or absf(point.y) > 180.0:
            return Vector2(INF, INF)
        return point

    static func _number_or_inf(value: Variant) -> float:
        if value is float or value is int:
            return float(value)
        if value is String and value.is_valid_float():
            return value.to_float()
        return INF

    func _scale() -> float:
        var available := (size - Vector2(70.0, 60.0)).max(Vector2(60.0, 60.0))
        var bounds_size := _bounds.size.max(Vector2(0.5, 0.5))
        return minf(available.x / bounds_size.x, available.y / bounds_size.y) * zoom

    func _redraw() -> void:
        queue_redraw()
        train_markers.named = _scale() > 95.0
        train_markers.queue_redraw()
        _redraw_player()

    func _redraw_player() -> void:
        position_dot.screen_position = project(position_dot.map_position)
        position_dot.queue_redraw()

    func _gui_input(event: InputEvent) -> void:
        if event is InputEventMouseButton:
            match event.button_index:
                MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                    if event.pressed:
                        zoom_at(event.position, 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18)
                    accept_event()
                MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
                    if event.pressed:
                        _dragging = true
                        _anchor = event.position
                        _moved = false
                    else:
                        if _dragging and not _moved and event.button_index == MOUSE_BUTTON_LEFT:
                            _select_station(event.position)
                        _dragging = false
                    accept_event()
        elif event is InputEventMouseMotion and _dragging:
            if not _moved and event.position.distance_to(_anchor) >= 4.0:
                _moved = true
            if _moved:
                map_center -= event.relative / _scale()
                _redraw()
            accept_event()

    func _select_station(screen: Vector2) -> void:
        var picked := -1
        var best := 12.0
        for i in stations.size():
            var distance := screen.distance_to(project(stations[i].point))
            if distance < best:
                picked = i
                best = distance
        if best > 2.0 and show_entrances and _scale() >= MIN_ENTRANCE_SCALE:
            var point := unproject(screen)
            var key := _cell(point)
            var exit_pick: EntranceDot
            var exit_distance := minf(6.0, best)
            for x in range(key.x - 1, key.x + 2):
                for y in range(key.y - 1, key.y + 2):
                    var bin := Vector2i(x, y)
                    if not _entrance_cells.has(bin):
                        continue
                    for dot: EntranceDot in _entrance_cells[bin]:
                        var distance := screen.distance_to(project(dot.point))
                        if distance < exit_distance:
                            exit_pick = dot
                            exit_distance = distance
            if exit_pick != null:
                entrance_info.emit(entrance_caption(exit_pick) + "   ·   MTA")
                return

        selected_index = picked
        _update_nearby()
        var stop := select_stop()
        if stop == null:
            station_info.emit("")
        else:
            var details := "   ·   Линии: " + ", ".join(stop.routes) if not stop.routes.is_empty() else ""
            station_info.emit(stop.name + details)
        queue_redraw()

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), WATER)
        _draw_grid()
        var area := Rect2(Vector2(-10, -10), size + Vector2(20, 20))
        for route in routes:
            for stroke in route.paths:
                var screen := PackedVector2Array()
                screen.resize(stroke.size())
                for i in stroke.size():
                    screen[i] = project(stroke[i])
                draw_polyline(screen, route.color, 3.2, true)
        for i in stations.size():
            var stop := stations[i]
            var screen := project(stop.point)
            if not area.has_point(screen):
                continue
            if i == selected_index:
                draw_circle(screen, 6.0, Color.WHITE, false, 1.3, true)
            draw_circle(screen, 3.1, FRAME, true, -1.0, true)
            draw_circle(screen, 1.8, STATION, true, -1.0, true)
        for dot in visible_entrances():
            var at := project(dot.point)
            if dot in _nearby:
                draw_circle(at, 4.5, ENTRANCE, false, 1.15, true)
            draw_circle(at, 2.1, ENTRANCE if dot.accessible else Color(ENTRANCE, 0.67), true, -1.0, true)
        var font := ThemeDB.get_fallback_font()
        if show_entrances and not entrances.is_empty():
            var help := "Входы MTA: приблизь карту" if _scale() < MIN_ENTRANCE_SCALE else "●  Входы MTA"
            draw_string(font, Vector2(13.0, 22.0), help, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, ENTRANCE)
        draw_string(font, Vector2(size.x - 39.0, 24.0), "↑ N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, STATION)
        var km := 1.0 if _scale() >= 48.0 else 2.0
        if _scale() > 200.0:
            km = 0.25
        elif _scale() > 98.0:
            km = 0.5
        var bar := Vector2(14.0, size.y - 16.0)
        draw_line(bar, bar + Vector2(km * _scale(), 0.0), STATION, 1.5, true)
        draw_string(font, bar - Vector2(0.0, 5.0), "%d м" % roundi(km * 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, STATION)

    func _draw_grid() -> void:
        var corner := unproject(Vector2.ZERO)
        var end := unproject(size)
        var interval := 2.0 if _scale() >= 34.0 else 5.0
        if _scale() > 120.0:
            interval = 0.5
        var begin_x := floori(corner.x / interval)
        var begin_y := floori(corner.y / interval)
        for x in range(begin_x, ceili(end.x / interval)):
            var screen_x := project(Vector2(x * interval, 0.0)).x
            draw_line(Vector2(screen_x, 0.0), Vector2(screen_x, size.y), GRID)
        for y in range(begin_y, ceili(end.y / interval)):
            var screen_y := project(Vector2(0.0, y * interval)).y
            draw_line(Vector2(0.0, screen_y), Vector2(size.x, screen_y), GRID)

var opened := false
var _lines: Array = []
var _stops: Array = []
var _entrances: Array = []
var _profiles: Dictionary = {}
var _locate: Callable
var _overlay: PanelContainer
var _surface: MapSurface
var _details: Label
var _my_location: Button
var _total_label: Label
var _entrance_toggle: CheckButton
var _evidence_card: PanelContainer
var _evidence_title: Label
var _evidence_status: Label
var _evidence_detail: Label
var _evidence_sources: Label
var _evidence_exits: Label
var _evidence_note: Label
var _restore_mouse := Input.MOUSE_MODE_VISIBLE
var _next_location := 0.0
var _minimap: Minimap
var _reserve_top_left := false
var _train_rows: Array = []
var _train_legend: Label

func setup(lines: Array, stops: Array, locate: Callable, reserve_top_left := false) -> void:
    _lines = lines
    _stops = stops
    _locate = locate
    _reserve_top_left = reserve_top_left
    if is_node_ready():
        _load_network()
        _place_minimap()
        _refresh_location()

func set_train_positions(rows: Array) -> void:
    _train_rows = rows
    if is_node_ready():
        _load_trains()

func _load_trains() -> void:
    var trains: Array[TrainDot] = []
    for row in _train_rows:
        if not row is Dictionary:
            continue
        var geo := MapSurface._read_geo(row)
        if not geo.is_finite():
            continue
        var train := TrainDot.new()
        train.id = str(row.get("id", ""))
        train.point = MapSurface.geo_to_map(geo)
        var route := str(row.get("route", ""))
        train.route = "S" if route == "GS" else route
        var route_color: Color = _surface.route_colors.get(route, MUTED)
        var chosen: Variant = row.get("color", null)
        train.color = chosen if chosen is Color else Color.from_string(str(chosen), route_color)
        trains.append(train)
    _surface.train_markers.trains = trains
    if opened:
        _surface.train_markers.queue_redraw()
    _minimap.chart.set_trains(trains)
    _train_legend.visible = not trains.is_empty()


func set_evidence(entries: Array, profiles: Dictionary) -> void:
    _entrances = entries
    _profiles = profiles
    if is_node_ready():
        _load_evidence()

func _ready() -> void:
    layer = 30
    _minimap = Minimap.new()
    _minimap.name = "Minimap"
    add_child(_minimap)
    _minimap.hide()
    get_viewport().size_changed.connect(_place_minimap)
    _place_minimap()

    _overlay = PanelContainer.new()
    _overlay.add_theme_stylebox_override("panel", _style(PANEL, BORDER, 8))
    add_child(_overlay)
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.offset_left = 18.0
    _overlay.offset_top = 18.0
    _overlay.offset_right = -18.0
    _overlay.offset_bottom = -18.0
    _overlay.hide()

    var margins := MarginContainer.new()
    for edge in ["left", "top", "right", "bottom"]:
        margins.add_theme_constant_override("margin_" + edge, 10)
    _overlay.add_child(margins)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", 7)
    margins.add_child(stack)

    var toolbar := HBoxContainer.new()
    toolbar.add_theme_constant_override("separation", 5)
    stack.add_child(toolbar)
    var title := _label("Карта метро", 18, TEXT)
    toolbar.add_child(title)
    _total_label = _label("", 12, MUTED)
    _total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _total_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    toolbar.add_child(_total_label)
    _entrance_toggle = CheckButton.new()
    _entrance_toggle.text = "Входы MTA"
    _entrance_toggle.tooltip_text = "Показать официальные точки входов при приближении карты"
    _entrance_toggle.focus_mode = Control.FOCUS_NONE
    _entrance_toggle.button_pressed = true
    _entrance_toggle.toggled.connect(_toggle_entrances)
    toolbar.add_child(_entrance_toggle)
    _my_location = _button("К игроку", _center_player)
    toolbar.add_child(_my_location)
    toolbar.add_child(_button("Обзор", _fit))
    toolbar.add_child(_button("−", _zoom_out))
    toolbar.add_child(_button("+", _zoom_in))
    toolbar.add_child(_button("Закрыть · M", _close))

    _surface = MapSurface.new()
    _surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _surface.station_info.connect(_station_info)
    _surface.entrance_info.connect(_entrance_info)
    stack.add_child(_surface)
    _build_evidence_card()

    var bottom := HBoxContainer.new()
    bottom.add_theme_constant_override("separation", 8)
    stack.add_child(bottom)
    _details = _label("", 13, TEXT)
    _details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    bottom.add_child(_details)
    _train_legend = _label("◆ Поезда в игре", 12, MUTED)
    bottom.add_child(_train_legend)
    bottom.add_child(_label("● Вы", 12, PLAYER))
    bottom.add_child(_label("Колесо: масштаб · Перетащи карту", 12, MUTED))
    _station_info("")
    _load_network()
    _load_evidence()
    _refresh_location()

func _place_minimap() -> void:
    _minimap.place(get_viewport().get_visible_rect().size.x, _reserve_top_left)

func _load_network() -> void:
    _surface.load_network(_lines, _stops)
    _minimap.chart.load_network(_surface.routes, _surface.stations)
    _load_trains()
    _total_label.text = "%d станций" % _surface.stations.size()
    _update_evidence_card()

func _load_evidence() -> void:
    _surface.load_entrances(_entrances)
    _entrance_toggle.visible = not _surface.entrances.is_empty()
    _update_evidence_card()

func _toggle_entrances(enabled: bool) -> void:
    _surface.set_entrances_visible(enabled)

func _build_evidence_card() -> void:
    _evidence_card = PanelContainer.new()
    _evidence_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _evidence_card.add_theme_stylebox_override("panel", _style(Color("#15262f"), BORDER, 7))
    _surface.add_child(_evidence_card)
    _evidence_card.anchor_left = 1.0
    _evidence_card.anchor_right = 1.0
    _evidence_card.offset_left = -304.0
    _evidence_card.offset_right = -12.0
    _evidence_card.offset_top = 34.0
    _evidence_card.offset_bottom = 34.0
    var padding := MarginContainer.new()
    padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for edge in ["left","top","right","bottom"]:
        padding.add_theme_constant_override("margin_" + edge, 9)
    _evidence_card.add_child(padding)
    var column := VBoxContainer.new()
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_theme_constant_override("separation", 4)
    padding.add_child(column)

    _evidence_title = _wrapped_label("", 15, TEXT, 2)
    _evidence_status = _wrapped_label("", 12, MUTED, 1)
    _evidence_detail = _wrapped_label("", 12, MUTED, 3)
    _evidence_sources = _wrapped_label("", 11, MUTED, 2)
    _evidence_exits = _wrapped_label("", 12, Color("#abd8dc"), 6)
    _evidence_note = _wrapped_label("Расстояние по прямой от метки станции. Это не план подземных проходов.", 11, MUTED, 3)
    for label in [_evidence_title,_evidence_status,_evidence_detail,_evidence_sources,_evidence_exits,_evidence_note]:
        column.add_child(label)
    _evidence_card.hide()

func _wrapped_label(words: String, size: int, color: Color, lines: int) -> Label:
    var label := _label(words, size, color)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.max_lines_visible = lines
    return label

func _update_evidence_card() -> void:
    var stop := _surface.select_stop()
    if stop == null or (_profiles.is_empty() and _surface.entrances.is_empty()):
        _evidence_card.hide()
        return
    _evidence_card.show()
    _evidence_title.text = stop.name
    var profile: Dictionary = _profiles.get(stop.id, {})
    var confidence := str(profile.get("confidence", "")).to_lower()
    match confidence:
        "documented_layout":
            _evidence_status.text = "Есть опубликованная схема"
            _evidence_status.add_theme_color_override("font_color", Color("#a3e4c9"))
        "public_photo", "medium", "partial":
            _evidence_status.text = "Частично сверено по публичным фото"
            _evidence_status.add_theme_color_override("font_color", Color("#f1d48b"))
        "reference_only":
            _evidence_status.text = "Есть только общие референсы"
            _evidence_status.add_theme_color_override("font_color", MUTED)
        _:
            _evidence_status.text = "Внутренний план не подтверждён"
            _evidence_status.add_theme_color_override("font_color", MUTED)

    _evidence_detail.text = str(profile.get("detail", "")).strip_edges()
    var level: Dictionary = profile.get("public_vertical", {})
    var measured: Array = level.get("vertical_values", [])
    var available_depth := PackedStringArray()
    for height: Dictionary in measured:
        if height.get("feature","") != "passenger_platform_deck": continue
        if not height.has("offset_ft"): continue
        available_depth.append("Платформа: %.1f м от улицы по опубликованным данным." % (float(height["offset_ft"])*.3048))
    if not available_depth.is_empty():
        _evidence_detail.text += "\n"+" ".join(available_depth)
    elif int(level.get("public_platform_levels",0)) > 1:
        _evidence_detail.text += "\nПодтверждена многоуровневая станция."
    _evidence_detail.visible = not _evidence_detail.text.is_empty()
    var sources := _source_names(profile.get("sources", []))
    _evidence_sources.text = "Источники: " + ", ".join(sources)
    _evidence_sources.visible = not sources.is_empty()
    var exit_names := PackedStringArray()
    for dot in _surface.nearest_entrances():
        var meters := roundi(dot.point.distance_to(stop.point) * 1000.0)
        var name := dot.name if not dot.name.is_empty() else _surface.entrance_kind(dot.kind)
        var ada := " · ADA" if dot.accessible else " · Лифт" if _surface.entrance_kind(dot.kind) == "Лифт" else ""
        exit_names.append("%s · %d м%s" % [name, meters, ada])
    _evidence_exits.text = "Ближайшие входы MTA
" + "
".join(exit_names) if not exit_names.is_empty() else "Нет загруженных входов MTA для этой станции."

func _source_names(raw: Variant) -> PackedStringArray:
    var labels := PackedStringArray()
    var values: Array = raw if raw is Array else [raw]
    for source in values:
        var label := ""
        var url := ""
        if source is Dictionary:
            label = str(source.get("label", "")).strip_edges()
            url = str(source.get("url", "")).strip_edges()
        elif source is String:
            url = source.strip_edges()
        if label.is_empty():
            if url.begins_with("https://") or url.begins_with("http://"):
                label = url.get_slice("/", 2).trim_prefix("www.")
            else:
                label = url
        if not label.is_empty() and not labels.has(label):
            labels.append(label)
    return labels

func _process(delta: float) -> void:
    _next_location -= delta
    if _next_location > 0.0:
        return
    _next_location = 0.08
    _refresh_location()

func _refresh_location() -> void:
    var geo: Variant = _locate.call() if _locate.is_valid() else null
    var point := MapSurface._read_geo(geo)
    var has_location := point.is_finite()
    if opened:
        _surface.set_player(point)
        _my_location.disabled = not has_location
    var minimap_was_visible := _minimap.visible
    _minimap.visible = not opened and has_location and not _surface.routes.is_empty()
    if _minimap.visible:
        _minimap.chart.center_at(MapSurface.geo_to_map(point))
        if not minimap_was_visible:
            _minimap.chart.markers.queue_redraw()

func _exit_tree() -> void:
    if opened:
        Input.mouse_mode = _restore_mouse

func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
    if key == KEY_M and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
        set_open(not opened)
    elif key == KEY_ESCAPE and opened:
        _close()
    else:
        return
    get_viewport().set_input_as_handled()

func set_open(show_map: bool) -> void:
    if opened == show_map or not is_instance_valid(_overlay):
        return
    opened = show_map
    _overlay.visible = opened
    if opened:
        _restore_mouse = Input.mouse_mode
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        _surface.train_markers.queue_redraw()
    else:
        Input.mouse_mode = _restore_mouse
    _next_location = 0.0
    _process(0.0)

func _close() -> void:
    set_open(false)

func _fit() -> void:
    _surface.fit_network()

func _center_player() -> void:
    _surface.center_on_player()

func _zoom_in() -> void:
    _surface.zoom_at(_surface.size * 0.5, 1.18)

func _zoom_out() -> void:
    _surface.zoom_at(_surface.size * 0.5, 1.0 / 1.18)

func _station_info(details: String) -> void:
    _details.text = "Щёлкни по станции, чтобы увидеть линии" if details.is_empty() else details
    _update_evidence_card()

func _entrance_info(details: String) -> void:
    _details.text = details

func _label(words: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = words
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return label

func _button(words: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = words
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.custom_minimum_size = Vector2(30, 30)
    button.add_theme_font_size_override("font_size", 13)
    for state in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(state, TEXT)
    var normal := _style(Color("#263440"), BORDER, 4)
    var hover := _style(Color("#374a59"), Color("#607284"), 4)
    for box in [normal, hover]:
        box.content_margin_left = 9.0
        box.content_margin_right = 9.0
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", hover)
    button.pressed.connect(action)
    return button

func _style(fill: Color, outline: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = outline
    style.set_border_width_all(1)
    style.set_corner_radius_all(radius)
    return style
