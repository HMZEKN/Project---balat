// Arka plan evlerinin pencereleri: gündüz koyu cam, gece bazıları yanar.
// COLOR.a > 0.5 ise bu pencere gece yanar; COLOR.rgb ışık tonu.
shader_type spatial;
render_mode blend_mix, cull_back, unshaded;
global uniform float night_factor;
void fragment() {
	float lit = step(0.5, COLOR.a) * smoothstep(0.2, 0.7, night_factor);
	vec3 day = vec3(0.06, 0.07, 0.08) + vec3(0.1, 0.12, 0.14) * (1.0 - UV.y);
	vec3 night_off = vec3(0.012, 0.014, 0.02);
	vec3 base = mix(day, night_off, smoothstep(0.1, 0.6, night_factor));
	ALBEDO = mix(base, COLOR.rgb * 2.6, lit);
}
