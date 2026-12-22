shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled, specular_schlick_ggx;
// The crest of a wave. UV.x runs along it, UV.y from its foot over the crest to the curling lip.
uniform vec4 tint : source_color = vec4(0.10, 0.42, 0.52, 1.0);
uniform float fade = 1.0;
uniform float radius = 1.0;      // how far it has rolled; its thickness stays the same
uniform float tall = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	// UV2: angle along the arc and the place in the cross-section.
	float swell = tall * (0.74 + 0.52 * noise(vec2(UV.x * 7.0, TIME * 4.0)));
	float r = radius + UV2.y * min(1.0, 0.45 + 0.55 * tall) + 0.16 * noise(vec2(UV.x * 5.0 + 3.0, TIME * 3.0));
	VERTEX = vec3(cos(UV2.x) * r, VERTEX.y * swell, sin(UV2.x) * r);
}
void fragment() {
	float streak = noise(vec2(UV.x * 46.0, UV.y * 2.2 - TIME * 6.0));
	float foam = smoothstep(0.62, 0.92, UV.y + streak * 0.40 - 0.14) + smoothstep(0.16, 0.0, UV.y) * (0.4 + streak * 0.6);
	foam = clamp(foam + smoothstep(0.66, 0.9, streak) * 0.45, 0.0, 1.0);
	float ends = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	ALBEDO = mix(tint.rgb * (0.35 + 0.9 * UV.y), vec3(0.93, 0.99, 1.0), foam);
	ROUGHNESS = mix(0.08, 0.7, foam);
	SPECULAR = 0.6;
	EMISSION = mix(tint.rgb * 0.25, vec3(0.30, 0.34, 0.35), foam);
	ALPHA = fade * ends * mix(0.80, 0.96, foam);
}
