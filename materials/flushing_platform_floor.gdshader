shader_type spatial;

varying vec2 tile_position;
varying vec4 tint;
varying float edge_distance;

void vertex() {
    vec2 span = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
    tile_position = VERTEX.xz * span / 0.305;
    edge_distance = (0.5 - abs(VERTEX.x)) * span.x;
    tint = COLOR;
}

void fragment() {
    vec2 edges = abs(fract(tile_position + 0.5) - 0.5);
    float px = max(fwidth(tile_position.x), fwidth(tile_position.y));
    float seam = smoothstep(0.004, 0.016 + min(px * 0.42, 0.08), min(edges.x, edges.y));
    float tile = fract(sin(dot(floor(tile_position + 0.5), vec2(71.13, 28.31))) * 5438.55);
    float clear = 1.0 - smoothstep(0.18, 0.82, px);
    float contact = mix(0.76, 1.0, smoothstep(0.015, 0.38, edge_distance));
    ALBEDO = tint.rgb * mix(0.94, mix(0.76, 0.92 + tile * 0.10, seam), clear) * contact;
    ROUGHNESS = 0.74;
}
