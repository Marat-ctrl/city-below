shader_type spatial;

uniform sampler2D finish_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform int surface : hint_enum("Glaze", "Paint", "Soffit", "Steel", "Concrete");
uniform vec3 tint : source_color = vec3(1.0);
uniform float metal;
uniform float rough;
varying vec3 world_m;
varying vec3 world_normal;

void vertex() {
    world_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
    vec3 n = abs(world_normal);
    vec2 p = n.y > 0.72 ? world_m.xz : vec2(n.x > n.z ? world_m.z : world_m.x, world_m.y);
    vec4 wear = texture(patina, p * vec2(0.237,0.28));
    vec4 grain = texture(patina, p * 1.43);
    float runs = smoothstep(0.45, 0.91, wear.b*0.52 + grain.b*0.23 + wear.a*0.25);
    float dust = 0.58*wear.a + 0.42*grain.a;
    vec3 base = texture(finish_colour, UV).rgb * tint;
    vec2 normal = (texture(relief, UV).rg - 0.5);
    float foot = 1.0 - smoothstep(1.08, 1.57, world_m.y);
    float top = smoothstep(3.43, 4.12, world_m.y) * (1.0 - smoothstep(4.66, 5.3, world_m.y));
    float ao = 1.0;
    METALLIC = metal;
    ROUGHNESS = rough;
    if (surface == 0) {
        float soil = 0.19*dust + 0.13*runs + 0.56*foot*dust;
        base *= vec3(0.84,0.858,0.849) * (1.0 - soil);
        normal += (wear.rg - 0.5)*0.024 + (grain.rg - 0.5)*0.009;
        ROUGHNESS = 0.23 + soil*0.66;
        ao = 1.0 - 0.45*top - 0.23*foot;
    } else if (surface == 1) {
        // More paint is rubbed off at the base of the columns.
        float chip = smoothstep(0.78, 0.89, grain.a + 0.16*foot + 0.08*runs);
        base *= vec3(0.41, 0.69, 0.69) * (1.12 - 0.38*dust);
        base = mix(base, vec3(0.12,0.071,0.039), chip*0.74);
        normal += (grain.rg - 0.5)*0.048 + (wear.rg - 0.5)*0.03;
        METALLIC = 0.25 + 0.37*chip;
        ROUGHNESS = 0.19 + 0.21*dust + 0.24*chip;
        ao = 1.0 - 0.49*foot - 0.26*top;
    } else if (surface == 2 || surface == 4) {
        float seam = abs(fract(UV.x*0.5 + 0.5) - 0.5);
        float joint = 1.0 - smoothstep(0.001, max(fwidth(seam), 0.005), seam);
        base *= (1.1 - 0.48*dust - 0.26*runs - 0.31*joint);
        normal += (grain.rg - 0.5)*0.12;
        ROUGHNESS = 0.82;
        // The housings block direct light above the fluorescent tubes.
        if (surface == 2) {
            base *= vec3(0.52,0.50,0.48);
            ao = 0.44;
        } else {
            ao = 0.64;
        }
    } else {
        base *= 1.04 - 0.23*dust - 0.18*runs;
        normal += (wear.rg - 0.5)*0.038 + (grain.rg - 0.5)*0.02;
        ROUGHNESS = clamp(rough - 0.118 + 0.14*dust + 0.14*runs, 0.14, 0.62);
        ao = 1.0 - 0.39*foot - 0.25*top;
    }
    ALBEDO = base;
    NORMAL_MAP = vec3(0.5 + normal, 1.0);
    AO = ao;
    AO_LIGHT_AFFECT = 0.98;
}
