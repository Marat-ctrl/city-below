extends CanvasLayer

signal wait_requested

const PANEL := Color("#17212b")
const LINE := Color("#425360")
const TEXT := Color("#f0f5f8")
const MUTED := Color("#bbcbd6")
const NEAR := Color("#aff0d8")
const DEFAULT_ROUTE := Color("#626e77")
const REFRESH_SECONDS := 0.5
const PER_DIRECTION := 3

class Arrival:
    var route := ""
    var destination := ""
    var seconds := 0.0
    var eta_text := ""
    var route_color := DEFAULT_ROUTE
    var is_at_platform := false

class Board extends Control:
    const FRAME_DP := Vector2(560, 199)
    var station_name := ""
    var wait_message := ""
    var wait_width := 0.0
    var ui_scale := 1.0
    var forward: Array[Arrival] = []
    var backward: Array[Arrival] = []

    func arrivals(direction: int) -> Array[Arrival]:
        return forward if direction > 0 else backward

    func font_px(design_px: int) -> int:
        return maxi(12, roundi(float(design_px) * ui_scale))

    func place(view_size: Vector2) -> void:
        ui_scale = clampf(minf(view_size.x / 1440.0, view_size.y / 810.0), 0.80, 2.1)
        size = Vector2(minf(FRAME_DP.x * ui_scale, view_size.x - 24.0), FRAME_DP.y * ui_scale).round()
        position = Vector2(floorf((view_size.x - size.x) * 0.5), 14.0 * ui_scale).round()
        queue_redraw()

    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        var inner := 14.0 * ui_scale
        draw_rect(Rect2(Vector2.ZERO, size), PANEL)
        draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), LINE, false, 1.0)
        var head := "Следующие поезда"
        draw_string(font, Vector2(inner, 23 * ui_scale), head, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px(18), TEXT)
        var station_x := font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px(18)).x + inner * 2.0
        var station_width := size.x - station_x - inner
        draw_string(font, Vector2(station_x, 23 * ui_scale), _fit_text(font, station_name, station_width, font_px(14)),
            HORIZONTAL_ALIGNMENT_RIGHT, station_width, font_px(14), MUTED)
        draw_line(Vector2(inner, 33 * ui_scale), Vector2(size.x - inner, 33 * ui_scale), LINE)
        var column := (size.x - inner * 3.0) * 0.5
        _draw_direction(font, forward, Vector2(inner, 56 * ui_scale), column, "Направление A")
        _draw_direction(font, backward, Vector2(inner * 2.0 + column, 56 * ui_scale), column, "Направление B")
        var border_x := size.x * 0.5
        draw_line(Vector2(border_x, 42 * ui_scale), Vector2(border_x, size.y - 44 * ui_scale), LINE)
        var footer_y := size.y - 40 * ui_scale
        draw_line(Vector2(inner, footer_y), Vector2(size.x - inner, footer_y), LINE)
        var note := wait_message if not wait_message.is_empty() else "Поезда в игре · мин:сек"
        var note_width := size.x - inner * 2.0 - wait_width
        draw_string(font, Vector2(inner, size.y - 16 * ui_scale),
            _fit_text(font,note,note_width,font_px(12)), HORIZONTAL_ALIGNMENT_LEFT, note_width, font_px(12), MUTED)

    func _draw_direction(font: Font, rows: Array[Arrival], start: Vector2, width: float, heading: String) -> void:
        draw_string(font, start, heading, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px(13), MUTED)
        var baseline := start + Vector2(0, 27 * ui_scale)
        if rows.is_empty():
            draw_string(font, baseline, "Нет ближайших поездов", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px(12), MUTED)
            return
        for row in rows:
            var time_px := font_px(13)
            var route_px := font_px(12)
            var badge_width := maxi(24, roundi((12 + row.route.length() * 8) * ui_scale))
            var badge_top := baseline - Vector2(0, 15 * ui_scale)
            draw_rect(Rect2(badge_top, Vector2(badge_width, 19.0 * ui_scale)), row.route_color)
            var ink := Color("#14212a") if row.route_color.get_luminance() > 0.42 else Color.WHITE
            draw_string(font, baseline, row.route, HORIZONTAL_ALIGNMENT_CENTER, badge_width, route_px, ink)
            var time_width := font.get_string_size(row.eta_text, HORIZONTAL_ALIGNMENT_LEFT, -1, time_px).x
            var time_draw := baseline + Vector2(width - time_width, 0)
            draw_string(font, time_draw, row.eta_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, time_px,
                NEAR if row.is_at_platform else TEXT)
            var name_x := badge_width + 7 * ui_scale
            var name_width := maxf(0.0, width - name_x - time_width - 8 * ui_scale)
            draw_string(font, baseline + Vector2(name_x, 0), _fit_text(font,row.destination,name_width,font_px(13)),
                HORIZONTAL_ALIGNMENT_LEFT, name_width, font_px(13), TEXT)
            baseline.y += 25.0 * ui_scale

    static func _fit_text(font: Font, words: String, width: float, px: int) -> String:
        if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
            return words
        var short := words
        while not short.is_empty():
            short = short.left(-1)
            if font.get_string_size(short + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
                return short + "…"
        return ""

var _query: Callable
var _title: Callable
var _suppressed: Callable
var _board: Board
var _wait_button: Button
var _wait_available := false
var _wait_message := ""
var _until_refresh := 0.0

func setup(query: Callable, station_title: Callable, suppressed: Callable = Callable()) -> void:
    _query = query
    _title = station_title
    _suppressed = suppressed
    if is_node_ready():
        refresh()

func _ready() -> void:
    layer = 21
    _board = Board.new()
    _board.name = "TrainEtaBoard"
    _board.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_board)
    _wait_button = Button.new()
    _wait_button.name = "WaitForTrain"
    _wait_button.text = "J  ·  Ждать поезд"
    _wait_button.tooltip_text = "Перемотать игровое время до 30 секунд перед ближайшим поездом с посадкой"
    _wait_button.focus_mode = Control.FOCUS_NONE
    _wait_button.mouse_filter = Control.MOUSE_FILTER_STOP
    _wait_button.add_theme_stylebox_override("normal", _wait_style(Color("#293946"), Color("#5d7485")))
    _wait_button.add_theme_stylebox_override("hover", _wait_style(Color("#344c5c"), Color("#a3c4d2")))
    _wait_button.add_theme_stylebox_override("pressed", _wait_style(Color("#487185"), Color("#b0d7d9")))
    _wait_button.add_theme_stylebox_override("disabled", _wait_style(PANEL, LINE))
    _wait_button.add_theme_color_override("font_color", TEXT)
    _wait_button.add_theme_color_override("font_disabled_color", Color("#7d92a2"))
    _wait_button.pressed.connect(func() -> void: wait_requested.emit())
    _board.add_child(_wait_button)
    set_wait_state(_wait_available, _wait_message)
    get_viewport().size_changed.connect(_place)
    _place()
    refresh()

