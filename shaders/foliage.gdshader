shader_type spatial;
// Yaprak kartları: alfa kesmeli yaprak kümesi dokusu, iki yüzlü, rüzgârda hafif salınım.
// COLOR.rgb renk tonu, COLOR.a ağaç başına rastgele tohum.
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
global uniform float wind_strength;
global uniform float wetness;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * (1.1 + wind_strength * 1.6);
	float amp = 0.025 + wind_strength * 0.11;
	float sway = sin(t + wp.x * 0.35 + wp.z * 0.27 + COLOR.a * 6.28) * amp;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
	VERTEX.y += cos(t * 1.3 + wp.x * 0.5) * amp * 0.3;
	// taç ışığı yumuşak düşsün diye normaller yukarı bükülür
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.5));
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = t.rgb * COLOR.rgb * 1.55 * (1.0 - wetness * 0.18);
	ROUGHNESS = 0.78 - wetness * 0.3;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.22, 0.28, 0.1);
}
