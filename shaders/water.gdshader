// Haliç suyu: kayan iki normal haritası, Fresnel yansıması, yeşilimsi derin renk,
// güneş parıltısı. Mobil için yalnızca parça (fragment) tabanlı dalga.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.03, 0.09, 0.09);
uniform vec3 shallow_color : source_color = vec3(0.07, 0.16, 0.15);
uniform float wave_scale = 0.045;
uniform float wave_speed = 0.02;
uniform float normal_strength = 0.6;

global uniform float wind_strength;
global uniform float wetness;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = wind_strength * 0.12;
	VERTEX.y += sin(wpos.x * 0.21 + TIME * 0.9) * a + sin(wpos.z * 0.17 + TIME * 0.7) * a;
}

void fragment() {
	float sp = wave_speed * (0.6 + wind_strength);
	vec2 uva = wpos.xz * wave_scale + vec2(TIME * sp, TIME * sp * 0.6);
	vec2 uvb = wpos.xz * wave_scale * 2.3 + vec2(-TIME * sp * 0.8, TIME * sp * 1.1);
	vec3 na = texture(wave_a, uva).rgb;
	vec3 nb = texture(wave_b, uvb).rgb;
	vec3 n = normalize(vec3((na.xy + nb.xy) - 1.0, 1.0));
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float fade = clamp(dist / 400.0, 0.0, 1.0);
	NORMAL_MAP = mix(n * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), fade * 0.6);
	NORMAL_MAP_DEPTH = normal_strength * (1.0 + wind_strength);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(shallow_color, deep_color, clamp(fres + fade * 0.5, 0.0, 1.0));
	ROUGHNESS = 0.05 + wetness * 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
