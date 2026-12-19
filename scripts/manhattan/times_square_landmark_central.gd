extends RefCounted

const FOOTPRINT_SOURCE := "https://data.cityofnewyork.us/d/5zhs-2jue"
const ONE_SOURCE := "https://s9architecture.com/one-times-square/"
const TOWER_SOURCE := "https://www.bxp.com/properties/7-times-square"
const ONE_FIN_SOURCE := "https://www.gobamco.com/news/one-times-square/"
const STORE_BAY_M := 2.12
const ONE_ROOF_M := 110.6
const TOWER_TOP_M := 221.3
const TOWER_ROOF_M := 687.61*.3048

# NYC OTI BUILDING, WGS84 exterior rings; the closing vertex is implied.
const ONE_RING := [
    [40.756398556084,-73.986392956953],
    [40.756013306291,-73.986522368165],
    [40.756098045061,-73.986718944677],
    [40.756235958166,-73.986616133160],
    [40.756232352471,-73.986607769767],
    [40.756352618911,-73.986518114497],
    [40.756428214227,-73.986461758779],
    [40.756411806143,-73.986423694206],
]
const TOWER_RING := [
    [40.755727325415,-73.986613566134],
    [40.755199869704,-73.986785567859],
    [40.755272417033,-73.986958622946],
    [40.755381257805,-73.987218253054],
    [40.755761416692,-73.986942654109],
    [40.755841074244,-73.986884904759],
    [40.755796137579,-73.986777711978],
    [40.755788208258,-73.986758797013],
]

const GLAZING := """
shader_type spatial;
render_mode cull_disabled;

uniform vec4 pane : source_color;
uniform vec4 frame_tint : source_color;
uniform vec2 bay = vec2(1.48, 3.78);
uniform float sill = .15;

void fragment() {
    vec2 grid = UV / bay;
    vec2 footprint = fwidth(grid);
    vec2 pixel = min(footprint,vec2(.18));
    float detail = 1.0-smoothstep(.15,.55,max(footprint.x,footprint.y));
    vec2 edge = abs(fract(grid)-.5);
    float vjoint = smoothstep(.474-pixel.x,.49+pixel.x,edge.x);
    float hband = 1.0-smoothstep(sill-pixel.y,sill+pixel.y,fract(grid.y));
    vec2 cell = floor(grid);
    float quiet = fract(sin(dot(cell,vec2(79.17,183.17)))*8391.33);
    vec3 glass = pane.rgb * (.98+(quiet-.5)*.21*detail);
    float seam = mix(.12,max(vjoint,hband*.85),detail);
    ALBEDO = mix(glass,frame_tint.rgb,seam);
    ROUGHNESS = mix(.39,.64,seam);
    METALLIC = mix(.10,.05,seam);
}
"""
static var _glass_shader: Shader


static func build(root: Node3D, project: Callable, ground_at: Callable) -> void:
    var one := _place(root,project,ground_at,ONE_RING,"OneTimesSquare",
        "One Times Square","1022581",ONE_SOURCE,ONE_ROOF_M,337.0)
    if not one.is_empty():
        _one_times_square(one.node,one.ring)
    var seven := _place(root,project,ground_at,TOWER_RING,"TimesSquareTower",
        "7 Times Square","1086069",TOWER_SOURCE,TOWER_TOP_M,687.61)
    if not seven.is_empty():
        _times_square_tower(seven.node,seven.ring)


static func _place(root: Node3D, project: Callable, ground_at: Callable, coordinates: Array,
        node_name: String, display_name: String, bin: String, source: String, height: float,
        oti_roof_ft: float) -> Dictionary:
    var footprint := PackedVector2Array()
    for pair: Array in coordinates:
        var anchor: Vector3 = project.call(float(pair[0]),float(pair[1]))
        footprint.append(Vector2(anchor.x,anchor.z))
    var origin := _mean(footprint)
    var ground: float = ground_at.call(origin.x,origin.y)
    if not is_finite(ground):
        return {}
    var exterior := Node3D.new()
    exterior.name = node_name
    root.add_child(exterior)
    exterior.global_position = Vector3(origin.x,ground,origin.y)
    exterior.set_meta("display_name",display_name)
    exterior.set_meta("source_url",source)
    exterior.set_meta("footprint_source",FOOTPRINT_SOURCE)
    exterior.set_meta("footprint_xz",footprint)
    exterior.set_meta("nyc_bin",bin)
    exterior.set_meta("roof_height_m",height)
    exterior.set_meta("oti_roof_height_ft",oti_roof_ft)
    var ring := PackedVector2Array()
    for point in footprint:
        ring.append(point-origin)
    return {"node":exterior,"ring":ring}


