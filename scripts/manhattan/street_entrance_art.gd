extends RefCounted
## Lightweight street furniture at public station entrances. No photos bundled.

const CORTLANDT_STEPS := ["row-hfs7_e66a~57ic","row-ma73~3htz.pk28"]
const HUDSON_STEPS := ["row-u3tn-v62t_6dzi","row-n36c.75k5_yhfb"]
const BATTERY_DOORS := ["row-edw6_mqhr-krcs","row-fjn7.seie~xpcm"]
const TIMES_SQUARE_PLAZA_STAIR := "row-3h8h~js4r~gixc"
const PLAZA_CANOPY_FRONT := .39
const PLAZA_CANOPY_OVERHANG := .40
const PLAZA_CANOPY_TOP := 3.28
const IRON := Color("#30493f")
const GRANITE := Color("#918d83")
const STAINLESS := Color("#b8c2c2")
const GLASS := Color(.57,.76,.75,.32)
const SIGN := Color("#222629")
const WHITE := Color("#faf6eb")
const PLAZA_PAVERS := """
shader_type spatial;
render_mode cull_disabled;

uniform vec4 darker : source_color = vec4(.29, .31, .32, 1.0);
uniform vec4 lighter : source_color = vec4(.39, .415, .423, 1.0);

void fragment() {
    vec2 grid = UV / vec2(.74, .44);
    grid.x += .5 * mod(floor(grid.y), 2.0);
    vec2 from_center = abs(fract(grid) - .5);
    vec2 width = fwidth(grid);
    vec2 joints = smoothstep(vec2(.478) - width, vec2(.493) + width, from_center);
    float joint = max(joints.x, joints.y);
    float tonal_shift = step(.58, fract(sin(dot(floor(grid), vec2(12.9898, 78.233))) * 43758.5453));
    vec2 pitch = vec2(.27, 1.32);
    float disk_distance = length((fract(UV / pitch) - .5) * pitch);
    float inset = 1.0 - smoothstep(.008, .015 + fwidth(disk_distance), disk_distance);
    inset *= 1.0 - smoothstep(.013, .033, fwidth(UV.x) + fwidth(UV.y));
    vec3 concrete = mix(darker.rgb, lighter.rgb, tonal_shift) * (1.0 - joint * .40);
    ALBEDO = mix(concrete, vec3(.51, .54, .55), inset * .88);
    METALLIC = inset * .70;
    ROUGHNESS = mix(.91, .42, inset);
    ALPHA = (1.0 - smoothstep(4.5, 6.3, abs(UV.x)))
        * smoothstep(.18, .64, UV.y) * (1.0 - smoothstep(6.6, 8.6, UV.y));
}
"""

var _root: Node3D
var _boxes := {}
var _body: StaticBody3D

static func style(entry: Dictionary) -> String:
    var id := String(entry.get("id",""))
    if id in CORTLANDT_STEPS: return "cortlandt_glass"
    if id in HUDSON_STEPS: return "hudson_canopy"
    if id in BATTERY_DOORS: return "battery_control_house"
    if id == TIMES_SQUARE_PLAZA_STAIR and entry.get("kind","") == "Stair": return "times_square_plaza"
    if entry.get("stop_id","") == "137" and entry.get("kind","") == "Stair":
        return "chambers_iron"
    return ""

func build(parent: Node3D, kind: String, width: float, throat: float, primary_house: bool,
        ground_at: Callable = Callable()) -> void:
    _root = Node3D.new()
    _root.name = "StreetFrontage"
    _root.set_meta("finish",kind)
    parent.add_child(_root)
    match kind:
        "cortlandt_glass": _cortlandt(width,throat)
        "chambers_iron": _chambers(width,throat)
        "battery_control_house": _battery(width,throat,primary_house)
        "hudson_canopy": _hudson(width,throat)
        "times_square_plaza":
            _times_square_plaza(width,throat)
            if ground_at.is_valid(): _plaza_approach_pavers(ground_at)
    _commit()

