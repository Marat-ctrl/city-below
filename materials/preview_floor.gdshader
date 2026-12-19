shader_type spatial;

varying vec2 world_xz;

void vertex() {
    world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float grid(vec2 p) {
    vec2 d = max(fwidth(p), vec2(0.0001));
    vec2 line = abs(fract(p - 0.5) - 0.5) / d;
    return 1.0 - clamp(min(line.x, line.y), 0.0, 1.0);
}

void fragment() {
    float minor = grid(world_xz) * (1.0 - smoothstep(13.0, 38.0, length(VERTEX)));
    float major = grid(world_xz / 5.0) * (1.0 - smoothstep(37.0, 85.0, length(VERTEX)));
    ALBEDO = mix(vec3(0.23, 0.26, 0.30), vec3(0.53, 0.61, 0.69), max(minor * 0.40, major * 0.69));
    ROUGHNESS = 1.0;
}
