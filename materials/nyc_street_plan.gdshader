shader_type spatial;
render_mode cull_disabled;

uniform sampler2D plan : filter_linear_mipmap, repeat_disable;
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 street_position;

void vertex() {
    street_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 sample_point = (street_position.xz - vec2(-200.0, -820.0)) / vec2(400.0, 1040.0);
    vec2 in_map = step(vec2(0.0), sample_point) * step(sample_point, vec2(1.0));
    vec2 coverage = texture(plan, sample_point).rg * in_map.x * in_map.y;
    vec3 pavement = texture(paving, UV).rgb;
    float grit = texture(paving, street_position.xz * 1.71).r;
    vec3 asphalt = vec3(0.105, 0.102, 0.101) * (0.90 + grit * 0.20);
    ALBEDO = mix(pavement, vec3(0.39, 0.37, 0.34), coverage.g * 0.38);
    ALBEDO = mix(ALBEDO, asphalt, coverage.r);
    ALBEDO = FRONT_FACING ? ALBEDO : vec3(0.072, 0.072, 0.065);
    ROUGHNESS = 0.91;
}
