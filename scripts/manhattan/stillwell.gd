extends RefCounted
## D43, local +X east, +Z toward Surf Avenue. Dimensions are game fits.
const AXIS := {"D":-19.5,"F":-6.5,"FX":-6.5,"Q":6.5,"N":19.5}
const CENTRES := [-19.5,-6.5,6.5,19.5]
const SERVICES := ["D","F","Q","N"]
const PAIRS := ["8   •   7","6   •   5","4   •   3","2   •   1"]
const EDGE := 3.17
const HALF_PAIR := 4.60
# Track 5 uses the public centre cross-section. Track 6 stays on the
# existing road because the independently modeled D road is too close.
const F_TRACKS := Vector2(-11.10,-1.70)
const F_COPING := Vector2(-9.46,-3.34)
const MOUTH := Vector3(29,-4.55,33)
const WHITE := Color("#d3dbda")
const NAVY := Color("#264464")
const STEEL := Color("#8799a6")

static func _culver(route: String) -> bool:
    return route in ["F","FX"]


static func rail_axis(route: String) -> float:
    return (F_TRACKS.x+F_TRACKS.y)*.5 if _culver(route) else float(AXIS[route])


static func rail_half_pair(route: String) -> float:
    return (F_TRACKS.y-F_TRACKS.x)*.5 if _culver(route) else HALF_PAIR


static func platform_span(route: String) -> Vector2:
    if _culver(route): return F_COPING
    var x := float(AXIS[route])
    return Vector2(x-EDGE,x+EDGE)


static func decks() -> Array:
    var spans := []
    for route: String in SERVICES: spans.append(platform_span(route))
    return spans

