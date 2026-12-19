shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;

void fragment() {
    float depth = texture(opaque_depth, SCREEN_UV).x;
    if (depth <= 0.0000001) {
        discard;
    }
    vec3 screen = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    screen.z = depth * 2.0 - 1.0;
#endif
    vec4 receiver = INV_PROJECTION_MATRIX * vec4(screen, 1.0);
    float gap = dot(normalize(NORMAL), VERTEX - receiver.xyz / receiver.w);
    if (gap < -0.003 || gap >= 0.070) {
        discard;
    }

    vec2 metre = (UV - 0.5) * vec2(2.42, 14.8);
    float width = 1.0 - smoothstep(0.66, 1.20, abs(metre.x));
    float body = 1.0 - smoothstep(5.5, 7.38, abs(metre.y));
    float truck = 1.0 - smoothstep(0.7, 1.87, abs(abs(metre.y) - 5.4864));
    ALBEDO = vec3(0.012, 0.013, 0.015);
    ALPHA = width * (0.20 * body + 0.24 * truck) * (1.0 - smoothstep(0.025, 0.070, gap));
}