static func _one_times_square(exterior: Node3D, ring: PackedVector2Array) -> void:
    var north_face := (ring[6]+ring[0])*.5
    var deck_axis := (ring[0]-ring[6]).normalized()
    var north := Vector2(deck_axis.y,-deck_axis.x)
    if north.dot(north_face-_mean(ring))<0.0:
        north = -north
    var lower_glass := _glass(Color("#485e64"),Color("#465054"),Vector2(STORE_BAY_M,3.8),.12)
    var smoked_glass := _glass(Color("#3a4b54"),Color("#62666a"),Vector2(1.44,3.72),.10)
    var metal := _paint(Color("#494f53"),.48)
    var roof := _paint(Color("#73777a"),.69)
    _level(exterior,"StreetGlazing",ring,-.65,7.85,lower_glass)
    _broadway_storefront(exterior,ring)
    _level(exterior,"MetalSill",ring,7.85,8.48,metal)
    _level(exterior,"GlazedWedge",ring,8.48,77.9,smoked_glass)
    var upper := _clip(ring,north,10.4)
    _level(exterior,"NorthTerraceRoof",ring,77.9,78.55,roof)
    _level(exterior,"RearTower",upper,78.55,102.7,smoked_glass)
    var crown := _scaled(upper,.86)
    _level(exterior,"RoofSetback",crown,102.7,ONE_ROOF_M,metal)

    var dark_screen := _paint(Color("#252a2f"),.60)
    var inactive_panels: Array[Transform3D] = []
    _screen(inactive_panels,ring[6],ring[0],north,.49,9.1,70.3,.86)
    _screen(inactive_panels,ring[0],ring[1],_outward(ring,0),.19,14.4,60.9,.30)
    _screen(inactive_panels,ring[0],ring[1],_outward(ring,0),.19,62.2,72.3,.31)
    var north_upper := _edge_facing(upper,north)
    _screen(inactive_panels,upper[north_upper],upper[(north_upper+1)%upper.size()],north,.51,
        87.6,100.1,.83)
    _box_batch(exterior,"DormantDisplayPanels",inactive_panels,dark_screen,0.0)

    var skywalk: Array[Transform3D] = []
    var parapet: Array[Transform3D] = []
    var reach := 55.0*.3048
    var deck_span := (ring[0]-ring[6]).length()*.96
    var deck_front := north_face+north*reach
    var along := (north_face+deck_front)*.5
    skywalk.append(_box_at(along,78.25,deck_axis,Vector3(deck_span,.74,reach+.18)))
    for side: float in [-1,1]:
        parapet.append(_box_at(along+deck_axis*side*(deck_span*.5-.07),79.04,deck_axis,
            Vector3(.075,.96,reach)))
    parapet.append(_box_at(deck_front-north*.05,79.04,deck_axis,Vector3(deck_span,.96,.08)))
    _box_batch(exterior,"SkywalkMetal",skywalk,metal,0.0)
    _box_batch(exterior,"SkywalkGlass",parapet,_paint(Color("#74949a"),.32),0.0)

    var mast_at := _mean(crown)
    var mast_height := 139.0*.3048
    var pole := CylinderMesh.new()
    pole.top_radius = .14
    pole.bottom_radius = .29
    pole.height = mast_height
    pole.radial_segments = 8
    pole.rings = 0
    pole.material = _paint(Color("#9ca7a9"),.43)
    _mesh(exterior,"BallMast",pole).position = Vector3(mast_at.x,ONE_ROOF_M+mast_height*.5,mast_at.y)
    var ball := SphereMesh.new()
    ball.radius = 12.5*.3048*.5
    ball.height = ball.radius*2.0
    ball.radial_segments = 14
    ball.rings = 7
    ball.material = _paint(Color("#bed4da"),.35)
    _mesh(exterior,"ConstellationBall",ball).position = Vector3(mast_at.x,ONE_ROOF_M+3.12,mast_at.y)


static func _broadway_storefront(exterior: Node3D,ring: PackedVector2Array) -> void:
    var fins: Array[Transform3D] = []
    # The Broadway face and the two short returns at its plaza end.
    for index: int in [0,6,7]:
        var a := ring[index]
        var b := ring[(index+1)%ring.size()]
        var axis := (b-a).normalized()
        var outward := _outward(ring,index)
        var span := a.distance_to(b)
        for bay in range(1,floori((span-.19)/STORE_BAY_M)+1):
            var at := a+axis*float(bay)*STORE_BAY_M+outward*.043
            fins.append(_box_at(at,3.98,axis,Vector3(.107,7.57,.113)))
        for transom: Vector2 in [Vector2(.29,.215),Vector2(3.88,.173)]:
            var at := (a+b)*.5+outward*.047
            fins.append(_box_at(at,transom.x,axis,Vector3(span-.035,transom.y,.118)))
    _box_batch(exterior,"BroadwayStorefrontFins",fins,_paint(Color("#31393d"),.48),96.0)
    exterior.set_meta("street_detail_source",ONE_FIN_SOURCE)

