extends CanvasLayer

const PANEL := Color("#12191f")
const BORDER := Color("#3d4952")
const TEXT := Color("#f4f6f7")
const MUTED := Color("#aebac3")
const KEY_BG := Color("#202b33")
const HEADER := 62.0
const SIDE := 14.0
const ROW := 26.0

const PAGE_TITLES := {
    "line_walk": "Линия 1 · платформа",
    "line_drive": "Кабина R62A",
    "line_fly": "Облёт",
    "city_walk": "Платформа",
    "city_fly": "Свободная камера",
    "city_passenger": "Пассажир",
    "city_street": "Улица",
    "city_exit": "Выход на улицу",
    "city_transfer": "Пересадка",
    "manhattan_walk": "Манхэттен · пешком",
    "manhattan_street": "Манхэттен · улица",
    "manhattan_exit": "Выход на улицу",
    "manhattan_transfer": "Пересадка",
}

const PAGES := {
    "line_walk": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Открыть дверь"],
        ["T", "Сесть за пульт"], ["Shift+F", "Облёт"], ["F2", "Станции линии 1"],
        ["F3 / F4", "Манхэттен / весь город"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "line_drive": [
        ["W / S", "Тяга / тормоз"], ["E", "Открыть двери на остановке"], ["V", "Камера"], ["C", "Следующий вагон"],
        ["Мышь", "Камера"], ["Колесо", "Приблизить"], ["R", "Сменить кабину"],
        ["F", "Встать с кресла"], ["T", "Выйти на платформу"],
        ["M", "Карта"], ["Shift+M", "Включить / выключить звук"],
    ],
    "line_fly": [
        ["WASD", "Лететь"], ["Мышь", "Камера"], ["E / Q", "Выше / ниже"],
        ["Shift", "Лететь быстрее"], ["Shift+F", "Вернуться к станции"], ["F2", "Станции линии 1"],
        ["F3 / F4", "Манхэттен / весь город"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_fly": [
        ["WASD", "Лететь"], ["Мышь", "Осмотреться"], ["Пробел / Q", "Выше / ниже"],
        ["Shift", "Лететь быстрее"], ["G", "Вернуться к игроку"], ["Esc", "Освободить курсор"],
    ],
    "city_walk": [
        ["WASD", "Идти"], ["Shift", "Бежать"], ["G", "Свободная камера"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Подняться с путей"],
        ["J", "Ждать поезд"], ["X", "Выходы на карте"], ["F2", "Станции и линии"],
        ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_passenger": [
        ["WASD", "Идти по салону"], ["Мышь", "Осмотреться"], ["G", "Свободная камера"],
        ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_street": [
        ["WASD", "Идти"], ["Shift", "Бежать"], ["G", "Свободная камера"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["F2", "Станции и линии"],
        ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_exit": [
        ["WASD", "Идти к выходу"], ["Shift", "Бежать"], ["G", "Свободная камера"], ["Мышь", "Осмотреться"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "city_transfer": [
        ["WASD", "Идти к платформе"], ["Shift", "Бежать"], ["G", "Свободная камера"], ["Мышь", "Осмотреться"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_walk": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E", "Подняться с путей"],
        ["J", "Ждать поезд"],
        ["X", "Выходы"], ["T", "На улицу"], ["F2", "Станции и линии"],
        ["F3 / Home", "Обзор"], ["F4", "Весь город в 3D"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_street": [
        ["WASD", "Идти"], ["Мышь", "Осмотреться"], ["Пробел", "Прыгнуть"], ["E / X", "Вернуться на станцию"],
        ["F2", "Станции и линии"], ["F3 / Home", "Обзор"], ["F4", "Весь город в 3D"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_exit": [
        ["WASD", "Идти к выходу"], ["Мышь", "Осмотреться"], ["T", "Выйти на улицу"],
        ["E / X", "Вернуться на станцию"], ["M", "Карта"], ["Esc", "Освободить курсор"],
    ],
    "manhattan_transfer": [
        ["WASD", "Идти к платформе"], ["Мышь", "Осмотреться"],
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
        var width := minf(344.0, view_size.x - 36.0)
        var left := 18.0
        row_height = ROW
        columns = 1
        if available < HEADER + count * ROW + SIDE:
            row_height = maxf(17.0, floorf((available - HEADER - SIDE) / count))
            if available < HEADER + count * row_height + SIDE and view_size.x >= 665.0:
                columns = 2
                width = minf(682.0, view_size.x - 36.0)
                count = ceili(count / 2.0)
                if available < HEADER + count * row_height + SIDE:
                    left = ceilf(310.0 * mini_scale) + 26.0
                    width = minf(view_size.x - left - 12.0, width)
        position = Vector2(left, top)
        size = Vector2(width, HEADER + count * row_height + SIDE)
        queue_redraw()

    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        draw_style_box(Ink.panel(),Rect2(Vector2.ZERO,size))
        draw_string(font,Vector2(SIDE,28),"Управление",HORIZONTAL_ALIGNMENT_LEFT,-1.0,19,TEXT)
        Ink.key(self,font,"Tab",Rect2(size.x - SIDE - 42.0,12.0,42.0,22.0))
        draw_string(font,Vector2(SIDE,48),PAGE_TITLES[context],HORIZONTAL_ALIGNMENT_LEFT,-1.0,13,MUTED)
        draw_line(Vector2(SIDE,55),Vector2(size.x-SIDE,55),BORDER)
        var rows: Array = PAGES[context]
        var per_column := ceili(float(rows.size()) / columns)
        var column_width := (size.x - SIDE * 2.0) / columns
        var px := 13 if row_height >= 22.0 else 11
        for i in rows.size():
            var column := floori(float(i) / per_column)
            var slot := i % per_column
            var y := HEADER + slot * row_height
            var x := SIDE + column * column_width
            var pill_width := minf(75.0,column_width*.29)
            Ink.key(self,font,rows[i][0],Rect2(x,y,pill_width,row_height-4.0))
            var baseline := y + (row_height - 4.0 + font.get_ascent(px) - font.get_descent(px)) * .5
            draw_string(font,Vector2(x+pill_width+9.0,baseline),rows[i][1],
                HORIZONTAL_ALIGNMENT_LEFT,column_width-pill_width-12.0,px,TEXT)

class ReferenceHint extends Control:
    func _draw() -> void:
        var font := ThemeDB.get_fallback_font()
        draw_style_box(Ink.panel(),Rect2(Vector2.ZERO,size))
        Ink.key(self,font,"Tab",Rect2(5,4,34,20))
        draw_string(font,Vector2(45,19),"Управление",HORIZONTAL_ALIGNMENT_LEFT,-1.0,12,TEXT)

class Ink:
    static var _cap: StyleBoxFlat
    static var _card: StyleBoxFlat

    static func panel() -> StyleBoxFlat:
        if _card == null:
            _card = _surface(PANEL,4)
        return _card

    static func key(canvas: Control, font: Font, label: String, cap: Rect2) -> void:
        if _cap == null:
            _cap = _surface(KEY_BG,3)
        canvas.draw_style_box(_cap,cap)
        var px := 12 if cap.size.y >= 18.0 else 10
        var y := cap.position.y + (cap.size.y + font.get_ascent(px) - font.get_descent(px)) * .5
        canvas.draw_string(font,Vector2(cap.position.x,y),label,HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,px,TEXT)

    static func _surface(color: Color, radius: int) -> StyleBoxFlat:
        var box := StyleBoxFlat.new()
        box.bg_color = color
        box.border_color = BORDER
        box.set_border_width_all(1)
        box.set_corner_radius_all(radius)
        return box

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
    _hint.size = Vector2(131, 28)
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
