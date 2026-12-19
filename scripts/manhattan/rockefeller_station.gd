extends RefCounted

# NYC Greater East Midtown FEIS ch.12, fig.12-25. Local +Z points uptown.
const STAIRS := [-83.,-59.,-35.,-11.,13.,37.,61.]
const HIGH := 4.77
const EDGE := 9.35
const BERTH := 6.89
const LIFT_Z := 37.
const NORTH := ["row-m6ka-jsa3.5wdh","row-4vn6-s7jb~9ynf","row-jvj7_twtc-sxh4","row-5fgw-xz35~jsnw","row-63qx~4pxp_z7dn"]

static func door(frame: Transform3D,entry: Dictionary) -> Dictionary:
    var p := frame.affine_inverse()*Vector3(entry.point)
    var side := signf(p.x)
    var lift: bool = entry.kind=="Elevator"
    var heading := Vector3.RIGHT*side if lift else Vector3.FORWARD if entry.id in NORTH else Vector3.BACK
    var z := p.z-heading.z*15.
    return {"at":Vector3(side*EDGE,HIGH,z),"out":Vector3.RIGHT*side,"street":heading,
        "title":"47 St" if p.z< -40 else "48 St" if p.z<30 else "49 St" if p.z<125 else "50 St"}

static func ceiling(k,kind: String,at: Vector3,size: Vector3,tint: Color) -> void:
    for side: float in [-1,1]:
        var left := at.z-size.z*.5
        var last := at.z+size.z*.5
        for z: float in STAIRS:
            if z+10.5<=left or z+.95>=last: continue
            var end := minf(last,z+10.5)
            var half := Vector3(size.x*.5,size.y,end-left)
            var extra := 1.94 if z==LIFT_Z else 0.
            k._shaft_slab(kind,Vector3(side*size.x*.25,at.y,(left+end)*.5),half,tint,false,
                Rect2(side*(BERTH-extra*.5)-1.-extra*.5,z+.95,2.+extra,9.55))
            left=end
        if last>left+.001:
            k._box(kind,Vector3(side*size.x*.25,at.y,(left+last)*.5),Vector3(size.x*.5,size.y,last-left),tint)

static func build(k,doors: Array) -> void:
    var stone := Color("#a49f91")
    var steel := Color("#394e53")
    var tile := Color("#e0dcd1")
    var amber := Color("#cb6529")
    var y := HIGH
    var first := -120.
    var last := 175.
    k._box("structure",Vector3(0,y+3.,27.5),Vector3(19.,.22,295.),stone)
    for z in [first,last]:
        k._box("tile",Vector3(0,y+1.45,z),Vector3(18.8,2.9,.15),tile,true)
    for side: float in [-1,1]:
        var x := side*BERTH
        var cursor := first
        for z: float in STAIRS:
            var start := z+1.21
            var end := start+9.
            slab(k,0.,side*EDGE,cursor,start)
            slab(k,0.,x-side*.78,start,end)
            slab(k,x+side*.78,side*EDGE,start,end)
            k._mezzanine_stair(Vector3(x,k.PLATFORM_Y,end),Vector3(x,y,start),1.56)
            for hand: float in [-1,1]:
                k._box("metal",Vector3(x+hand*.84,y+.52,start+4.5),Vector3(.1,1.04,9.),steel,true)
            k._box("metal",Vector3(x,y+.52,end),Vector3(1.76,1.04,.1),steel,true)
            var title := "47 St" if z< -40 else "48 St" if z<12 else "49 St / 50 St"
            k._times_stair_board(Vector3(x,3.38,end+.18),"Exit   "+title,[])
            var board := Vector3(x,y+2.32,start)
            k._place_board(board,Basis.IDENTITY,Vector2(2.84,.7),false)
            k._board_face(board,Basis(Vector3.UP,PI),"Uptown" if side<0 else "Downtown",["B","D","F","M"],Vector2(2.84,.7),true)
            cursor=end
        slab(k,0.,side*EDGE,cursor,last)
        k._times_cab(x-side*1.94,LIFT_Z,y)
        var openings := doors.filter(func(d): return d.at.x*side>0)
        openings.sort_custom(func(a,b): return a.at.z<b.at.z)
        cursor=first
        for d in openings:
            var z: float=d.at.z
            wall(k,side,cursor,z-1.46,tile,amber)
            cursor=z+1.46
            k._sign(Vector3(side*(EDGE-.12),y+2.48,z),-int(side),"Exit   "+d.title,[],false)
        wall(k,side,cursor,last,tile,amber)
        for z in range(-116,175,8):
            k._box("diffuser",Vector3(side*3.1,y+2.8,z),Vector3(.26,.08,4.6),Color("#fff6e2"))
            k._fixture_points.append(Vector3(side*3.1,y+2.5,z))
            k._box("metal_column",Vector3(side*2.15,y+1.44,z),Vector3(.27,2.88,.32),steel,true)
    for z in [-92.,-19.,29.,78.]:
        # Four fare-control groups. Leave a continuous central aisle.
        var flank := -1. if z in [-92.,29.] else 1.
        for n in range(-2,3):
            var pos := Vector3(flank*4.12,y,z+n*1.12)
            k._box("metal",pos+Vector3.UP*.47,Vector3(1.13,.94,.25),Color("#8e999c"),true)
            k._box("wayfinding",pos+Vector3.UP*.97,Vector3(1.16,.065,.27),Color("#202729"))
            k._box("diffuser",pos+Vector3(flank*.37,1.01,0),Vector3(.14,.02,.17),Color("#57ddba"))
            if n<2:
                k._box("metal",pos+Vector3(0,.76,.35),Vector3(.045,.045,.51),Color("#b2babc"))
        for post in [-1.,1.]:
            k._box("metal",Vector3(flank*4.12,y+1.4,z+post*2.7),Vector3(.11,2.8,.11),steel,true)
        k._sign(Vector3(flank*4.12,y+2.26,z),int(flank),"Subway",["B","D","F","M"],false)
        var board := Vector3(0,y+2.35,z)
        k._place_board(board,Basis.IDENTITY,Vector2(3.92,.49),false)
        for yaw: float in [0.,PI]:
            k._board_face(board,Basis(Vector3.UP,yaw),"↑ 47 St / 48 St" if yaw==0 else "↑ 49 St / 50 St",[],Vector2(3.92,.49),true)

static func slab(k,a: float,b: float,start: float,end: float) -> void:
    k._box("floor",Vector3((a+b)*.5,HIGH-.09,(start+end)*.5),Vector3(absf(b-a),.18,end-start),Color("#969388"),true)

static func wall(k,side: float,a: float,b: float,tile: Color,amber: Color) -> void:
    if b<=a: return
    k._box("tile",Vector3(side*(EDGE+.06),HIGH+1.45,(a+b)*.5),Vector3(.12,2.9,b-a),tile,true)
    k._box("metal",Vector3(side*(EDGE-.01),HIGH+1.92,(a+b)*.5),Vector3(.03,.24,b-a),amber)
