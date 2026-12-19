shader_type sky;

// Indirect specular light outside the camera frustum. The cross section
// is in station space with the origin at standing eye height.
vec3 concourse(vec3 ray) {
    vec2 span = vec2(3.6, ray.y > 0.0 ? 1.65 : 1.55);
    vec2 dist = span / max(abs(ray.xy), vec2(0.001));
    vec3 hit = min(dist.x, dist.y) * ray;
    float bay = abs(fract(hit.z / 4.57) - 0.5);
    float across = abs(hit.x);
    vec3 light;
    if (dist.y < dist.x) {
        if (ray.y > 0.0) {
            float tubes = abs(across - 1.72);
            light = vec3(0.16, 0.145, 0.128) * (bay < 0.025 || across > 2.85 ? 0.17 : 1.0);
            if (tubes < 0.18) {
                light = vec3(0.055);
                if (abs(tubes - 0.082) < 0.037 && bay < 0.47) {
                    light = vec3(7.5, 7.3, 6.85);
                }
            }
        } else {
            light = vec3(0.143, 0.115, 0.091);
            if (across > 2.65) {
                light = across < 3.2 ? vec3(0.46, 0.29, 0.028) : vec3(0.018);
            }
        }
    } else {
        light = vec3(0.35, 0.321, 0.28);
        if (bay < 0.058 || hit.y < -1.32 || hit.y > 1.06) {
            light = vec3(0.033, 0.048, 0.039);
        }
        if (hit.y > 0.34 && hit.y < 0.78 && bay > 0.28) {
            light = vec3(0.031, 0.029, 0.026);
        }
    }
    return mix(light, vec3(0.037, 0.034, 0.03), smoothstep(8.0, 27.0, abs(hit.z)));
}

void sky() {
    // Only the reflection cubemap contains the station. A sightline through
    // a stair opening must see daylight even below the upper landing.
    if (AT_CUBEMAP_PASS) {
        COLOR = concourse(EYEDIR);
    } else {
        COLOR = mix(vec3(0.65,0.75,0.85), vec3(0.09,0.2,0.37), sqrt(max(EYEDIR.y, 0.0)));
    }
}
