extends Node
## A listener mix. Mechanical layers follow the train while ambience follows the camera.
const Train := preload("res://scripts/line_1/r62a.gd")
const BED := {
    "platform": preload("res://assets/audio/line_1/platform.ogg"),
    "fan": preload("res://assets/audio/line_1/fan.ogg"),
    "bore": preload("res://assets/audio/line_1/bore.ogg"),
    "plaza": preload("res://assets/audio/line_1/plaza.ogg"),
    "roll": preload("res://assets/audio/line_1/roll.ogg"),
    "traction": preload("res://assets/audio/line_1/traction.ogg"),
    "brake": preload("res://assets/audio/line_1/brake.ogg"),
    "flange": preload("res://assets/audio/line_1/flange.ogg"),
}
const FX := {
    "joint": preload("res://assets/audio/line_1/joint.ogg"),
    "open": preload("res://assets/audio/line_1/open.ogg"),
    "close": preload("res://assets/audio/line_1/close.ogg"),
    "release": preload("res://assets/audio/line_1/release.ogg"),
    "cab": preload("res://assets/audio/line_1/cab.ogg"),
    "step0": preload("res://assets/audio/line_1/step0.ogg"),
    "step1": preload("res://assets/audio/line_1/step1.ogg"),
    "step2": preload("res://assets/audio/line_1/step2.ogg"),
}
@onready var ride: Train = $"../R62A"
@onready var viewer := $"../Observer"
@onready var lighting := $"../Daylight"
var players := {}
var hall := AudioEffectReverb.new()
var bus: StringName
var control: PanelContainer
var settings_file := "user://city_below_audio.cfg"
var volume := 80
var muted := false
var pending_save := 0.0
var previous_speed := 0.0
var previous_progress := 0.0
var last_position: Vector3
var last_door := true
var last_cab := false
var stride := 0.0
var foot := 0
var smooth := 0.0
var clicks := 0
var switch_begin: float
var switch_end: float

func _ready() -> void:
    bus = StringName("Subway%d" % get_instance_id())
    AudioServer.add_bus()
    var i := AudioServer.bus_count-1
    AudioServer.set_bus_name(i,bus)
    hall.room_size = .73
    hall.damping = .53
    hall.predelay_msec = 42
    hall.wet = .17
    AudioServer.add_bus_effect(i,hall)
    AudioServer.add_bus_effect(i,AudioEffectLimiter.new())
    _attach_map_control.call_deferred()
    var cfg := ConfigFile.new()
    if cfg.load(settings_file)==OK:
        volume = clampi(int(cfg.get_value("sound","volume",80)),1,100)
        muted = bool(cfg.get_value("sound","muted",false))
    _apply()
    for key in BED:
        var layer := _voice(key,BED[key])
        layer.volume_linear = 0
        layer.play()
    for key in FX:
        _voice(key,FX[key])
    last_position = viewer.global_position
    previous_progress = ride.progress
    var alignment = $"../Railway".layout
    switch_begin = ride.route.get_closest_offset(alignment.center[alignment.diamond_begin])
    switch_end = ride.route.get_closest_offset(alignment.center[alignment.diamond_end])

func _attach_map_control() -> void:
    var map = get_node("../FullLine1").borough_map
    control = map.audio_control
    control.adjusted.connect(_adjust)
    control.toggle_requested.connect(_toggle)
    control.display(volume,muted)


func _exit_tree() -> void:
    if pending_save>0: _save()
    for player in players.values(): player.stop()
    var i := AudioServer.get_bus_index(bus)
    if i>0: AudioServer.remove_bus(i)

func _voice(key: String, clip: AudioStream) -> AudioStreamPlayer:
    var voice := AudioStreamPlayer.new()
    voice.name = key
    voice.stream = clip
    voice.bus = bus
    voice.max_polyphony = 6 if key=="joint" else 1
    add_child(voice)
    players[key] = voice
    return voice

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.physical_keycode==KEY_M and event.shift_pressed and event.pressed and not event.echo:
        _toggle()

func _toggle() -> void:
    muted = not muted
    _apply()
    pending_save = .22

func _adjust(percent: int) -> void:
    muted = percent==0
    if percent>0: volume = percent
    _apply()
    pending_save = .22

func _apply() -> void:
    var i := AudioServer.get_bus_index(bus)
    AudioServer.set_bus_volume_db(i,linear_to_db(pow(volume/100.0,1.6)))
    AudioServer.set_bus_mute(i,muted)
    if is_instance_valid(control): control.display(volume,muted)
    viewer.hud.muted = muted

func _save() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("sound","volume",volume)
    cfg.set_value("sound","muted",muted)
    if cfg.save(settings_file)!=OK: push_warning("Could not save City Below audio settings")