func _cortlandt(width: float, throat: float) -> void:
    var length := maxf(2.2,throat)
    _rails(width,length,.52,GRANITE,GLASS,STAINLESS)
    var pillar := width+.36
    _box(Vector3(pillar,.935,.128),Vector3(.17,1.87,.22),STAINLESS,true)
    _box(Vector3(pillar,1.64,.237),Vector3(.57,.56,.04),SIGN)
    _text("WTC Cortlandt",Vector3(width+.43,1.382,.261),.79,38)
    _bullet("1",Vector3(pillar,1.704,.265),Color("#ee352e"),.185)
    _text("Downtown",Vector3(pillar,1.494,.261),.43,26)

func _chambers(width: float, throat: float) -> void:
    var length := maxf(2.2,throat)
    var x := width+.08
    for side: float in [-1,1]:
        _box(Vector3(side*x,.108,-length*.5),Vector3(.24,.216,length),GRANITE,true)
        _box(Vector3(side*x,1.057,-length*.5),Vector3(.11,.084,length+.06),IRON,true)
        _box(Vector3(side*x,.33,-length*.5),Vector3(.067,.052,length),IRON)
        var rails := maxi(3,roundi(length/.115))
        for i in range(rails+1):
            _box(Vector3(side*x,.642,-length*float(i)/rails),Vector3(.039,.79,.041),IRON)
        _box(Vector3(side*x,.56,-.02),Vector3(.121,1.12,.13),IRON,true)
    _box(Vector3(0,.74,-length-.06),Vector3(2*x+.13,1.36,.13),IRON,true)
    _post(-x-.13,-.055,2.52)
    _post(x+.13,-.055,2.52)
    _box(Vector3(0,1.935,-.057),Vector3(2.68,.475,.067),SIGN)
    _text("Chambers Street Station",Vector3(0,2.016,-.018),2.48,42)
    for i in 3:
        _bullet(str(i+1),Vector3(-.255+i*.255,1.84,-.011),Color("#ee352e"),.106)

func _battery(width: float, throat: float, primary: bool) -> void:
    var length := clampf(throat,3.2,6.4) if primary else 3.45
    var x := width+.28
    var buff := Color("#c9ae81")
    var stone := Color("#d0b995")
    var copper := Color("#53665b")
    for side: float in [-1,1]:
        _box(Vector3(side*x,.185,-length*.5),Vector3(.35,.37,length),Color("#5a5248"),true)
        _box(Vector3(side*x,.97,-length*.5),Vector3(.25,1.18,length),buff,true)
        _box(Vector3(side*x,2.79,-length*.5),Vector3(.25,.30,length),buff,true)
        _box(Vector3(side*x,2.52,-length*.5),Vector3(.32,.136,length+.10),stone)
        _box(Vector3(side*x,2.02,-length*.5),Vector3(.105,.84,length-.48),GLASS,true)
        for index in 3:
            var z := -.24-(length-.48)*float(index)*.5
            _box(Vector3(side*x,2.00,z),Vector3(.21,1.41,.16),stone,true)
        _box(Vector3(side*x,1.44,.13),Vector3(.41,2.88,.42),stone,true)
        for course in 8:
            _box(Vector3(side*x,.328+course*.30,.351),Vector3(.438,.022,.037),buff.darkened(.15))
        _beam(Vector3(side*(x+.21),3.01,.30),Vector3(0,3.78,.30),Vector2(.098,.14),stone)
        _beam(Vector3(side*(x+.21),3.01,-length-.24),Vector3(0,3.78,-length-.24),Vector2(.083,.11),copper)
        var a := Vector3(side*(x+.23),2.984,0)
        var b := Vector3(0,3.745,0)
        var ridge := Transform3D(Basis(Vector3.BACK,atan2(b.y-a.y,b.x-a.x)),(a+b)*.5+Vector3.FORWARD*length*.5)
        _box_with_basis(ridge,Vector3(a.distance_to(b),.082,length+.62),copper)
    _box(Vector3(0,2.788,.125),Vector3(x*2+.41,.31,.314),stone,true)
    _box(Vector3(0,2.575,.324),Vector3(1.75,.165,.029),SIGN)
    _text("Bowling Green",Vector3(0,2.575,.343),1.58,44)
    _disk(Vector3(0,3.28,.327),.206,stone)
    _disk(Vector3(0,3.28,.352),.137,buff.darkened(.25))

