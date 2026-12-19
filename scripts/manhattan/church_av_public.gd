extends RefCounted

const Archive := preload("res://data/mta_church_av_public.json")
const LocalPlatform := preload("res://scripts/manhattan/culver_local_platforms.gd")
const STATION := "F27"
const ROUTES := ["F","FX","G"]
const LENGTH := 182.0
const COPING := 1.604
const DOCK_END := 101.0
const BLEND_END := 209.0
const HALF_G_RAIL := 94.0
const FALLBACK_HALF := 1.905


class Deck extends LocalPlatform.Section:
    var roads: Array[PackedVector2Array] = []
    var road_at_center := PackedFloat64Array()
    var spans: Array[Vector2] = []

    func road_x(index: int, z: float) -> float:
        var row := roads[index]
        var lo := 0
        var hi := row.size()-1
        while hi-lo>1:
            var mid := (lo+hi)/2
            if row[mid].x>z: hi=mid
            else: lo=mid
        return lerpf(row[lo].y,row[hi].y,clampf(inverse_lerp(row[lo].x,row[hi].x,z),0,1))

    func pair_at(z: float, is_express: bool) -> Vector2:
        var left := road_x(1 if is_express else 0,z)
        var right := road_x(2 if is_express else 3,z)
        return Vector2(.5*(left+right),.5*(right-left))

    func width_at(z: float, is_express: bool) -> float:
        var dx := pair_at(z+.40,is_express).x-pair_at(z-.40,is_express).x
        return pair_at(z,is_express).y/sqrt(1.0+pow(dx/.80,2.0))

    func _banks(z: float) -> PackedFloat64Array:
        return PackedFloat64Array([road_x(0,z)+COPING,road_x(1,z)-COPING,
            road_x(2,z)+COPING,road_x(3,z)-COPING])

    func _carry(x: float, from: PackedFloat64Array, into: PackedFloat64Array) -> float:
        if x<=from[0]: return x+into[0]-from[0]
        if x>=from[-1]: return x+into[-1]-from[-1]
        for i in range(1,from.size()):
            if x<=from[i]: return lerpf(into[i-1],into[i],inverse_lerp(from[i-1],from[i],x))
        return x

    func yaw_frame(z: float) -> Basis:
        var dx := pair_at(z+.30,false).x-pair_at(z-.30,false).x
        var forward := Vector3(dx,0,.60).normalized()
        return Basis(Vector3.UP.cross(forward),Vector3.UP,forward)

    func bend(point: Vector3) -> Vector3:
        return Vector3(_carry(point.x,road_at_center,_banks(point.z)),point.y,point.z)

    func unbend(point: Vector3) -> Vector3:
        return Vector3(_carry(point.x,_banks(point.z),road_at_center),point.y,point.z)

    func outer_margin(side: int) -> float:
        return road_x(0 if side<0 else 3,0)+side*2.35

    func landing(platform_y: float) -> Vector3:
        return Vector3(maxf(14.38,outer_margin(1)+4.70),platform_y,18.0)


var deck: Deck


func configure(frame: Transform3D, project: Callable) -> void:
    var section := Deck.new()
    section.frame = frame
    var inverse := frame.affine_inverse()
    for i in 4:
        var rail := PackedVector2Array()
        for row: Array in Archive.data.rows:
            var coordinate: Array = row[i]
            var at := inverse*(project.call(coordinate[0],coordinate[1]) as Vector3)
            rail.append(Vector2(at.z,at.x))
        if rail[0].x>rail[-1].x: rail.reverse()
        if rail[0].x>-BLEND_END or rail[-1].x<BLEND_END: return
        section.roads.append(rail)
    if section.road_x(0,0)>section.road_x(3,0): section.roads.reverse()
    section.road_at_center = section._banks(0)
    for i in range(1,4):
        if section.road_at_center[i]-section.road_at_center[i-1]<2.0: return
    section.spans = [Vector2(section.road_at_center[0],section.road_at_center[1]),
        Vector2(section.road_at_center[2],section.road_at_center[3])]
    deck = section


func platform_center() -> Vector3:
    return deck.frame*Vector3(deck.pair_at(0.0,false).x,0,0)


func _weight(local: Vector3) -> float:
    return (1.0-smoothstep(DOCK_END,BLEND_END,absf(local.z))) \
        *(1.0-smoothstep(27.0,45.0,absf(local.x))) \
        *(1.0-smoothstep(2.0,7.0,absf(local.y)))


func spacing(point: Vector3, route: String) -> float:
    if deck==null or route not in ROUTES: return NAN
    var at := deck.frame.affine_inverse()*point
    var weight := _weight(at)
    if weight<=0.0: return NAN
    return lerpf(FALLBACK_HALF,deck.width_at(at.z,route=="FX"),weight)


func fit(points: PackedVector3Array, route: String) -> PackedVector3Array:
    if deck==null or route not in ROUTES or points.size()<2: return points
    var inverse := deck.frame.affine_inverse()
    var fitted := points.duplicate()
    for i in fitted.size():
        var local := inverse*fitted[i]
        var weight := _weight(local)
        if weight<=0.0: continue
        var center := deck.pair_at(local.z,route=="FX").x
        fitted[i] = fitted[i].lerp(deck.frame*Vector3(center,0,local.z),weight)
    if route=="G":
        var last := inverse*fitted[-1]
        if absf(last.z)<HALF_G_RAIL and absf(last.x)<22.0 and absf(last.y)<2.0:
            var before := inverse*fitted[-2]
            var toward := signf(last.z-before.z)
            if absi(int(toward))!=1: return fitted
            var end := toward*HALF_G_RAIL
            var samples := ceili(absf(end-last.z)/2.0)
            for i in range(1,samples+1):
                var z := lerpf(last.z,end,float(i)/samples)
                fitted.append(deck.frame*Vector3(deck.pair_at(z,false).x,0,z))
    return fitted
