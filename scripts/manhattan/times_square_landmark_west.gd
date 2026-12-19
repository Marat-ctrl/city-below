extends RefCounted

const OTI := "https://data.cityofnewyork.us/d/5zhs-2jue"
const PANYNJ_STREET_PHOTO := "https://www.panynj.gov/content/dam/corporate/annual-reports/2014.pdf#page=24"
const PANYNJ_EXISTING := "https://www.panynj.gov/content/dam/bus-terminals/pabt/pabtr-deis-september-2024/PABTR%20FEIS_APP%20D_Section_4%28f%29_Evaluation.pdf#page=56"
const LPC := "https://s-media.nyc.gov/agencies/lpc/lp/1050.pdf#page=8"
const TERMINAL_ROOF := 103.0 * .3048
const MCGRAW_ROOF := 483.360882 * .3048

# NYC OTI rows 305816 and 581244. Coordinates are latitude, longitude.
const TERMINAL_WGS := [
    [40.75718947, -73.99003478], [40.75707567, -73.99011706], [40.75697422, -73.99019055],
    [40.75682636, -73.99029762], [40.75668439, -73.99040026], [40.75664071, -73.99043184],
    [40.75659747, -73.99046312], [40.75658003, -73.99047571], [40.75629013, -73.99068753],
    [40.75609287, -73.99083165], [40.75610657, -73.99086441], [40.75612541, -73.99090947],
    [40.75623236, -73.99116529], [40.75634471, -73.99143408], [40.75634953, -73.99144561],
    [40.75637373, -73.99150349], [40.75647037, -73.99173470], [40.75658033, -73.99199772],
    [40.75668905, -73.99225781], [40.75682906, -73.99259274], [40.75688078, -73.99271647],
    [40.75696838, -73.99292600], [40.75702775, -73.99306806], [40.75704195, -73.99310202],
    [40.75711944, -73.99328741], [40.75715090, -73.99336266], [40.75727070, -73.99327606],
    [40.75727816, -73.99327067], [40.75730272, -73.99325291], [40.75731951, -73.99324077],
    [40.75733079, -73.99323262], [40.75734144, -73.99322492], [40.75734677, -73.99322107],
    [40.75737619, -73.99319980], [40.75740171, -73.99318135], [40.75741033, -73.99317512],
    [40.75741724, -73.99317012], [40.75745269, -73.99314449], [40.75747611, -73.99312757],
    [40.75749053, -73.99311714], [40.75750251, -73.99310848], [40.75751764, -73.99309754],
    [40.75756553, -73.99306292], [40.75759928, -73.99303852], [40.75761048, -73.99303042],
    [40.75762517, -73.99301981], [40.75763927, -73.99300961], [40.75762707, -73.99298043],
    [40.75730904, -73.99221962], [40.75708731, -73.99168920], [40.75710654, -73.99163938],
    [40.75713073, -73.99157671], [40.75713171, -73.99157418], [40.75715492, -73.99151404],
    [40.75716350, -73.99149182], [40.75717669, -73.99148228], [40.75738015, -73.99133518],
    [40.75741601, -73.99130926], [40.75744728, -73.99138406], [40.75748447, -73.99135717],
    [40.75768245, -73.99121405], [40.75763775, -73.99110714], [40.75750499, -73.99078951],
    [40.75737220, -73.99047189], [40.75723941, -73.99015424],
]
const MCGRAW_WGS := [
    [40.75768245, -73.99121405], [40.75748447, -73.99135717], [40.75744728, -73.99138406],
    [40.75741142, -73.99140999], [40.75738015, -73.99133518], [40.75717669, -73.99148228],
    [40.75724852, -73.99165412], [40.75725842, -73.99167781], [40.75726744, -73.99169938],
    [40.75727981, -73.99172896], [40.75729761, -73.99177155], [40.75730895, -73.99179868],
    [40.75731601, -73.99181555], [40.75733772, -73.99186750], [40.75734573, -73.99188666],
    [40.75738029, -73.99196934], [40.75770688, -73.99173324], [40.75785479, -73.99162631],
]

const TERMINAL_CORNERS := [0, 9, 25, 46, 49, 54, 57, 58, 60]
const MCGRAW_CORNERS := [0, 3, 4, 5, 15, 17]
const TERMINAL_DARK := Color("#343c41")
const TERMINAL_GLASS := Color("#324a59")
const TERMINAL_FRAME := Color("#768488")
const TERMINAL_METAL := Color("#52636b")
const TERMINAL_ROOF_COLOR := Color("#676c6e")
const MCGRAW_TILE := Color("#4b8381")
const MCGRAW_GLASS := Color("#314e57")
const MCGRAW_TRIM := Color("#77a699")


