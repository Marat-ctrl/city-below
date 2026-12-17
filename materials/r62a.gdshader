shader_type spatial;

// Both maps share the padded tile layout in train_source/atlas.py.
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D erm_atlas : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform int plate = 0;
instance uniform float cab_end = 0.0; // +1 leading, -1 trailing, 0 in the middle
varying flat float lamp;
varying flat float deck;
varying vec2 floor_m;

void vertex() {
    vec2 pixel = UV * 2048.0;
    if (pixel.x > 1024.0 && pixel.x < 1280.0 && pixel.y > 688.0 && pixel.y < 800.0) {
        UV += vec2(float(plate / 5)*256.0, -float(plate % 5)*112.0)/2048.0;
    }
    // "Speckled non-slip floor" is one 256 px square with a 10 px gutter.
    deck = float(pixel.x > 768.0 && pixel.x < 1024.0 && pixel.y < 256.0);
    floor_m = VERTEX.xz;
    lamp = 1.0;
    if (pixel.y < 128.0 && pixel.x > 1920.0) {
        lamp = max(0.0, cab_end);
    }
    if (pixel.x > 1792.0 && pixel.x < 1920.0 && pixel.y > 128.0 && pixel.y < 256.0) {
        lamp = max(0.0, -cab_end);
    }
}

void fragment() {
    vec3 paint = texture(albedo_atlas, UV).rgb;
    vec3 erm = texture(erm_atlas, UV).rgb;
    // Use local metres so the speckles stay round and travel with each car.
    // Differentiate before wrapping. A mirrored repeat keeps the seams continuous.
    vec2 grid = floor_m / 0.96;
    vec2 grad = grid * (234.0 / 2048.0);
    vec2 dx = dFdx(grad);
    vec2 dy = dFdy(grad);
    if (deck > 0.5) {
        vec2 tile = abs(fract(grid * 0.5) * 2.0 - 1.0);
        vec2 st = (vec2(779.0, 11.0) + tile * 234.0) / 2048.0;
        paint = textureGrad(albedo_atlas, st, dx, dy).rgb;
        erm = vec3(0.0, 0.76, 0.0);
    }
    ALBEDO = paint * mix(0.13, 1.0, lamp);
    METALLIC = erm.b;
    ROUGHNESS = max(0.22, erm.g);
    EMISSION = paint * (3.1 * erm.r * lamp);
}
