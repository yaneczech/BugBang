shader_type spatial;
render_mode ambient_light_disabled;

uniform vec4 enamel : source_color = vec4(0.9, 0.6, 0.2, 1.0);
uniform float material_roughness : hint_range(0.0, 1.0) = 0.56;
uniform float edge_sheen : hint_range(0.0, 1.0) = 0.08;
varying vec3 surface_point;

void vertex() {
	surface_point = VERTEX;
}

void fragment() {
	vec3 mottling = sin(surface_point * vec3(73.0, 111.0, 89.0));
	float grain = mottling.x * mottling.y * mottling.z;
	ALBEDO = enamel.rgb * (0.99 + grain * 0.033);
	ROUGHNESS = material_roughness;
	float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.2);
	EMISSION = ALBEDO * 0.33 + mix(vec3(0.63, 0.74, 0.73), ALBEDO, 0.45) * edge_sheen * rim;
}

void light() {
	float diffuse = max(dot(NORMAL, LIGHT), 0.0);
	float bands = 0.29 * smoothstep(0.13, 0.31, diffuse)
		+ 0.28 * smoothstep(0.42, 0.60, diffuse)
		+ 0.18 * smoothstep(0.71, 0.90, diffuse);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * bands * ATTENUATION;
	float reflected = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float shine = smoothstep(mix(0.94, 0.79, material_roughness), 0.997, reflected);
	SPECULAR_LIGHT += LIGHT_COLOR * shine * (1.0 - material_roughness) * 0.055 * ATTENUATION;
}
