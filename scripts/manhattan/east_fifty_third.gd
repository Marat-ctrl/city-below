extends RefCounted

const LOCAL := "630"
const IND := "F11"
const SOURCE := "https://www.bers.nyc.gov/assets/planning/download/pdf/plans-studies/greater-east-midtown/presentation-community-board-0217.pdf#page=48"
const RISE_M := 56.0*.3048
const LOCAL_HALL_Z := 48.0
const LOCAL_MOUTH_X := -14.38
const LOCAL_STAIR_X := 5.28
const IND_START_Z := 60.0
const IND_HALL_Z := 107.25
const IND_MOUTH_Z := 116.0
const EXIT_X := 14.38
const EXIT_Z := -18.0
const SIDE_STAIR := "row-suzn-59px-bu3e"
const SIDE_STAIR_RUN := 11.9
const HALL_X := 3.64
const HALF_WIDTH := 1.21
const FLIGHT_HALF := .97
const HEADROOM := 2.45
const WALL_TINT := Color("#d0cbbe")
const STEEL := Color("#767a75")
const TRIM := Color("#4b554b")
const LAMP := Color("#fff3d4")


static func supports(id: String) -> bool:
    return id in [LOCAL,IND]


static func transfer_mouth(irt: bool, underpass_y: float, platform_y: float) -> Vector3:
    return Vector3(LOCAL_MOUTH_X,underpass_y,LOCAL_HALL_Z) if irt else Vector3(0,platform_y+RISE_M,IND_MOUTH_Z)


static func street_mouth(platform_y: float) -> Vector3:
    return Vector3(EXIT_X,platform_y+RISE_M,EXIT_Z)


static func outward(irt: bool) -> Vector3:
    return Vector3.LEFT if irt else Vector3.BACK


