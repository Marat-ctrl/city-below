extends RefCounted

const STATION := "D16"
const SHUTTLE := "902"
const FIFTH_AVENUE := "724"
const TARGETS := [SHUTTLE,FIFTH_AVENUE]
const TIMES_SQ_TITLE := "To Times Sq"
const TIMES_SQ_ROUTES := ["1","2","3","A","C","E","N","Q","R","W","S"]
const NORTH_STREET_PIN := "row-prqj-f3ey_uaer"
const SOUTH_STREET_PIN := "row-7tmz-yy5n.sk54"
const GALLERY_HALF := 1.68
const GALLERY_HEADROOM := 2.46
const STAIR_HALF := .83
const STAIR_HEADROOM := 2.40
const STAIR_GRADE := .39
const LAMP := Color("#f3ebd9")


# The two public sides follow FEIS Fig. 12-47 and the built 011 connector.
# Street pins orient the halls but do not locate the stair flights or set their elevations.
static func layout(frame: Transform3D, north_pin: Vector3, south_pin: Vector3, deck: Dictionary,
        landing_x: float, platform_y: float, gallery_y: float) -> Dictionary:
    var north_sign := -1.0 if frame.basis.z.z>0.0 else 1.0
    var inverse := frame.affine_inverse()
    var north := (inverse*north_pin).z*north_sign
    var south := (inverse*south_pin).z*north_sign
    var half := float(deck.half_length)
    var stair_run := (gallery_y-platform_y)/STAIR_GRADE
    var stair_x := .5*(float(deck.edge)+float(deck.outer))
    if float(deck.outer)-float(deck.edge)<2.82 or stair_run<8.0: return {}
    north = minf(north-5.0,half-1.6)
    south = minf(south,north-stair_run-2.0*GALLERY_HALF-3.0)
    if south-stair_run < -half+GALLERY_HALF+3.0: return {}
    var west := 1.0 if frame.basis.x.x<0.0 else -1.0
    return {
        SHUTTLE:_gallery(landing_x*west,north*north_sign,north_sign,stair_x,platform_y,gallery_y,stair_run),
        FIFTH_AVENUE:_gallery(-landing_x*west,south*north_sign,north_sign,stair_x,platform_y,gallery_y,stair_run),
    }


static func _gallery(exit_x: float, z: float, north: float, stair_x: float, platform_y: float,
        gallery_y: float, stair_run: float) -> Dictionary:
    var upper_z := z-north*GALLERY_HALF
    var lower_z := upper_z-north*stair_run
    return {
        "mouth":Vector3(exit_x,gallery_y,z),
        "out":Vector3(signf(exit_x),0,0),
        "north":north,
        "stairs":[
            PackedVector3Array([Vector3(-stair_x,platform_y,lower_z),Vector3(-stair_x,gallery_y,upper_z)]),
            PackedVector3Array([Vector3(stair_x,platform_y,lower_z),Vector3(stair_x,gallery_y,upper_z)]),
        ],
    }


static func overlaps_stair(galleries: Dictionary, z: float, padding: float) -> bool:
    for gallery: Dictionary in galleries.values():
        var stair: PackedVector3Array = gallery.stairs[0]
        if z>minf(stair[0].z,stair[1].z)-padding and z<maxf(stair[0].z,stair[1].z)+padding:
            return true
    return false


static func ceiling(kit: Node3D, galleries: Dictionary, kind: String, at: Vector3, size: Vector3,
        tint: Color) -> void:
    var panels: Array[Rect2] = [Rect2(Vector2(at.x-size.x*.5,at.z-size.z*.5),Vector2(size.x,size.z))]
    for gallery: Dictionary in galleries.values():
        for stair: PackedVector3Array in gallery.stairs:
            var x := stair[0].x
            var low := minf(stair[0].z,stair[1].z)-.14
            var high := maxf(stair[0].z,stair[1].z)+.14
            var cut := Rect2(x-STAIR_HALF-.15,low,2.0*(STAIR_HALF+.15),high-low)
            var remaining: Array[Rect2] = []
            for panel: Rect2 in panels:
                var hole := panel.intersection(cut)
                if not hole.has_area():
                    remaining.append(panel)
                    continue
                remaining.append_array([
                    Rect2(panel.position.x,panel.position.y,panel.size.x,hole.position.y-panel.position.y),
                    Rect2(panel.position.x,hole.end.y,panel.size.x,panel.end.y-hole.end.y),
                    Rect2(panel.position.x,hole.position.y,hole.position.x-panel.position.x,hole.size.y),
                    Rect2(hole.end.x,hole.position.y,panel.end.x-hole.end.x,hole.size.y),
                ])
            panels = remaining.filter(func(panel: Rect2) -> bool: return panel.size.x>.003 and panel.size.y>.003)
    for panel: Rect2 in panels:
        var center := panel.get_center()
        kit._box(kind,Vector3(center.x,at.y,center.y),Vector3(panel.size.x,size.y,panel.size.y),tint)


