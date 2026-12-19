extends SceneTree

const Widget := preload("res://scripts/manhattan/train_eta_widget.gd")
const Help := preload("res://scripts/controls_reference.gd")
const DISPLAY_SIZES := [Vector2i(640, 360), Vector2i(960, 540), Vector2i(1440, 810), Vector2i(1920, 1080), Vector2i(2917, 1636)]
const ROWS := [
    {"route":"N","direction":1,"destination_name":"Astoria-Ditmars Boulevard","eta_seconds":99.3,"color":"FCCC0A"},
    {"route":"6X","direction":1,"destination_name":"Pelham Bay Park","eta_seconds":0.0,"color":"00933C","at_station":true},
    {"route":"B","direction":1,"destination_name":"Brighton Beach","eta_seconds":155.0,"color":"FF6319"},
    {"route":"A","direction":1,"destination_name":"Inwood–207 Street","eta_seconds":200.0,"color":"2850AD"},
    {"route":"H","direction":-1,"destination_name":"Rockaway Park–Beach 116 Street","eta_seconds":27.0,
        "color":"808183","continues_off_map":true},
    {"route":"SIR","direction":-1,"destination_name":"St George","eta_seconds":8.0,
        "color":"1A5689","boards":false,"continues_off_map":true},
    {"route":"W","direction":-1,"destination_name":"Whitehall Street–South Ferry","eta_seconds":1.0,
        "overview_only":true,"color":"FCCC0A"},
]

var failures := 0
var checks := 0
var muted := false
var waits := 0


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        print("FAIL ", label)
        failures += 1


func run() -> void:
    var hosted := SubViewport.new()
    hosted.size = DISPLAY_SIZES[0]
    root.add_child(hosted)
    var widget := Widget.new()
    widget.setup(func() -> Array: return ROWS,func() -> String: return "34 St–Herald Square",
        func() -> bool: return muted)
    widget.wait_requested.connect(func() -> void: waits += 1)
    hosted.add_child(widget)
    await process_frame
    expect(widget._board.forward.size() == 3 and widget._board.backward.size() == 2,
        "three entries per direction, no map-only position")
    expect(widget._board.forward[0].route == "6" and widget._board.forward[0].express,
        "express number renders in its own shape")
    expect(widget._board.forward[0].eta_text == "У платформы" and widget._board.forward[1].eta_text == "1:40",
        "station and rounding semantics preserved")
    expect(widget._board.backward[0].destination == "St George" and "Без посадки" in widget._board.backward[0].status,
        "destination and boarding restriction are separate")
    expect(widget._board.backward[1].route == "S" and widget._board.backward[1].status == "За пределы карты",
        "shuttle badge and off-map status retained")
    for reading in DISPLAY_SIZES:
        hosted.size = reading
        await process_frame
        widget._place()
        var board := widget._board.get_rect()
        var action_rect := widget._wait_button.get_rect()
        var bounds := Rect2(Vector2.ZERO,Vector2(reading))
        expect(bounds.encloses(board) and Rect2(Vector2.ZERO,board.size).encloses(action_rect),
            "board and wait button fit at %s" % reading)
        expect(widget._board.font_px(14) >= 10,"body font above minimum at %s" % reading)
        var font := ThemeDB.get_fallback_font()
        var fit := Widget.Board._fit_text(font,"Coney Island–Stillwell Av",84.,widget._board.font_px(14))
        expect(font.get_string_size(fit,HORIZONTAL_ALIGNMENT_LEFT,-1,widget._board.font_px(14)).x <= 84.0,
            "destination measures inside the ETA column")
    widget.set_wait_state(true,"Поезд C уже у платформы")
    expect(not widget._wait_button.disabled and "J" in widget._wait_button.text,"wait shortcut remains in the button")
    widget._wait_button.pressed.emit()
    expect(waits == 1,"wait signal still emitted")
    muted = true
    widget.refresh()
    expect(not widget._board.visible,"map and modal suppression retained")
    muted = false
    widget.refresh()
    expect(widget._board.visible,"board returns once the station view is active")
    var guide := Help.new()
    hosted.add_child(guide)
    var card := guide.get_node("ControlReference")
    card.context = "city_walk"
    var walk_keys: PackedStringArray = card.key_names()
    expect(walk_keys.has("X") and not walk_keys.has("F1") and not walk_keys.has("T"),
        "city card advertises wayfinding, not historical scene shortcuts")
    card.context = "city_street"
    expect(not card.key_names().has("E / X"),"street card does not offer instant return to station")
    hosted.free()
    print("Arrival board layout: %d checks, %d failures." % [checks,failures])
    quit(failures)