static func ceiling(kit: Node3D, kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    var aperture := Rect2(-FLIGHT_HALF-.12,IND_START_Z-.14,FLIGHT_HALF*2.0+.24,IND_HALL_Z-IND_START_Z+.30)
    kit._shaft_slab(kind,at,size,tint,false,aperture)


static func build_ind(kit: Node3D, platform_y: float, side_exit: Dictionary = {}) -> void:
    var y := platform_y+RISE_M
    var top := Vector3(0,y,IND_HALL_Z)
    var foot := Vector3(0,platform_y,IND_START_Z)
    kit._mezzanine_stair(foot,top,2.0*FLIGHT_HALF)
    _flight_finish(kit,foot,top)
    var left := HALL_X-HALF_WIDTH
    var right := HALL_X+HALF_WIDTH
    var edge := EXIT_Z+HALF_WIDTH
    var near := EXIT_Z-HALF_WIDTH
    _room(kit,Vector2(left,right),Vector2(near,IND_HALL_Z),y)
    _room(kit,Vector2(-HALF_WIDTH,right),Vector2(IND_HALL_Z,IND_MOUTH_Z),y)
    _room(kit,Vector2(right,EXIT_X),Vector2(near,edge),y)
    if side_exit.is_empty():
        _wall(kit,Vector2(left,near),Vector2(left,IND_HALL_Z),y)
    else:
        var mouth: Vector3 = side_exit.mouth
        var low := mouth.z-1.56
        var high := mouth.z+1.56
        _wall(kit,Vector2(left,near),Vector2(left,low),y)
        _wall(kit,Vector2(left,high),Vector2(left,IND_HALL_Z),y)
        _room(kit,Vector2(mouth.x-.60,left),Vector2(low,high),y)
        _wall(kit,Vector2(mouth.x-.56,low),Vector2(left,low),y)
        _wall(kit,Vector2(mouth.x-.56,high),Vector2(left,high),y)
        _wayfinding(kit,Vector3(HALL_X,y+2.21,mouth.z+1.65),"3 Av / Exit",[],false)
    _wall(kit,Vector2(right,edge),Vector2(right,IND_MOUTH_Z),y)
    _wall(kit,Vector2(-HALF_WIDTH,IND_HALL_Z),Vector2(-HALF_WIDTH,IND_MOUTH_Z),y)
    _wall(kit,Vector2(-HALF_WIDTH,IND_HALL_Z),Vector2(-FLIGHT_HALF,IND_HALL_Z),y)
    _wall(kit,Vector2(FLIGHT_HALF,IND_HALL_Z),Vector2(left,IND_HALL_Z),y)
    _wall(kit,Vector2(HALF_WIDTH,IND_MOUTH_Z),Vector2(right,IND_MOUTH_Z),y)
    _wall(kit,Vector2(left,near),Vector2(EXIT_X,near),y)
    _wall(kit,Vector2(right,edge),Vector2(EXIT_X,edge),y)
    for z: float in [42.0,66.0,91.0,113.1]:
        _wayfinding(kit,Vector3(HALL_X,y+2.21,z),"51 St",["6"],true)
    _wayfinding(kit,Vector3(HALL_X,y+2.21,16.0),"3 Av / Exit",[],false)
    _wayfinding(kit,Vector3(0,platform_y+2.25,IND_START_Z-.49),"Transfer / Exit",["6"],true)
    _wayfinding(kit,Vector3(0,y+2.21,IND_HALL_Z+.57),"Platforms",["E","F"],false)


static func _room(kit: Node3D, lateral: Vector2, axis: Vector2, y: float) -> void:
    var x := (lateral.x+lateral.y)*.5
    var z := (axis.x+axis.y)*.5
    var width := lateral.y-lateral.x
    var length := axis.y-axis.x
    kit._box("floor",Vector3(x,y-.092,z),Vector3(width,.184,length),kit._stone)
    kit._solid(Vector3(x,y-.094,z),Vector3(width+.022,.188,length+.022))
    kit._box("structure",Vector3(x,y+HEADROOM+.072,z),Vector3(width+.098,.144,length+.034),WALL_TINT,true)
    var cross := width>length
    var fixtures := maxi(1,ceili(maxf(width,length)/4.3))
    for segment in fixtures:
        var t := (float(segment)+.5)/fixtures
        var lamp := Vector3(lerpf(lateral.x,lateral.y,t) if cross else x,
            y+HEADROOM-.032,z if cross else lerpf(axis.x,axis.y,t))
        var size := Vector3(1.38,.038,.183) if cross else Vector3(.183,.038,1.38)
        kit._box("metal",lamp+Vector3.UP*.021,size+Vector3(.034,.034,.034),STEEL)
        kit._box("diffuser",lamp,size,LAMP)
        kit._fixture_points.append(lamp-Vector3.UP*.17)


static func _wall(kit: Node3D, start: Vector2, end: Vector2, y: float) -> void:
    var direction := (end-start).normalized()
    var length := start.distance_to(end)
    var center := (start+end)*.5
    var along := Basis(Vector3.UP,atan2(direction.x,direction.y))
    var at := Vector3(center.x,y,center.y)
    kit._instance("tile",at+Vector3.UP*HEADROOM*.5,along.scaled_local(Vector3(.099,HEADROOM,length+.028)),WALL_TINT)
    kit._solid(at+Vector3.UP*HEADROOM*.5,
        Vector3(.099,HEADROOM,length+.028) if absf(direction.y)>.5 else Vector3(length+.028,HEADROOM,.099))
    kit._instance("metal",at+Vector3.UP*.13,along.scaled_local(Vector3(.117,.256,length)),TRIM)


static func _flight_finish(kit: Node3D, foot: Vector3, top: Vector3) -> void:
    var delta := top-foot
    var angle := -atan2(delta.y,delta.z)
    var slope := Basis(Vector3.RIGHT,angle)
    var middle := (top+foot)*.5
    for side: float in [-1,1]:
        var x := side*(FLIGHT_HALF+.067)
        kit._instance("tile",middle+Vector3(x,1.19,0),
            slope.scaled_local(Vector3(.086,2.33,delta.length())),WALL_TINT)
        kit._instance("metal",middle+Vector3(x-side*.049,1.03,0),
            slope.scaled_local(Vector3(.079,.070,delta.length())),STEEL)
    kit._instance("structure",middle+Vector3.UP*2.40,
        slope.scaled_local(Vector3(2.0*FLIGHT_HALF+.21,.13,delta.length())),WALL_TINT)
    for fixture in 12:
        var t := (float(fixture)+.5)/12.0
        var at := foot.lerp(top,t)+Vector3.UP*2.31
        kit._instance("diffuser",at,slope.scaled_local(Vector3(.21,.045,1.22)),LAMP)
        kit._fixture_points.append(at-Vector3.UP*.18)


static func _wayfinding(kit: Node3D, at: Vector3, title: String, codes: Array[String], south_side: bool) -> void:
    var face := Basis(Vector3.UP,PI if south_side else 0.0)
    var board: Vector2 = kit._board_size(title,codes.size(),2.13,true)
    board.y = minf(board.y,.43)
    kit._place_board(at,face,board,false)
    kit._board_face(at,face,title,codes,board,true)


static func walk_points(irt: bool, side: int, platform_y: float, underpass_y: float,
        local_half: float, local_run: float) -> PackedVector3Array:
    var mouth := transfer_mouth(irt,underpass_y,platform_y)
    if irt:
        var x := LOCAL_STAIR_X*(-1.0 if side<0 else 1.0)
        var foot := LOCAL_HALL_Z+local_half+local_run
        return PackedVector3Array([Vector3(x,platform_y,foot+.55),Vector3(x,platform_y,foot),
            Vector3(x,underpass_y,LOCAL_HALL_Z+local_half-.08),Vector3(x,underpass_y,LOCAL_HALL_Z),mouth])
    return PackedVector3Array([Vector3(0,platform_y,IND_START_Z-.78),Vector3(0,platform_y,IND_START_Z),
        Vector3(0,platform_y+RISE_M,IND_HALL_Z+.15),mouth])


static func side_entrance(frame: Transform3D, coordinate: Vector3, outward_world: Vector3, platform_y: float) -> Dictionary:
    var direction := (frame.basis.inverse()*outward_world).normalized()
    var pin := frame.affine_inverse()*coordinate
    var mouth := Vector3(pin.x,platform_y+RISE_M,pin.z)-direction*SIDE_STAIR_RUN
    if mouth.x<.3 or mouth.x>HALL_X-HALF_WIDTH-.10 or mouth.z<25.0 or mouth.z>65.0:
        return {}
    return {"mouth":mouth,"out":direction}


static func street_keepouts(frame: Transform3D, platform_y: float, side_exit: Dictionary = {}) -> Array[Dictionary]:
    var y := platform_y+RISE_M
    var bounds: Array[Dictionary] = [
        _keepout(frame, Vector2(-HALF_WIDTH,HALL_X+HALF_WIDTH),
            Vector2(IND_HALL_Z,IND_MOUTH_Z), y-.16,y+HEADROOM+.17),
        _keepout(frame, Vector2(HALL_X+HALF_WIDTH,EXIT_X-2.65),
            Vector2(EXIT_Z-HALF_WIDTH,EXIT_Z+HALF_WIDTH), y-.16,y+HEADROOM+.17)
    ]
    var side_span := [Vector2(EXIT_Z-HALF_WIDTH,IND_HALL_Z)]
    if not side_exit.is_empty():
        var approach: Vector3 = side_exit.mouth
        side_span = [Vector2(EXIT_Z-HALF_WIDTH,approach.z-3.85),Vector2(approach.z+3.85,IND_HALL_Z)]
    for span: Vector2 in side_span:
        bounds.append(_keepout(frame,Vector2(HALL_X-HALF_WIDTH,HALL_X+HALF_WIDTH),span,y-.16,y+HEADROOM+.17))
    for section in 6:
        var a := float(section)/6.0
        var b := float(section+1)/6.0
        bounds.append(_keepout(frame,Vector2(-FLIGHT_HALF-.12,FLIGHT_HALF+.12),
            Vector2(lerpf(IND_START_Z,IND_HALL_Z,a),lerpf(IND_START_Z,IND_HALL_Z,b)),
            lerpf(platform_y,y,a)-.16,lerpf(platform_y,y,b)+HEADROOM+.16))
    return bounds


static func _keepout(frame: Transform3D, x: Vector2, z: Vector2, bottom: float, top: float) -> Dictionary:
    var center := Vector3((x.x+x.y)*.5,0,(z.x+z.y)*.5)
    return {"frame":Transform3D(frame.basis,frame*center),"half_width":(x.y-x.x)*.5+.10,
        "half_length":(z.y-z.x)*.5+.10,"bottom":bottom,"top":top}