class Exterior:
    var surface := SurfaceTool.new()

    func _init() -> void:
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    func triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color) -> void:
        if (b-a).cross(c-a).length_squared() < .00000001: return
        var vertices := [a, b, c]
        if (b-a).cross(c-a).dot(normal) > 0.0:
            vertices = [a, c, b]
        for vertex: Vector3 in vertices:
            surface.set_normal(normal)
            surface.set_color(tint)
            surface.add_vertex(vertex)

    func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,normal: Vector3,tint: Color) -> void:
        triangle(a,b,c,normal,tint)
        triangle(a,c,d,normal,tint)

    func finish(building: Node3D) -> void:
        var material := StandardMaterial3D.new()
        material.vertex_color_use_as_albedo = true
        material.roughness = .88
        var node := MeshInstance3D.new()
        node.name = "Exterior"
        node.mesh = surface.commit()
        node.material_override = material
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        building.add_child(node)


static func build(root: Node3D, project: Callable, ground_at: Callable) -> void:
    if root.get_node_or_null("PortAuthorityTerminal") == null:
        _terminal(root,project,ground_at)
    if root.get_node_or_null("McGrawHillBuilding") == null:
        _mcgraw(root,project,ground_at)


static func _terminal(root: Node3D, project: Callable, ground_at: Callable) -> void:
    var survey := _project_ring(TERMINAL_WGS,project)
    var hull := _corners(survey,TERMINAL_CORNERS)
    var stair: Vector3 = project.call(40.7561151,-73.9909193)
    var base := _terminal_base(hull,Vector2(stair.x,stair.z))
    var origin := hull[0].lerp(hull[1],.5)
    var terminal := _landmark(root,"PortAuthorityTerminal","Port Authority Bus Terminal",origin,
        ground_at,base,survey,TERMINAL_ROOF,"1083268",PANYNJ_EXISTING)
    terminal.set_meta("other_source_urls",PackedStringArray([OTI,PANYNJ_STREET_PHOTO]))
    terminal.set_meta("street_recess_pin","row-mmf7_am36_yzax")
    terminal.set_meta("exterior_notes","2024 existing terminal, not the replacement project. Roof tiers and street recess are approximate.")
    var outline := _local_ring(hull,origin)
    var exterior := Exterior.new()
    _shell(exterior,_local_ring(base,origin),-3.0,6.45,TERMINAL_DARK)
    _shell(exterior,outline,6.45,26.15,TERMINAL_METAL)
    _roof(exterior,outline,26.15,TERMINAL_ROOF_COLOR)

    var corner := outline[0]
    var south := (outline[1]-corner).normalized()
    var east := _normal(outline,0)
    var frontage := corner.distance_to(outline[1])
    var cap := _rectangle(corner,south,-east,3.8,frontage-9.0,2.1,24.0)
    _shell(exterior,cap,26.15,TERMINAL_ROOF,TERMINAL_METAL)
    _roof(exterior,cap,TERMINAL_ROOF,TERMINAL_ROOF_COLOR)

    _terminal_glazing(exterior,corner,outline[1],east,true)
    _terminal_glazing(exterior,outline[0],outline[8],_normal(outline,8),false)
    var fascia_end := corner+south*minf(43.0,frontage*.4)
    _band(exterior,corner+south*8.0,fascia_end,east,6.43,8.0,.07,TERMINAL_DARK)

    var notice := Label3D.new()
    notice.name = "TerminalName"
    notice.text = "PORT AUTHORITY BUS TERMINAL"
    notice.font_size = 56
    notice.pixel_size = .018
    notice.outline_size = 0
    notice.modulate = Color("#d2dade")
    terminal.add_child(notice)
    notice.position = _point(corner.lerp(fascia_end,.60)+east*.15,7.23)
    notice.rotation.y = atan2(east.x,east.y)
    exterior.finish(terminal)


static func _terminal_base(hull: PackedVector2Array, stair: Vector2) -> PackedVector2Array:
    var base := PackedVector2Array([hull[0],hull[1]])
    var south_wall := (hull[2]-hull[1]).normalized()
    var distance := (stair-hull[1]).dot(south_wall)
    var notch_start := hull[1]+south_wall*(distance-4.9)
    var notch_end := hull[1]+south_wall*(distance+4.9)
    var recess := -_normal(hull,1)*8.5
    base.append_array(PackedVector2Array([notch_start,notch_start+recess,notch_end+recess,notch_end]))
    for i in range(2,hull.size()): base.append(hull[i])
    return base


