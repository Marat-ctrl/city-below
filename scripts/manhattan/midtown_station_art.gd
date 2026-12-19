extends RefCounted

const PENN := "128"
const TIMES := "127"
const PENN_STEEL := Color("#39484c")
const TIMES_STEEL := Color("#365848")
const PENN_FLOOR := "penn_banded_floor"
const TIMES_STRIPE := "times_track_warning"
const GLAZE := "varick_glaze"
const FRIEZE := "varick_frieze"
const PANEL_PITCH := 1.524

const FLOOR := """
shader_type spatial;
varying vec2 grid;
varying vec4 tint;

void vertex() {
    grid = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}

void fragment() {
    vec2 p = (grid+vec2(.064,.12))/vec2(.438,.468);
    vec2 cuts = abs(fract(p+.5)-.5);
    float antialias = min(max(fwidth(p.x),fwidth(p.y)),.09);
    float joint = smoothstep(.022-antialias*.25,.023+antialias,min(cuts.x,cuts.y));
    float longitudinal = 1.-step(.50,abs(floor(p.x-.11)-1.));
    float tie = 1.-step(.50,abs(mod(floor(p.y),12.)-5.));
    float hatch = max(longitudinal,tie*step(abs(grid.x),1.18)*.64);
    float warm_gray = mix(1.05,.68,hatch);
    float mottling = fract(sin(dot(floor(p+.5),vec2(79.61,181.23)))*19061.);
    ALBEDO = tint.rgb*mix(.58,warm_gray*(.93+.1*mottling),joint);
    ROUGHNESS = .76;
}
"""

const STRIPES := """
shader_type spatial;
varying vec2 stripe_plane;
varying vec4 tint;
void vertex() {
    stripe_plane = VERTEX.zy*vec2(length(MODEL_MATRIX[2].xyz),length(MODEL_MATRIX[1].xyz));
    tint = COLOR;
}
void fragment() {
    float wave = (stripe_plane.x+stripe_plane.y*.82)/.238;
    float width = min(fwidth(wave),.34);
    float stripe = smoothstep(.25-width,.25+width,abs(fract(wave)-.5));
    ALBEDO = mix(tint.rgb,vec3(.69,.66,.59),stripe);
    ROUGHNESS = .68;
}
"""

static var _serif: SystemFont


static func surface_material(kind: String) -> Material:
    if kind not in [PENN_FLOOR,TIMES_STRIPE]:
        return null
    var shader := Shader.new()
    shader.code = FLOOR if kind==PENN_FLOOR else STRIPES
    var material := ShaderMaterial.new()
    material.shader = shader
    return material


