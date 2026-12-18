extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL ",label)

func run() -> void:
    var path := "res://scripts/ui/city_glass_theme.gd"
    expect(ResourceLoader.exists(path),"Shared City Below glass theme exists")
    if not ResourceLoader.exists(path):
        quit(failures)
        return
    var style := load(path) as GDScript
    var theme: Theme = style.shared()
    for type in ["Button","TabBar","TabContainer","ProgressBar","PanelContainer","LineEdit"]:
        expect(theme.get_type_list().has(type),type+" receives the same palette")
    for state: String in ["normal","hover","pressed","disabled","focus"]:
        expect(theme.has_stylebox(state,"Button"),"Visible and styled button state: "+state)
    expect(theme.get_stylebox("focus","Button").border_width_top>=2,"Keyboard focus has its own outline")
    var hud: StyleBoxFlat = style.card()
    var map: StyleBoxFlat = style.card(false)
    expect(hud.bg_color.a>=.82 and hud.bg_color.a<.94,"HUD more transparent than the Stage 1 substrate")
    expect(map.bg_color.a<.96,"Full map chrome also uses tinted glass")
    expect(hud.corner_radius_top_left>=14 and hud.border_width_top==1,"HUD has softened corners and narrow edge")
    expect(style.body().has_char("Ё".unicode_at(0)) and style.body().has_char("W".unicode_at(0)),
        "Russian and Latin glyphs available")
    var digit_font: Font = style.digits()
    expect(is_equal_approx(digit_font.get_string_size("11:11",HORIZONTAL_ALIGNMENT_LEFT,-1,18).x,
        digit_font.get_string_size("88:88",HORIZONTAL_ALIGNMENT_LEFT,-1,18).x),"ETA digits have stable advances")
    print("City Below glass theme: %d checks, %d failures." % [checks,failures])
    quit(failures)
