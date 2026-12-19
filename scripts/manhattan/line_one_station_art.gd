extends RefCounted

const WTC := "138"
const CHAMBERS := "137"
const WTC_CEILING := 4.68
const CHAMBERS_STEEL := Color("#313e5a")
const FAIENCE := Color("#cab280")
const MARBLE := """
shader_type spatial;
varying vec3 metric;
varying vec4 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(128.7, 73.1))) * 25365.81); }

void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    tint = COLOR;
}

void fragment() {
    vec2 p = vec2(metric.z, metric.y);
    vec2 grid = p / vec2(1.23, .365);
    grid.x += .5 * mod(floor(grid.y), 2.);
    vec2 d = abs(fract(grid + .5) - .5);
    float pixels = max(fwidth(grid.x), fwidth(grid.y));
    float seam = smoothstep(.003, .009 + min(.03, pixels * .22), min(d.x, d.y));
    seam = mix(seam, 1., smoothstep(.31, .75, pixels));
    float cloud = sin(p.x * 2.8 + sin(p.y * 7.1 + p.x * .21) * 1.7)
                * cos(p.y * 8.3 + sin(p.x * .78));
    float pale = .97 + cloud * .024 + (hash(floor(grid + .5)) - .5) * .028;
    ALBEDO = tint.rgb * mix(.82, pale, seam);
    ROUGHNESS = .46;
}
"""

const TESSERA := """
shader_type spatial;
varying vec3 metric;

float hash(vec2 p) { return fract(sin(dot(p, vec2(75.31, 118.41))) * 19342.91); }

void vertex() {
    metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
    vec2 p = vec2(metric.z, metric.y);
    vec2 tessera = p / .023;
    vec2 edge = abs(fract(tessera + .5) - .5);
    float aa = max(fwidth(tessera.x), fwidth(tessera.y));
    float seam = mix(smoothstep(.061, .12 + min(.11, aa * .14), min(edge.x, edge.y)), 1.,
        smoothstep(.25, .92, aa));
    vec2 key = floor(tessera + .5);
    float row = abs(key.y);
    float diamond = abs(mod(key.x + 5.0, 10.0) - 5.0) + row;
    vec3 sage = vec3(.176, .21, .134);
    vec3 earth = vec3(.273, .128, .06);
    vec3 clay = vec3(.44, .31, .166);
    vec3 wheat = vec3(.56, .405, .20);
    vec3 stone = row<4.2 ? sage : earth;
    if (diamond > 4.0 && diamond < 6.0) { stone = clay; }
    if (row==0.0 && mod(key.x, 5.)==0.) { stone = wheat; }
    ALBEDO = mix(stone * .60, stone * (.86 + .27 * hash(key)), seam);
    ROUGHNESS = .57;
}
"""


static func surface_material(kind: String) -> Material:
    var code := MARBLE if kind == "wtc_marble" else TESSERA if kind == "chambers_frieze" else ""
    if not code.is_empty():
        var shader := Shader.new()
        shader.code = code
        var mat := ShaderMaterial.new()
        mat.shader = shader
        return mat
    if kind in ["wtc_ceiling","wtc_soffit","chambers_pipe","chambers_faience"]:
        var mat := StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo = true
        mat.roughness = .38 if kind in ["wtc_ceiling","chambers_pipe"] else .64
        mat.metallic = .31 if kind in ["wtc_ceiling","chambers_pipe"] else .02
        return mat
    return null


static func wtc_roof(kit: Node3D, length: float, half_width: float, edge: float) -> void:
    kit._box("wtc_soffit", Vector3(0, WTC_CEILING + .135, 0), Vector3(half_width * 2.05, .27, length),
        Color("#363b40"))
    for side: float in [-1,1]:
        var strip := half_width - edge
        var x := side * (edge + strip * .5)
        kit._box("wtc_ceiling", Vector3(x, WTC_CEILING-.037, 0), Vector3(strip+.12,.074,length),
            Color("#acaba2"))
        kit._box("wtc_soffit", Vector3(side*(edge-.047),WTC_CEILING-.146,0),
            Vector3(.105,.243,length),Color("#585a58"))
        var cove := side*(half_width-.115)
        kit._box("wtc_ceiling", Vector3(cove,4.52,0), Vector3(.21,.105,length),Color("#bbbab4"))
        kit._box("diffuser", Vector3(cove-side*.098,4.457,0), Vector3(.068,.023,length-.30),Color("#e9e9d8"))
        for j in range(ceili(-length/6.2), floori(length/6.2)+1):
            var z := j*3.1
            if absf(z) > length*.5-.25: continue
            kit._box("wtc_ceiling",Vector3(x,WTC_CEILING-.079,z),
                Vector3(strip-.15,.032,.081),Color("#777973"))
            if j%2 != 0: continue
            kit._detail_box("wtc_soffit",Vector3(cove-side*.55,4.555,z+.64),
                Vector3(.462,.177,.891),Color("#484c4e"))
            for k in range(-4,5):
                kit._detail_box("wtc_ceiling",Vector3(cove-side*.55,4.462,z+.64+k*.079),
                    Vector3(.409,.019,.022),Color("#8d918b"))


