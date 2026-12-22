// Tactical overlay projected straight onto the ground.
uniform sampler2D board_map : filter_nearest;   // r move, g attack, b threat, a area
uniform sampler2D board_mark : filter_nearest;  // r on board, g hover, b spawn, a path
uniform float overlay_strength = 1.0;
uniform vec3 side_light = vec3(1.0, 0.55, 0.03);   // whoever is playing
uniform vec4 active_spot = vec4(0.0);               // x, z, strength of the light under whoever acts
uniform vec3 active_light = vec3(1.0, 0.55, 0.03);
const vec2 BOARD = vec2(32.0, 16.0);

vec2 hex_round(vec2 h) {
	vec3 c = vec3(h.x, h.y, -h.x - h.y);
	vec3 r = round(c);
	vec3 d = abs(r - c);
	if (d.x > d.y && d.x > d.z) r.x = -r.y - r.z;
	else if (d.y > d.z) r.y = -r.x - r.z;
	return r.xy;
}
vec2 hex_center(vec2 h) { return vec2(1.7320508 * (h.x + h.y * 0.5), 1.5 * h.y); }
vec2 hex_uv(vec2 h) { return (h + BOARD * 0.5 + 0.5) / BOARD; }

// Returns rgb light to add and, in a, how much of the ground to keep.
vec4 hex_overlay(vec2 p, float time) {
	vec2 cell = hex_round(vec2(0.57735027 * p.x - p.y / 3.0, 0.6666667 * p.y));
	vec2 local = p - hex_center(cell);
	vec4 map = texture(board_map, hex_uv(cell));
	vec4 mark = texture(board_mark, hex_uv(cell));
	vec2 dirs[6] = {vec2(1, 0), vec2(0, 1), vec2(-1, 1), vec2(-1, 0), vec2(0, -1), vec2(1, -1)};
	float aa = max(fwidth(p.x), 0.004) * 1.2;
	float nearest = 1.0;
	for (int i = 0; i < 6; i++) nearest = min(nearest, 0.8660254 - dot(local, normalize(hex_center(dirs[i]))));
	float grid = (1.0 - smoothstep(0.008, 0.008 + aa * 1.6, nearest)) * mark.r;
	float pulse = 0.5 + 0.5 * sin(time * 4.0);
	vec3 light = vec3(0.0);
	float keep = 1.0;
	light += vec3(0.55, 0.45, 0.30) * grid * 0.16;
	keep -= grid * 0.22;
	// Only soft tints live in the soil; the outlines are BoardLines above it.
	light += side_light * map.r * 0.105;
	light += vec3(0.85, 0.05, 0.015) * map.b * 0.20;
	keep -= map.b * 0.30;
	light += vec3(1.0, 0.86, 0.62) * map.g * (0.07 + 0.03 * pulse);
	light += vec3(1.0, 0.86, 0.62) * map.a * 0.16;
	light += vec3(1.0, 0.85, 0.45) * mark.a * (1.0 - smoothstep(0.10, 0.13, length(local))) * 0.9;
	light += vec3(1.0, 0.93, 0.75) * mark.g * 0.13;
	float dist = length(local);
	float quake = (1.0 - smoothstep(0.02, 0.05, abs(dist - fract(time * 0.5) * 0.72))) * (1.0 - fract(time * 0.5));
	light += vec3(1.0, 0.35, 0.05) * mark.b * (quake * 0.7 + (1.0 - smoothstep(0.1, 0.5, dist)) * 0.12);
	// Whoever acts stands in a pool of light ; its rim is a BoardLines hoop.
	float from_active = length(p - active_spot.xy);
	vec3 spot = active_light * (1.0 - smoothstep(0.70, 0.76, from_active)) * 0.30;
	return vec4(light * overlay_strength + spot * active_spot.z, mix(1.0, clamp(keep, 0.0, 1.0), overlay_strength));
}
