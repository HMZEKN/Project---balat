// Pencere camı + "interior mapping": tek bir düzlemde, bakış açısına göre
// değişen sahte oda derinliği (düşük maliyetli iç mekân). Gece bazı odalar yanar.
// UV: 0..1 (v=0 üst). UV2 = (genişlik, yükseklik) metre.
// COLOR.r = tohum, COLOR.g = gece ışığı (0/1), COLOR.b = tür (0 ev, 1 dükkân), COLOR.a = perde oranı
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float room_depth = 3.2;
uniform float shop_depth = 5.0;
uniform float day_interior = 0.16;
uniform float night_interior = 1.7;

global uniform float night_factor;
global uniform float wetness;

float h11(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec3 pick_wall(float s) {
	float k = h11(s * 3.1);
	if (k < 0.25) return vec3(0.82, 0.78, 0.70);
	if (k < 0.45) return vec3(0.70, 0.76, 0.68);
	if (k < 0.6)  return vec3(0.86, 0.84, 0.80);
	if (k < 0.75) return vec3(0.76, 0.66, 0.56);
	if (k < 0.88) return vec3(0.62, 0.70, 0.78);
	return vec3(0.80, 0.70, 0.66);
}

void fragment() {
	float seed = COLOR.r * 97.0;
	bool shop = COLOR.b > 0.5;
	float W = UV2.x;
	float H = UV2.y;
	float D = shop ? shop_depth : room_depth * (0.8 + 0.5 * h11(seed));
	vec3 v = -VIEW;
	vec3 rd = normalize(vec3(dot(v, TANGENT), dot(v, BINORMAL), dot(v, NORMAL)));
	rd.z = min(rd.z, -0.02);
	vec3 ro = vec3(UV.x * W, (1.0 - UV.y) * H, 0.0);
	float xmin = shop ? -0.2 : -W * 0.7;
	float xmax = shop ? W + 0.2 : W * 1.7;
	float ymin = shop ? -0.15 : -0.95;
	float ymax = shop ? H + 0.4 : H + 0.45;
	float tx = rd.x > 0.0 ? (xmax - ro.x) / rd.x : (xmin - ro.x) / min(rd.x, -1e-4);
	float ty = rd.y > 0.0 ? (ymax - ro.y) / rd.y : (ymin - ro.y) / min(rd.y, -1e-4);
	float tz = -D / rd.z;
	float t = min(tx, min(ty, tz));
	vec3 hit = ro + rd * t;
	vec3 wallc = pick_wall(seed);
	vec3 col;
	float depthk = clamp(-hit.z / D, 0.0, 1.0);
	if (t == tz) {
		col = wallc;
		if (shop) {
			// raflar ve renkli ürünler
			float row = fract(hit.y * 2.2);
			float shelf = step(0.88, row);
			float item = h11(floor(hit.x * 7.0) + floor(hit.y * 2.2) * 13.0 + seed);
			vec3 prod = mix(vec3(0.75, 0.2, 0.15), vec3(0.2, 0.45, 0.7), item);
			prod = mix(prod, vec3(0.85, 0.75, 0.3), step(0.66, item));
			col = mix(prod, vec3(0.35, 0.3, 0.26), shelf);
			col = mix(col, wallc, step(H + 0.1, hit.y));
		} else {
			// dolap / büfe silueti ve bir tablo
			float fx = h11(seed + 1.3) * (xmax - xmin - 1.4) + xmin;
			if (hit.x > fx && hit.x < fx + 1.3 && hit.y < 1.9 - 0.9) {
				col = vec3(0.32, 0.22, 0.16);
			}
			float px = fx + 1.6;
			if (hit.x > px && hit.x < px + 0.6 && hit.y > 0.8 && hit.y < 1.25) {
				col = vec3(0.25, 0.3, 0.32);
			}
		}
	} else if (t == ty) {
		if (rd.y > 0.0) {
			col = vec3(0.88, 0.86, 0.82);
		} else {
			float boards = step(0.93, fract(hit.x * 5.0));
			col = mix(vec3(0.36, 0.25, 0.17), vec3(0.22, 0.15, 0.1), boards);
			if (shop) col = vec3(0.55, 0.53, 0.5);
		}
	} else {
		col = wallc * 0.85;
		if (shop) {
			float row = fract(hit.y * 2.2);
			float item = h11(floor(hit.z * 6.0) + floor(hit.y * 2.2) * 7.0 + seed);
			col = mix(mix(vec3(0.7, 0.55, 0.2), vec3(0.3, 0.55, 0.3), item), vec3(0.3), step(0.88, row));
		}
	}
	col *= mix(1.0, 0.45, depthk);
	bool lit = COLOR.g > 0.5 || shop;
	float lamp = lit ? night_interior * (shop ? 1.4 : 1.0) : 0.02;
	vec3 lampc = shop ? vec3(1.0, 0.97, 0.9) : vec3(1.0, 0.78, 0.5);
	vec3 interior = col * mix(vec3(day_interior), lampc * lamp, night_factor);

	// perdeler
	float cov = COLOR.a;
	float lx = UV.x;
	float curtain = 0.0;
	if (!shop) {
		float side = smoothstep(cov * 0.5 + 0.02, cov * 0.5 - 0.02, min(lx, 1.0 - lx));
		float lace = h11(seed + 7.7) < 0.45 ? 0.55 : 0.0;   // ortada tül
		float folds = 0.85 + 0.15 * sin(lx * 70.0 + seed);
		curtain = max(side, lace * smoothstep(0.02, 0.1, UV.y)) * folds;
	}
	vec3 cc = h11(seed + 2.0) < 0.6 ? vec3(0.86, 0.83, 0.76) : vec3(0.62, 0.55, 0.45);
	vec3 emis = mix(interior, cc * mix(vec3(day_interior * 1.4), lampc * lamp * 0.55, night_factor), curtain * 0.85);
	ALBEDO = cc * curtain * 0.5 + vec3(0.01);
	EMISSION = emis;
	ROUGHNESS = mix(0.03, 0.6, curtain * 0.3);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
