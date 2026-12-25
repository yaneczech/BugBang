shader_type spatial;
#include "res://game/shaders/hexgrid.gdshaderinc"
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 soil_tint = vec3(1.0);
uniform vec3 moss_tint = vec3(1.0);
uniform float fade = 0.0;
uniform float snow = 0.0;
varying vec3 world;
varying vec3 normal_w;
varying vec2 more;    // x ice, y coals
varying vec4 splat;   // r moss, g wet, b sap, a hole

// Broken plates: x distance to the nearest gap, y a number of the plate.
vec3 shards(vec2 p) {
	vec2 home = floor(p); vec2 f = p - home;
	vec2 best = vec2(9.0); vec2 owner = vec2(0.0); float far = 9.0;
	for (int k = 0; k < 9; k++) {
		vec2 g = vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec2 seed_at = home + g;
		vec2 o = fract(sin(vec2(dot(seed_at, vec2(127.1, 311.7)), dot(seed_at, vec2(269.5, 183.3)))) * 43758.5);
		float d = length(g + o - f);
		if (d < best.x) { far = best.x; best.x = d; owner = seed_at; }
		else far = min(far, d);
	}
	return vec3(far - best.x, fract(sin(dot(owner, vec2(41.3, 289.1))) * 43758.5), 0.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_w = NORMAL;
	splat = COLOR;
	more = UV;
}

void fragment() {
	vec3 n = normalize(normal_w);
	vec2 uv = world.xz * 0.19;
	vec3 big = texture(soil, world.xz * 0.047 + 0.3).rgb;
	float vary = smoothstep(0.10, 0.42, big.g);
	vec3 ground = texture(soil, uv).rgb;
	vec3 ground2 = texture(soil, world.zx * 0.41 + 0.17).rgb;
	ground = mix(ground, ground2, 0.35);
	ground = mix(ground, vec3(dot(ground, vec3(0.4, 0.4, 0.2))), fade) * soil_tint * mix(0.55, 1.15, vary);
	vec3 ng = texture(soil_n, uv).rgb;
	// Moss and cliffs cover a small part of the picture; elsewhere their textures are not read at all.
	vec2 moss_uv = world.xz * 0.27;
	vec2 moss_x = dFdx(moss_uv); vec2 moss_y = dFdy(moss_uv);
	vec3 grass = vec3(0.0);
	vec3 nm = vec3(0.5, 0.5, 1.0);
	float detail = 0.45;
	if (splat.r > 0.003) {
		grass = textureGrad(moss, moss_uv, moss_x, moss_y).rgb;
		nm = textureGrad(moss_n, moss_uv, moss_x, moss_y).rgb;
		detail = grass.g;
	}
	grass = mix(vec3(dot(grass, vec3(0.33))), grass, 0.72) * vec3(0.80, 0.78, 0.55) * moss_tint * mix(0.75, 1.25, vary);
	float m = smoothstep(0.30, 0.62, splat.r + (detail - 0.45) * 0.75 * smoothstep(0.0, 0.2, splat.r));
	vec3 w = pow(abs(n), vec3(3.0));
	vec2 side_uv = w.x > w.z ? world.zy : world.xy;
	vec2 wall_uv = side_uv * vec2(0.24, 0.30) + vec2(0.0, 0.06);
	vec2 wall_x = dFdx(wall_uv); vec2 wall_y = dFdy(wall_uv);
	float steep = 1.0 - smoothstep(0.62, 0.84, n.y + (ground.g - 0.2) * 0.3);
	vec3 wall = vec3(0.0);
	vec3 nw = vec3(0.5, 0.5, 1.0);
	if (steep > 0.0) {
		wall = textureGrad(cliff, wall_uv, wall_x, wall_y).rgb;
		nw = textureGrad(cliff_n, wall_uv, wall_x, wall_y).rgb;
	}
	vec3 color = mix(ground, grass, m);
	vec3 nmap = mix(ng, nm, m);
	wall = mix(wall, vec3(dot(wall, vec3(0.4, 0.4, 0.2))), fade * 0.8) * mix(vec3(1.0), soil_tint, 0.55);
	color = mix(color, wall * vec3(0.85, 0.80, 0.78), steep);
	// Hoarfrost keeps to level ground and lets the grain show through.
	float powder = snow * smoothstep(0.70, 0.93, n.y) * smoothstep(0.30, 0.62, vary * 0.5 + 0.35 - (ground.g - 0.15) * 0.8 + m * 0.10) * (1.0 - splat.g);
	color = mix(color, vec3(0.62, 0.70, 0.80), powder * 0.82);
	nmap = mix(nmap, nw, steep);
	float wet = splat.g;
	color *= mix(1.0, 0.42, wet);
	float ice = smoothstep(0.42, 0.58, more.x);
	vec3 sheet = ice > 0.0 ? shards(world.xz * 0.55 + (big.rg - 0.2) * 0.8) : vec3(1.0);
	float crack = (1.0 - smoothstep(0.0, 0.035, sheet.x)) * step(0.35, sheet.y);
	vec3 pane = mix(vec3(0.07, 0.22, 0.31), vec3(0.24, 0.45, 0.56), clamp(vary * 0.7 + sheet.y * 0.3, 0.0, 1.0));
	pane += vec3(0.42, 0.46, 0.48) * crack + vec3(0.10) * (1.0 - smoothstep(0.0, 0.22, sheet.x)) * step(0.35, sheet.y);
	pane = mix(pane, vec3(0.70, 0.78, 0.86), smoothstep(0.0, 0.5, ice * (1.0 - ice) * 4.0) * 0.8);
	color = mix(color, pane, ice);
	float coal = smoothstep(0.30, 0.62, more.y);
	vec3 lump = coal > 0.0 ? shards(world.xz * 3.4 + (big.rg - 0.2) * 1.6 + sin(world.zx * 7.0) * 0.12) : vec3(1.0);
	color = mix(color, mix(vec3(0.030, 0.026, 0.025), vec3(0.16, 0.15, 0.15), smoothstep(0.15, 0.5, lump.x) * lump.y * 0.8), coal);
	float breath = 0.55 + 0.45 * sin(TIME * 1.3 + lump.y * 17.0 + world.x);
	// Only some gaps glow, and nothing runs down the walls: there the pattern would be stretched.
	float glow = pow(1.0 - smoothstep(0.0, 0.26, lump.x), 2.2) * smoothstep(0.12, 0.55, vary * 0.6 + lump.y * 0.5) + 0.07 * step(0.7, lump.y);
	float heat = coal * glow * breath * smoothstep(0.62, 0.88, n.y);
	float sap = smoothstep(0.35, 0.6, splat.b + (ground.r - 0.3) * 0.3);
	color = mix(color, vec3(0.30, 0.085, 0.004) * mix(0.55, 1.2, vary), sap * 0.94);
	color *= mix(1.0, 0.03, splat.a);
	vec4 over = hex_overlay(world.xz, TIME);
	float top = smoothstep(0.72, 0.95, n.y);
	over = mix(vec4(over.rgb * 0.5, 1.0), over, top);
	// Below the surface the water plane carries the overlay instead.
	over = mix(vec4(vec3(0.0), 1.0), over, smoothstep(-0.16, -0.12, world.y));
	ALBEDO = color * over.a;
	EMISSION = over.rgb * mix(0.75, 1.0, color.r) + vec3(0.9, 0.35, 0.02) * sap * 0.05 + vec3(2.4, 0.42, 0.04) * heat;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = mix(mix(1.3, 0.25, sap), 0.12, ice);
	ROUGHNESS = mix(mix(mix(0.93, 0.30, wet), 0.20, sap), 0.10, ice);
	SPECULAR = mix(0.25, 0.6, max(wet, sap * 0.7));
	AO = mix(1.0, 0.55, m * (1.0 - smoothstep(0.2, 0.6, detail)));
	AO_LIGHT_AFFECT = 0.6;
}