static func _times_square_tower(exterior: Node3D, ring: PackedVector2Array) -> void:
    var podium := _glass(Color("#405960"),Color("#7a817d"),Vector2(2.23,4.14),.12)
    var blue := _glass(Color("#345c74"),Color("#8094a0"),Vector2(1.47,4.115),.09)
    var crown_glass := _glass(Color("#486075"),Color("#85939b"),Vector2(1.56,4.115),.12)
    var stone := _paint(Color("#777678"),.69)
    _level(exterior,"StreetGlazing",ring,-.65,6.65,podium)
    _level(exterior,"BroadwayPodium",ring,6.65,17.4,blue)
    _level(exterior,"PodiumCoping",ring,17.4,18.05,stone)
    var tower := _scaled(ring,.862)
    _level(exterior,"CurtainWall",tower,18.05,TOWER_ROOF_M,blue)

    var crown := _scaled(ring,.778)
    var northwest := Vector2(-.58,-.82).normalized()
    var min_proj := INF
    var max_proj := -INF
    for point in crown:
        var bias := point.dot(northwest)
        min_proj = minf(min_proj,bias)
        max_proj = maxf(max_proj,bias)
    var slopes := PackedFloat32Array()
    for point in crown:
        slopes.append(lerpf(TOWER_ROOF_M+2.35,TOWER_TOP_M,
            inverse_lerp(min_proj,max_proj,point.dot(northwest))))
    _shell(exterior,"SlopedGlassCrown",crown,TOWER_ROOF_M,slopes,crown_glass)

    var braces: Array[Transform3D] = []
    for wall: int in [0,4,7]:
        var a := tower[wall]
        var b := tower[(wall+1)%tower.size()]
        if a.distance_to(b)<6.0:
            continue
        var n := _outward(tower,wall)*.075
        var left := a.lerp(b,.13)+n
        var right := a.lerp(b,.36)+n if wall==0 else a.lerp(b,.75)+n
        var low := 22.0
        for bay in 9:
            var y := low+float(bay)*19.8
            var start := left if bay%2==0 else right
            var end := right if bay%2==0 else left
            braces.append(_between(Vector3(start.x,y,start.y),
                Vector3(end.x,y+19.81,end.y),Vector2(.23,.16)))
    _box_batch(exterior,"FacadeDiagonals",braces,_paint(Color("#7492a1"),.47),340.0)

    var dormant: Array[Transform3D] = []
    _screen(dormant,ring[4],ring[5],_outward(ring,4),.52,10.4,16.9,.88)
    _screen(dormant,ring[5],ring[6],_outward(ring,5),.49,8.2,15.9,.82)
    _box_batch(exterior,"DormantPodiumDisplays",dormant,_paint(Color("#30363d"),.60),0.0)


static func _mean(ring: PackedVector2Array) -> Vector2:
    var center := Vector2.ZERO
    for point in ring:
        center += point
    return center/float(ring.size())


static func _scaled(ring: PackedVector2Array, ratio: float) -> PackedVector2Array:
    var center := _mean(ring)
    var inset := PackedVector2Array()
    for point in ring:
        inset.append(center+(point-center)*ratio)
    return inset


static func _outward(ring: PackedVector2Array,index: int) -> Vector2:
    var a := ring[index]
    var b := ring[(index+1)%ring.size()]
    var edge := (b-a).normalized()
    var normal := Vector2(-edge.y,edge.x)
    return normal if normal.dot((a+b)*.5-_mean(ring))>0.0 else -normal


static func _edge_facing(ring: PackedVector2Array, heading: Vector2) -> int:
    var index := 0
    var closest := -INF
    for i in ring.size():
        var score := _outward(ring,i).dot(heading)
        if score>closest:
            closest = score
            index = i
    return index


static func _clip(ring: PackedVector2Array,normal: Vector2,line: float) -> PackedVector2Array:
    var result := PackedVector2Array()
    for i in ring.size():
        var a := ring[i]
        var b := ring[(i+1)%ring.size()]
        var from := a.dot(normal)-line
        var to := b.dot(normal)-line
        if from<=0.0:
            result.append(a)
        if (from<=0.0)!=(to<=0.0):
            result.append(a.lerp(b,from/(from-to)))
    return result


static func _level(exterior: Node3D, label: String, ring: PackedVector2Array, bottom: float,
        top: float, surface: Material) -> void:
    var roof := PackedFloat32Array()
    roof.resize(ring.size())
    roof.fill(top)
    _shell(exterior,label,ring,bottom,roof,surface)