func _level(key: String, gain: float, pitch := 1.0) -> void:
    var voice: AudioStreamPlayer = players[key]
    voice.volume_linear = lerpf(voice.volume_linear, gain, smooth)
    voice.pitch_scale = lerpf(voice.pitch_scale, pitch, smooth)

func _play(key: String, gain: float, pitch := 1.0) -> void:
    var voice: AudioStreamPlayer = players[key]
    voice.volume_linear = gain
    voice.pitch_scale = pitch
    voice.play()

func _physics_process(delta: float) -> void:
    if pending_save>0:
        pending_save -= delta
        if pending_save<=0: _save()
    var cam := get_viewport().get_camera_3d()
    if not cam: return
    var p := cam.global_position
    var outdoors := smoothstep(6.75,9.96,p.y)
    var tunnel: float = lighting.tunnel_factor(p)
    var onboard := ride.active and ride.view!=Train.View.EXTERIOR
    var near := 1.0
    if not ride.active:
        var distance := INF
        for car in ride.cars:
            var local := car.to_local(p)
            local.z -= clampf(local.z,-7.4,7.4)
            distance = minf(distance,local.distance_to(Vector3.UP*2.35))
        near = (1.0-smoothstep(1.0,12.0,distance))*(1.0-outdoors)
        onboard = distance < 1.38
    var v := ride.speed/ride.MAX_SPEED
    var acceleration := (ride.speed-previous_speed)/delta
    var powered := ride.active and acceleration>=-.01 and (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
    var outside := 1.0 if onboard else 1.32
    smooth = 1.0-exp(-delta*9)
    hall.wet = lerpf(.135 if onboard else .23,.32,tunnel)*(1.0-outdoors)
    _level("platform",.092*(1.0-outdoors)*(1.0-tunnel)*(.42 if onboard else 1.0))
    _level("plaza",.119*outdoors)
    _level("fan",(.108 if onboard else .056)*near)
    _level("bore",tunnel*(.059+.192*v*near))
    _level("roll",outside*near*sqrt(v)*(.315+.073*tunnel),.56+.61*v)
    _level("traction",near*smoothstep(0,.15,v)*(.175 if powered else .063),.38+.96*v)
    _level("brake",near*smoothstep(0,.074,v)*(.212 if acceleration<-.48 else 0),.8+.26*v)
    # Estimate bogie angle from the track tangent at both ends of this car.
    var offset := ride.progress+(4.5-ride.focus_car)*Train.PITCH
    var back := ride.route.sample_baked(offset-5.0)
    var ahead := ride.route.sample_baked(offset+5.0)
    var middle := ride.route.sample_baked(offset)
    var bend := (middle-back).angle_to(ahead-middle)
    _level("flange",near*outside*v*smoothstep(.011,.041,bend)*.143,.95+.11*v)
    if ride.doors_open!=last_door:
        _play("open" if ride.doors_open else "close",.42*near)
        last_door = ride.doors_open
    if ride.cab_open!=last_cab:
        _play("cab",.34*near,1.0 if ride.cab_open else .94)
        last_cab = ride.cab_open
    if ride.speed==0 and previous_speed>0: _play("release",.285*near)
    previous_speed = ride.speed
    _joints(near*outside*v)
    _steps()

func _joints(gain: float) -> void:
    if absf(ride.progress-previous_progress)<1 and ride.speed>0:
        # Fixed rail joints and the four crossing frogs. Each axle sounds in turn.
        var car := (4.5-ride.focus_car)*Train.PITCH
        for truck in [-5.4864,5.4864]:
            for axle in [-1.0414,1.0414]:
                var prev: float = previous_progress+car+truck+axle
                var at: float = ride.progress+car+truck+axle
                var hit := floori(prev/18.288)!=floori(at/18.288)
                var frog := false
                if at>switch_begin and at<switch_end:
                    for part in [.13,.43,.57,.87]:
                        var point := lerpf(switch_begin,switch_end,part)
                        if (at>=point)!=(prev>=point): frog=true
                if hit or frog:
                    clicks += 1
                    _play("joint",gain*(.35 if frog else .142),randf_range(.88,1.05))
    previous_progress = ride.progress

func _steps() -> void:
    var travel := last_position.distance_to(viewer.global_position)
    last_position = viewer.global_position
    if ride.active or viewer.flying or travel>.28 or not viewer.is_on_floor():
        stride = 0
        return
    stride += travel
    var stair: bool = viewer.position.y>1.18 and viewer.position.y<8.39
    if stride > (.46 if stair else (.98 if travel>.07 else .71)):
        stride = 0
        foot = (foot+1)%3
        _play("step%d"%foot,.215 if stair else .161,randf_range(.91,1.09)*(1.19 if stair else 1.0))
