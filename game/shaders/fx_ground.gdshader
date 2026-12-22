shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Marks that lie on the ground for a moment: 0 whirlpool, 1 cracks, 2 sticky puddle.
uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 1.0;      // 0..1 how far it has spread or opened
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest;
varying vec2 flat_at;
float rand(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rand(i.x + i.y * 57.0), rand(i.x + 1.0 + i.y * 57.0), f.x), mix(rand(i.x + (i.y + 1.0) * 57.0), rand(i.x + 1.0 + (i.y + 1.0) * 57.0), f.x), f.y);
}
void vertex() {
	flat_at = VERTEX.xz;         // unit disc
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(eye.xyz * (1.0 - 0.13 / max(length(eye.xyz), 1.0)), 1.0);
	POSITION = PROJECTION_MATRIX * eye;
	POSITION.z = near.z / near.w * POSITION.w;
}
void fragment() {
	float r = length(flat_at);
	float a = atan(flat_at.y, flat_at.x);
	vec3 color = tint.rgb;
	float alpha = 0.0;
	if (kind == 0) {
		float turn = a + 5.5 * log(r + 0.12) + TIME * 7.0;
		// Torn streams of foam: broad swells, thin threads and bubbles, all wound the same way.
		vec2 round_at = vec2(cos(turn), sin(turn));
		float broad = noise(round_at * 2.6 + r * 2.0);
		float threads = noise(round_at * 9.0 + vec2(r * 5.0, -r * 3.0));
		float grain = noise(flat_at * 34.0 + round_at);
		float foam = smoothstep(0.56, 0.86, broad * 0.62 + threads * 0.48 + (grain - 0.5) * 0.30) * 0.85;
		foam += smoothstep(0.14, 0.0, abs(r - 0.90 * amount)) * smoothstep(0.35, 0.8, threads) * 0.7;
		foam += smoothstep(0.22, 0.10, r) * 0.25 * grain;
		color = mix(mix(vec3(0.01, 0.07, 0.10), tint.rgb, smoothstep(0.0, 0.75, r)), vec3(0.85, 0.97, 1.0), clamp(foam, 0.0, 1.0) * smoothstep(0.04, 0.3, r));
		alpha = (0.80 + 0.20 * foam) * (1.0 - smoothstep(0.86, 1.0, r / max(amount, 0.01) + grain * 0.10));
	} else if (kind == 1) {
		float line = 0.0;
		for (int i = 0; i < 9; i++) {
			float n = float(i);
			float way = (n + rand(n) * 0.7) * 6.28318 / 9.0;
			float bend = (noise(vec2(r * 7.0, n * 9.0)) - 0.5) * 0.7 + (noise(vec2(r * 19.0, n * 5.0)) - 0.5) * 0.25;
			float off = abs(mod(a - way - bend + 9.42477, 6.28318) - 3.14159) * r;
			float reach = (0.6 + 0.4 * rand(n + 20.0)) * amount;
			float w = 0.050 * (1.0 - r / max(reach, 0.01));
			line = max(line, smoothstep(w, w * 0.35, off) * step(r, reach));
		}
		color = mix(vec3(0.02, 0.01, 0.005), tint.rgb, 0.12);
		alpha = line * 0.92;
	} else {
		float edge = 0.62 + 0.30 * noise(vec2(cos(a), sin(a)) * 2.4 + 7.0) ;
		float d = r / (edge * max(amount, 0.01));
		float shine = smoothstep(0.55, 0.9, noise(flat_at * 5.0 + 3.0)) * smoothstep(0.9, 0.5, d);
		color = tint.rgb * (0.65 + 0.5 * smoothstep(1.0, 0.7, d)) + vec3(1.0, 0.9, 0.6) * shine * 0.5;
		alpha = 0.88 * smoothstep(1.0, 0.94, d);
	}
	if (kind != 0) {
		// Cracks and puddles belong to the ground: none of them may hang in the air past an edge.
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
		alpha *= 1.0 - smoothstep(0.25, 0.40, VERTEX.z - behind.z / behind.w);
	}
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0) * fade;
}
