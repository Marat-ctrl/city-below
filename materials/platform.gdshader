shader_type spatial;

uniform sampler2D slabs : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform sampler2D visibility : filter_linear_mipmap, repeat_disable;
uniform sampler2D edge_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D edge_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int course : hint_enum("Stone", "Tactile", "Nosing", "Inlay");
uniform vec2 slab_repeat;
uniform bool island;
instance uniform vec4 train; // longitudinal offset, door opening, car pitch, half-length

varying vec2 station_m;

void vertex() {
    // All the wearing courses share the station origin, including the curved ends.
    station_m = VERTEX.xz;
}

void fragment() {
    float light = texture(visibility, station_m / vec2(24.0, 192.0) + 0.5).r;
    vec4 wear = texture(patina, station_m * 0.193);
    float dirt = clamp(wear.a + 0.32 * (1.0-light), 0.0, 1.0);
    float grain = texture(patina, station_m * 1.41).a;
    if (course == 0) {
        // RG = tangent slopes, B = stone value, A = perceptual roughness.
        vec4 slab = texture(slabs, UV * slab_repeat);
        float diffuse = max(0.065, (0.21 + 0.60*slab.b) * (1.065 - 0.265*dirt) + 0.031*(grain-0.5));
        ALBEDO = vec3(0.89, 0.765, 0.655) * (diffuse*diffuse);
        ROUGHNESS = clamp(slab.a + 0.36*(dirt-0.63), 0.29, 0.94);
        NORMAL_MAP = vec3(slab.rg + (wear.rg - 0.5) * 0.041, 1.0);
        NORMAL_MAP_DEPTH = 0.37;
    } else if (course == 1) {
        vec3 relief = texture(edge_normal, UV).rgb;
        float rim = length(relief.rg - 0.5);
        float scuff = smoothstep(0.52, 0.94, dirt*0.49 + grain*0.51 + rim*0.33);
        vec3 rubber = texture(edge_colour, UV).rgb * vec3(0.94, 1.04, 0.71);
        ALBEDO = rubber * (1.04 - 0.6*scuff - 0.42*rim);
        NORMAL_MAP = relief;
        NORMAL_MAP_DEPTH = 1.23;
        ROUGHNESS = 0.43 + 0.24*scuff + 0.14*rim;
        light *= 1.0 - 0.39*rim;
    } else if (course == 2) {
        // Anti-slip ribs run across the narrow painted rubber lip.
        float phase = UV.x * 64.0;
        float fade = 1.0 - smoothstep(0.15, 0.53, fwidth(phase));
        float ridges = cos(phase * TAU);
        float paint = mix(0.58, smoothstep(-0.74, 0.17, ridges), fade);
        paint *= 1.0 - smoothstep(0.51, 0.84, dirt*0.43 + grain*0.57);
        ALBEDO = mix(vec3(0.022,0.019,0.015), vec3(0.84,0.49,0.031), paint);
        NORMAL_MAP = vec3(0.5 + 0.25*fade*sin(phase * TAU), 0.5, 1.0);
        ROUGHNESS = 0.54;
    } else {
        vec4 slab = texture(slabs, UV * 0.5);
        ALBEDO = vec3(0.12,0.112,0.103) * slab.b * (1.2 - dirt);
        NORMAL_MAP = vec3(slab.rg, 1.0);
        NORMAL_MAP_DEPTH = 0.5;
        ROUGHNESS = slab.a;
    }
    if ((course == 1 || course == 2) && station_m.x > 2.9 && train.w > 0.0) {
        // Only the east track carries the playable train. On the island its
        // warning strip runs in the opposite UV direction to Rector Street.
        float s = -station_m.y;
        if (island) {
            float pivot = clamp(s, -32.0, 44.0);
            float radius = s > 0.0 ? 224.0 : 455.0;
            s = pivot + (radius-5.2133)*atan(s-pivot, radius-station_m.x);
        }
        float offset = s - train.x;
        float car = abs(mod(offset, train.z) - 0.5*train.z);
        float doorway = min(car, abs(car-4.8006));
        float spill = train.y * (1.0 - smoothstep(0.42*train.y, 0.88, doorway));
        float occupied = 1.0 - smoothstep(train.w - 0.6, train.w + 0.15, abs(offset));
        float edge = course == 2 ? 0.0 : (island ? 1.0 - UV.x : UV.x);
        float shade = 0.62*exp(-3.1*edge) + 0.13*(1.0-edge);
        light *= 1.0 - occupied*shade*(1.0 - 0.87*spill);
    }
    AO = light;
    AO_LIGHT_AFFECT = 0.96;
}
