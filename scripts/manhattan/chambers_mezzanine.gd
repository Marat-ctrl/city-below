extends RefCounted

const FLOOR := 4.34
const CEILING := 6.60
const SIDE := 11.50
const NORTH := -8.1
const SOUTH := 12.75
const STAIR_TOP := 12.75
const STAIR_BOTTOM := 21.05
const STAIR_X := 5.14
const STAIR_HALF := .83
const WEST_STAIRS := ["row-35vg_zqky_6hfy","row-euar.p5kn.k2b2"]
const WEST_EDGE := -14.30
const WEST_LOBBY_SOUTH := 4.32
const WEST_LOBBY_NORTH := 1.19
const STEEL := Color("#303b37")
const FLOOR_TILE := Color("#a6a296")
const WALL_TILE := Color("#ccc7b8")


static func build(kit: Node3D, platform_y: float) -> void:
    var middle := (NORTH+SOUTH)*.5
    kit._box("floor",Vector3(0,FLOOR-.11,middle),
        Vector3(2.0*SIDE,.22,SOUTH-NORTH),FLOOR_TILE,true)
    kit._box("structure",Vector3(0,CEILING+.07,middle),
        Vector3(2.0*SIDE,.14,SOUTH-NORTH),STEEL,true)
    for side: float in [-1.0,1.0]:
        _stair(kit,side,platform_y)
        _wayfinding(kit,side)
        if side < 0:
            _wall_segment(kit,-SIDE,NORTH,WEST_LOBBY_NORTH)
            _wall_segment(kit,-SIDE,WEST_LOBBY_SOUTH,SOUTH)
        else:
            _wall_segment(kit,side*SIDE,NORTH,SOUTH)
        kit._box("diffuser",Vector3(side*5.0,CEILING-.032,middle),
            Vector3(.163,.055,7.3),Color("#fff5dc"))
        kit._fixture_points.append(Vector3(side*5.0,CEILING-.23,middle))
    _balustrade(kit,-SIDE,SIDE,NORTH)
    _balustrade(kit,-SIDE,-STAIR_X-STAIR_HALF,SOUTH)
    _balustrade(kit,-STAIR_X+STAIR_HALF,STAIR_X-STAIR_HALF,SOUTH)
    _balustrade(kit,STAIR_X+STAIR_HALF,SIDE,SOUTH)
    _west_lobby(kit)
    kit.set_meta("chambers_mezzanine_floor",FLOOR)
    kit.set_meta("chambers_platform_stairs",2)


static func street_landing(pin: Vector3, official: String) -> Vector3:
    if official == WEST_STAIRS[0]: return Vector3(WEST_EDGE,FLOOR,pin.z)
    return Vector3(pin.x,FLOOR,WEST_LOBBY_SOUTH)


static func street_direction(official: String) -> Vector3:
    return Vector3.LEFT if official == WEST_STAIRS[0] else Vector3.BACK


static func _west_lobby(kit: Node3D) -> void:
    var x := (WEST_EDGE-SIDE)*.5
    var z := (WEST_LOBBY_NORTH+WEST_LOBBY_SOUTH)*.5
    var width := -SIDE-WEST_EDGE
    var length := WEST_LOBBY_SOUTH-WEST_LOBBY_NORTH
    kit._box("floor",Vector3(x,FLOOR-.11,z),Vector3(width,.22,length),FLOOR_TILE,true)
    kit._box("structure",Vector3(x,CEILING+.07,z),Vector3(width,.14,length),STEEL,true)
    kit._box("tile",Vector3(x,(FLOOR+CEILING)*.5,WEST_LOBBY_NORTH),
        Vector3(width,CEILING-FLOOR,.12),WALL_TILE,true)
    kit._box("diffuser",Vector3(x,CEILING-.036,z),Vector3(1.69,.052,.206),Color("#fff5dc"))
    kit._fixture_points.append(Vector3(x,CEILING-.23,z))
    var face := Basis(Vector3.UP,PI*.5)
    var at := Vector3(-SIDE+.15,CEILING-.31,z)
    var board: Vector2 = kit._board_size("Exit  Chambers St",0,2.43,false)
    kit._place_board(at,face,board,false)
    kit._board_face(at,face,"Exit  Chambers St",[],board,false)


