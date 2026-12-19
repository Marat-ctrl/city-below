// Orthographic captures of both platforms, 32 texels per metre.
// The camera-facing side of the car can reflect surfaces outside the screen.
uniform sampler2D platform_view : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 south_from_world;
uniform mat4 rector_from_world;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;

vec4 platform_light(vec3 position, vec3 ray, float roughness) {
    bool south = position.z > -300.0;
    mat4 station = south ? south_from_world : rector_from_world;
    vec3 local = (station * vec4(position, 1.0)).xyz;
    vec3 direction = mat3(station) * ray;
    float s = -local.z;
    float across = direction.x;
    float along = -direction.z;
    if (south) {
        // Invert the two arcs in alignment.sf_point at the train's position.
        float pivot = clamp(s, -32.0, 44.0);
        float radius = s > 0.0 ? 224.0 : 455.0;
        float angle = atan(s - pivot, radius - local.x);
        s = pivot + radius * angle;
        across = -dot(direction.xz, vec2(cos(angle), sin(angle)));
        along = dot(direction.xz, vec2(sin(angle), -cos(angle)));
    }
    // Project towards the line of columns. Blend into the environment at
    // floor/ceiling intersections, at grazing angles and past either portal.
    float limit = south ? 91.44 : 78.49;
    float travel = (south ? 3.53 : 1.32) / max(0.1, across);
    float hit = s + travel * along;
    float height = local.y + travel * direction.y;
    float weight = smoothstep(0.14, 0.39, across);
    weight *= 1.0 - smoothstep(limit - 2.0, limit + 2.0, max(abs(s), abs(hit)));
    weight *= smoothstep(1.13, 1.49, height) * (1.0 - smoothstep(3.75, 4.52, height));
    float layer = south ? 0.0 : 0.5;
    vec2 uv = vec2(hit / 192.0 + 0.5, layer + clamp((5.0-height)/8.0, 0.058, 0.442));
    float lod = clamp(log2(32.0 * travel * roughness * roughness), 0.35, 4.9);
    vec3 colour = textureLod(platform_view, uv, lod).rgb;
    return vec4(colour * (south ? 1.08 : 0.72), weight);
}
