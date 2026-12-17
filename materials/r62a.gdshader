shader_type spatial;

// Both maps share the padded tile layout in train_source/atlas.py.
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D erm_atlas : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform int plate = 0;
instance uniform float cab_end = 0.0; // +1 leading, -1 trailing, 0 in the middle
varying flat float lamp;

void vertex() {
    vec2 pixel = UV * 2048.0;
    if (pixel.x > 1024.0 && pixel.x < 1280.0 && pixel.y > 688.0 && pixel.y < 800.0) {
        UV += vec2(float(plate / 5)*256.0, -float(plate % 5)*112.0)/2048.0;
    }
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
    ALBEDO = paint * mix(0.13, 1.0, lamp);
    METALLIC = erm.b;
    ROUGHNESS = max(0.22, erm.g);
    EMISSION = paint * (3.1 * erm.r * lamp);
}
