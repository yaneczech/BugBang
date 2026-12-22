shader_type spatial;
render_mode cull_disabled, depth_draw_always;
#include "res://game/shaders/hexgrid.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D ripple : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(ripple, world.xz * 0.09 + TIME * vec2(0.012, 0.008)).rg - 0.5;
	vec2 b = texture(ripple, world.zx * 0.13 - TIME * vec2(0.010, 0.013)).rg - 0.5;
	vec2 r = a + b;
	float z = texture(depth_map, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float thick = clamp(VERTEX.z - view.z / view.w, 0.0, 3.0);
	vec3 below = textureLod(screen, SCREEN_UV + r * 0.02 * smoothstep(0.0, 0.3, thick), 0.0).rgb;
	float deep = 1.0 - exp(-thick * 3.4);
	float shore = 1.0 - smoothstep(0.01, 0.06, thick + r.x * 0.08);
	ALBEDO = mix(vec3(0.004, 0.022, 0.020), vec3(0.30, 0.34, 0.28), shore * 0.35);
	EMISSION = below * mix(1.0, 0.10, deep) * vec3(0.72, 0.92, 0.85) * (1.0 - shore * 0.3);
	vec4 over = hex_overlay(world.xz, TIME);
	ALBEDO *= over.a;
	EMISSION = EMISSION * over.a + over.rgb * 0.6;
	NORMAL_MAP = vec3(r * 0.55 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.12;
	ROUGHNESS = 0.16;
	SPECULAR = 0.75;
	METALLIC = 0.0;
	ALPHA = smoothstep(0.0, 0.03, thick);
}
