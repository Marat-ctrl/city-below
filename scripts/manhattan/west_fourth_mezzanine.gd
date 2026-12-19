extends RefCounted

const UPPER := "A32"
const LOWER := "D20"
const LEVEL_SOURCE := "https://www.mta.info/document/88326#page=3"
const ESCALATOR_SOURCE := "https://www.mta.info/document/87246#page=2"
const RISE_M := 7.417
const UPPER_BRANCH_X := 11.4
const UPPER_BRANCH_Z := -19.21
const LOWER_HALL_Z := 34.0
const LOWER_HALL_Y := 4.32
const LOWER_STAIR_X := 5.28
const LOWER_STAIR_RUN := 9.0
const HALF_HALL := 1.21
const HALF_STAIR := .78
const MOUTH_X := 14.38
const LAMP := Color("#fff1d2")


static func supports(id: String) -> bool:
    return id in [UPPER,LOWER]


static func transfer_mouth(upper: bool, upper_hall_y: float) -> Vector3:
    return Vector3(UPPER_BRANCH_X,upper_hall_y,UPPER_BRANCH_Z) if upper else Vector3(-MOUTH_X,LOWER_HALL_Y,LOWER_HALL_Z)


static func outward(upper: bool) -> Vector3:
    return Vector3.FORWARD if upper else Vector3.LEFT


static func stair_clear(z: float) -> bool:
    return z>LOWER_HALL_Z+HALF_HALL-.38 and z<LOWER_HALL_Z+HALF_HALL+LOWER_STAIR_RUN+.62


static func upper_wall(kit: Node3D, y: float, z: float, left: float, right: float) -> void:
    for span: Vector2 in [Vector2(left,minf(right,UPPER_BRANCH_X-1.18)),
            Vector2(maxf(left,UPPER_BRANCH_X+1.18),right)]:
        if span.y<=span.x: continue
        kit._box("tile",Vector3((span.x+span.y)*.5,y+1.16,z),Vector3(span.y-span.x,2.32,.1),kit._finish,true)


static func lower_ceiling(kit: Node3D, kind: String, at: Vector3, size: Vector3, tint: Color) -> void:
    var first := LOWER_HALL_Z+HALF_HALL-.15
    var run := LOWER_STAIR_RUN+.35
    for side: float in [-1,1]:
        var cross := side*LOWER_STAIR_X
        var piece := at+Vector3.RIGHT*side*size.x*.25
        var aperture := Rect2(cross-HALF_STAIR-.12,first,2.0*HALF_STAIR+.24,run)
        kit._shaft_slab(kind,piece,Vector3(size.x*.5,size.y,size.z),tint,false,aperture)


static func build_lower(kit: Node3D, platform_y: float) -> void:
    var start := -MOUTH_X
    var end := LOWER_STAIR_X+HALF_STAIR
    var span := end-start
    var mid := (end+start)*.5
    var y := LOWER_HALL_Y
    var z := LOWER_HALL_Z
    var ceiling := y+2.42
    kit._box("floor",Vector3(mid,y-.093,z),Vector3(span,.186,2.0*HALF_HALL),kit._stone,true)
    kit._box("structure",Vector3(mid,ceiling+.091,z),Vector3(span+.064,.182,2.0*HALF_HALL+.20),kit._stone,true)
    kit._box("tile",Vector3(mid,(y+ceiling)*.5,z-HALF_HALL-.05),Vector3(span,ceiling-y,.10),kit._finish,true)
    kit._box("tile",Vector3(end+.05,(y+ceiling)*.5,z),Vector3(.10,ceiling-y,2.0*HALF_HALL+.20),kit._finish,true)
    var cursor := start
    for x: float in [-LOWER_STAIR_X,LOWER_STAIR_X]:
        var flight_open := x-HALF_STAIR
        kit._box("tile",Vector3((flight_open+cursor)*.5,(y+ceiling)*.5,z+HALF_HALL+.05),
            Vector3(flight_open-cursor,ceiling-y,.10),kit._finish,true)
        cursor = x+HALF_STAIR
        var top := Vector3(x,y,z+HALF_HALL)
        var foot := Vector3(x,platform_y,z+HALF_HALL+LOWER_STAIR_RUN)
        kit._mezzanine_stair(foot,top,HALF_STAIR*2.0)
        _flight_finish(kit,top,foot)
        var plaque := Vector3(x,platform_y+2.29,foot.z+.46)
        var label := "Transfer"
        var board: Vector2 = kit._board_size(label,3,1.81,true)
        kit._place_board(plaque,Basis.IDENTITY,board,false)
        kit._board_face(plaque,Basis.IDENTITY,label,["A","C","E"],board,true)
    for x: float in [-12.66,-8.93,-4.90,-.92,2.95,5.04]:
        kit._box("diffuser",Vector3(x,ceiling-.032,z),Vector3(.94,.044,.23),LAMP)
        kit._fixture_points.append(Vector3(x,ceiling-.15,z))
    kit._sign(Vector3(-7.62,y+2.13,z),1,"Upper level / Exit",["A","C","E"],false)


