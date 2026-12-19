extends RefCounted

const FRANKLIN := "136"
const CANAL := "135"
const FRANKLIN_STEEL := Color("#856844")
const CANAL_STEEL := Color("#b5ac98")
const MOSAIC := """
shader_type spatial;
uniform bool frieze = false;
varying vec3 metric;
varying vec4 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(89.13, 135.43))) * 41579.62); }

void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}

void fragment() {
    vec2 p = vec2(metric.z, metric.y);
    vec2 grid = p / vec2(.021, .0165);
    float pixels = max(fwidth(grid.x), fwidth(grid.y));
    vec2 key = floor(grid + .5);
    vec2 edge = abs(fract(grid + .5) - .5);
    float grout = smoothstep(.042, .097 + min(.11, pixels * .31), min(edge.x, edge.y));
    float detail = 1. - smoothstep(.27, .88, pixels);
    vec3 surface = tint.rgb * mix(.97, .86 + .21 * hash(key), detail);
    if (frieze) {
        float row = abs(key.y);
        float diamond = abs(mod(key.x + 14., 28.) - 14.) * .84 + row;
        float stripe = smoothstep(5.1, 6., row);
        float joint = step(5., diamond) * (1.-step(6.7, diamond));
        vec3 border = tint.rgb * .43 + vec3(.022, .027, .026);
        surface = mix(surface, border, max(stripe, joint * .77));
    }
    ALBEDO = mix(surface * .67, surface, mix(1., grout, detail));
    ROUGHNESS = .47;
}
"""

const TERRAZZO := """
shader_type spatial;
varying vec2 tile_plane;
varying vec4 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(47.51, 91.17))) * 32719.34); }

void vertex() {
    vec3 x = MODEL_MATRIX[0].xyz;
    vec3 z = MODEL_MATRIX[2].xyz;
    vec3 origin = MODEL_MATRIX[3].xyz;
    tile_plane = vec2(VERTEX.x * length(x) + dot(origin, normalize(x)),
                      VERTEX.z * length(z) + dot(origin, normalize(z)));
    tint = COLOR;
}

void fragment() {
    vec2 slab = tile_plane / vec2(1.02, 2.27);
    vec2 seam = abs(fract(slab + .5) - .5);
    float joint = smoothstep(.011, .033, min(seam.x, seam.y));
    vec2 chip = tile_plane / .013;
    float dose = hash(floor(chip));
    float visible = 1. - smoothstep(.18, .8, max(fwidth(chip.x), fwidth(chip.y)));
    float finish = mix(.94, .88 + dose * .135, visible);
    float field = mod(floor(slab.x + .5) + floor(slab.y + .5), 2.);
    ALBEDO = tint.rgb * mix(.76, mix(.94, 1.02, field) * finish, joint);
    ROUGHNESS = .71;
}
"""

const SCREEN := """
shader_type spatial;
varying vec2 plate;
varying vec4 tint;

void vertex() {
    plate = VERTEX.zy * vec2(length(MODEL_MATRIX[2].xyz), length(MODEL_MATRIX[1].xyz));
    tint = COLOR;
}

void fragment() {
    vec2 grid = plate / .019;
    grid.x += mod(floor(grid.y),2.)*.5;
    float radius = length(fract(grid+.5)-.5);
    float dot_mask = 1. - smoothstep(.165,.228,radius);
    dot_mask *= 1. - smoothstep(.25,.91,max(fwidth(grid.x),fwidth(grid.y)));
    ALBEDO = tint.rgb * mix(1.,.51,dot_mask);
    METALLIC = .29;
    ROUGHNESS = .54;
}
"""

static var _font: SystemFont


static func supports(id: String) -> bool:
    return id == FRANKLIN or id == CANAL


static func surface_material(kind: String) -> Material:
    var code := ""
    match kind:
        "varick_frieze", "varick_glaze": code = MOSAIC
        "franklin_terrazzo": code = TERRAZZO
        "franklin_screen": code = SCREEN
        "varick_relief":
            var ceramic := StandardMaterial3D.new()
            ceramic.vertex_color_use_as_albedo = true
            ceramic.roughness = .47
            return ceramic
        _: return null
    var shader := Shader.new()
    shader.code = code
    var material := ShaderMaterial.new()
    material.shader = shader
    if code == MOSAIC:
        material.set_shader_parameter("frieze",kind=="varick_frieze")
    return material


