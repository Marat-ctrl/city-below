extends RefCounted

const PANEL := Color("#122438e1")
const MAP_PANEL := Color("#13273ae6")
const NESTED := Color("#1c3446e9")
const CONTROL := Color("#273e53ee")
const EDGE := Color("#84a9c46b")
const LINE := Color("#6a8da748")
const TEXT := Color("#f3f8fc")
const MUTED := Color("#c1cfda")
const ACCENT := Color("#a6d9ee")
const DARK_ACCENT := Color("#4c85a8")
const FOCUS := Color("#b5e3f7")
const FONT_PATH := "res://assets/ui/InterVariable.ttf"

static var _font: Font
static var _body: Font
static var _title: Font
static var _digits: Font
static var _theme: Theme
static var _card: StyleBoxFlat
static var _map: StyleBoxFlat
static var _key: StyleBoxFlat
static var _hover: StyleBoxFlat
static var _press: StyleBoxFlat
static var _disabled: StyleBoxFlat
static var _focus: StyleBoxFlat


static func shared() -> Theme:
    if _theme != null: return _theme
    _theme = Theme.new()
    _theme.default_font = body()
    _theme.default_font_size = 15
    for type in ["Panel","PanelContainer","PopupPanel"]:
        _theme.set_stylebox("panel",type,card())
    for type in ["Button","OptionButton","CheckButton"]:
        for state in ["normal","hover","pressed","disabled","focus"]:
            _theme.set_stylebox(state,type,button(state))
        for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
            _theme.set_color(state,type,TEXT)
        _theme.set_color("font_disabled_color",type,Color("#91a4b4"))
        _theme.set_constant("h_separation",type,8)
    for type in ["Label","RichTextLabel","LineEdit","ItemList","PopupMenu","ProgressBar","TabBar","TabContainer"]:
        _theme.set_color("font_color",type,TEXT)
    _theme.set_color("default_color","RichTextLabel",TEXT)
    _theme.set_color("font_placeholder_color","LineEdit",MUTED)
    _theme.set_color("caret_color","LineEdit",ACCENT)
    _theme.set_color("selection_color","LineEdit",Color("#2a5979"))
    _theme.set_stylebox("normal","LineEdit",pane(Color("#132b41ef"),EDGE,8,Vector2(10,6)))
    _theme.set_stylebox("focus","LineEdit",button("focus"))
    _theme.set_stylebox("read_only","LineEdit",button("disabled"))
    _theme.set_stylebox("panel","ItemList",pane(Color("#172d40e8"),LINE,9,Vector2(7,6)))
    _theme.set_stylebox("selected","ItemList",button("pressed"))
    _theme.set_stylebox("selected_focus","ItemList",button("pressed"))
    _theme.set_stylebox("focus","ItemList",button("focus"))
    _theme.set_stylebox("panel","PopupMenu",card(false))
    _theme.set_stylebox("hover","PopupMenu",button("hover"))
    _theme.set_color("font_hover_color","PopupMenu",TEXT)
    _theme.set_color("font_separator_color","PopupMenu",MUTED)
    for type in ["TabBar","TabContainer"]:
        _theme.set_stylebox("tab_selected",type,button("pressed"))
        _theme.set_stylebox("tab_unselected",type,button("normal"))
        _theme.set_stylebox("tab_hovered",type,button("hover"))
        _theme.set_stylebox("tab_disabled",type,button("disabled"))
        _theme.set_stylebox("tab_focus",type,button("focus"))
        _theme.set_color("font_selected_color",type,TEXT)
        _theme.set_color("font_unselected_color",type,MUTED)
        _theme.set_color("font_hovered_color",type,TEXT)
    _theme.set_stylebox("panel","TabContainer",pane(NESTED,LINE,9,Vector2(12,9)))
    _theme.set_stylebox("background","ProgressBar",pane(Color("#162a3c"),LINE,7,Vector2(4,2)))
    _theme.set_stylebox("fill","ProgressBar",pane(Color("#4793ac"),Color("#98d5e0"),7,Vector2(3,2)))
    for type in ["HBoxContainer","VBoxContainer","HFlowContainer"]:
        _theme.set_constant("separation",type,8)
    return _theme


