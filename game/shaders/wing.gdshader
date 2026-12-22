shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
instance uniform float flash : instance_index(1) = 0.0;    // the same place as in bug.gdshader
uniform vec3 tint : source_color = vec3(0.75, 0.62, 0.38);
void fragment() {
	vec2 u = UV;
	float veins = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i);
		veins = max(veins, 1.0 - smoothstep(0.0, 0.035, abs(u.y - (0.1 + 0.2 * k + 0.09 * sin(u.x * (3.0 + k) + k)))));
	}
	veins = max(veins, (1.0 - smoothstep(0.0, 0.05, abs(fract(u.x * 5.0 + 0.3 * sin(u.y * 12.0)) - 0.5))) * 0.6);
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	vec3 film = 0.5 + 0.5 * cos(6.28 * (f + u.x * 0.8 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(mix(tint, film, 0.35), vec3(0.09, 0.05, 0.02), veins);
	ALPHA = clamp(0.20 + veins * 0.6 + f * 0.3, 0.0, 0.9);
	ROUGHNESS = 0.18;
	EMISSION = vec3(flash) + film * 0.06;
}
