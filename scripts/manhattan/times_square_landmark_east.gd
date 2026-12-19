extends RefCounted

const SOURCE := "https://data.cityofnewyork.us/d/5zhs-2jue"
const LIBRARY_SOURCE := "https://www.nypl.org/sites/default/files/NYPL_Side_A_05.12.11.pdf#page=5"
const GRACE_SOURCE := "https://swigco.com/properties/new-york/1114-avenue-of-the-americas"
const LIBRARY_ORIGIN := Vector2(40.7532729,-73.9821394)
const GRACE_ORIGIN := Vector2(40.7546604,-73.9826472)
const LIBRARY_ROOF := 125.26*.3048
const GRACE_ROOF := 626.74*.3048
const GRID_EAST := Vector3(.874,0,.486)
const MARBLE := Color("#d9d4c6")
const TRIM := Color("#eae3d2")
const BASE := Color("#a6a296")
const DARK := Color("#364047")
const BORDER := Color("#afa99c")
const TRAVERTINE := Color("#ded8c4")
const GLASS := Color("#354550")

# NYC OTI ground footprints, vertices in each building's street-aligned frame.
const LIBRARY_PLAN := [Vector2(-45.2,-47.6),Vector2(-10.2,-47.6),Vector2(-10.2,-48.4),
    Vector2(1.4,-48.4),Vector2(1.4,-47.7),Vector2(36.2,-47.7),Vector2(36.3,-3.7),
    Vector2(42.5,-3.7),Vector2(42.5,25.7),Vector2(36.0,25.7),Vector2(36.1,70.4),
    Vector2(-45.0,70.5),Vector2(-45.0,59.6),Vector2(-45.9,59.6),Vector2(-45.9,49.2),
    Vector2(-45.5,49.2),Vector2(-45.6,-26.3),Vector2(-45.9,-26.3),Vector2(-45.9,-36.7),
    Vector2(-45.2,-36.7)]
const GRACE_PLAN := [Vector2(28.2,-31.2),Vector2(28.3,-18),Vector2(32.4,-18),
    Vector2(32.6,22.8),Vector2(27.9,22.8),Vector2(28.0,26.4),Vector2(-36.5,26.5),
    Vector2(-36.6,14.1),Vector2(-39.3,14.2),Vector2(-39.3,3.8),Vector2(-36.6,3.7),
    Vector2(-36.8,-30.9)]


static func build(root: Node3D, project: Callable, ground_at: Callable) -> void:
    if not project.is_valid() or not ground_at.is_valid(): return
    var library := _site(root,"SchwarzmanLibrary","Stephen A. Schwarzman Building",LIBRARY_ORIGIN,
        LIBRARY_PLAN,LIBRARY_ROOF,"1034194",LIBRARY_SOURCE,project,ground_at)
    var grace := _site(root,"GraceBuilding","W. R. Grace Building",GRACE_ORIGIN,
        GRACE_PLAN,GRACE_ROOF,"1034196",GRACE_SOURCE,project,ground_at)
    if library != null: _library(library)
    if grace != null: _grace(grace)


static func _site(root: Node3D, key: String, title: String, geo: Vector2, plan: Array,
        height: float, bin: String, reference: String, project: Callable, ground_at: Callable) -> Node3D:
    if root.has_node(key): return null
    var center: Vector3 = project.call(geo.x,geo.y)
    if not center.is_finite(): return null
    center.y = ground_at.call(center.x,center.z)
    if not center.is_finite(): return null
    var east := GRID_EAST.normalized()
    var frame := Transform3D(Basis(east,Vector3.UP,east.cross(Vector3.UP)),center)
    var footprint := PackedVector2Array()
    var low := center.y
    for point: Vector2 in plan:
        var world := frame*Vector3(point.x,0,point.y)
        footprint.append(Vector2(world.x,world.z))
        var grade: float = ground_at.call(world.x,world.z)
        if is_finite(grade): low = minf(low,grade)
    var landmark := Node3D.new()
    landmark.name = key
    root.add_child(landmark)
    landmark.global_transform = frame
    landmark.set_meta("display_name",title)
    landmark.set_meta("footprint_xz",footprint)
    landmark.set_meta("roof_height_m",height)
    landmark.set_meta("source_url",reference)
    landmark.set_meta("footprint_source",SOURCE)
    landmark.set_meta("nyc_bin",bin)
    landmark.set_meta("foundation_y",low-center.y-.6)
    return landmark