static func pane(fill: Color, edge: Color, radius: int, margin := Vector2.ZERO) -> StyleBoxFlat:
    var tone := StyleBoxFlat.new()
    tone.bg_color = fill
    tone.border_color = edge
    tone.set_border_width_all(1)
    tone.set_corner_radius_all(radius)
    tone.corner_detail = 8
    for side in [SIDE_LEFT,SIDE_RIGHT]:
        tone.set_content_margin(side,margin.x)
    for side in [SIDE_TOP,SIDE_BOTTOM]:
        tone.set_content_margin(side,margin.y)
    return tone


static func card(floating := true) -> StyleBoxFlat:
    if floating:
        if _card == null:
            _card = pane(PANEL,EDGE,16)
            _card.shadow_color = Color("#06111e45")
            _card.shadow_size = 5
            _card.shadow_offset = Vector2(0,3)
        return _card
    if _map == null:
        _map = pane(MAP_PANEL,EDGE,16)
        _map.shadow_color = Color("#06111e39")
        _map.shadow_size = 5
        _map.shadow_offset = Vector2(0,3)
    return _map


static func keycap() -> StyleBoxFlat:
    if _key == null: _key = pane(Color("#345065f2"),Color("#92b6d367"),6,Vector2(7,3))
    return _key


static func button(state: String) -> StyleBoxFlat:
    match state:
        "hover":
            if _hover == null: _hover = pane(Color("#365673f5"),Color("#a3c4dd9e"),8,Vector2(9,5))
            return _hover
        "pressed":
            if _press == null: _press = pane(Color("#3a607cf8"),Color("#a2d4ebac"),8,Vector2(9,5))
            return _press
        "disabled":
            if _disabled == null: _disabled = pane(Color("#1b3043e8"),Color("#7e9ab340"),8,Vector2(9,5))
            return _disabled
        "focus":
            if _focus == null:
                _focus = pane(Color.TRANSPARENT,FOCUS,8)
                _focus.set_border_width_all(2)
                _focus.draw_center = false
            return _focus
    return keycap()


static func sheen(item: CanvasItem, size: Vector2, radius: float = 15.0) -> void:
    if size.x < radius*2.0+1.0: return
    var a := Vector2(radius,1.3)
    var b := Vector2(size.x-radius,1.3)
    var reach := (b.x-a.x)*.54
    item.draw_line(a,Vector2(a.x+reach,a.y),Color("#bbdfef6c"),1.0,true)
    item.draw_line(Vector2(a.x+reach,a.y),b,Color("#bbdfef38"),1.0,true)


static func base() -> Font:
    if _font != null: return _font
    if ResourceLoader.exists(FONT_PATH,"FontFile"):
        _font = load(FONT_PATH) as Font
    if _font == null and FileAccess.file_exists(FONT_PATH):
        var face := FontFile.new()
        face.data = FileAccess.get_file_as_bytes(FONT_PATH)
        if face.has_char("Ё".unicode_at(0)): _font = face
    if _font == null:
        var fallback := SystemFont.new()
        fallback.font_names = PackedStringArray(["Helvetica Neue","Arial","DejaVu Sans"])
        _font = fallback
    return _font


static func body() -> Font:
    if _body == null: _body = _variation(480)
    return _body


static func title() -> Font:
    if _title == null: _title = _variation(610)
    return _title


static func digits() -> Font:
    if _digits == null:
        var figures := _variation(540)
        var server := TextServerManager.get_primary_interface()
        figures.opentype_features = {server.name_to_tag("tnum"):1}
        _digits = figures
        if not is_equal_approx(_digits.get_string_size("11:11").x,_digits.get_string_size("88:88").x):
            var mono := SystemFont.new()
            mono.font_names = PackedStringArray(["Menlo","DejaVu Sans Mono","Liberation Mono","Consolas"])
            _digits = mono
    return _digits


static func _variation(weight: int) -> FontVariation:
    var face := FontVariation.new()
    face.base_font = base()
    var server := TextServerManager.get_primary_interface()
    face.variation_opentype = {server.name_to_tag("wght"):weight}
    return face


static func darkest_safe_trim(ink: Color) -> Color:
    return Color("#132436") if ink.srgb_to_linear().get_luminance()>.29 else Color.WHITE