static func wall(kit: Node3D, id: String, side: int, x: float, y: float, height: float,
        a: float, b: float, floor_y: float) -> void:
    var width := b - a
    var z := (a+b)*.5
    var franklin := id == FRANKLIN
    var cream := Color("#e6ddd1") if franklin else Color("#e5e3db")
    var frieze := Color("#a18155") if franklin else Color("#aa9b65")
    var rim := Color("#534237") if franklin else Color("#424a47")
    var gap := x - side*.076
    var band_y := height - .583
    kit._box("tile",Vector3(x-side*.047,y,z),Vector3(.026,height-.024,width),cream)
    kit._box("varick_frieze",Vector3(gap,band_y,z),Vector3(.027,.239,width),frieze)
    for dy: float in [-.139,.139]:
        kit._box("varick_glaze",Vector3(gap-side*.010,band_y+dy,z),Vector3(.020,.036,width),rim)
    kit._box("varick_glaze",Vector3(gap-side*.001,floor_y+.117,z),Vector3(.018,.226,width),
        Color("#736153") if franklin else Color("#677069"))
    var front := gap - side*.029
    var face := Basis(Vector3.UP,-side*PI*.5)
    for j in range(ceili((a+2.5)/18.20),floori((b+2.5)/18.20)+1):
        var plate_z := j*18.20-2.5
        if plate_z<a+1.23 or plate_z>b-1.23: continue
        _tablet(kit,side,front,2.553,plate_z,2.013 if franklin else 1.683,.396,
            "FRANKLIN ST." if franklin else "CANAL ST.",face,franklin)
    for j in range(ceili((a+2.9)/12.6),floori((b+2.9)/12.6)+1):
        var mark := j*12.6-2.9
        if mark<a+.40 or mark>b-.40: continue
        if franklin or j%3 != 1:
            _tablet(kit,side,front,band_y,mark,.279,.268,"F" if franklin else "C",face,franklin)
        else:
            _chapel(kit,side,front,band_y,mark)


static func canopy(kit: Node3D, id: String, side: int, edge: float, wall_x: float, length: float) -> void:
    if id == CANAL:
        var width := wall_x-edge
        kit._box("structure",Vector3((wall_x+edge)*.5*side,3.994,0),
            Vector3(width+.064,.109,length-.21),Color("#aaa393"))
        return
    var x := side*(wall_x-.82)
    for i in range(-floori(length/14.34),floori(length/14.34)+1):
        var z := i*7.17 + .47
        if absf(z)>length*.5-1.1: continue
        kit._detail_box("franklin_screen",Vector3(x,3.706,z),Vector3(.072,.144,.91),Color("#807966"))
        kit._detail_box("metal",Vector3(x,3.853,z),Vector3(.119,.152,.036),FRANKLIN_STEEL.darkened(.22))


static func _tablet(kit: Node3D, side: int, x: float, y: float, z: float, width: float, height: float,
        label_text: String, face: Basis, franklin: bool) -> void:
    var border := Color("#947248") if franklin else Color("#6a7555")
    var frame := Color("#c7a46d") if franklin else Color("#b5a16b")
    var field := Color("#443931") if franklin else Color("#343d41")
    kit._detail_box("varick_glaze",Vector3(x,y,z),Vector3(.037,height+.071,width+.078),border)
    kit._detail_box("varick_glaze",Vector3(x-side*.018,y,z),Vector3(.032,height+.024,width+.026),frame)
    kit._detail_box("varick_glaze",Vector3(x-side*.034,y,z),Vector3(.029,height,width),field)
    var label := kit._label(Vector3(x-side*.055,y+.008,z),face,label_text,
        .00431 if label_text.length()>1 else .00377,Color("#dfcda0"),45,"CeramicTablet") as Label3D
    if _font == null:
        _font = SystemFont.new()
        _font.font_names = PackedStringArray(["Georgia","Liberation Serif","Times New Roman","DejaVu Serif"])
        _font.font_weight = 500
    label.font = _font
    label.outline_size = 0
    label.visibility_range_end = 42.0


static func _chapel(kit: Node3D, side: int, x: float, y: float, z: float) -> void:
    var ceramic := Color("#c6ae77")
    var shade := Color("#55493e")
    var stone := Color("#b89462")
    kit._detail_box("varick_relief",Vector3(x,y,z),Vector3(.041,.35,.498),ceramic.darkened(.33))
    kit._detail_box("varick_relief",Vector3(x-side*.028,y,z),Vector3(.029,.294,.441),Color("#75795d"))
    var front := x-side*.052
    kit._detail_box("varick_relief",Vector3(front,y-.071,z),Vector3(.032,.114,.307),stone)
    for dz: float in [-.107,-.036,.036,.107]:
        kit._detail_box("varick_relief",Vector3(front-side*.023,y-.061,z+dz),Vector3(.018,.112,.021),ceramic)
    for j in range(3):
        kit._detail_box("varick_relief",Vector3(front-side*.027,y-.006+j*.021,z),
            Vector3(.018,.025,.303-j*.084),shade)
    for j in range(5):
        kit._detail_box("varick_relief",Vector3(front-side*.031,y+.047+j*.018,z),
            Vector3(.020,.022,.087-j*.015),ceramic.darkened(j*.066))
    kit._detail_box("varick_relief",Vector3(front-side*.035,y+.143,z),Vector3(.018,.026,.014),shade)
    kit._detail_box("varick_relief",Vector3(front-side*.036,y-.131,z),Vector3(.018,.022,.355),shade)