static func _wayfinding(kit: Node3D,side: float) -> void:
    var direction := "Downtown & Brooklyn" if side < 0 else "Uptown & The Bronx"
    var marker := Vector3(side*(STAIR_X+1.55),CEILING-.35,STAIR_TOP-.125)
    var face := Basis(Vector3.UP,PI)
    var board: Vector2 = kit._board_size(direction,3,2.28,false)
    kit._place_board(marker,face,board,false)
    kit._board_face(marker,face,direction,["1","2","3"],board,false)


static func _wall_segment(kit: Node3D,x: float, start: float, end: float) -> void:
    if end<=start: return
    kit._box("tile",Vector3(x,(FLOOR+CEILING)*.5,(start+end)*.5),
        Vector3(.12,CEILING-FLOOR,end-start),WALL_TILE,true)


static func _balustrade(kit: Node3D,left: float,right: float,z: float) -> void:
    var run := right-left
    if run<=.008: return
    var x := (left+right)*.5
    kit._box("metal",Vector3(x,FLOOR+1.08,z),Vector3(run,.064,.085),STEEL,true)
    kit._box("metal",Vector3(x,FLOOR+.17,z),Vector3(run,.045,.071),STEEL)
    for picket in range(ceili(run/.16)+1):
        var px := lerpf(left,right,float(picket)/ceili(run/.16))
        kit._box("metal",Vector3(px,FLOOR+.615,z),Vector3(.031,.92,.034),STEEL)


static func _stair(kit: Node3D, side: float, platform_y: float) -> void:
    var x := side*STAIR_X
    var run := STAIR_BOTTOM-STAIR_TOP
    var angle := atan2(FLOOR-platform_y,run)
    var rise := FLOOR-platform_y
    var treads := ceili(rise/.165)
    for i in treads:
        var t := (float(i)+.5)/treads
        var y := lerpf(FLOOR,platform_y,t)
        var z := lerpf(STAIR_TOP,STAIR_BOTTOM,t)
        kit._box("structure",Vector3(x,y-.085,z),
            Vector3(2.0*STAIR_HALF,.17,run/treads+.005),FLOOR_TILE)
        kit._box("metal",Vector3(x,y+.001,z+run/treads*.46),
            Vector3(2.0*STAIR_HALF-.07,.007,.032),Color("#e6c142"))
    var slope := Basis(Vector3.RIGHT,angle)
    kit._solid(Vector3(x,(FLOOR+platform_y)*.5,(STAIR_TOP+STAIR_BOTTOM)*.5)-slope.y*.08,
        Vector3(2.0*STAIR_HALF,.16,Vector2(run,rise).length()+.02))
    var ramp := kit._physics.get_child(-1) as CollisionShape3D
    ramp.basis = slope
    for hand: float in [-1,1]:
        var rail_at := Vector3(x+hand*STAIR_HALF,(FLOOR+platform_y)*.5+.94,
            (STAIR_TOP+STAIR_BOTTOM)*.5)
        var rail_size := Vector3(.062,.064,Vector2(run,rise).length())
        kit._instance("metal",rail_at,slope.scaled_local(rail_size),STEEL)
        kit._solid(rail_at,rail_size)
        var collider := kit._physics.get_child(-1) as CollisionShape3D
        collider.basis = slope
        for j in 5:
            var t := float(j)/4.0
            kit._box("metal",Vector3(x+hand*STAIR_HALF,lerpf(FLOOR,platform_y,t)+.47,
                lerpf(STAIR_TOP,STAIR_BOTTOM,t)),Vector3(.09,.94,.09),STEEL,true)