static func _terminal_glazing(exterior: Exterior, a: Vector2, b: Vector2, normal: Vector2, braced: bool) -> void:
    var across := (b-a).normalized()
    var length := a.distance_to(b)
    var n := maxi(2,roundi(length/(6.2 if braced else 7.5)))
    var bay_width := length/n
    for bay in n:
        var start := a + across*bay_width*bay
        var end := start + across*bay_width
        var glass := TERMINAL_GLASS.lightened(float((bay*7)%5)*.021)
        _band(exterior,start+across*.16,end-across*.16,normal,1.05,5.7,.095,glass.darkened(.24))
        _band(exterior,start,end,normal,3.66,3.78,.14,TERMINAL_FRAME.darkened(.13))
        if not braced:
            _band(exterior,start+across*.12,end-across*.12,normal,8.1,23.9,.13,glass.darkened(.31))
        for floor_index in range(4):
            var h := 8.2 + floor_index*4.05
            _band(exterior,start+across*.14,end-across*.14,normal,h,h+3.68,.20,glass)
            _band(exterior,start,end,normal,h+3.64,h+3.86,.24,TERMINAL_FRAME)
        for f: float in [0.0,.48]:
            var mullion := start.lerp(end,f)
            _band(exterior,mullion-across*.075,mullion+across*.075,normal,8.19,24.24,.25,TERMINAL_FRAME)
        if braced:
            var x1 := start+across*.18
            var x2 := end-across*.18
            var sign_value := 1.0 if bay%2==0 else -1.0
            _brace(exterior,x1,x2,normal,8.2,24.1,sign_value,TERMINAL_FRAME.darkened(.20))
    _band(exterior,a,b,normal,24.32,25.1,.24,TERMINAL_DARK)
    _band(exterior,a,b,normal,5.98,6.5,.20,TERMINAL_FRAME.darkened(.15))


static func _brace(exterior: Exterior, a: Vector2, b: Vector2, normal: Vector2,
        low: float, high: float, direction: float, tint: Color) -> void:
    var left := a if direction > 0.0 else b
    var right := b if direction > 0.0 else a
    var delta := (right-left).normalized()*.19
    var offset := normal*.30
    exterior.quad(_point(left+offset-delta,low),_point(left+offset+delta,low),
        _point(right+offset+delta,high),_point(right+offset-delta,high),_point(normal,0.0),tint)


static func _mcgraw(root: Node3D, project: Callable, ground_at: Callable) -> void:
    var survey := _project_ring(MCGRAW_WGS,project)
    var hull := _corners(survey,MCGRAW_CORNERS)
    var origin := hull[0].lerp(hull[5],.5)
    var building := _landmark(root,"McGrawHillBuilding","330 West 42nd Street / McGraw-Hill Building",
        origin,ground_at,hull,survey,MCGRAW_ROOF,"1024926",LPC)
    building.set_meta("other_source_urls",PackedStringArray([OTI]))
    building.set_meta("exterior_notes","LPC setback floors, blue-green terra cotta and ribbon windows. Approximate terrace dimensions.")
    var outline := _local_ring(hull,origin)
    var street_depth := -_normal(outline,5)
    var north := INF
    var south := -INF
    for corner: Vector2 in outline:
        north = minf(north,corner.dot(street_depth))
        south = maxf(south,corner.dot(street_depth))
    # LPC identifies the floors; the published footprint has no setback dimensions.
    var tiers := [[0.0,29.0,0.0,0.0,6],[29.0,47.0,0.0,5.6,4],
        [47.0,69.0,5.0,10.5,5],[69.0,132.0,9.5,15.2,16],
        [132.0,141.5,15.0,18.3,2],[141.5,MCGRAW_ROOF,18.4,21.8,0]]
    var exterior := Exterior.new()
    for tier: Array in tiers:
        var ring := _clip(_clip(outline,street_depth,north+float(tier[2])), -street_depth,-south+float(tier[3]))
        var bottom := float(tier[0])
        var top := float(tier[1])
        _shell(exterior,ring,-2.3 if bottom == 0.0 else bottom,top,MCGRAW_TILE)
        _roof(exterior,ring,top,MCGRAW_TILE.darkened(.31))
        var floors := int(tier[4])
        if floors > 0:
            _ribbons(exterior,ring,bottom,top,floors)
        else:
            for i in ring.size():
                var normal := _normal(ring,i)
                if absf(normal.dot(street_depth)) > .45: continue
                for y: float in [142.1,143.0,143.9,144.8,145.7,146.6]:
                    _band(exterior,ring[i],ring[(i+1)%ring.size()],normal,y,y+.16,.12,MCGRAW_TRIM)
    exterior.finish(building)