static func _library(site: Node3D) -> void:
    var stone := FacadeMesh.new()
    stone.band(LIBRARY_PLAN,float(site.get_meta("foundation_y")),3.45,BASE)
    stone.band(LIBRARY_PLAN,3.45,23.5,MARBLE)
    stone.roof(LIBRARY_PLAN,23.5,BORDER)
    for rim: Vector2 in [Vector2(3.35,.32),Vector2(6.7,.22),Vector2(20.3,.24),Vector2(22.5,.43),Vector2(23.6,.39)]:
        var brim: Array = []
        for p: Vector2 in LIBRARY_PLAN: brim.append(p+p.normalized()*.48)
        stone.band(brim,rim.x,rim.x+rim.y,TRIM)
    stone.box(Vector3(-7.35,26.15,10.8),Vector3(70.8,5.3,99.4),MARBLE)
    stone.box(Vector3(-7.35,28.98,10.8),Vector3(72.0,.38,100.3),TRIM)
    stone.box(Vector3(-12.2,33.38,11.1),Vector3(52.4,8.35,92.0),BORDER)
    stone.box(Vector3(-12.2,37.58,11.1),Vector3(53.3,.43,92.8),TRIM)
    stone.box(Vector3(-12.2,(37.8+LIBRARY_ROOF)*.5,11.1),Vector3(50.7,LIBRARY_ROOF-37.8,90.6),BASE)

    # The park façade alternates narrow stack-room windows and pale piers.
    for window in 27:
        var at := Vector2(-46.04,-38.7+window*3.65)
        for band in [Vector2(2.1,2.4),Vector2(5.2,2.65),Vector2(8.7,2.2)]:
            stone.panel(at,Vector2.LEFT,band.x,band.y,1.22,DARK)
        stone.arch(at,Vector2.LEFT,12.25,8.0,2.28,BORDER)
        stone.arch(at+Vector2.LEFT*.026,Vector2.LEFT,12.43,7.63,1.9,DARK)
    for flank: float in [-1,1]:
        var front: float = -47.93 if flank<0 else 70.7
        var facing := Vector2(0,flank)
        for bay in 9:
            var x := -37.5+bay*8.15
            stone.box(Vector3(x,10.4,front+flank*.07),Vector3(.68,13.4,.40),TRIM)
            if bay==8: continue
            var at := Vector2(x+4.09,front+flank*.24)
            stone.arch(at,facing,8.0,10.3,4.35,BORDER)
            stone.arch(at+facing*.025,facing,8.23,9.85,3.69,DARK)
            stone.panel(at+facing*.031,facing,8.4,6.8,.11,BASE)
            stone.box(Vector3(at.x,6.68,at.y),Vector3(5.32,.42,.54),TRIM)
    for start: float in [-40.1,33.2]:
        for bay in 4:
            var at := Vector2(36.56,start+8.0*bay)
            stone.arch(at,Vector2.RIGHT,8.1,11.05,4.7,BORDER)
            stone.arch(at+Vector2.RIGHT*.026,Vector2.RIGHT,8.33,10.59,3.87,DARK)
            stone.box(Vector3(36.65,7.8,at.y),Vector3(.64,.42,5.75),TRIM)
    # Fifth Avenue's projecting triple-arch pavilion and broad ceremonial stair.
    for bay in 3:
        var z := 2.45+bay*8.55
        stone.arch(Vector2(42.61,z),Vector2.RIGHT,4.3,15.2,6.15,BORDER)
        stone.arch(Vector2(42.65,z),Vector2.RIGHT,4.57,14.65,5.37,DARK)
        for panel_z: float in [z-.85,z+.85]:
            stone.panel(Vector2(42.73,panel_z),Vector2.RIGHT,4.46,4.8,1.53,Color("#5d584d"))
    for pier in 4:
        var z := -1.86+8.55*pier
        for offset: float in [-.82,.82]:
            stone.column(Vector3(43.05,4.18,z+offset),14.9,.45,TRIM)
            stone.box(Vector3(43.06,4.25,z+offset),Vector3(1.34,.77,1.34),BASE)
            stone.box(Vector3(43.06,19.17,z+offset),Vector3(1.45,.64,1.52),TRIM)
    stone.box(Vector3(42.2,20.2,11.02),Vector3(3.15,.85,30.54),TRIM)
    stone.box(Vector3(42.58,4.02,11.02),Vector3(4.0,.68,34.4),TRIM)
    for tread in 13:
        var y := (tread+1)*.28
        var depth := 9.0-tread*.62
        stone.box(Vector3(42.95+depth*.5,y*.5,11.02),Vector3(depth,y,33.85),MARBLE.lerp(BASE,.23))
    stone.install(site,"LibraryMasonry",380.0)