func _hudson(width: float, throat: float) -> void:
    var length := clampf(throat+1.35,7.1,10.0)
    var x := width+.54
    var lip := maxf(2.72,throat*.18+.9)
    _rails(width,length-1.1,.39,GRANITE,GLASS,STAINLESS)
    for j in 5:
        var z := .63-length*float(j)/4.0
        var span := x*(.94+.10*sin(PI*float(j)/4.0))
        var curve := PackedVector3Array()
        for i in 7:
            var n := float(i)/3.0-1.0
            curve.append(Vector3(span*n,lip+(1.25+.20*sin(PI*float(j)/4.0))*(1.0-n*n),z))
        for i in range(1,curve.size()):
            var a := curve[i-1]
            var b := curve[i]
            _beam(a,b,Vector2(.067,.095),STAINLESS)
            if j < 4:
                var roof := Transform3D(Basis(Vector3.BACK,atan2((b-a).y,(b-a).x)),
                    (a+b)*.5+Vector3(0,-.016,-length*.125))
                _box_with_basis(roof,Vector3(a.distance_to(b)-.035,.018,length*.25-.026),GLASS)
        for side: float in [-1,1]:
            var px := side*span
            _box(Vector3(px,lip*.5,z),Vector3(.106,lip,.13),STAINLESS,true)
            if j < 4:
                _beam(Vector3(px,lip,z),Vector3(px,lip,z-length*.25),Vector2(.066,.079),STAINLESS)
    _box(Vector3(0,2.42,.614),Vector3(3.0,.35,.068),SIGN)
    _text("34 St–Hudson Yards",Vector3(-.165,2.435,.658),2.41,49)
    _bullet("7",Vector3(1.28,2.435,.663),Color("#b933ad"),.119)

static func plaza_canopy_depth(throat: float) -> float:
    return clampf(throat,2.50,6.15)


func _times_square_plaza(width: float, throat: float) -> void:
    var steel := Color("#25282d")
    var casing := Color("#14171b")
    var half := width+PLAZA_CANOPY_OVERHANG
    var depth := plaza_canopy_depth(throat)
    var front := PLAZA_CANOPY_FRONT
    _rails(width,maxf(2.2,throat),.32,Color("#484b51"),GLASS,STAINLESS)
    for side: float in [-1,1]:
        for z: float in [.16,-depth+.18]:
            _box(Vector3(side*(width+.27),1.46,z),Vector3(.19,2.92,.22),steel,true)
        _box(Vector3(side*(half-.062),3.02,(front-depth)*.5),Vector3(.124,.38,front+depth),casing)
    _box(Vector3(0,3.015,front-.069),Vector3(half*2,.412,.138),casing)
    _box(Vector3(0,2.83,-depth+.053),Vector3(half*2,.15,.11),steel)
    _plaza_glass_roof(half-.084,depth-.08,front-.13,steel)
    _text("Times Square–42 Street",Vector3(-1.04,3.084,front+.008),1.25,52)
    _text("Subway Station",Vector3(-1.22,2.950,front+.008),.89,47)
    var badges := "NQRWS1237"
    for i in badges.length():
        var color := Color("#fccc0a") if i<4 else Color("#808183") if i==4 else Color("#ee352e") if i<8 else Color("#b933ad")
        var ink := Color("#1b1b19") if i<4 else WHITE
        _bullet(badges[i],Vector3(-.25+i*.237,3.015,front+.018),color,.103,ink)


