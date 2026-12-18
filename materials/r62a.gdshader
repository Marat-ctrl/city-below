shader_type spatial;

// Both maps share the padded tile layout in train_source/atlas.py.
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D erm_atlas : filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://materials/platform_reflection.gdshaderinc"
instance uniform int plate = 0;
uniform sampler2D route_badges : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_platform_reflection = true;
instance uniform int route_badge = -1;
instance uniform float cab_end = 0.0; // +1 leading, -1 trailing, 0 in the middle
const int ATLAS = 0;
const int FLOOR = 1;
const int SHEET = 2;
const int POLISHED = 3;
const int SATIN = 4;
const int SEAT = 5;
const int DIFFUSER = 6;

varying flat int finish;
varying flat float lamp;
varying vec3 car_m;
varying vec3 car_normal;

// Atlas islands are padded, so all three vertices pick the same finish.
// Enamel decals, route signs and rubber seals use the original atlas values.
int surface_at(vec2 pixel) {
    if (pixel.x < 1024.0) {
        if (pixel.y > 256.0 && pixel.y < 768.0) { return SHEET; }
        if (pixel.x > 768.0 && pixel.y < 256.0) { return FLOOR; }
    } else if (pixel.y < 256.0) {
        int tile = int(pixel.x / 128.0);
        if (tile == 10) { return SATIN; }
        if (pixel.y < 128.0) {
            if (tile == 13) { return SEAT; }
            if (tile == 14) { return DIFFUSER; }
        } else {
            if (tile == 8) { return SEAT; }
            if (tile == 9) { return POLISHED; }
        }
    }
    return ATLAS;
}

