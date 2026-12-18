shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

#include "res://materials/platform_reflection.gdshaderinc"

varying vec3 car_m;
varying vec3 car_normal;

void vertex() {
    car_m = VERTEX;
    car_normal = NORMAL;
}

void fragment() {
    vec2 panel = vec2(abs(car_normal.x) > 0.7 ? car_m.z : car_m.x, car_m.y);
    vec4 film = texture(patina, panel * 0.56);
    float haze = smoothstep(0.38, 0.96, 0.63*film.a + 0.37*film.b);
    float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
    vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
    vec3 position = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float exterior = step(1.23, car_m.x * car_normal.x);
    vec4 station = platform_light(position, reflected, 0.09 + 0.11*haze);
    // Keep the driver's view through the windscreen clear.
    float side = smoothstep(0.45,0.89,abs(car_normal.x));
    ALBEDO = vec3(0.052,0.084,0.073);
    SPECULAR = 0.22 * side;
    METALLIC = 0.23 * side;
    ROUGHNESS = 0.12 + 0.13*haze;
    EMISSION = station.rgb * station.a * exterior * (0.32 + 0.67*grazing);
    ALPHA = mix(0.086, 0.24, side) + (0.054*haze + 0.5*grazing)*side;
}
