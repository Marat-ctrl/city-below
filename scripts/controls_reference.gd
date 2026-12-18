extends CanvasLayer

const PANEL := Color("#17212b")
const BORDER := Color("#384754")
const TEXT := Color("#eef4fa")
const MUTED := Color("#adbdcb")
const KEY_INK := Color("#2a3946")
const ACCENT := Color("#ace2d3")
const HEADER := 51.0
const SIDE := 14.0
const ROW := 23.0

const PAGE_TITLES := {
    "line_walk": "Линия 1 · пешком",
    "line_drive": "Кабина R62A",
    "line_fly": "Облёт города",
    "city_walk": "Нью-Йорк · платформа",
    "city_passenger": "Пассажир",
    "manhattan_walk": "Манхэттен · пешком",
    "manhattan_street": "Манхэттен · улица",
    "manhattan_exit": "Выход на улицу",
    "manhattan_transfer": "Переход между станциями",
}

const PAGES := {
    "line_walk": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Открыть дверь"],
        ["T", "За пульт на South Ferry или Rector St"], ["Shift+F", "Начать облёт"], ["F2", "Станции линии 1"],
        ["F3 / F4", "Манхэттен / весь город"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "line_drive": [
        ["W / S", "Тяга / тормоз"], ["E", "Двери на платформе"], ["V", "Сменить вид"], ["C", "Следующий вагон"],
        ["Мышь", "Повернуть камеру"], ["Колесо", "Приблизить вид"], ["R", "Сменить кабину на конечной"],
        ["F", "Встать из кресла на остановке"], ["T", "На платформу на остановке"],
        ["M", "Карта"], ["Shift+M", "Звук вкл. / выкл."],
    ],
    "line_fly": [
        ["WASD", "Лететь по направлению взгляда"], ["Мышь", "Повернуть камеру"], ["E / Q", "Набрать / сбросить высоту"],
        ["Shift", "Ускорить полёт"], ["Shift+F", "Вернуться к станции"], ["F2", "Станции линии 1"],
        ["F3 / F4", "Манхэттен / весь город"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_walk": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Войти у открытой двери / пересадка"],
        ["J", "Дождаться поезда"],
        ["X", "Публичные выходы MTA"], ["T", "Выйти на улицу, где доступно"], ["F2", "Станции и линии"],
        ["F1", "Демо с управлением поездом"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_passenger": [
        ["WASD", "Идти по салону"], ["Мышь", "Осмотреться"], ["E", "Выйти у открытой двери"],
        ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_walk": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Войти у открытой двери / пересадка"],
        ["J", "Дождаться поезда"],
        ["X", "Публичные выходы MTA"], ["T", "Выйти на улицу, где доступно"], ["F2", "Станции и линии"],
        ["F3 / Home", "Обзор на карте"], ["F4", "Весь город в 3D"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_street": [
        ["WASD", "Идти по городу"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E / X", "Вернуться на станцию"],
        ["F2", "Станции и линии"], ["F3 / Home", "Обзор на карте"], ["F4", "Весь город в 3D"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_exit": [
        ["WASD", "Идти к выходу"], ["Мышь", "Осмотреться"], ["T", "На улицу у метки MTA"],
        ["E / X", "Вернуться на станцию"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_transfer": [
        ["WASD", "Идти по переходу"], ["Мышь", "Осмотреться"], ["E", "Выйти на платформу у двери"],
        ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
}

class ReferenceCard extends Control:
    var context := "line_walk"
    var row_height := ROW
    var columns := 1

    func key_names() -> PackedStringArray:
        var names := PackedStringArray()
        for row: Array in PAGES[context]:
            names.append(row[0])
        return names

    func place(view_size: Vector2) -> void:
        var is_line_one := context.begins_with("line_")
        var hud_scale := clampf(view_size.x / 1280.0, 0.68, 1.35)
        var mini_scale := clampf(minf(view_size.x / 1040.0, view_size.y / 680.0), 0.6, 1.0)
        var top := ceilf(133.0 * hud_scale) + 10.0 if is_line_one else 18.0
        var mini_top := view_size.y - roundf(230.0 * mini_scale) - (84.0 if is_line_one else 70.0)
        var available := maxi(0, floori(mini_top - top - 8.0))
        var count: int = PAGES[context].size()
        var width := minf(328.0, view_size.x - 36.0)
        var left := 18.0
        row_height = ROW
        columns = 1
        if available < HEADER + count * ROW + SIDE:
            row_height = maxf(17.0, floorf((available - HEADER - SIDE) / count))
            if available < HEADER + count * row_height + SIDE and view_size.x >= 665.0:
                columns = 2
                width = minf(654.0, view_size.x - 36.0)
                count = ceili(count / 2.0)
                if available < HEADER + count * row_height + SIDE:
                    left = ceilf(310.0 * mini_scale) + 26.0
                    width = minf(view_size.x - left - 12.0, width)
        position = Vector2(left, top)
        size = Vector2(width, HEADER + count * row_height + SIDE)
        queue_redraw()

    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        draw_rect(Rect2(Vector2.ZERO, size), PANEL)
        draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), BORDER, false, 1.0)
        draw_string(font, Vector2(SIDE, 21), "Управление", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, TEXT)
        draw_string(font, Vector2(size.x - 79, 20), "Tab  закрыть", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, ACCENT)
        draw_string(font, Vector2(SIDE, 39), PAGE_TITLES[context], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, MUTED)
        draw_line(Vector2(SIDE, 45), Vector2(size.x - SIDE, 45), BORDER)
        var rows: Array = PAGES[context]
        var per_column := ceili(float(rows.size()) / columns)
        var column_width := (size.x - SIDE * 2.0) / columns
        for i in rows.size():
            var column := floori(float(i) / per_column)
            var slot := i % per_column
            var y := HEADER + slot * row_height
            var x := SIDE + column * column_width
            var pill_width := minf(67.0, column_width * 0.28)
            draw_rect(Rect2(x, y, pill_width, row_height - 3.0), KEY_INK)
            draw_string(font, Vector2(x, y + row_height - 7.0), rows[i][0], HORIZONTAL_ALIGNMENT_CENTER, pill_width, 11, TEXT)
            draw_string(font, Vector2(x + pill_width + 7.0, y + row_height - 6.0), rows[i][1],
                HORIZONTAL_ALIGNMENT_LEFT, column_width - pill_width - 10.0, 12, TEXT)

class ReferenceHint extends Control:
    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        draw_rect(Rect2(0, 0, 116, 22), PANEL)
        draw_rect(Rect2(0.5, 0.5, 115, 21), BORDER, false, 1.0)
        draw_string(font, Vector2(8, 15), "Tab  Управление", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, TEXT)

var opened := false
var _context: Callable
var _blocked: Callable
var _card: ReferenceCard
var _hint: ReferenceHint

func setup(context: Callable, blocked: Callable = Callable()) -> void:
    _context = context
    _blocked = blocked
    if is_node_ready():
        _sync()

func _ready() -> void:
    layer = 24
    _card = ReferenceCard.new()
    _card.name = "ControlReference"
    _card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_card)
    _hint = ReferenceHint.new()
    _hint.name = "ControlHint"
    _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hint.size = Vector2(116, 22)
    add_child(_hint)
    get_viewport().size_changed.connect(_place)
    _place()
    _sync()

func _process(_delta: float) -> void:
    _sync()

func _place() -> void:
    _card.place(get_viewport().get_visible_rect().size)
    _hint.position = _card.position

func _is_blocked() -> bool:
    return _blocked.is_valid() and bool(_blocked.call())

func _sync() -> void:
    var context := str(_context.call()) if _context.is_valid() else "line_walk"
    var has_page := PAGES.has(context)
    if has_page and context != _card.context:
        _card.context = context
        _place()
    var enabled := has_page and not _is_blocked()
    _card.visible = opened and enabled
    _hint.visible = not opened and enabled

func set_open(show_help: bool) -> void:
    opened = show_help
    if is_node_ready():
        _sync()

func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
    if key != KEY_TAB or event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
        return
    if _is_blocked() or get_viewport().gui_get_focus_owner() != null:
        return
    var context := str(_context.call()) if _context.is_valid() else "line_walk"
    if not PAGES.has(context):
        return
    set_open(not opened)
    get_viewport().set_input_as_handled()
