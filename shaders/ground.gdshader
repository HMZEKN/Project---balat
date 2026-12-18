// Zemin: dünya XZ koordinatından UV (eğri sokaklarda kesintisiz), büyük ölçekli
// renk değişimi (tekrarı kırar), yağmurda su birikintileri.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_normal = false;
uniform float tile_size = 2.0;
uniform float tint_strength = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float macro_strength = 0.25;
uniform float normal_strength = 1.0;
uniform float puddle_factor = 1.0;
uniform float ao_strength = 1.0;
uniform float rough_bias = 0.0;
uniform bool use_uv = false;       // kaldırım/bordür gibi kendi UV'si olanlar için

global uniform float wetness;
global uniform float puddle_amount;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = use_uv ? UV : wpos.xz / tile_size;
	vec3 alb = texture(albedo_tex, uv).rgb;
	alb = mix(alb, alb * tint, tint_strength);
	float macro = texture(mask_tex, wpos.xz * 0.013).r;
	float macro2 = texture(mask_tex, wpos.xz * 0.061 + 0.5).r;
	alb *= mix(1.0 - macro_strength, 1.0 + macro_strength * 0.6, macro * 0.7 + macro2 * 0.3);
	float rough = clamp(texture(rough_tex, uv).r + rough_bias, 0.05, 1.0);
	float ao = texture(ao_tex, uv).r;
	vec3 nrm = has_normal ? texture(normal_tex, uv).rgb : vec3(0.5, 0.5, 1.0);
	// ıslaklık: derzler (düşük AO) önce dolar
	float w = wetness;
	float pud = smoothstep(0.62, 0.7, texture(mask_tex, wpos.xz * 0.045 + 0.21).r + (1.0 - ao) * 0.35) * puddle_amount * puddle_factor;
	alb *= mix(1.0, 0.55, w * 0.85);
	rough = mix(rough, 0.2, w * 0.75);
	rough = mix(rough, 0.03, pud);
	nrm = mix(nrm, vec3(0.5, 0.5, 1.0), pud * 0.9);
	alb = mix(alb, alb * 0.7, pud);
	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	AO = mix(1.0, ao, ao_strength);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
}