static func build(s: Node3D) -> void:
    var y: float = s.PLATFORM_Y
    s._track_floor(26.5,186.0,Color("#4c5051"))
    for i in 4:
        var x: float = CENTRES[i]
        var edges := platform_span(SERVICES[i])
        var centre := .5*(edges.x+edges.y)
        var span := edges.y-edges.x
        s._deck("structure",Vector3(centre,y-.77,0),Vector3(span,1.54,182),Color("#767f83"),true)
        s._deck("floor",Vector3(centre,y+.002,0),Vector3(span-.04,.012,181.98),Color("#a5a59f"))
        for side: float in [-1,1]:
            var edge := edges.x if side < 0 else edges.y
            s._box("tactile",Vector3(edge-side*.29,y+.015,0),Vector3(.56,.022,182),Color("#efc332"))
            s._box("metal",Vector3(edge-side*.025,y-.09,0),Vector3(.055,.175,182),STEEL)
            var end := side*90.8
            s._box("fence",Vector3(centre,y+.55,end),Vector3(span-.11,1.1,.08),NAVY,true)
            s._box("metal",Vector3(centre,y+1.12,end),Vector3(span-.04,.063,.08),STEEL)
            for k in range(-2,3):
                s._box("metal",Vector3(centre+k*1.48,y+.55,end),Vector3(.07,1.11,.07),NAVY)
            for j in 14:
                var z := -27.0+j*8.5
                s._box("metal",Vector3(x+side*1.75,4.18,z),Vector3(.15,.16,8.52),NAVY)
                s._box("diffuser",Vector3(x+side*1.75,4.08,z),Vector3(.19,.07,4.6),Color("#fff6e3"))
                s._fixture_points.append(Vector3(x+side*1.75,3.85,z))
        for z: float in [-70,-50,-31,-14,3,20,54,71,88]:
            var top := 4.55 if z < -31 else 8.44
            s._box("metal",Vector3(x,(y+top)*.5,z),Vector3(.22,top-y,.24),NAVY,true)
            s._box("metal",Vector3(x,y+.27,z),Vector3(.43,.54,.43),STEEL)
            s._box("structure",Vector3(x,4.32,z),Vector3(4.4,.15,.19),WHITE)
            for side: float in [-1,1]:
                beam(s,Vector3(x,3.3,z),Vector3(x+side*1.94,4.31,z),.095,WHITE)
                if z>=-31: beam(s,Vector3(x,6.15,z),Vector3(x+side*3.1,7.88,z),.125,WHITE)
                else: s._box("diffuser",Vector3(x+side*1.81,4.19,z),Vector3(.68,.12,.43),WHITE)
            if z in [-50.0,-14.0,20.0,54.0,88.0]:
                var title: String = "Coney Island" if z in [-14.0,54.0] else "Tracks  "+PAIRS[i]
                var board := Vector2(3.35,.72)
                var at := Vector3(x,3.78,z+1.25)
                for hand: float in [-1,1]:
                    s._box("metal",at+Vector3(hand*.78,.45,0),Vector3(.048,.45,.048),STEEL)
                    s._box("metal",at+Vector3(hand*.78,.54,-.625),Vector3(.06,.06,1.25),STEEL)
                s._place_board(at,Basis.IDENTITY,board,false)
                for angle: float in [0,PI]:
                    s._board_face(at,Basis(Vector3.UP,angle),title,[SERVICES[i]],board,true)
                s._platform_sign_count+=1
        for z: float in [-59,-22,12,63]:
            s._seat(x-.29,z,1)
            s._seat(x+.29,z,-1)
            s._litter(x,z+1.55)
        s._help_point(x,6.5,1)
        var notice := Vector3(x,y+1.6,-5.5)
        s._notice_supports(notice,Basis.IDENTITY)
        s._notice(notice,Basis.IDENTITY,"Stillwell Av","Exit • Surf Avenue")
        s._notice(notice+Vector3.FORWARD*.09,Basis(Vector3.UP,PI),"Manhattan","Via "+SERVICES[i]+" train")
        # Steel grab rails follow the stair pitch, leaving the full centre clear.
        var rise: float = y-MOUTH.y
        for hand: float in [-1,1]:
            var px: float = x+hand*(s.WELL_HALF-.09)
            var origin := Vector3(px,MOUTH.y+.9,MOUTH.z+s.HALL_HALF)
            var rail := Basis(Vector3.RIGHT,-atan2(rise,s.RUN))
            s._instance("metal",origin+Vector3(0,rise*.5,s.RUN*.5),
                rail.scaled_local(Vector3(.055,.055,Vector2(rise,s.RUN).length())),STEEL)
            for k in 6:
                var pos := origin+Vector3(0,rise,s.RUN)*k/5.0
                s._box("metal",pos+Vector3.DOWN*.43,Vector3(.046,.86,.046),STEEL)
        var face := Basis.IDENTITY
        var label := "Platform  "+str(4-i)
        var size: Vector2 = s._board_size(label,1,2.1,true)
        var at := Vector3(x,MOUTH.y+1.55,MOUTH.z-1.13)
        s._place_board(at,face,size,false)
        s._board_face(at,face,label,[SERVICES[i]],size,true)
    for side: float in [-1,1]:
        s._box("structure",Vector3(26.4*side,.22,0),Vector3(.18,1.42,185),NAVY,true)
        s._box("metal",Vector3(26.4*side,1.02,0),Vector3(.2,.08,185),STEEL)
    # A pair of wide barrel vaults, with open north end.
    for center: float in [-13,13]:
        for k in 20:
            var a := rib(center,k)
            var b := rib(center,k+1)
            var d := b-a
            var mid := (a+b)*.5
            var glaze := Color("#7799ad") if k%5 in [0,4] else Color("#385776")
            s._box("train_shed",Vector3(mid.x,mid.y,28.5),Vector3(d.length()+.01,.058,119),glaze,false,d.angle())
            s._box("metal",Vector3(a.x,a.y-.06,28.5),Vector3(.074,.10,119),WHITE)
            for bay in 15:
                var z := -31.0+bay*8.5
                var start := Vector3(a.x,a.y-.15,z)
                var finish := Vector3(b.x,b.y-.15,z)
                beam(s,start,finish,.14,WHITE)
                if bay%2==0:
                    beam(s,start-Vector3.UP*.71,finish-Vector3.UP*.71,.10,WHITE)
                    beam(s,start,finish-Vector3.UP*.71,.066,WHITE)
                    beam(s,start-Vector3.UP*.71,finish,.066,WHITE)
    for x: float in [-26,0,26]:
        for level: float in [5.96,6.76]:
            s._box("structure",Vector3(x,level,28.5),Vector3(.17,.13,119),WHITE)
        for k in 84:
            var diagonal := Basis(Vector3.RIGHT,atan2(.8,119./84)*(1 if k%2==0 else -1))
            s._instance("structure",Vector3(x,6.36,-31+(k+.5)*119./84),
                diagonal.scaled_local(Vector3(.065,.065,1.64)),WHITE)
        for k in 8:
            var z := -31.0+17*k
            s._box("metal",Vector3(x,3.22,z),Vector3(.24,7.46,.26),NAVY,true)
    s.set_meta("station_art","stillwell_solar_terminal")

static func rib(center: float, k: int) -> Vector2:
    var u := k*.1-1.0
    return Vector2(center+13*u,6.9+3.1*(1.0-u*u))

static func beam(s: Node3D, a: Vector3,b: Vector3,width: float,color: Color) -> void:
    var d := b-a
    s._box("structure",(a+b)*.5,Vector3(d.length()+.02,width,width),color,false,atan2(d.y,d.x))