static func _shell(exterior: Node3D, label: String, ring: PackedVector2Array, bottom: float,
        roof: PackedFloat32Array, surface: Material) -> void:
    var skin := SurfaceTool.new()
    skin.begin(Mesh.PRIMITIVE_TRIANGLES)
    skin.set_material(surface)
    for i in ring.size():
        var n := (i+1)%ring.size()
        var a := ring[i]
        var b := ring[n]
        var span := a.distance_to(b)
        var normal := _outward(ring,i)
        var lo := Vector3(a.x,bottom,a.y)
        var ro := Vector3(b.x,bottom,b.y)
        var up := Vector3(a.x,roof[i],a.y)
        var rp := Vector3(b.x,roof[n],b.y)
        var facing := Vector3(normal.x,0,normal.y)
        var p := Vector2(0,bottom)
        var q := Vector2(span,bottom)
        var r := Vector2(span,roof[n])
        var s := Vector2(0,roof[i])
        if (ro-lo).cross(up-lo).dot(facing)<0.0:
            _triangle(skin,lo,ro,up,p,q,s,facing)
            _triangle(skin,ro,rp,up,q,r,s,facing)
        else:
            _triangle(skin,lo,up,ro,p,s,q,facing)
            _triangle(skin,ro,up,rp,q,s,r,facing)
    var triangles := Geometry2D.triangulate_polygon(ring)
    for i in range(0,triangles.size(),3):
        var a := triangles[i]
        var b := triangles[i+1]
        var c := triangles[i+2]
        var p := ring[a]
        var q := ring[b]
        var r := ring[c]
        _triangle(skin,Vector3(p.x,roof[a],p.y),Vector3(q.x,roof[b],q.y),Vector3(r.x,roof[c],r.y),
            p,q,r,Vector3.UP)
    _mesh(exterior,label,skin.commit())


static func _triangle(skin: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, p: Vector2,
        q: Vector2, r: Vector2, normal: Vector3) -> void:
    skin.set_normal(normal)
    skin.set_uv(p)
    skin.add_vertex(a)
    skin.set_uv(q)
    skin.add_vertex(b)
    skin.set_uv(r)
    skin.add_vertex(c)


static func _glass(pane: Color, frame_tint: Color, bay: Vector2, sill: float) -> ShaderMaterial:
    if _glass_shader == null:
        _glass_shader = Shader.new()
        _glass_shader.code = GLAZING
    var glass := ShaderMaterial.new()
    glass.shader = _glass_shader
    glass.set_shader_parameter("pane",pane)
    glass.set_shader_parameter("frame_tint",frame_tint)
    glass.set_shader_parameter("bay",bay)
    glass.set_shader_parameter("sill",sill)
    return glass


static func _paint(tint: Color, roughness: float) -> StandardMaterial3D:
    var paint := StandardMaterial3D.new()
    paint.albedo_color = tint
    paint.roughness = roughness
    paint.cull_mode = BaseMaterial3D.CULL_DISABLED
    return paint


static func _mesh(parent: Node3D, label: String, mesh: Mesh) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.name = label
    visual.mesh = mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    return visual


static func _screen(boxes: Array[Transform3D], a: Vector2, b: Vector2, outward: Vector2,
        slide: float, bottom: float, top: float, share: float) -> void:
    var center := a.lerp(b,slide)+outward*.11
    boxes.append(_box_at(center,(top+bottom)*.5,(b-a).normalized(),
        Vector3(a.distance_to(b)*share,top-bottom,.21)))


static func _box_at(at: Vector2, y: float, axis: Vector2, size: Vector3) -> Transform3D:
    var across := Vector3(axis.x,0,axis.y)
    var frame := Basis(across,Vector3.UP,across.cross(Vector3.UP))
    return Transform3D(frame.scaled_local(size),Vector3(at.x,y,at.y))


static func _between(a: Vector3,b: Vector3, size: Vector2) -> Transform3D:
    var forward := b-a
    return Transform3D(Basis.looking_at(forward,Vector3.UP).scaled_local(
        Vector3(size.x,size.y,forward.length())),(a+b)*.5)


static func _box_batch(exterior: Node3D, label: String, boxes: Array[Transform3D], paint: Material,
        range_end: float) -> void:
    if boxes.is_empty():
        return
    var box := BoxMesh.new()
    box.size = Vector3.ONE
    box.material = paint
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = box
    batch.instance_count = boxes.size()
    for i in boxes.size():
        batch.set_instance_transform(i,boxes[i])
    var visual := MultiMeshInstance3D.new()
    visual.name = label
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    visual.visibility_range_end = range_end
    exterior.add_child(visual)
