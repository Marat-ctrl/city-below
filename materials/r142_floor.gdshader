shader_type spatial;

varying vec2 deck;

void vertex() {
    deck = VERTEX.xz;
}

float fleck_hash(vec2 cell) {
    return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
    vec2 grit = deck * 95.0;
    float resolve = 1.0 - smoothstep(0.22, 1.05, max(fwidth(grit.x), fwidth(grit.y)));
    float fleck = (fleck_hash(floor(grit)) - 0.5) * resolve;
    ALBEDO = vec3(0.083, 0.089, 0.095) + vec3(fleck * 0.062);
    ROUGHNESS = 0.72 + fleck * 0.10;
}
