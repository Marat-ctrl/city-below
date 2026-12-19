extends "res://scripts/manhattan/transfer_kit.gd"
## Stairs can rise more steeply than the default walking ramp. Preserve the
## full turn and self-intersection checks in the shared passage planner.
var steps := false
var enclosed_parts: Array[Node3D] = []


func set_enclosed_visible(enabled: bool) -> void:
    for part: Node3D in enclosed_parts:
        part.visible = enabled
        part.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


func _capture_enclosed() -> void:
    for part in get_children():
        if part is Node3D: enclosed_parts.append(part)

func _usable_route_length(path: PackedVector3Array) -> float:
    var length := super._usable_route_length(path)
    return length * (MAX_FLIGHT_GRADE / GRADE) if steps else length


func build_straight_stair(station: Vector3, street: Vector3, street_out: Vector3,
        keepouts: Array, rail_blocked: Callable) -> float:
    _world_origin = global_position
    var base := station-_world_origin
    var threshold := street-_world_origin
    var run := (threshold-base).dot(street_out)
    var rise := threshold.y-base.y
    var sill := threshold-street_out*.85
    var first_step := sill-street_out*(rise/.465)
    first_step.y = base.y
    if rise < .5 or (first_step-base).dot(street_out)<.30 \
            or (_flat_heading(base,threshold)-street_out).length()>.001:
        return 0.0
    var checked_bounds: Array[Dictionary] = []
    for keepout: Dictionary in keepouts:
        var volume := keepout.duplicate()
        var frame: Transform3D = volume.frame
        volume["inverse"] = frame.affine_inverse()
        checked_bounds.append(volume)
    for span: Array in [[base,first_step],[first_step,sill],[sill,threshold]]:
        if not _street_flight_clear(span[0],span[1],checked_bounds,rail_blocked):
            return 0.0
        _street_flight(span[0],span[1],threshold.y,"stairs")
    _points = PackedVector3Array([station,first_step+_world_origin,sill+_world_origin,street])
    _finish_meshes()
    return run

# A single bank per streamed street route. Broadway Plaza's two approaches
# share the ten-turnstile layout. Other banks are representative.
var fare_bank := 0

func _segment(a: Vector3,b: Vector3,flight: String="") -> void:
    if fare_bank==0 or not a.is_equal_approx(_deck_origin) or absf(a.y-b.y)>.03:
        super._segment(a,b,flight)
        return
    var d := _flat_heading(a,b)
    var x := Vector3.UP.cross(d)
    var up := Vector3.UP
    var mid := a.lerp(b,.5)
    var width := 9.35 if fare_bank==10 else 3.42
    var w := width*x
    var roof := up*HEIGHT
    _deck_polygon("floor",[a-w,a+w,b+w,b-w],up,true)
    _deck_polygon("soffit",[a-w+roof,b-w+roof,b+w+roof,a+w+roof],-up,true)
    for sign_x: float in [-1,1]:
        var side := x*sign_x
        _wall(a+w*sign_x,b+w*sign_x,-side,0.)
        _wall(a+side*HALF_WIDTH,a+side*width,d,0.)
        _wall(b+side*width,b+side*HALF_WIDTH,-d,0.)
        for k in ceili(width/3.):
            _box("lamp",mid+side*(1.9+k*2.9)+up*2.68,Vector3(2.1,.08,.2),d)
    # Centre aisle stays open in either direction. Metal cases have solid sides.
    for i in range(-fare_bank/2,ceili(fare_bank*.5)+1):
        var pos := mid+x*(i*1.04+(.52 if fare_bank==10 else -.52))
        _box("steel",pos+up*.48,Vector3(.23,.96,1.08),d)
        _box("portal",pos+up*.975,Vector3(.25,.055,1.1),d)
        _box("route:28d7ac",pos+up*1.015+d*.35,Vector3(.154,.036,.19),d)
        for hand: float in [-1.,1.]:
            var edge := pos+x*.115*hand
            _deck_polygon("steel",[edge-d*.54,edge+d*.54,edge+d*.54+up*.94,edge-d*.54+up*.94],x*hand,true)
        if i==ceili(fare_bank*.5): continue
        var hub := pos+x*.145+up*.72
        for angle: float in [0.,2.0944,4.1888]:
            _beam("steel",hub,hub+x*.36+(d*cos(angle)+up*sin(angle))*.31,.039,.039)
    for hand: float in [-1.,1.]:
        var gate := mid+x*hand*(6.47 if fare_bank==10 else 2.34)
        for i in range(-5,6):
            _box("steel",gate+x*i*.119+up*.99,Vector3(.035,1.98,.042),d)
        for y: float in [.09,.97,1.95]:
            _box("steel",gate+up*y,Vector3(1.27,.064,.08),d)
        _box("route:b6372c",gate+up*1.43,Vector3(1.24,.31,.06),d)
        _text("GateSign","Emergency Exit",gate+up*1.43-d*.04,Basis.looking_at(d,up),.109,1.17)
        if fare_bank==10:
            for j in 5:
                var panel := mid+x*hand*(7.37+j*.435)
                _box("myrtle_window",panel+up*1.04,Vector3(.418,2.08,.04),d)
                _box("steel",panel+x*.21+up*1.04,Vector3(.023,2.08,.07),d)
    set_meta("turnstiles",fare_bank)

func rock_walk(start: Vector3,out: Vector3,street: Vector3,heading: Vector3,lift: bool) -> float:
    _world_origin=street
    var a := start-street
    _deck_origin=a
    _deck_heading=out
    var sill := -heading*.85
    if lift:
        var foot := -heading*3.45+Vector3.UP*a.y
        _segment(a,foot)
        _flight_lamps(a,foot)
        _points=PackedVector3Array([start,street+foot,street+sill,street])
    else:
        var turn := -heading*15.+Vector3.UP*a.y
        var low := turn+heading*HALF_WIDTH
        var throat := low.lerp(sill,1.-3.05/absf(a.y))
        _segment(a,turn-out*HALF_WIDTH)
        _flight_lamps(a,turn-out*HALF_WIDTH)
        _corner(a,turn,sill,false)
        _segment(low,throat,"stairs")
        _flight_lamps(low,throat)
        _street_flight(throat,sill,0.,"stairs")
        _points=PackedVector3Array([start,street+turn,street+low,street+throat,street+sill,street])
    _street_flight(sill,Vector3.ZERO,0.,"")
    _finish_meshes()
    return 3.45 if lift else 3.05*12.69/absf(a.y)+.85