static func wtc_wall(kit: Node3D, side: int, x: float, y: float, span: float, a: float, b: float) -> void:
    var width := b - a
    var z := (a+b)*.5
    kit._box("wtc_marble",Vector3(x-side*.047,y,z),Vector3(.026,span-.024,width),Color("#eeeade"))
    kit._box("wtc_soffit",Vector3(x-side*.065,1.176,z),Vector3(.025,.161,width),Color("#414749"))
    kit._box("wtc_ceiling",Vector3(x-side*.068,4.420,z),Vector3(.075,.118,width),Color("#b2b1ab"))


static func chambers_wall(kit: Node3D, side: int, x: float, length: float) -> void:
    var on_wall := x - side*.098
    var y := 3.175
    kit._box("chambers_frieze",Vector3(on_wall,y,0),Vector3(.042,.290,length-.2),Color.WHITE)
    for dy: float in [-.181,.175]:
        kit._box("chambers_faience",Vector3(on_wall-side*.022,y+dy,0),
            Vector3(.027,.051,length-.2),Color("#8c6844"))
    for j in range(ceili(-length/12.68),floori(length/12.68)+1):
        var z := j*6.34
        if absf(z)>length*.5-.8: continue
        _college_plaque(kit,side,on_wall,y,z)


static func _college_plaque(kit: Node3D, side: int, x: float, y: float, z: float) -> void:
    var front := x-side*.055
    var brick := Color("#955c46")
    var slate := Color("#615447")
    kit._detail_box("chambers_faience",Vector3(front,y,z),Vector3(.043,.399,.629),FAIENCE.darkened(.29))
    kit._detail_box("chambers_faience",Vector3(front-side*.027,y,z),Vector3(.031,.335,.566),FAIENCE)
    kit._detail_box("chambers_faience",Vector3(front-side*.048,y+.011,z),
        Vector3(.020,.253,.496),Color("#6f7a58"))
    for dz: float in [-.148,0.0,.148]:
        var high := .143 if is_zero_approx(dz) else .107
        kit._detail_box("chambers_faience",Vector3(front-side*.064,y-.018,z+dz),
            Vector3(.021,high,.145),brick)
        for k in [-1,1]:
            kit._detail_box("chambers_faience",Vector3(front-side*.080,y-.016,z+dz+k*.029),
                Vector3(.018,.049,.021),Color("#514335"))
    for j in range(5):
        kit._detail_box("chambers_faience",Vector3(front-side*.074,y+.073+j*.016,z),
            Vector3(.019,.019,.539-j*.101 if j < 4 else .099),slate)
    kit._detail_box("chambers_faience",Vector3(front-side*.078,y+.146,z),
        Vector3(.020,.041,.046),brick)
    kit._detail_box("chambers_faience",Vector3(front-side*.086,y-.101,z),
        Vector3(.024,.024,.522),FAIENCE.lightened(.11))


static func chambers_plenum(kit: Node3D, side: int, edge: float, length: float) -> void:
    var x := side*(edge+.603)
    var paint := Color("#9b4b42")
    var axis := Basis(Vector3.RIGHT, PI*.5)
    for lip: float in [0.0,.155]:
        var along := x+lip*side
        kit._instance("chambers_pipe",Vector3(along,3.650,0),
            axis.scaled_local(Vector3(.104,length-.18,.104)),paint.darkened(lip*.8))
        for i in range(-floori(length/11.2), floori(length/11.2)+1):
            var z := i*5.60
            if absf(z)>length*.5-.25: continue
            kit._instance("chambers_pipe",Vector3(along,3.650,z),
                axis.scaled_local(Vector3(.141,.112,.141)),paint.lightened(.10),true)
            if i%2 == 0:
                kit._detail_box("metal",Vector3(along,3.759,z),Vector3(.031,.135,.044),CHAMBERS_STEEL)
    var tray := x+side*.37
    kit._box("metal",Vector3(tray,3.743,0),Vector3(.265,.101,length-.278),Color("#3a4143"))
    for z: float in [-length*.36,-length*.19,0.0,length*.21,length*.378]:
        kit._detail_box("metal",Vector3(tray,3.707,z),Vector3(.317,.131,.21),CHAMBERS_STEEL.lightened(.10))
