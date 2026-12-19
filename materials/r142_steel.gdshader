shader_type spatial;

uniform vec3 steel_tone = vec3(0.39, 0.41, 0.43);
uniform float wear_strength = 1.0;
uniform bool roof = false;
varying vec3 model_pos;
varying vec3 model_normal;

void vertex() {
    model_pos = VERTEX;
    model_normal = NORMAL;
}

float noise_at(vec2 p) {
    vec2 cell = floor(p);
    vec2 s = smoothstep(vec2(0.0), vec2(1.0), fract(p));
    vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)),
        dot(cell + vec2(1.0, 0.0), vec2(127.1, 311.7)),
        dot(cell + vec2(0.0, 1.0), vec2(127.1, 311.7)),
        dot(cell + vec2(1.0, 1.0), vec2(127.1, 311.7)))) * 43758.5453);
    return mix(mix(h.x, h.y, s.x), mix(h.z, h.w, s.x), s.y);
}

void fragment() {
    vec3 n = abs(normalize(model_normal));
    vec2 side = vec2(model_pos.z, model_pos.y);
    vec2 end = vec2(model_pos.x, model_pos.y);
    vec2 panel = mix(side, end, smoothstep(-0.2, 0.2, n.z - n.x));
    if (roof) {
        panel = vec2(model_pos.z, model_pos.x);
    }
    float wash = noise_at(panel * vec2(3.0, 7.0));
    float speckle = noise_at(panel * vec2(21.0, 42.0));
    vec2 brush = panel * vec2(9.0, 148.0);
    float footprint = max(fwidth(brush.x), fwidth(brush.y));
    float grain = (noise_at(brush) - 0.5) * (1.0 - smoothstep(0.30, 1.10, footprint));
    float oxide = smoothstep(0.30, 0.83, 0.75 * wash + 0.25 * speckle);
    float dirt = oxide * wear_strength * (roof ? 0.44 : 0.23);
    float variation = (wash - 0.5) * 0.29 + (speckle - 0.5) * 0.09 + grain * 0.23;
    ALBEDO = steel_tone * (0.96 + variation * wear_strength)
        * mix(vec3(1.0), vec3(0.65, 0.60, 0.53), dirt);
    METALLIC = clamp(0.63 - dirt * 0.27, 0.0, 1.0);
    ROUGHNESS = clamp((roof ? 0.52 : 0.35) + 0.18 * oxide + 0.11 * grain, 0.20, 0.84);
}
