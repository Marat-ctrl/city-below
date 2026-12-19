extends RefCounted

const Culver := preload("res://scripts/manhattan/culver_local_platforms.gd")
const SOURCE := preload("res://data/mta_hoyt_public_core.json")
const STATION := "A42"
const ROUTES := ["A","C","G"]
const G_HALF := 2.138
const AC_HALF := 11.6475
const COPING_M := 1.61
const INNER_EDGE := G_HALF+COPING_M
const OUTER_EDGE := AC_HALF-COPING_M
const CORE := 108.0
const JOIN := 178.0
const FLAT_EDGES := [-OUTER_EDGE,-INNER_EDGE,INNER_EDGE,OUTER_EDGE]


class Deck extends Culver.Section:
    func yaw_frame(_z: float) -> Basis:
        return Basis.IDENTITY

    func bend(point: Vector3) -> Vector3:
        point.x = _remap(point.x,FLAT_EDGES,coping_edges(point.z))
        return point

    func unbend(point: Vector3) -> Vector3:
        point.x = _remap(point.x,coping_edges(point.z),FLAT_EDGES)
        return point

    func _remap(x: float, old: Array, target: Array) -> float:
        if x < old[0]: return x-old[0]+target[0]
        if x > old[-1]: return x-old[-1]+target[-1]
        for i in range(1,old.size()):
            if x <= old[i]:
                return lerpf(target[i-1],target[i],inverse_lerp(old[i-1],old[i],x))
        return x


    func road_at(z: float, column: int) -> float:
        var rows: Array = SOURCE.data.sections
        var index := clampi(floori((z-float(rows[0][0]))/10.0),0,rows.size()-2)
        var a: Array = rows[index]
        var b: Array = rows[index+1]
        var p: Array = rows[maxi(0,index-1)]
        var q: Array = rows[mini(rows.size()-1,index+2)]
        var u := clampf((z-float(a[0]))/10.0,0.0,1.0)
        var start := float(a[column])
        var finish := float(b[column])
        if index==0 or index==rows.size()-2: return lerpf(start,finish,u)
        var advance := (finish-float(p[column]))*10.0/float(b[0]-p[0])
        var join := (float(q[column])-start)*10.0/float(q[0]-a[0])
        var u2 := u*u
        var u3 := u2*u
        return start*(2.0*u3-3.0*u2+1.0)+advance*(u3-2.0*u2+u) \
            +finish*(-2.0*u3+3.0*u2)+join*(u3-u2)


    func coping_edges(z: float) -> Array:
        return [road_at(z,1)+COPING_M,road_at(z,2)-COPING_M,
            road_at(z,3)+COPING_M,road_at(z,4)-COPING_M]

var deck: Deck
var frame := Transform3D.IDENTITY
var configured := false


func fit_frame(previous: Transform3D, project: Callable) -> Transform3D:
    var source: Dictionary = SOURCE.data
    var centre: Vector3 = project.call(source.origin[0],source.origin[1])
    var direction: Vector3 = project.call(source.along[0],source.along[1])-centre
    var along := direction.slide(Vector3.UP).normalized()
    centre.y = previous.origin.y
    frame = Transform3D(Basis(Vector3.UP.cross(along),Vector3.UP,along),centre)
    deck = Deck.new()
    deck.frame = frame
    configured = true
    return frame


func _pair(z: float, route: String) -> Vector2:
    return Vector2(deck.road_at(z,2),deck.road_at(z,3)) if route=="G" else Vector2(deck.road_at(z,1),deck.road_at(z,4))


func _midpoint(z: float, route: String) -> float:
    var pair := _pair(z,route)
    return (pair.x+pair.y)*.5


func _weight(local: Vector3) -> float:
    if absf(local.y)>10.0 or absf(local.x)>35.0: return 0.0
    return (1.0-smoothstep(CORE,JOIN,absf(local.z)))*(1.0-smoothstep(24,35,absf(local.x)))


func align(point: Vector3, fitted: Vector3, route: String) -> Vector3:
    if not configured or route not in ROUTES: return fitted
    var local := frame.affine_inverse()*point
    return fitted.lerp(frame*Vector3(_midpoint(local.z,route),0,local.z),_weight(local))


func spacing(point: Vector3, route: String) -> float:
    if not configured or route not in ROUTES: return NAN
    var local := frame.affine_inverse()*point
    var fraction := _weight(local)
    if fraction<=0: return NAN
    var pair := _pair(local.z,route)
    var slope := (_midpoint(local.z+.40,route)-_midpoint(local.z-.40,route))/.80
    return lerpf(1.905,(pair.y-pair.x)*.5/sqrt(1.0+slope*slope),fraction)
