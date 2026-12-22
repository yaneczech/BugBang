shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 root : source_color = vec3(0.05, 0.10, 0.02);
uniform vec3 tip : source_color = vec3(0.36, 0.52, 0.12);
uniform float sway = 0.06;
varying float tone;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = VERTEX.y * VERTEX.y * sway;
	VERTEX.x += sin(TIME * 1.3 + at.x * 0.6 + at.z * 0.3) * w;
	VERTEX.z += cos(TIME * 1.1 + at.z * 0.7) * w * 0.7;
	tone = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 437.5);
}
void fragment() {
	vec3 c = mix(root, tip, smoothstep(0.0, 0.85, UV.y));
	c = mix(c, c.grr * vec3(1.15, 0.9, 0.35), tone * 0.35);
	float rib = 1.0 - smoothstep(0.0, 0.10, abs(UV.x - 0.5));
	ALBEDO = c * (0.85 + 0.35 * rib);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = c * vec3(0.9, 1.1, 0.4) * 0.8;
}