static func _flight_finish(kit: Node3D, top: Vector3, foot: Vector3) -> void:
    var angle := atan2(top.y-foot.y,foot.z-top.z)
    var slope := Basis(Vector3.RIGHT,angle)
    var distance := foot.distance_to(top)
    var middle := (top+foot)*.5
    for side: float in [-1,1]:
        var x := side*(HALF_STAIR+.085)
        var lining := middle+Vector3(x,1.18,0)
        kit._instance("tile",lining,slope.scaled_local(Vector3(.092,2.23,distance)),kit._finish)
        kit._instance("metal",lining+Vector3(-side*.039,.029,0),
            slope.scaled_local(Vector3(.042,.083,distance)),kit._tint)
        for t: float in [.19,.49,.79]:
            var lamp := top.lerp(foot,t)+Vector3(x-side*.23,2.06,0)
            kit._box("diffuser",lamp,Vector3(.079,.081,.62),LAMP)
            kit._fixture_points.append(lamp+Vector3(-side*.16,-.17,0))
    kit._instance("structure",middle+Vector3.UP*2.36,
        slope.scaled_local(Vector3(2.0*HALF_STAIR+.25,.13,distance)),kit._stone)


static func walk_points(upper: bool, side: int, platform_y: float, upper_hall_y: float, upper_hall_z: float, run: float) -> PackedVector3Array:
    var x := LOWER_STAIR_X*(-1.0 if side<0 else 1.0)
    var z := upper_hall_z if upper else LOWER_HALL_Z
    var y := upper_hall_y if upper else LOWER_HALL_Y
    var end := HALF_HALL+(run if upper else LOWER_STAIR_RUN)
    var walk := PackedVector3Array([Vector3(x,platform_y,z+end+.58),Vector3(x,platform_y,z+end),
        Vector3(x,y,z+HALF_HALL-.09),Vector3(x,y,z)])
    if upper: walk.append(Vector3(UPPER_BRANCH_X,y,z))
    walk.append(transfer_mouth(upper,upper_hall_y))
    return walk


static func track_wall(kit: Node3D, side: int, outer: float, length: float) -> void:
    var face := Basis(Vector3.UP,-side*PI*.5)
    var x := outer-side*.095
    kit._box("structure",Vector3(x,.41,0),Vector3(.026,.99,length-.04),Color("#343832"))
    kit._box("varick_glaze",Vector3(x,3.368,0),Vector3(.026,.34,length-.04),Color("#345148"))
    for dy: float in [-.191,.191]:
        kit._box("varick_glaze",Vector3(x-side*.007,3.368+dy,0),
            Vector3(.031,.044,length-.04),Color("#20332c"))
    var pitch := 8.53
    for i in range(-floori(length/(pitch*2.0)),floori(length/(pitch*2.0))+1):
        var z := float(i)*pitch+1.63
        if absf(z)>length*.5-.79: continue
        kit._detail_box("varick_glaze",Vector3(x-side*.016,2.978,z),Vector3(.024,.159,.918),Color("#1c2221"))
        var tablet: Label3D = kit._label(Vector3(x-side*.032,2.976,z),face,"WEST 4",.0037,Color("#eee9de"),42,"WestFourthTile")
        tablet.outline_size = 0
        tablet.visibility_range_end = 42.0
