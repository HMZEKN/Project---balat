// Lamba camı / tabela ışığı: gece parlar.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;
uniform vec3 day_color : source_color = vec3(0.75, 0.74, 0.7);
uniform vec3 glow_color : source_color = vec3(1.0, 0.82, 0.55);
uniform float glow_energy = 4.0;
global uniform float night_factor;
void fragment() {
	float k = smoothstep(0.15, 0.6, night_factor);
	ALBEDO = mix(day_color * COLOR.rgb, glow_color * glow_energy * COLOR.rgb, k);
}
