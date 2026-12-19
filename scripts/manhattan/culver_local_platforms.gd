extends RefCounted

const ARCHIVE := preload("res://data/mta_culver_local_platforms.json")
const BERGEN := "F20"
const STATIONS := [BERGEN,"F25","F26"]
const ROUTES := ["F","G"]
# Game coping allowance measured from the running center, not an as-built curb.
const COPING_M := 1.604
const DOCK_M := 94.0
const APPROACH_M := 178.0
const DEFAULT_TRACK_M := 1.905
const BERGEN_JOIN_MARGIN_M := 2.75
const BERGEN_DOCK_M := 103.0


class Section extends RefCounted:
    var frame: Transform3D
    var rows: Array[Vector3] = []
    var is_island: bool
    var joined_m := NAN

    func _section(z: float) -> Vector2:
        if z <= rows[0].x:
            var delta := (rows[1]-rows[0])/(rows[1].x-rows[0].x)
            return Vector2(rows[0].y+(z-rows[0].x)*delta.y,rows[0].z)
        if z >= rows[-1].x:
            var delta := (rows[-1]-rows[-2])/(rows[-1].x-rows[-2].x)
            return Vector2(rows[-1].y+(z-rows[-1].x)*delta.y,rows[-1].z)
        var i := clampi(floori((z-rows[0].x)/10.0),0,rows.size()-2)
        var a := rows[i]
        var b := rows[i+1]
        var p := rows[maxi(0,i-1)]
        var q := rows[mini(rows.size()-1,i+2)]
        var t := (z-a.x)/(b.x-a.x)
        var d1 := (b.y-p.y)/(b.x-p.x)*(b.x-a.x)
        var d2 := (q.y-a.y)/(q.x-a.x)*(b.x-a.x)
        var t2 := t*t
        var t3 := t*t2
        var offset := (2.0*t3-3.0*t2+1.0)*a.y+(t3-2.0*t2+t)*d1 \
            +(-2.0*t3+3.0*t2)*b.y+(t3-t2)*d2
        return Vector2(offset,lerpf(a.z,b.z,t))

    func yaw_frame(z: float) -> Basis:
        var dx := (_section(z+.35).x-_section(z-.35).x)/.70
        var forward := Vector3(dx,0,1.0).normalized()
        return Basis(Vector3.UP.cross(forward),Vector3.UP,forward)

    func railway_center(z: float) -> Vector3:
        return Vector3(_section(z).x,0,z)

    func rail_offset(z: float) -> float:
        return _section(z).y*.5*yaw_frame(z).x.x

    func coping(z: float) -> float:
        return rail_offset(z)+(-COPING_M if is_island else COPING_M)

    func flat_coping() -> float:
        return coping(0.0)

    func _scaled_x(flat: float, z: float) -> float:
        var nominal := flat_coping()
        var actual := coping(z)
        var distance := absf(flat)
        if distance <= nominal: return flat*actual/nominal
        return signf(flat)*(actual+distance-nominal)

    func bend(point: Vector3) -> Vector3:
        var normal := yaw_frame(point.z).x
        return railway_center(point.z)+normal*_scaled_x(point.x,point.z)+Vector3.UP*point.y

    func unbend(point: Vector3) -> Vector3:
        var z := point.z
        for _iteration: int in 4:
            z += (point-railway_center(z)).dot(yaw_frame(z).z)*yaw_frame(z).z.z
        var distance := (point-railway_center(z)).dot(yaw_frame(z).x)
        var nominal := flat_coping()
        var actual := coping(z)
        var x := distance*nominal/actual if absf(distance)<=actual else signf(distance)*(absf(distance)-actual+nominal)
        return Vector3(x,point.y,z)

    func world_to_flat(point: Vector3, placement: Transform3D) -> Vector3:
        return unbend(placement.affine_inverse()*point)

    func flat_to_world(point: Vector3, placement: Transform3D) -> Vector3:
        return placement*bend(point)

    func world_basis(z: float, placement: Transform3D) -> Basis:
        return placement.basis*yaw_frame(z)

    func approach_weight(point: Vector3) -> float:
        var local := frame.affine_inverse()*point
        var across := absf(local.x-railway_center(local.z).x)
        if absf(local.y)>6.0 or across>31.0: return 0.0
        var hold := DOCK_M
        var end := APPROACH_M
        if is_finite(joined_m) and local.z*joined_m>0.0:
            # Stay beyond both published joins; the earlier crossings are outside this fit.
            hold = BERGEN_DOCK_M
            end = absf(joined_m)-BERGEN_JOIN_MARGIN_M
        return (1.0-smoothstep(hold,end,absf(local.z)))*(1.0-smoothstep(18.0,31.0,across))


var sections: Dictionary[String,Section] = {}


func fit_frame(id: String, previous: Transform3D, project: Callable) -> Transform3D:
    var station: Dictionary = ARCHIVE.data.stations[id]
    var center: Vector3 = project.call(station.origin[0],station.origin[1])
    var along: Vector3 = project.call(station.along[0],station.along[1])
    var forward := (along-center).slide(Vector3.UP).normalized()
    var sign := 1.0 if forward.dot(previous.basis.z) >= 0.0 else -1.0
    forward *= sign
    center.y = previous.origin.y
    var section := Section.new()
    section.frame = Transform3D(Basis(Vector3.UP.cross(forward),Vector3.UP,forward),center)
    section.is_island = id=="F25"
    if id==BERGEN:
        var joins: Array = station.joined_m
        var nearest := minf(absf(float(joins[0])),absf(float(joins[1])))
        section.joined_m = nearest*signf(float(joins[0]))*sign
    for row: Array in station.sections:
        section.rows.append(Vector3(sign*float(row[0]),sign*float(row[1]),float(row[2])))
    if sign < 0: section.rows.reverse()
    sections[id] = section
    return section.frame


func choose(point: Vector3) -> Section:
    for id: String in STATIONS:
        var section: Section = sections.get(id)
        if section != null and section.approach_weight(point)>0.0: return section
    return null


func align(point: Vector3, fitted: Vector3) -> Vector3:
    var section := choose(point)
    if section == null or is_finite(section.joined_m): return fitted
    return _fit_point(section,point,fitted)


func _fit_point(section: Section, point: Vector3, fitted: Vector3) -> Vector3:
    var local := section.frame.affine_inverse()*point
    var target := section.frame*section.railway_center(local.z)
    # The crossing references are XY only; the established model holds the dock's datum.
    target.y = section.frame.origin.y
    return fitted.lerp(target,section.approach_weight(point))


func fit_bergen(path: PackedVector3Array) -> PackedVector3Array:
    var section: Section = sections.get(BERGEN)
    if section==null or path.size()<2: return path
    var adjusted := PackedVector3Array([_fit_point(section,path[0],path[0])])
    var center := section.frame.origin
    for i in range(1,path.size()):
        var a := path[i-1]
        var b := path[i]
        if a.distance_to(center)>APPROACH_M+24.0 and b.distance_to(center)>APPROACH_M+24.0:
            adjusted.append(b)
            continue
        var steps := maxi(1,ceili(a.distance_to(b)/2.0))
        for step in range(1,steps+1):
            var point := a.lerp(b,float(step)/steps)
            adjusted.append(_fit_point(section,point,point))
    return adjusted


func spacing(point: Vector3) -> float:
    var section := choose(point)
    if section == null: return NAN
    var z := (section.frame.affine_inverse()*point).z
    return lerpf(DEFAULT_TRACK_M,section.rail_offset(z),section.approach_weight(point))
