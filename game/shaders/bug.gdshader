shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
stencil_mode write, compare_always, 1;      // see line.gdshader
// Worn enamel over chitin. Everything is projected in body space, no UVs needed.

uniform vec3 base_color : source_color = vec3(0.9, 0.5, 0.05);
uniform vec3 second_color : source_color = vec3(0.03);
uniform vec3 under_color : source_color = vec3(0.10, 0.06, 0.04);
uniform sampler2D wear_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, repeat_enable, filter_linear_mipmap;
// 0 plain, 1 chevrons, 2 horn rings, 3 spots, 4 cross bands, 5 mottled
uniform int pattern = 0;
uniform float pattern_scale = 5.0;
uniform float wear = 0.5;
uniform float gloss = 0.7;
uniform float metallic_paint = 0.0;
uniform float iridescence = 0.0;
// Painted livery (see build_liveries.gd); alpha 0 leaves the body colour.
// 1 = clean lacquer without the hand-made unevenness of old enamel.
uniform float lacquer = 0.0;
uniform bool use_livery = false;
uniform sampler2D livery : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
// Colour runs into black between two positions along an axis, like dipped tips.
uniform vec3 tip_axis = vec3(0.0);
uniform vec2 tip_range = vec2(0.0, 1.0);
instance uniform vec3 pivot = vec3(0.0);
instance uniform float flash = 0.0;
instance uniform vec3 flash_color : source_color = vec3(1.0, 0.9, 0.7);
instance uniform float dissolve = 0.0;
instance uniform float glow = 0.0;
varying vec3 body;
varying vec3 body_normal;

void vertex() {
	body = VERTEX + pivot;
	body_normal = NORMAL;
}

float mask(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(wear_map, p.zy * s).r * w.x + texture(wear_map, p.xz * s).r * w.y + texture(wear_map, p.xy * s).r * w.z;
}

float grain(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float g = texture(grain_map, p.zy * s).g * w.x + texture(grain_map, p.xz * s).g * w.y + texture(grain_map, p.xy * s).g * w.z;
	return smoothstep(0.12, 0.55, g);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void fragment() {
	vec3 n = normalize(body_normal);
	float side = abs(body.z);
	float second = 0.0;
	float aa = 0.03;
	if (pattern == 1) {
		float v = (body.x - side * 0.62) * pattern_scale;
		float t = abs(fract(v) - 0.5) * 2.0;
		aa = max(fwidth(v) * 2.0, 0.02);
		second = smoothstep(0.5 - aa, 0.5 + aa, t);
	} else if (pattern == 2) {
		float v = body.y * pattern_scale;
		float t = abs(fract(v) - 0.5) * 2.0;
		aa = max(fwidth(v) * 2.0, 0.02);
		second = smoothstep(0.5 - aa, 0.5 + aa, t);
	} else if (pattern == 3) {
		vec2 g = vec2(body.x * pattern_scale * 0.62, side * pattern_scale);
		vec2 c = floor(g);
		vec2 f = fract(g) - 0.5 + (vec2(hash(c), hash(c + 7.0)) - 0.5) * 0.4;
		float r = 0.17 + 0.17 * hash(c + 3.0);
		second = 1.0 - smoothstep(r - 0.04, r + 0.04, length(f));
	} else if (pattern == 4) {
		float v = body.x * pattern_scale + 0.35 * sin(side * 9.0);
		float t = abs(fract(v) - 0.5) * 2.0;
		aa = max(fwidth(v) * 2.0, 0.03);
		second = smoothstep(0.42 - aa, 0.42 + aa, t);
	} else if (pattern == 5) {
		second = 0.6 * smoothstep(0.45, 0.75, grain(body.zyx * 0.6 + 2.0, n, 0.35)) + 0.3 * smoothstep(0.2, 0.9, 0.5 + 0.5 * sin(body.x * 23.0 + sin(body.z * 17.0) * 2.0) * sin(body.z * 29.0));
	}
	vec3 paint = mix(base_color, second_color, second);
	if (use_livery) {
		vec4 art = texture(livery, UV);
		paint = mix(paint, art.rgb, art.a);
	}
	if (dot(tip_axis, tip_axis) > 0.0)
		paint = mix(paint, vec3(0.012, 0.012, 0.014), smoothstep(tip_range.x, tip_range.y, dot(body, tip_axis)));
	float fine = grain(body + 0.37, n, 0.8);
	float m = mask(body, n, 0.55) * 0.55 + mask(body.zxy + 0.71, n, 0.85) * 0.45;
	float chip = 1.0 - smoothstep(0.62, 0.74, m - (wear - 0.55) * 0.6 + (fine - 0.5) * 0.10);
	chip = max(chip, wear * (1.0 - smoothstep(0.0, 0.30, m)));
	float grime = smoothstep(0.52, 0.02, body.y) * 0.65;
	vec3 color = mix(paint, under_color, chip);
	fine = mix(fine, 1.0, lacquer);
	color *= 0.86 + 0.18 * fine;
	color = mix(color, vec3(0.15, 0.095, 0.055), grime * (0.45 + 0.5 * (1.0 - m)));
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 shift = 0.5 + 0.5 * cos(6.28 * (fres * 1.2 + body.x * 0.25 + vec3(0.0, 0.33, 0.6)));
	color = mix(color, color * 0.5 + shift * 0.4, iridescence * (0.25 + fres));
	vec3 bump = vec3(textureLod(relief_map, body.xz * 0.6, 2.5).r + textureLod(relief_map, body.xy * 0.6, 2.5).r - 1.0,
		textureLod(relief_map, body.xy * 0.6, 2.5).g - 0.5,
		textureLod(relief_map, body.xz * 0.6, 2.5).g + textureLod(relief_map, body.zy * 0.6, 2.5).g - 1.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz * 0.35 * (1.0 - lacquer));
	ALBEDO = color;
	METALLIC = metallic_paint * (1.0 - chip);
	ROUGHNESS = clamp(mix(0.62, 0.24, gloss) + chip * 0.35 + grime * 0.4 + (1.0 - fine) * 0.12, 0.08, 1.0);
	SPECULAR = 0.5;
	CLEARCOAT = gloss * (1.0 - chip) * (1.0 - grime);
	CLEARCOAT_ROUGHNESS = mix(0.12, 0.05, lacquer) + (1.0 - fine) * 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;
	EMISSION = flash_color * flash * 1.6 + color * fres * 0.10 + flash_color * glow * fres * 1.8;
	if (dissolve > 0.0) {
		float d = fine;
		if (d < dissolve) discard;
		EMISSION += vec3(1.0, 0.42, 0.08) * smoothstep(0.08, 0.0, d - dissolve) * 3.0;
	}
}
