extends RefCounted
## Lightweight street furniture at public station entrances. No photos bundled.

const CORTLANDT_STEPS := ["row-hfs7_e66a~57ic","row-ma73~3htz.pk28"]
const HUDSON_STEPS := ["row-u3tn-v62t_6dzi","row-n36c.75k5_yhfb"]
const BATTERY_DOORS := ["row-edw6_mqhr-krcs","row-fjn7.seie~xpcm"]
const IRON := Color("#30493f")
const GRANITE := Color("#918d83")
const STAINLESS := Color("#b8c2c2")
const GLASS := Color(.57,.76,.75,.32)
const SIGN := Color("#222629")
const WHITE := Color("#faf6eb")

var _root: Node3D
var _boxes := {}
var _body: StaticBody3D

static func style(entry: Dictionary) -> String:
    var id := String(entry.get("id",""))
    if id in CORTLANDT_STEPS: return "cortlandt_glass"
    if id in HUDSON_STEPS: return "hudson_canopy"
    if id in BATTERY_DOORS: return "battery_control_house"
    if entry.get("stop_id","") == "137" and entry.get("kind","") == "Stair":
        return "chambers_iron"
    return ""

func build(parent: Node3D, kind: String, width: float, throat: float, primary_house: bool) -> void:
    _root = Node3D.new()
    _root.name = "StreetFrontage"
    _root.set_meta("finish",kind)
    parent.add_child(_root)
    match kind:
        "cortlandt_glass": _cortlandt(width,throat)
        "chambers_iron": _chambers(width,throat)
        "battery_control_house": _battery(width,throat,primary_house)
        "hudson_canopy": _hudson(width,throat)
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

func _bullet(letter: String, at: Vector3, color: Color, radius: float) -> void:
    _disk(at,radius,color)
    _text(letter,at+Vector3.BACK*.014,radius*1.34,58)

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

func _text(copy: String, at: Vector3, width: float, font_size: int) -> void:
    var text := Label3D.new()
    text.text = copy
    text.font = ThemeDB.get_fallback_font()
    text.font_size = font_size
    text.pixel_size = minf(.0049,width/maxf(1.,text.font.get_string_size(copy,
        HORIZONTAL_ALIGNMENT_LEFT,-1.,font_size).x))
    text.position = at
    text.modulate = WHITE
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