static func _grace(site: Node3D) -> void:
    var facade := FacadeMesh.new()
    facade.band(GRACE_PLAN,float(site.get_meta("foundation_y")),4.2,TRAVERTINE)
    var previous := _grace_level(4.2)
    for floor_number in 49:
        var a := lerpf(4.2,GRACE_ROOF,float(floor_number)/49.0)
        var b := lerpf(4.2,GRACE_ROOF,float(floor_number+1)/49.0)
        var sill := lerpf(a,b,.14)
        var lintel := lerpf(a,b,.74)
        var lower := _grace_level(sill)
        var upper := _grace_level(lintel)
        var top := _grace_level(b)
        facade.loft(previous,lower,a,sill,TRAVERTINE)
        facade.loft(lower,upper,sill,lintel,GLASS)
        facade.loft(upper,top,lintel,b,TRAVERTINE)
        for i in lower.size():
            var k: int = (i+1)%lower.size()
            var p: Vector2 = lower[i]
            var q: Vector2 = lower[k]
            var bays := maxi(1,roundi(p.distance_to(q)/4.3))
            var edge := (q-p).normalized()
            var facing := Vector2(edge.y,-edge.x)
            for bay in range(1,bays):
                var t := float(bay)/bays
                var al: Vector2 = p.lerp(q,t)+facing*.035
                var bl: Vector2 = upper[i].lerp(upper[k],t)+facing*.035
                facade.quad(facade.xyz(al-edge*.052,sill),facade.xyz(al+edge*.052,sill),
                    facade.xyz(bl+edge*.052,lintel),facade.xyz(bl-edge*.052,lintel),Color("#69747a"))
        previous = top
    facade.roof(previous,GRACE_ROOF,BASE)
    facade.install(site,"GraceRibbonFacade",580.0)


static func _grace_level(y: float) -> Array:
    # Only the faces overlooking 42nd and 43rd Street slope inward.
    var setback := 11.6*(1.0-exp(-maxf(0.0,y-3.0)/29.0))
    var profile: Array = []
    for p: Vector2 in GRACE_PLAN:
        var strength := clampf(absf(p.y)/28.0,0.0,1.0)
        profile.append(Vector2(p.x,p.y-signf(p.y)*setback*strength))
    return profile


class FacadeMesh:
    var surface := SurfaceTool.new()

    func _init() -> void:
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    func xyz(p: Vector2, y: float) -> Vector3:
        return Vector3(p.x,y,p.y)

    func tri(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
        var normal := (c-a).cross(b-a).normalized()
        for corner: Vector3 in [a,b,c]:
            surface.set_color(tint)
            surface.set_normal(normal)
            surface.add_vertex(corner)

    func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
        tri(a,b,c,tint)
        tri(a,c,d,tint)

    func loft(low: Array, high: Array, bottom: float, top: float, tint: Color) -> void:
        for i in low.size():
            var n := (i+1)%low.size()
            quad(xyz(low[i],bottom),xyz(low[n],bottom),xyz(high[n],top),xyz(high[i],top),tint)

    func band(plan: Array, bottom: float, top: float, tint: Color) -> void:
        loft(plan,plan,bottom,top,tint)

    func roof(plan: Array,y: float,tint: Color) -> void:
        var poly := PackedVector2Array(plan)
        var indices := Geometry2D.triangulate_polygon(poly)
        for i in range(0,indices.size(),3):
            tri(xyz(poly[indices[i]],y),xyz(poly[indices[i+1]],y),xyz(poly[indices[i+2]],y),tint)

    func box(at: Vector3,size: Vector3,tint: Color) -> void:
        var h := size*.5
        var corners := [Vector2(at.x-h.x,at.z-h.z),Vector2(at.x+h.x,at.z-h.z),
            Vector2(at.x+h.x,at.z+h.z),Vector2(at.x-h.x,at.z+h.z)]
        band(corners,at.y-h.y,at.y+h.y,tint)
        roof(corners,at.y+h.y,tint)

    func column(at: Vector3,height: float,radius: float,tint: Color) -> void:
        var lower: Array = []
        var upper: Array = []
        for i in 12:
            var side := Vector2.from_angle(float(i)*TAU/12.0)
            lower.append(Vector2(at.x,at.z)+side*radius)
            upper.append(Vector2(at.x,at.z)+side*radius*.82)
        loft(lower,upper,at.y,at.y+height,tint)
        roof(upper,at.y+height,tint)

    func panel(at: Vector2,facing: Vector2,bottom: float,height: float,width: float,tint: Color) -> void:
        var axis := Vector2(-facing.y,facing.x)*width*.5
        quad(xyz(at-axis,bottom),xyz(at+axis,bottom),xyz(at+axis,bottom+height),xyz(at-axis,bottom+height),tint)

    func arch(at: Vector2,facing: Vector2,bottom: float,height: float,width: float,tint: Color) -> void:
        var radius := width*.5
        var shoulder := bottom+height-radius
        panel(at,facing,bottom,shoulder-bottom,width,tint)
        var axis := Vector2(-facing.y,facing.x)*radius
        for segment in 10:
            var a := float(segment)*PI/10.0
            var b := float(segment+1)*PI/10.0
            tri(xyz(at,shoulder),xyz(at+axis*cos(a),shoulder+radius*sin(a)),
                xyz(at+axis*cos(b),shoulder+radius*sin(b)),tint)

    func install(root: Node3D,key: String, distance: float) -> void:
        var mesh := MeshInstance3D.new()
        mesh.name = key
        mesh.mesh = surface.commit()
        var material := StandardMaterial3D.new()
        material.vertex_color_use_as_albedo = true
        material.vertex_color_is_srgb = true
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
        material.roughness = .86
        mesh.material_override = material
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh.visibility_range_end = distance
        root.add_child(mesh)
