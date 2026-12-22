shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 tint_b : source_color = vec3(0.3);
uniform sampler2D cover : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_cover = false;
uniform bool cutout = false;
uniform float roughness = 0.8;
uniform float metal = 0.0;
uniform float grain_scale = 0.5;
uniform float inner_glow = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.55, 0.2);
instance uniform float flash = 0.0;
instance uniform vec3 flash_color : source_color = vec3(1.0, 0.9, 0.7);
varying vec3 p;
float hash3(vec3 i) {
	i = fract(i * vec3(0.1031, 0.1030, 0.0973));
	i += dot(i, i.yzx + 33.33);
	return fract((i.x + i.y) * i.z);
}
float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { p = VERTEX; }
void fragment() {
	// Mineral mottling: broad stains, fine grain and a few darker veins.
	vec3 q = p * grain_scale * 9.0;
	float g = noise3(q) * 0.45 + noise3(q * 2.7 + 4.0) * 0.3 + noise3(q * 8.3) * 0.25;
	g = smoothstep(0.22, 0.78, g);
	g *= 0.6 + 0.4 * smoothstep(0.0, 0.10, abs(noise3(q * 0.9 + 11.0) - 0.5));
	vec3 c = mix(tint_b, tint, g);
	if (use_cover) {
		vec4 t = texture(cover, UV);
		c = t.rgb;
		if (cutout && t.a < 0.5) discard;
	}
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	ALBEDO = c;
	ROUGHNESS = clamp(roughness + (0.5 - g) * 0.3, 0.05, 1.0);
	METALLIC = metal;
	float pulse = 0.75 + 0.25 * sin(TIME * 1.7);
	EMISSION = flash_color * flash + glow_color * inner_glow * (1.0 - f) * pulse * (0.5 + g);
	BACKLIGHT = c * 0.35;
}