func _plaza_glass_roof(half: float, depth: float, front: float, steel: Color) -> void:
    const ACROSS := 4
    const ALONG := 6
    var grid: Array[PackedVector3Array] = []
    for row in ALONG+1:
        var points := PackedVector3Array()
        for column in ACROSS+1:
            points.append(Vector3(lerpf(-half,half,float(column)/ACROSS),
                PLAZA_CANOPY_TOP-.16+.095*float((row+column)%2),lerpf(front,-depth,float(row)/ALONG)))
        grid.append(points)
    var panes := SurfaceTool.new()
    panes.begin(Mesh.PRIMITIVE_TRIANGLES)
    for row in ALONG:
        for column in ACROSS:
            var a := grid[row][column]
            var b := grid[row][column+1]
            var c := grid[row+1][column]
            var d := grid[row+1][column+1]
            var diagonal := Vector2(.051,.102)
            _beam(a,b,Vector2(.065,.13),steel)
            _beam(a,c,Vector2(.067,.12),steel)
            if row==ALONG-1: _beam(c,d,Vector2(.065,.13),steel)
            if column==ACROSS-1: _beam(b,d,Vector2(.067,.12),steel)
            var rim := Vector3.DOWN*.026
            if (row+column)%2==0:
                _beam(a,d,diagonal,steel)
                for point: Vector3 in [a,b,d,a,d,c]: panes.add_vertex(point+rim)
            else:
                _beam(b,c,diagonal,steel)
                for point: Vector3 in [a,b,c,b,d,c]: panes.add_vertex(point+rim)
    panes.generate_normals()
    var glass := MeshInstance3D.new()
    glass.name = "CanopyGlass"
    glass.mesh = panes.commit()
    glass.material_override = _finish(Color(.66,.79,.84,.40))
    glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    glass.visibility_range_end = 88.0
    _root.add_child(glass)
    _plaza_downlight(grid[2][2].lerp(grid[3][2],.54)-Vector3.UP*.052,steel)


func _plaza_downlight(at: Vector3, steel: Color) -> void:
    var fixture := Node3D.new()
    fixture.name = "CanopyDownlight"
    fixture.position = at
    _root.add_child(fixture)
    var finish := StandardMaterial3D.new()
    finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    finish.albedo_color = Color("#ffe2ac")
    const HOUSING_HEIGHT := .22
    for spec: Array in [["Housing",.055,HOUSING_HEIGHT,-HOUSING_HEIGHT*.5,_finish(steel)],
            ["Lens",.039,.009,-HOUSING_HEIGHT-.002,finish]]:
        var cylinder := CylinderMesh.new()
        cylinder.top_radius = spec[1]
        cylinder.bottom_radius = spec[1]
        cylinder.height = spec[2]
        cylinder.radial_segments = 12
        cylinder.rings = 0
        var part := MeshInstance3D.new()
        part.name = spec[0]
        part.position.y = spec[3]
        part.mesh = cylinder
        part.material_override = spec[4]
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        part.visibility_range_end = 34.0
        fixture.add_child(part)


func _plaza_approach_pavers(ground_at: Callable) -> void:
    # Keep the treatment on the street side of the threshold. No new floor or obstacle.
    const ACROSS := 18
    const ALONG := 12
    var grid: Array[PackedVector3Array] = []
    for row in ALONG+1:
        var points := PackedVector3Array()
        for column in ACROSS+1:
            var local := Vector3(lerpf(-6.3,6.3,float(column)/ACROSS),0,lerpf(.18,8.6,float(row)/ALONG))
            var world := _root.to_global(local)
            var grade: float = ground_at.call(world.x,world.z)
            var offset := grade-world.y
            local.y = offset+.072 if absf(offset)<.26 else INF
            points.append(local)
        grid.append(points)
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var has_surface := false
    for row in ALONG:
        for column in ACROSS:
            var a := grid[row][column]
            var b := grid[row][column+1]
            var c := grid[row+1][column]
            var d := grid[row+1][column+1]
            if not (a.is_finite() and b.is_finite() and c.is_finite() and d.is_finite()): continue
            has_surface = true
            for corner: Vector3 in [a,c,b,b,c,d]:
                surface.set_uv(Vector2(corner.x,corner.z))
                surface.add_vertex(corner)
    if not has_surface: return
    surface.generate_normals()
    var mesh := surface.commit()
    var shader := Shader.new()
    shader.code = PLAZA_PAVERS
    var finish := ShaderMaterial.new()
    finish.shader = shader
    var paving := MeshInstance3D.new()
    paving.name = "PlazaPavers"
    paving.mesh = mesh
    paving.material_override = finish
    paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    paving.visibility_range_end = 42.0
    _root.add_child(paving)