func _place() -> void:
    _board.place(get_viewport().get_visible_rect().size)
    var scale_factor := _board.ui_scale
    _wait_button.add_theme_font_size_override("font_size", _board.font_px(13))
    _wait_button.size = Vector2(155 * scale_factor, 27 * scale_factor).round()
    _wait_button.position = (_board.size - _wait_button.size - Vector2(14, 7) * scale_factor).round()
    _board.wait_width = _wait_button.size.x + 12.0 * scale_factor

func set_wait_state(available: bool, message: String = "") -> void:
    var changed := available != _wait_available or message != _wait_message
    _wait_available = available
    _wait_message = message
    if not is_instance_valid(_wait_button): return
    if not changed and _wait_button.disabled == not available and _board.wait_message == message: return
    _wait_button.disabled = not available
    _board.wait_message = message
    _board.queue_redraw()

func _wait_style(fill: Color, outline: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = outline
    box.set_border_width_all(1)
    box.set_corner_radius_all(3)
    return box

func _process(delta: float) -> void:
    if _suppressed.is_valid() and bool(_suppressed.call()):
        _board.hide()
        _until_refresh = 0.0
        return
    _until_refresh -= delta
    if _until_refresh <= 0.0:
        refresh()

func refresh() -> void:
    _until_refresh = REFRESH_SECONDS
    var station := str(_title.call()).strip_edges() if _title.is_valid() else ""
    if station.is_empty() or (_suppressed.is_valid() and bool(_suppressed.call())):
        _board.hide()
        return
    _board.show()
    _board.station_name = station
    _board.forward.clear()
    _board.backward.clear()
    var incoming: Variant = _query.call() if _query.is_valid() else []
    if incoming is Array:
        for record in incoming:
            if not record is Dictionary or bool(record.get("overview_only", false)):
                continue
            var direction := int(record.get("direction", 0))
            var seconds := float(record.get("eta_seconds", record.get("seconds", INF)))
            if (direction != 1 and direction != -1) or not is_finite(seconds) or seconds < 0:
                continue
            var arrival := _parse_arrival(record, seconds)
            _board.arrivals(direction).append(arrival)
    for direction in [-1, 1]:
        var rows := _board.arrivals(direction)
        rows.sort_custom(func(a: Arrival, b: Arrival) -> bool:
            return a.seconds < b.seconds if not is_equal_approx(a.seconds, b.seconds) else a.route < b.route)
        rows.resize(mini(PER_DIRECTION, rows.size()))
    _board.queue_redraw()

func _parse_arrival(record: Dictionary, seconds: float) -> Arrival:
    var arrival := Arrival.new()
    arrival.route = str(record.get("route", ""))
    if arrival.route == "GS":
        arrival.route = "S"
    arrival.destination = str(record.get("destination_name", record.get("destination", "")))
    if arrival.destination.is_empty():
        arrival.destination = "Назначение не указано"
    if bool(record.get("continues_off_map", false)):
        arrival.destination += " · край карты"
    if not bool(record.get("boards", true)):
        arrival.destination += " · без посадки"
    var swatch: Variant = record.get("color", DEFAULT_ROUTE)
    if swatch is Color:
        arrival.route_color = swatch
    else:
        var hex := str(swatch)
        if not hex.begins_with("#") and hex.length() == 6:
            hex = "#" + hex
        arrival.route_color = Color.from_string(hex, DEFAULT_ROUTE)
    arrival.seconds = seconds
    arrival.is_at_platform = bool(record.get("at_station", false))
    var rounded := ceili(seconds)
    arrival.eta_text = "У платформы" if arrival.is_at_platform else "%d:%02d" % [floori(rounded / 60.0), rounded % 60]
    return arrival
