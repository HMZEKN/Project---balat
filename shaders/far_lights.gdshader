// Karşı kıyı şehir ışıkları: gece görünen küçük parlak noktalar (ekleyerek karışım).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float night_factor;
void vertex() {
	// kameraya dönük kare
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 d = UV - 0.5;
	float a = smoothstep(0.5, 0.0, length(d));
	float k = smoothstep(0.25, 0.75, night_factor);
	ALBEDO = COLOR.rgb * a * k * 1.6;
}