static func build(kit: Node3D, galleries: Dictionary) -> void:
    for target: String in TARGETS:
        var gallery: Dictionary = galleries[target]
        var mouth: Vector3 = gallery.mouth
        var north: float = gallery.north
        var stairs: Array = gallery.stairs
        var west_x: float = stairs[0][1].x
        var east_x: float = stairs[1][1].x
        var end_x := -signf(mouth.x)*(east_x+STAIR_HALF+.34)
        var left := minf(mouth.x,end_x)
        var right := maxf(mouth.x,end_x)
        var span := right-left
        var center := (left+right)*.5
        var head := mouth.y+GALLERY_HEADROOM
        var near := mouth.z-north*GALLERY_HALF
        var far := mouth.z+north*GALLERY_HALF
        kit._box("floor",Vector3(center,mouth.y-.108,mouth.z),Vector3(span+.020,.216,2.0*GALLERY_HALF+.02),kit._stone,true)
        kit._box("structure",Vector3(center,head+.06,mouth.z),Vector3(span+.10,.12,2.0*GALLERY_HALF+.10),kit._stone,true)
        _hall_wall(kit,left,right,mouth.y,far)
        var left_end := west_x-(STAIR_HALF+.06)
        var middle_left := west_x+(STAIR_HALF+.06)
        var middle_right := east_x-(STAIR_HALF+.06)
        var right_start := east_x+(STAIR_HALF+.06)
        for wall: Vector2 in [Vector2(left,left_end),Vector2(middle_left,middle_right),Vector2(right_start,right)]:
            _hall_wall(kit,wall.x,wall.y,mouth.y,near)
        kit._box("tile",Vector3(end_x,mouth.y+GALLERY_HEADROOM*.5,mouth.z),
            Vector3(.11,GALLERY_HEADROOM,2.0*GALLERY_HALF+.11),kit._finish,true)
        var lamps := maxi(2,roundi(span/4.0))
        for i in lamps:
            var x := lerpf(left,right,(float(i)+.5)/lamps)
            var light := Vector3(x,head-.035,mouth.z)
            kit._box("diffuser",light,Vector3(.96,.04,.18),LAMP)
            kit._fixture_points.append(light-Vector3.UP*.13)
        for stair: PackedVector3Array in stairs:
            var foot := stair[0]
            var upper := stair[1]
            kit._mezzanine_stair(foot,upper,2.0*STAIR_HALF)
            _line_flight_roof(kit,foot,upper)
            var to_times := target==SHUTTLE
            var title := TIMES_SQ_TITLE if to_times else "5 Av"
            var routes := TIMES_SQ_ROUTES if to_times else ["7"]
            var rows := 2 if to_times else 1
            var sign_at := foot+Vector3(0,2.24,-north*.51)
            var face := Basis(Vector3.UP,PI if north>0 else 0.0)
            var size: Vector2 = kit._board_size(title,routes.size(),1.96,true,rows)
            size.x = minf(1.96,size.x+.08)
            kit._place_board(sign_at,face,size,false)
            kit._board_face(sign_at,face,title,routes,size,true,rows)


static func _hall_wall(kit: Node3D, left: float, right: float, floor_y: float, z: float) -> void:
    kit._box("tile",Vector3((left+right)*.5,floor_y+GALLERY_HEADROOM*.5,z),
        Vector3(right-left+.022,GALLERY_HEADROOM,.11),kit._finish,true)


static func _line_flight_roof(kit: Node3D, foot: Vector3, upper: Vector3) -> void:
    var span := upper-foot
    var slope := Basis(Vector3.RIGHT,-atan2(span.y,span.z))
    var half := STAIR_HALF+.076
    for side: float in [-1,1]:
        var at := foot.lerp(upper,.5)+Vector3(side*half,STAIR_HEADROOM*.54+.07,0)
        kit._instance("structure",at,slope.scaled_local(Vector3(.083,STAIR_HEADROOM,span.length())),kit._finish)
    kit._instance("structure",foot.lerp(upper,.5)+Vector3.UP*(STAIR_HEADROOM+.035),
        slope.scaled_local(Vector3(2.0*half+.083,.12,span.length())),kit._stone)
    for i in 4:
        var at := foot.lerp(upper,(float(i)+.5)/4.0)+Vector3.UP*(STAIR_HEADROOM-.08)
        kit._instance("diffuser",at,slope.scaled_local(Vector3(.21,.045,.93)),LAMP)
        kit._fixture_points.append(at-Vector3.UP*.14)