static func _ribbons(exterior: Exterior, ring: PackedVector2Array, bottom: float, top: float, floors: int) -> void:
    var story := (top-bottom)/floors
    for i in ring.size():
        var a := ring[i]
        var b := ring[(i+1)%ring.size()]
        var length := a.distance_to(b)
        if length < 1.6: continue
        var normal := _normal(ring,i)
        var span := (b-a).normalized()
        var panes := maxi(1,roundi(length/2.95))
        for floor_index in floors:
            var sill := bottom + (floor_index+.29)*story
            var head := bottom + (floor_index+.76)*story
            var tint := MCGRAW_GLASS.lightened(float((floor_index+i*5)%4)*.022)
            _band(exterior,a+span*.43,b-span*.43,normal,sill,head,.052,tint)
            _band(exterior,a,b,normal,sill-.16,sill,.077,MCGRAW_TRIM)
            for pane in range(1,panes):
                var middle := a.lerp(b,float(pane)/panes)
                _band(exterior,middle-span*.066,middle+span*.066,normal,sill,head,.08,MCGRAW_TILE.darkened(.16))


static func _landmark(root: Node3D, node_name: String, display: String, at: Vector2, ground_at: Callable,
        base: PackedVector2Array, survey: PackedVector2Array, height: float, bin: String, source: String) -> Node3D:
    var node := Node3D.new()
    node.name = node_name
    node.position = _point(at,float(ground_at.call(at.x,at.y)))
    node.set_meta("display_name",display)
    node.set_meta("footprint_xz",base)
    node.set_meta("source_footprint_xz",survey)
    node.set_meta("source_url",source)
    node.set_meta("nyc_bin",bin)
    node.set_meta("roof_height_m",height)
    root.add_child(node)
    return node


static func _project_ring(wgs: Array, project: Callable) -> PackedVector2Array:
    var ring := PackedVector2Array()
    for geo: Array in wgs:
        var point: Vector3 = project.call(geo[0],geo[1])
        ring.append(Vector2(point.x,point.z))
    return ring


static func _corners(ring: PackedVector2Array, indices: Array) -> PackedVector2Array:
    var reduced := PackedVector2Array()
    for i: int in indices: reduced.append(ring[i])
    return reduced


static func _local_ring(ring: PackedVector2Array, origin: Vector2) -> PackedVector2Array:
    var local := PackedVector2Array()
    for p: Vector2 in ring: local.append(p-origin)
    return local


static func _rectangle(anchor: Vector2, across: Vector2, inward: Vector2, start: float,
        end: float, near_depth: float, far_depth: float) -> PackedVector2Array:
    return PackedVector2Array([anchor+across*start+inward*near_depth,
        anchor+across*end+inward*near_depth,anchor+across*end+inward*far_depth,
        anchor+across*start+inward*far_depth])


static func _clip(ring: PackedVector2Array, normal: Vector2, boundary: float) -> PackedVector2Array:
    var result := PackedVector2Array()
    for i in ring.size():
        var a := ring[i]
        var b := ring[(i+1)%ring.size()]
        var d1 := a.dot(normal)-boundary
        var d2 := b.dot(normal)-boundary
        if d1 >= 0.0: result.append(a)
        if d1*d2 < 0.0: result.append(a.lerp(b,d1/(d1-d2)))
    return result


static func _point(at: Vector2, y: float) -> Vector3:
    return Vector3(at.x,y,at.y)


static func _normal(ring: PackedVector2Array, edge: int) -> Vector2:
    var run := (ring[(edge+1)%ring.size()]-ring[edge]).normalized()
    return Vector2(-run.y,run.x) if Geometry2D.is_polygon_clockwise(ring) else Vector2(run.y,-run.x)


static func _band(exterior: Exterior, a: Vector2, b: Vector2, normal: Vector2, bottom: float,
        top: float, offset: float, tint: Color) -> void:
    var shift := normal*offset
    exterior.quad(_point(a+shift,bottom),_point(b+shift,bottom),_point(b+shift,top),
        _point(a+shift,top),_point(normal,0.0),tint)


static func _shell(exterior: Exterior, ring: PackedVector2Array, bottom: float, top: float, tint: Color) -> void:
    for i in ring.size():
        _band(exterior,ring[i],ring[(i+1)%ring.size()],_normal(ring,i),
            bottom,top,0.0, tint.darkened(float(i%4)*.035))


static func _roof(exterior: Exterior, ring: PackedVector2Array, y: float, tint: Color) -> void:
    var order := Geometry2D.triangulate_polygon(ring)
    for i in range(0,order.size(),3):
        exterior.triangle(_point(ring[order[i]],y),_point(ring[order[i+1]],y),
            _point(ring[order[i+2]],y),Vector3.UP,tint)