void vertex() {
    vec2 pixel = UV * 2048.0;
    if (pixel.x > 1024.0 && pixel.x < 1280.0 && pixel.y > 688.0 && pixel.y < 800.0) {
        UV += vec2(float(plate / 5)*256.0, -float(plate % 5)*112.0)/2048.0;
    }
    finish = surface_at(pixel);
    car_m = VERTEX;
    car_normal = NORMAL;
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
    vec2 grid = car_m.xz / 0.96;
    vec2 grad = grid * (234.0 / 2048.0);
    vec2 dx = dFdx(grad);
    vec2 dy = dFdy(grad);
    float sill_width = fwidth(car_m.x) * 91.0;
    if (finish == FLOOR) {
        vec2 tile = abs(fract(grid * 0.5) * 2.0 - 1.0);
        vec2 st = (vec2(779.0, 11.0) + tile * 234.0) / 2048.0;
        paint = textureGrad(albedo_atlas, st, dx, dy).rgb;
        erm = vec3(0.0, 0.76, 0.0);
    }
    vec3 n = normalize(car_normal);
    vec3 axis = abs(n);
    vec2 panel = vec2(axis.x > axis.z ? car_m.z : car_m.x, car_m.y);
    if (axis.y > 0.75) {
        panel = car_m.xz;
    }
    vec4 wear = texture(patina, panel * vec2(0.274, 0.32) + vec2(float(plate)*0.319, 0.0));
    vec4 fine = texture(patina, panel * vec2(0.83, 1.74));
    float occlusion = 1.0;
    float metallic = erm.b;
    float rough = erm.g;
    RADIANCE = vec4(0.0);
    if (finish == SHEET) {
        float height = car_m.y;
        float skirt = 1.0 - smoothstep(0.98, 1.64, height);
        float crown = smoothstep(2.84, 3.17, height);
        float runoff = smoothstep(0.44, 0.88, 0.56*wear.b + 0.29*fine.b + 0.15*wear.a);
        float dust = 0.17*wear.a + 0.16*runoff + 0.19*skirt + 0.17*crown;
        paint *= vec3(1.028, 1.012, 0.997) * (1.07 - dust);
        paint *= mix(vec3(1.0), vec3(0.91,0.78,0.63), skirt*wear.b);
        rough = clamp(0.208 + 0.127*(wear.a - 0.5) + 0.19*dust + 0.07*(fine.a-0.5), 0.17, 0.55);
        metallic = 0.91 - 0.29*dust;
        // The large flex is fixed in the panel. Reflections follow the eye.
        vec2 bend = (wear.rg - 0.5) * vec2(0.096, 0.085) + (fine.rg - 0.5) * 0.016;
        if (axis.x > 0.8 && abs(car_m.x) > 1.285) {
            float door = abs(mod(car_m.z + 2.4003, 4.8006) - 2.4003);
            float joint = min(abs(door - 0.692), abs(abs(car_m.z) - 7.364));
            float rib = height - (height < 1.73 ? 1.525 : 1.942);
            float hem = abs(rib + 0.029);
            float lip = exp(-joint*51.0) + exp(-hem*69.0);
            bend.x += sign(car_m.z) * 0.055*exp(-joint*22.0);
            occlusion *= 1.0 - min(0.76, lip * 0.72);
            if (abs(car_m.x) > 1.321 && abs(rib) < 0.029) {
                // Rolled edges on the two reinforcing strips below the windows.
                bend = vec2(0.0, rib*16.0);
                rough = 0.142 + 0.04*fine.a;
                paint = vec3(0.62, 0.615, 0.59);
                metallic = 0.95;
            }
        }
        occlusion *= 1.0 - 0.47 * (skirt + crown);
        vec3 delta = axis.x > axis.z ? vec3(0, bend.y, bend.x) : vec3(bend, 0);
        NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(delta,0)).xyz);
        if (use_platform_reflection && car_m.x * n.x > 1.22) {
            vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
            vec3 position = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
            vec4 field = platform_light(position, reflected, rough);
            RADIANCE = vec4(field.rgb, field.a*0.78);
        }
    } else if (finish == POLISHED) {
        metallic = 0.93;
        rough = 0.135 + fine.a*0.095;
    } else if (finish == SATIN) {
        float roof = smoothstep(3.12,3.24,car_m.y);
        float grime = 0.18*fine.a + 0.25*wear.b + roof*(0.14 + 0.23*wear.a);
        paint *= 1.08 - grime;
        rough = clamp(0.17 + 0.31*grime, 0.16, 0.5);
        metallic = 0.84 - 0.18*grime;
        occlusion = 1.0 - 0.44*roof;
        if (abs(car_m.x) > 1.14 && car_m.y < 1.13 && n.y > 0.8) {
            // Machined channels across the threshold.
            float phase = car_m.x * 91.0;
            float width = 1.0 - smoothstep(0.18, 0.57, sill_width);
            paint *= 0.68 + 0.29*width*cos(TAU*phase);
            rough += 0.13;
        }
    } else if (finish == SEAT) {
        paint *= vec3(0.81,0.72,0.66) * (0.89 + 0.19*wear.a);
        rough = 0.25 + 0.13*fine.a;
        occlusion = 1.0 - 0.31*smoothstep(0.88, 1.1, abs(car_m.x));
    } else if (finish == FLOOR) {
        float under_seat = smoothstep(0.39, 0.88, abs(car_m.x));
        paint *= mix(0.69, 1.26, wear.a);
        rough = 0.48 + 0.22*wear.a;
        occlusion = 1.0 - 0.46*under_seat;
    }
    vec2 px = UV * 2048.0;
    bool front_badge = px.x > 1024.0 && px.x < 1408.0 && px.y > 1216.0 && px.y < 1792.0;
    bool side_badge = px.x > 1024.0 && px.y > 1792.0;
    vec3 destination_glow = vec3(0.0);
    if (route_badge >= 0 && (front_badge || side_badge)) {
        vec2 coords = (px - vec2(1024.0,1216.0)) / vec2(384.0,576.0);
        coords = (coords - vec2(0.50)) * vec2(1.20,1.80) + 0.5;
        if (side_badge) {
            coords = (px - vec2(1024.0,1792.0)) / vec2(1024.0,256.0);
            coords = (coords - vec2(0.132,0.503)) * vec2(4.25,1.0625) + 0.5;
        }
        vec2 tile = vec2(float(route_badge % 8), float(route_badge / 8));
        vec4 bullet = texture(route_badges, (tile + clamp(coords, vec2(0.015), vec2(0.985))) / vec2(8.0,4.0));
        paint = mix(vec3(0.012,0.014,0.017), bullet.rgb, bullet.a);
        destination_glow = bullet.rgb * bullet.a * (0.48 + 0.24*abs(cab_end));
        erm.r = 0.0;
        metallic = 0.0;
        rough = 0.62;
    }
    if (!use_platform_reflection && metallic > 0.35) {
        vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
        float overhead = smoothstep(-0.49,0.64,reflected.y);
        vec3 neutral = mix(vec3(0.11,0.13,0.14),vec3(0.35,0.38,0.39),overhead);
        RADIANCE = vec4(neutral,0.75);
    }
    ALBEDO = paint * mix(0.13, 1.0, lamp);
    METALLIC = metallic;
    ROUGHNESS = max(0.125, rough);
    AO = occlusion;
    AO_LIGHT_AFFECT = 0.92;
    vec3 tint = finish == DIFFUSER ? vec3(0.77,0.9,0.76) : vec3(1.0);
    EMISSION = paint * (3.1 * erm.r * lamp) * tint + destination_glow;
}
