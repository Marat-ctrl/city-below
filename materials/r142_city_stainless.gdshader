shader_type spatial;

uniform sampler2D steel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sheet_tone : source_color = vec3(0.76, 0.77, 0.78);
uniform bool textured = false;

varying vec3 panel_point;
varying vec3 panel_normal;

void vertex() {
	panel_point = VERTEX;
	panel_normal = NORMAL;
}

void fragment() {
	vec3 local_normal = normalize(panel_normal);
	vec3 axis = abs(local_normal);
	bool side = axis.x > axis.z;
	vec2 panel = side ? vec2(panel_point.z, panel_point.y) : panel_point.xy;
	if (axis.y > 0.75) {
		panel = panel_point.xz;
	}
	vec4 wear = texture(patina, panel * vec2(0.274, 0.32));
	vec4 fine = texture(patina, panel * vec2(0.83, 1.74));
	float low = 1.0 - smoothstep(0.92, 1.62, panel_point.y);
	float high = smoothstep(2.84, 3.40, panel_point.y);
	float streak = smoothstep(0.36, 0.84, 0.62*wear.b + 0.25*fine.b + 0.13*wear.a);
	float dust = 0.13*wear.a + 0.20*streak + 0.13*low + 0.14*high;
	vec3 grain = textured ? texture(steel_albedo, UV).rgb : sheet_tone;
	vec2 bend = (wear.rg - 0.5) * vec2(0.070, 0.084) + (fine.rg - 0.5) * 0.019;
	vec3 local_bend = side ? vec3(0.0, bend.y, bend.x) : vec3(bend, 0.0);
	if (axis.y > 0.75) {
		local_bend = vec3(bend.x, 0.0, bend.y);
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(local_bend, 0.0)).xyz);
	vec3 along_panel = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float overhead = smoothstep(-0.49, 0.64, along_panel.y);
	float tube_band = pow(max(0.0, 1.0 - abs(along_panel.y - 0.36) * 2.85), 3.0);
	vec3 fill = mix(vec3(0.105, 0.123, 0.137), vec3(0.35, 0.38, 0.40), overhead);
	// A neutral fluorescent streak instead of a probe per car or a painted-on highlight.
	RADIANCE = vec4(fill + vec3(0.42, 0.40, 0.35)*tube_band, 0.84);
	ALBEDO = grain * (1.045 - dust) * mix(vec3(1.0), vec3(0.93, 0.84, 0.72), low * wear.b);
	METALLIC = 0.75 - 0.25*dust;
	ROUGHNESS = clamp(0.225 + 0.095*(wear.a - 0.5) + 0.25*dust + 0.07*(fine.a - 0.5), 0.17, 0.53);
	AO = 1.0 - 0.30*(low + high);
	AO_LIGHT_AFFECT = 0.58;
}
