// Genel PBR yüzey: doku + köşe rengiyle ton, dipte kir, yağmurda ıslaklık.
// COLOR.rgb = ton, COLOR.a = tohum. UV2.x = binanın zemininden yükseklik (m).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_normal = false;
uniform float normal_strength = 1.0;
uniform float uv_scale = 1.0;
uniform float tint_strength = 1.0;
uniform float tex_mean = 0.6;           // dokunun ortalama parlaklığı (tonlama için)
uniform float roughness_mul = 1.0;
uniform float roughness_add = 0.0;
uniform float metallic = 0.0;
uniform float specular_amt = 0.5;
uniform float grime_height = 1.4;
uniform float grime_strength = 0.3;
uniform float porosity = 0.6;           // ıslanınca ne kadar koyulaşır
uniform vec3 base_color : source_color = vec3(1.0);
uniform float ao_strength = 0.8;

global uniform float wetness;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 tex = texture(albedo_tex, uv).rgb;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	vec3 tinted = COLOR.rgb * (lum / max(tex_mean, 0.05));
	vec3 alb = mix(tex, tinted, tint_strength) * base_color;
	float g = (1.0 - smoothstep(0.0, grime_height, UV2.x)) * grime_strength;
	alb *= 1.0 - g * 0.6;
	float r = clamp(texture(rough_tex, uv).r * roughness_mul + roughness_add, 0.04, 1.0);
	float w = wetness * porosity;
	alb *= mix(1.0, 0.62, w);
	r = mix(r, 0.18, w * 0.8);
	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = r;
	METALLIC = metallic;
	SPECULAR = specular_amt;
	AO = mix(1.0, texture(ao_tex, uv).r, ao_strength);
	AO_LIGHT_AFFECT = 0.4;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
