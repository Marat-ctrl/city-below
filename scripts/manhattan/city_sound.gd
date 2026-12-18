extends Node

const HUM := preload("res://assets/audio/line_1/platform.ogg")
const STREET := preload("res://assets/audio/line_1/plaza.ogg")
const FAN := preload("res://assets/audio/line_1/fan.ogg")
const ROLL := preload("res://assets/audio/line_1/roll.ogg")
const OPEN := preload("res://assets/audio/line_1/open.ogg")
const CLOSE := preload("res://assets/audio/line_1/close.ogg")
const STEPS := [
    preload("res://assets/audio/line_1/step0.ogg"),
    preload("res://assets/audio/line_1/step1.ogg"),
    preload("res://assets/audio/line_1/step2.ogg"),
]
const SETTINGS := "user://city_below_audio.cfg"

var settings_file := SETTINGS
var _world: Node3D
var _control: PanelContainer
var _bus := &""
var _volume := 80
var _muted := false
var _station: AudioStreamPlayer
var _street: AudioStreamPlayer
var _fan: AudioStreamPlayer
var _roll: AudioStreamPlayer
var _door: AudioStreamPlayer
var _foot: AudioStreamPlayer
var _stride := 0.0
var _step_index := 0
var _poll := 0.0
var _save_in := 0.0
var _near := 0.0
var _speed_ratio := 0.0
var _train_id := ""
var _doors := false
var _position := Vector3.ZERO

func setup(world: Node3D, map: CanvasLayer) -> void:
    _world = world
    _control = map.get("audio_control")
    _bus = StringName("CityBelow_%d" % get_instance_id())
    AudioServer.add_bus()
    AudioServer.set_bus_name(AudioServer.bus_count-1,_bus)
    var cfg := ConfigFile.new()
    if cfg.load(settings_path()) == OK:
        _volume = clampi(int(cfg.get_value("sound","volume",80)),1,100)
        _muted = bool(cfg.get_value("sound","muted",false))
    _station = _voice(HUM,true)
    _street = _voice(STREET,true)
    _fan = _voice(FAN,true)
    _roll = _voice(ROLL,true)
    _door = _voice(OPEN,false)
    _foot = _voice(STEPS[0],false)
    _control.adjusted.connect(_set_volume)
    _control.toggle_requested.connect(_toggle_mute)
    _apply()

func foot_travel(before: Vector3, after: Vector3, grounded: bool, running: bool) -> void:
    var change := after-before
    var travel := Vector2(change.x,change.z).length()
    if not grounded or not is_finite(travel) or travel > .5:
        _stride = 0.0
        return
    _stride += travel
    var spacing := .90 if running else .68
    if _stride < spacing: return
    _stride -= spacing
    _foot.stream = STEPS[_step_index%STEPS.size()]
    _step_index += 1
    _foot.volume_linear = .24 if running else .18
    _foot.pitch_scale = randf_range(.94,1.06) * (1.07 if running else 1.0)
    _foot.play()

func settings_path() -> String:
    return settings_file

func _voice(clip: AudioStream, loop: bool) -> AudioStreamPlayer:
    var player := AudioStreamPlayer.new()
    player.stream = clip
    player.bus = _bus
    player.volume_linear = 0.0
    add_child(player)
    if loop: player.play()
    return player

func _process(delta: float) -> void:
    if _world == null or not _world.get("network_built"): return
    if _save_in > 0.0:
        _save_in -= delta
        if _save_in <= 0.0: _save()
    var street: bool = _world.get("street_active")
    var passenger = _world.get("passenger")
    var aboard: bool = passenger.is_aboard()
    _poll -= delta
    if _poll <= 0.0:
        _sample(aboard,street)
        _poll = 0.16
    var blend := 1.0-exp(-8.0*delta)
    _station.volume_linear = lerpf(_station.volume_linear,0.07 if not street and not aboard else 0.0,blend)
    _street.volume_linear = lerpf(_street.volume_linear,0.10 if street else 0.0,blend)
    _fan.volume_linear = lerpf(_fan.volume_linear,_near*(0.14 if aboard else 0.07),blend)
    _roll.volume_linear = lerpf(_roll.volume_linear,_near*sqrt(_speed_ratio)*0.28,blend)
    _roll.pitch_scale = lerpf(_roll.pitch_scale,0.61+_speed_ratio*0.49,blend)

func _sample(aboard: bool, street: bool) -> void:
    var body: CharacterBody3D = _world.get("body")
    var service = _world.get("traffic")
    var row: Dictionary
    _near = 0.0
    if aboard:
        var passenger = _world.get("passenger")
        row = service.ride_row(passenger.train_id)
        if not row.is_empty(): _near = 1.0
    elif not street and not _world.call("fullscreen_passage"):
        var index: int = _world.get("current_index")
        var stops: Array = _world.get("stops")
        if index >= 0 and index < stops.size():
            var best := 45.0
            for candidate: Dictionary in service.sample_near(body.global_position,165.0,4.0,stops[index].routes):
                var local: Vector3 = candidate.consist_center
                var along: Vector3 = candidate.forward
                var half := 7.8232*float(candidate.cars)
                var closest := local+along*clampf((body.global_position-local).dot(along),-half,half)
                var distance := body.global_position.distance_to(closest)
                if distance < best:
                    best = distance
                    row = candidate
            _near = 1.0-smoothstep(3.0,45.0,best)
    var id := String(row.get("id",""))
    var here: Vector3 = row.get("position",Vector3.ZERO)
    var movement := here.distance_to(_position)
    _speed_ratio = clampf(float(row.get("speed",0.0))/22.0,0.0,1.0)
    var open := bool(row.get("dwell",false)) and float(row.get("departs_in",0.0)) > 1.0
    if id == _train_id and not id.is_empty() and open != _doors and movement < 1.5 and _near > 0.05:
        _door.stream = OPEN if open else CLOSE
        _door.volume_linear = _near*0.37
        _door.play()
    _position = here
    _train_id = id
    _doors = open

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.physical_keycode == KEY_M and event.shift_pressed and event.pressed and not event.echo:
        _toggle_mute()

func _set_volume(value: int) -> void:
    _muted = value <= 0
    if value > 0: _volume = clampi(value,1,100)
    _apply()
    _save_in = 0.22

func _toggle_mute() -> void:
    _muted = not _muted
    _apply()
    _save_in = 0.22

func _apply() -> void:
    var index := AudioServer.get_bus_index(_bus)
    if index < 0: return
    AudioServer.set_bus_volume_db(index,linear_to_db(pow(_volume/100.0,1.6)))
    AudioServer.set_bus_mute(index,_muted)
    if is_instance_valid(_control): _control.call("display",_volume,_muted)

func _save() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("sound","volume",_volume)
    cfg.set_value("sound","muted",_muted)
    if cfg.save(settings_path()) != OK: push_warning("Could not save City Below audio settings")

func _exit_tree() -> void:
    if _save_in > 0.0: _save()
    var index := AudioServer.get_bus_index(_bus)
    if index > 0: AudioServer.remove_bus(index)
