// Cephe sıvası: renk tonu, yer yer dökülüp altından tuğla görünen sıva,
// dipte kir/nem, pencere altlarında yağmur izleri, ıslaklık.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D brick_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_normal = false;
uniform bool use_reveal = true;
uniform float uv_scale = 1.0;
uniform float brick_scale = 1.0;
uniform float tex_mean = 0.62;
uniform float tint_strength = 0.92;
uniform float reveal_amount = 0.22;
uniform float grime_height = 1.8;
uniform float grime_strength = 0.4;
uniform float streak_strength = 0.18;
uniform float normal_strength = 1.0;

global uniform float wetness;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 tex = texture(albedo_tex, uv).rgb;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	// tonlu sıva; dokunun ayrıntısı korunur
	vec3 plaster = mix(tex, COLOR.rgb * (lum / tex_mean), tint_strength);
	// renk solması: büyük ölçekli leke
	float big = texture(mask_tex, uv * 0.11 + COLOR.a * 7.13).r;
	plaster = mix(plaster, plaster * vec3(0.93, 0.9, 0.86) + 0.03, smoothstep(0.45, 0.8, big) * 0.6);
	vec3 alb = plaster;
	vec3 nrm = has_normal ? texture(normal_tex, uv).rgb : vec3(0.5, 0.5, 1.0);
	float rough = texture(rough_tex, uv).r * 0.9 + 0.1;
	if (use_reveal) {
		float hb = 1.0 - smoothstep(0.0, 4.5, UV2.x);   // dipte daha çok dökülme
		float m = texture(mask_tex, uv * 0.23 + COLOR.a * 3.71).r;
		float m2 = texture(mask_tex, uv * 0.9 + 0.37).r;
		float th = 1.0 - reveal_amount * (0.55 + hb * 0.9);
		float k = smoothstep(th, th + 0.035, m * 0.85 + m2 * 0.15);
		float edge = smoothstep(th - 0.05, th, m * 0.85 + m2 * 0.15) - k;
		vec2 buv = uv * brick_scale;
		vec3 b = texture(brick_albedo, buv).rgb;
		alb = mix(alb, b, k);
		alb *= 1.0 - edge * 0.35;                        // sıva kenarı gölgesi
		if (has_normal) {
			nrm = mix(nrm, texture(brick_normal, buv).rgb, k);
		}
		rough = mix(rough, 0.85, k);
	}
	// dipte nem ve kir
	float g = (1.0 - smoothstep(0.0, grime_height, UV2.x));
	g = g * g * grime_strength;
	alb *= 1.0 - g * 0.55;
	alb = mix(alb, alb * vec3(0.92, 0.95, 0.85), g);
	// dikey yağmur izleri
	float s = texture(mask_tex, vec2(uv.x * 3.1, UV2.x * 0.04 + COLOR.a)).r;
	alb *= 1.0 - smoothstep(0.55, 0.9, s) * streak_strength;
	float w = wetness * 0.75;
	alb *= mix(1.0, 0.6, w);
	rough = mix(rough, 0.25, w);
	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
}