static func penn_wall(kit: Node3D, side: int, x: float, y: float, span: float, a: float, b: float, deck: float) -> void:
    var length := b-a
    var middle := (a+b)*.5
    var wall := x-side*.079
    var high := span-.543
    kit._box("tile",Vector3(x-side*.047,y,middle),Vector3(.026,span-.024,length),Color("#e6e1d6"))
    kit._box(GLAZE,Vector3(wall,deck+.102,middle),Vector3(.022,.204,length),Color("#686560"))
    kit._box(FRIEZE,Vector3(wall,high,middle),Vector3(.026,.281,length),Color("#8c855b"))
    for dy: float in [-.145,.147]:
        kit._box(GLAZE,Vector3(wall-side*.013,high+dy,middle),Vector3(.021,.040,length),Color("#647f70"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    var tablets: Array[float] = []
    for n in range(ceili((a+4.4)/22.53),floori((b+4.4)/22.53)+1):
        var z := n*22.53-4.4
        if z<a+2.10 or z>b-2.10: continue
        tablets.append(z)
        var mid := Vector3(wall-side*.023,high-.014,z)
        var front := _tablet(kit,side,mid,Vector2(3.96,.598),Color("#683f30"),Color("#72877b"))
        _serif_label(kit,front,face,"PENNSYLVANIA",3.41,.349)
    for n in range(ceili((a+1.4)/14.30),floori((b+1.4)/14.30)+1):
        var z := n*14.30-1.4
        if z<a+.31 or z>b-.31: continue
        if tablets.any(func(tablet: float) -> bool: return absf(z-tablet)<2.33): continue
        var mid := Vector3(wall-side*.033,high,z)
        var front := _tablet(kit,side,mid,Vector2(.44,.304),Color("#654637"),Color("#7f8870"))
        _serif_label(kit,front,face,"P",.21,.212)


static func times_track_wall(kit: Node3D, side: int, outer: float, length: float) -> void:
    var face := Basis(Vector3.UP,-side*PI*.5)
    var wall := outer-side*.098
    var stripe_y := .831
    var high := 3.57
    kit._box(TIMES_STRIPE,Vector3(wall,stripe_y,0),Vector3(.017,.157,length-.028),Color("#aa5351"))
    var plain_edge := -.345*length if kit.global_basis.z.z<0.0 else .345*length
    var old_edge := -length*.5 if plain_edge>0 else length*.5
    var start := minf(plain_edge,old_edge)
    var end := maxf(plain_edge,old_edge)
    var middle := (start+end)*.5
    var historic_length := end-start
    kit._box(FRIEZE,Vector3(wall,high,middle),Vector3(.023,.274,historic_length),Color("#a38f5b"))
    for dy: float in [-.137,.137]:
        kit._box(GLAZE,Vector3(wall-side*.014,high+dy,middle),Vector3(.023,.045,historic_length),Color("#657f72"))
    for i in range(-floori(length/(2.0*PANEL_PITCH)),floori(length/(2.0*PANEL_PITCH))+1):
        var z := i*PANEL_PITCH
        kit._detail_box("metal",Vector3(wall-side*.025,2.117,z),Vector3(.037,3.55,.058),Color("#3a453c"))
        if i%3!=0 or z<start+.42 or z>end-.42: continue
        var at := Vector3(wall-side*.037,high-.012,z)
        _cross(kit,at,Vector2(.528,.475),Color("#769083"))
        _cross(kit,at-Vector3.RIGHT*side*.015,Vector2(.469,.417),Color("#aa8651"))
        _cross(kit,at-Vector3.RIGHT*side*.029,Vector2(.416,.373),Color("#394763"))
        _serif_label(kit,at-Vector3.RIGHT*side*.044,face,"T",.248,.266)


static func _cross(kit: Node3D, at: Vector3, size: Vector2, tint: Color) -> void:
    kit._detail_box(GLAZE,at,Vector3(.022,size.y*.573,size.x),tint)
    var end := size.y*.2135
    for rise: float in [-1,1]:
        kit._detail_box(GLAZE,at+Vector3.UP*rise*size.y*.39325,Vector3(.022,end,size.x*.673),tint)


static func column_sign(kit: Node3D, id: String, side: int, x: float, y: float, z: float, n: int) -> void:
    if id not in [PENN,TIMES] or n%2!=0:
        return
    var at := Vector3(x-side*.167,y+.225,z)
    kit._detail_box("wayfinding",at,Vector3(.024,.319,.224),Color("#22262b"))
    var face := Basis(Vector3.UP,-side*PI*.5)
    var label := kit._label(at-Vector3.RIGHT*side*.016,face,"34\nPenn\nStation" if id==PENN else "Times\nSquare",
        .00234,Color("#fffdf4"),34,"MidtownColumnFace") as Label3D
    label.outline_size = 0
    label.visibility_range_end = 31.0


static func _tablet(kit: Node3D, side: int, at: Vector3, size: Vector2, ink: Color, rim: Color) -> Vector3:
    kit._detail_box(GLAZE,at,Vector3(.037,size.y,size.x),rim)
    kit._detail_box(GLAZE,at-Vector3.RIGHT*side*.019,Vector3(.029,size.y-.040,size.x-.059),rim.darkened(.24))
    kit._detail_box(GLAZE,at-Vector3.RIGHT*side*.031,Vector3(.025,size.y-.078,size.x-.102),ink)
    return at-Vector3.RIGHT*side*.049


static func _serif_label(kit: Node3D, at: Vector3, face: Basis, text: String, max_width: float, max_height: float) -> void:
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _serif.font_weight = 400
    var pixels := _serif.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,45)
    var scale := minf(max_width/maxf(pixels.x,1.0),max_height/maxf(pixels.y*.69,1.0))
    var label := kit._label(at,face,text,scale,Color("#ede1bb"),45,"MidtownFaience") as Label3D
    label.font = _serif
    label.outline_size = 0
    label.visibility_range_end = 54.0