func _rails(width: float, length: float, curb: float, stone: Color, glass: Color, steel: Color) -> void:
    var span := maxf(1.0,length)
    for side: float in [-1,1]:
        var x := side*(width+.155)
        _box(Vector3(x,curb*.5,-span*.5),Vector3(.30,curb,span+.04),stone,true)
        _box(Vector3(x,curb+.289,-span*.5),Vector3(.039,.588,span),glass,true)
        _box(Vector3(x,curb+.583,-span*.5),Vector3(.078,.055,span+.03),steel)
        for i in range(ceili(span/1.23)+1):
            var z := -span*float(i)/ceili(span/1.23)
            _box(Vector3(x,curb+.267,z),Vector3(.062,.55,.061),steel)
    _box(Vector3(0,curb*.5,-span-.148),Vector3(width*2+.61,curb,.27),stone,true)
    _box(Vector3(0,curb+.29,-span-.148),Vector3(width*2+.57,.57,.044),glass,true)
    _box(Vector3(0,curb+.583,-span-.148),Vector3(width*2+.61,.078,.052),steel)

func _post(x: float,z: float,top: float) -> void:
    _box(Vector3(x,top*.5,z),Vector3(.091,top,.091),IRON,true)
    var shape := SphereMesh.new()
    shape.radius = .102
    shape.height = .204
    shape.radial_segments = 12
    shape.rings = 6
    var globe := MeshInstance3D.new()
    globe.mesh = shape
    globe.material_override = _finish(Color("#89a481"))
    globe.position = Vector3(x,top,z)
    globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _root.add_child(globe)

func _bullet(letter: String, at: Vector3, color: Color, radius: float, ink := WHITE) -> void:
    _disk(at,radius,color)
    _text(letter,at+Vector3.BACK*.014,radius*1.34,58,ink)

func _disk(at: Vector3, radius: float, color: Color) -> void:
    var shape := CylinderMesh.new()
    shape.top_radius = radius
    shape.bottom_radius = radius
    shape.height = .021
    shape.radial_segments = 16
    var disk := MeshInstance3D.new()
    disk.rotation.x = PI*.5
    disk.position = at
    disk.mesh = shape
    disk.material_override = _finish(color)
    disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _root.add_child(disk)

func _text(copy: String, at: Vector3, width: float, font_size: int, ink := WHITE) -> void:
    var text := Label3D.new()
    text.text = copy
    text.font = ThemeDB.get_fallback_font()
    text.font_size = font_size
    text.pixel_size = minf(.0049,width/maxf(1.,text.font.get_string_size(copy,
        HORIZONTAL_ALIGNMENT_LEFT,-1.,font_size).x))
    text.position = at
    text.modulate = ink
    text.outline_size = 0
    text.double_sided = false
    text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    text.visibility_range_end = 58.0
    _root.add_child(text)

func _beam(a: Vector3,b: Vector3,shape: Vector2,color: Color) -> void:
    var ahead := (b-a).normalized()
    if ahead.is_zero_approx(): return
    var normal := Vector3.UP if absf(ahead.y)<.98 else Vector3.RIGHT
    var axes := Basis.looking_at(ahead,normal)
    _box_with_basis(Transform3D(axes,(a+b)*.5),Vector3(shape.x,shape.y,a.distance_to(b)),color)

func _box(at: Vector3, size: Vector3, color: Color, solid := false) -> void:
    var transform := Transform3D(Basis.IDENTITY,at)
    _box_with_basis(transform,size,color)
    if not solid: return
    if _body == null:
        _body = StaticBody3D.new()
        _body.name = "FrontageCollider"
        _body.collision_layer = 1
        _body.collision_mask = 0
        _root.add_child(_body)
    var shape := BoxShape3D.new()
    shape.size = size
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.transform = transform
    _body.add_child(collider)

func _box_with_basis(transform: Transform3D, size: Vector3, color: Color) -> void:
    if not _boxes.has(color): _boxes[color] = []
    _boxes[color].append(transform.scaled_local(size))

func _finish(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = .22 if color.a<1.0 else .81
    if color.a<1.0:
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material

func _commit() -> void:
    for color: Color in _boxes:
        var source := BoxMesh.new()
        source.size = Vector3.ONE
        source.material = _finish(color)
        var geometry := MultiMesh.new()
        geometry.transform_format = MultiMesh.TRANSFORM_3D
        geometry.mesh = source
        var transforms: Array = _boxes[color]
        geometry.instance_count = transforms.size()
        for i in transforms.size(): geometry.set_instance_transform(i,transforms[i])
        var view := MultiMeshInstance3D.new()
        view.multimesh = geometry
        view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        view.visibility_range_end = 88.0
        view.visibility_range_end_margin = 12.0
        _root.add_child(view)
