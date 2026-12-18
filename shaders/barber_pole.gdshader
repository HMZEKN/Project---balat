// Berber direği: dönen kırmızı-beyaz-mavi şerit.
shader_type spatial;
render_mode blend_mix, cull_back;
void fragment() {
	float s = fract(UV.x * 3.0 + UV.y * 1.6 - TIME * 0.25);
	vec3 c = s < 0.33 ? vec3(0.75, 0.05, 0.05) : (s < 0.5 ? vec3(0.92) : (s < 0.83 ? vec3(0.08, 0.2, 0.65) : vec3(0.92)));
	ALBEDO = c;
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
}
