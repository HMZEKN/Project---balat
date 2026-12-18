// Gökyüzü: saate göre renkler (betik ayarlar), güneş ve ay diski, yıldızlar,
// hareketli bulutlar (hava durumuna göre yoğunluk).
shader_type sky;
render_mode use_half_res_pass;

uniform vec3 zenith_color : source_color = vec3(0.22, 0.42, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.76, 0.84);
uniform vec3 ground_color : source_color = vec3(0.3, 0.32, 0.34);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.75, 0.45);
uniform float sun_size = 0.9994;
uniform float night = 0.0;
uniform float cloud_cover = 0.4;
uniform float cloud_dark = 0.0;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.55, 0.6, 0.68);
uniform float cloud_speed = 0.004;
uniform float sky_exposure = 1.0;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_detail : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, h));
	// güneş
	vec3 sd = LIGHT0_DIRECTION;
	float sdot = dot(d, sd);
	float glow = pow(clamp(sdot, 0.0, 1.0), 8.0) * (1.0 - night);
	col += sun_glow_color * glow * 0.5 * (1.0 - cloud_cover * 0.6);
	float halo = pow(clamp(sdot, 0.0, 1.0), 64.0);
	col += sun_glow_color * halo * 0.6 * (1.0 - night) * (1.0 - cloud_cover * 0.7);
	if (!AT_CUBEMAP_PASS && sdot > sun_size && LIGHT0_ENABLED) {
		col += LIGHT0_COLOR * 18.0 * (1.0 - cloud_cover * 0.9) * smoothstep(sun_size, sun_size + 0.0002, sdot);
	}
	// ay
	if (LIGHT1_ENABLED) {
		float md = dot(d, LIGHT1_DIRECTION);
		if (md > 0.9996) {
			col += vec3(0.95, 0.95, 1.0) * 2.2 * night * (1.0 - cloud_cover * 0.8);
		}
		col += vec3(0.5, 0.55, 0.7) * pow(clamp(md, 0.0, 1.0), 200.0) * 0.4 * night;
	}
	// yıldızlar
	if (night > 0.01 && h > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 g = floor(d * 380.0);
		float st = hash(g);
		float twinkle = 0.7 + 0.3 * sin(TIME * 2.0 + st * 50.0);
		col += vec3(step(0.9975, st) * twinkle * 1.4) * night * smoothstep(0.0, 0.25, h) * (1.0 - cloud_cover);
	}
	// bulutlar
	if (h > 0.0) {
		vec2 cuv = d.xz / (h + 0.12) * 0.22;
		float n = texture(cloud_tex, cuv + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4)).r;
		float n2 = texture(cloud_detail, cuv * 3.1 + vec2(TIME * cloud_speed * 1.7, 0.0)).r;
		float c = n * 0.75 + n2 * 0.25;
		float th = 1.0 - cloud_cover;
		float a = smoothstep(th - 0.08, th + 0.22, c) * smoothstep(0.0, 0.12, h);
		vec3 cl = mix(cloud_lit, cloud_shadow, clamp((c - th) * 1.8 + cloud_dark, 0.0, 1.0));
		cl += sun_glow_color * glow * 0.6;
		col = mix(col, cl, a * 0.95);
	}
	COLOR = col * sky_exposure;
}
