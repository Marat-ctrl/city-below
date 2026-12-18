extends CanvasLayer

signal wait_requested

const PANEL := Color("#12191f")
const LINE := Color("#3d4952")
const TEXT := Color("#f4f6f7")
const MUTED := Color("#aebac3")
const NEAR := Color("#a0e6c6")
const NO_BOARDING := Color("#f0c687")
const DEFAULT_ROUTE := Color("#626e77")
const REFRESH_SECONDS := 0.5
const PER_DIRECTION := 3

class Arrival:
    var route := ""
    var destination := ""
    var seconds := 0.0
    var eta_text := ""
    var status := ""
    var route_color := DEFAULT_ROUTE
    var express := false
    var boards := true
    var is_at_platform := false

class Board extends Control:
    const FRAME_DP := Vector2(585, 218)
    const ROW_HEIGHT := 36.0

    var station_name := ""
    var wait_message := ""
    var wait_width := 0.0
    var ui_scale := 1.0
    var forward: Array[Arrival] = []
    var backward: Array[Arrival] = []
    var _surface := StyleBoxFlat.new()

    func _ready() -> void:
        _surface.bg_color = PANEL
        _surface.border_color = LINE
        _surface.set_border_width_all(1)
        _surface.set_corner_radius_all(4)

    func arrivals(direction: int) -> Array[Arrival]:
        return forward if direction > 0 else backward

    func font_px(design_px: int) -> int:
        return maxi(10, roundi(float(design_px) * ui_scale))

    func place(view_size: Vector2) -> void:
        ui_scale = clampf(minf(view_size.x / 1440.0, view_size.y / 810.0), 0.72, 1.8)
        size = Vector2(maxf(1.0,minf(FRAME_DP.x * ui_scale,view_size.x - 24.0)),FRAME_DP.y * ui_scale).round()
        position = Vector2((view_size.x - size.x) * .5, 14.0 * ui_scale).round()
        queue_redraw()

    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        var pad := 14.0 * ui_scale
        var mid := size.x * .5
        var text_y := 28.0 * ui_scale
        draw_style_box(_surface, Rect2(Vector2.ZERO, size))
        var title := "Следующие поезда" if size.x >= 410.0 * ui_scale else "Поезда"
        draw_string(font, Vector2(pad, text_y), title,
            HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px(20), TEXT)
        var station_x := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px(20)).x + pad * 2.0
        _label(font, Vector2(station_x,text_y), station_name, size.x - station_x - pad,
            font_px(14), MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
        var header_rule := 42.0 * ui_scale
        var footer_rule := 183.0 * ui_scale
        _line(pad, size.x - pad, header_rule)
        draw_line(Vector2(mid,header_rule),Vector2(mid,footer_rule - 5.0 * ui_scale),LINE)
        var column := mid - pad * 2.0
        _draw_direction(font, forward, Vector2(pad,0), column, 1)
        _draw_direction(font, backward, Vector2(mid + pad,0), column, -1)
        _line(pad, size.x - pad, footer_rule)
        _label(font,Vector2(pad,205.0 * ui_scale),
            wait_message if not wait_message.is_empty() else "Поезда в игре",
            size.x - pad * 2.0 - wait_width,font_px(12),MUTED)

    func _draw_direction(font: Font, rows: Array[Arrival], start: Vector2, width: float, direction: int) -> void:
        var heading_y := 60.0 * ui_scale
        var chevron := start + Vector2(5.5 * ui_scale,heading_y - 4.0 * ui_scale)
        var s := float(direction) * ui_scale
        draw_polyline(PackedVector2Array([chevron + Vector2(2.5 * s,3.8 * ui_scale),
            chevron - Vector2(1.5 * s,0),
            chevron + Vector2(2.5 * s,-3.8 * ui_scale)]),MUTED,1.4 * ui_scale,true)
        _label(font, start + Vector2(17.0 * ui_scale,heading_y),
            "Направление %s" % ("1" if direction > 0 else "2"),
            width - 18.0 * ui_scale,font_px(13),MUTED)
        var top := 70.0
        if rows.is_empty():
            _label(font,start + Vector2(0,87.0 * ui_scale),"Нет рейсов",width,font_px(14),MUTED)
        for i in rows.size():
            var row := rows[i]
            var baseline := start + Vector2(0,(top + 17.0) * ui_scale)
            var time_px := font_px(14)
            var time_width := font.get_string_size(row.eta_text,HORIZONTAL_ALIGNMENT_LEFT,-1,time_px).x
            var badge_center := start + Vector2(12.0 * ui_scale,(top + 12.0) * ui_scale)
            _draw_badge(font,row,badge_center)
            var name_x := 34.0 * ui_scale
            var name_width := width - name_x - time_width - 8.0 * ui_scale
            _label(font,baseline + Vector2(name_x,0),row.destination,name_width,font_px(14),TEXT)
            _label(font,baseline + Vector2(width - time_width,0),row.eta_text,time_width + 1.0,
                time_px,NEAR if row.is_at_platform else TEXT)
            if not row.status.is_empty():
                _label(font,baseline + Vector2(name_x,13.0 * ui_scale),row.status,
                    width - name_x,font_px(11),MUTED if row.boards else NO_BOARDING)
            top += ROW_HEIGHT

    func _draw_badge(font: Font, row: Arrival, center: Vector2) -> void:
        var radius := 11.6 * ui_scale
        if row.express:
            var point := radius + 1.5 * ui_scale
            draw_colored_polygon(PackedVector2Array([center + Vector2(0,-point),center + Vector2(point,0),
                center + Vector2(0,point),center + Vector2(-point,0)]),row.route_color)
        else:
            draw_circle(center,radius,row.route_color,true,-1.0,true)
        var font_size := font_px(12)
        var ink := Color("#172027") if row.route_color.get_luminance() > .40 else Color.WHITE
        var baseline := center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * .5
        draw_string(font,Vector2(center.x-radius,baseline), row.route,
            HORIZONTAL_ALIGNMENT_CENTER,2.0 * radius,font_size,ink)

    func _line(left: float, right: float, y: float) -> void:
        draw_line(Vector2(left,y),Vector2(right,y),LINE)

    func _label(font: Font, at: Vector2, words: String, width: float, px: int,
            color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
        if width <= 0.0:
            return
        draw_string(font,at,_fit_text(font,words,width,px),alignment,width,px,color)

    static func _fit_text(font: Font, words: String, width: float, px: int) -> String:
        if font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= width:
            return words
        if width < font.get_string_size("…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x:
            return ""
        var start := 0
        var end := words.length()
        while end-start > 1:
            var mid := floori((start+end)*.5)
            if font.get_string_size(words.left(mid)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x <= width:
                start = mid
            else:
                end = mid
        return words.left(start).strip_edges()+"…"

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
    _wait_button.text = "J   Ждать поезд"
    _wait_button.tooltip_text = "Оставить до ближайшей посадки не больше 30 секунд"
    _wait_button.focus_mode = Control.FOCUS_NONE
    _wait_button.mouse_filter = Control.MOUSE_FILTER_STOP
    _wait_button.add_theme_stylebox_override("normal", _wait_style(Color("#252f37"), Color("#52636d")))
    _wait_button.add_theme_stylebox_override("hover", _wait_style(Color("#34454e"), Color("#9bb3bd")))
    _wait_button.add_theme_stylebox_override("pressed", _wait_style(Color("#3a5c62"), Color("#a0d4c8")))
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
    _wait_button.size = Vector2(142 * scale_factor, 24 * scale_factor).round()
    _wait_button.position = (_board.size - _wait_button.size - Vector2(14, 5) * scale_factor).round()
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
    arrival.express = arrival.route.ends_with("X")
    if arrival.express:
        arrival.route = arrival.route.trim_suffix("X")
    if arrival.route in ["GS","FS","H"]:
        arrival.route = "S"
    arrival.destination = str(record.get("destination_name", record.get("destination", "")))
    if arrival.destination.is_empty():
        arrival.destination = "Конечная не указана"
    arrival.boards = bool(record.get("boards", true))
    if not arrival.boards:
        arrival.status = "Без посадки"
    if bool(record.get("continues_off_map", false)):
        arrival.status = "За пределы карты" if arrival.boards else "Без посадки · край карты"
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
