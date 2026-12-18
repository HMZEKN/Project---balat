class_name SkyController
extends Node3D
## Gökyüzü, güneş, ay, sis, ışık ve hava durumu.
## GameClock saatine ve WeatherState durumuna göre her kare güncellenir.

const SKY_SHADER := preload("res://shaders/sky.gdshader")

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var rain: GPUParticles3D
var night_factor := 0.0
var sun_elevation := 0.0

# hava durumu geçişleri yumuşak olsun diye hedefe doğru kayan değerler
var _cover := 0.3
var _fog := 0.0
var _rain_amount := 0.0
var _wet := 0.0
var _follow: Node3D

# Her hava durumu: bulut, bulut koyuluğu, sis, yağmur
const WEATHER := {
	0: {"cover": 0.12, "dark": 0.0, "fog": 0.0, "rain": 0.0},
	1: {"cover": 0.45, "dark": 0.1, "fog": 0.0, "rain": 0.0},
	2: {"cover": 0.9, "dark": 0.45, "fog": 0.25, "rain": 0.0},
	3: {"cover": 0.97, "dark": 0.7, "fog": 0.45, "rain": 1.0},
	4: {"cover": 0.7, "dark": 0.3, "fog": 1.0, "rain": 0.0},
}


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("cloud_tex", _noise(512, 0.006, 5, 3))
	sky_mat.set_shader_parameter("cloud_detail", _noise(256, 0.02, 3, 9))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.75, 0.82)
	env.fog_density = 0.002
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.04
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# güneş ilk eklenir (gök kabuğunda LIGHT0), ay ikinci (LIGHT1)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_angular_distance = 0.6
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.shadow_enabled = false
	moon.light_color = Color(0.62, 0.7, 0.95)
	add_child(moon)
	_build_rain()
	_cover = WEATHER[WeatherState.kind]["cover"]
	_fog = WEATHER[WeatherState.kind]["fog"]
	_rain_amount = WEATHER[WeatherState.kind]["rain"]
	_wet = _rain_amount
	update_now()


func set_follow(n: Node3D) -> void:
	_follow = n


func _noise(size: int, freq: float, oct: int, seed: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = oct
	n.seed = seed
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	return t


func _build_rain() -> void:
	rain = GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 2400
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.visibility_aabb = AABB(Vector3(-16, -12, -16), Vector3(32, 24, 32))
	rain.local_coords = false
	rain.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.5, 14)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 3.0
	pm.initial_velocity_min = 15.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.45)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.82, 0.88, 0.32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	q.material = m
	rain.draw_pass_1 = q
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


## Grafik kalitesine göre ışık/gölge/efekt ayarları
func apply_quality(q: int) -> void:
	var dist: float = [35.0, 55.0, 80.0, 110.0][q]
	sun.directional_shadow_max_distance = dist
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if q == 3:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	env.glow_enabled = q >= 1
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64 if q <= 1 else Sky.RADIANCE_SIZE_128
	rain.amount = [900, 1600, 2400, 3200][q]


func _process(delta: float) -> void:
	var target: Dictionary = WEATHER[WeatherState.kind]
	var k := 1.0 - exp(-delta * 0.6)
	_cover = lerpf(_cover, target["cover"], k)
	_fog = lerpf(_fog, target["fog"], k)
	_rain_amount = lerpf(_rain_amount, target["rain"], 1.0 - exp(-delta * 1.5))
	# zemin yağmurda hızlı ıslanır, yavaş kurur
	var wt: float = target["rain"]
	_wet = move_toward(_wet, wt, delta * (0.12 if wt > _wet else 0.012))
	update_now()
	if _follow:
		rain.global_position = _follow.global_position + Vector3(0, 9, 0)


## Hava durumunu anında uygula (ekran görüntüsü ve testler için)
func snap_weather() -> void:
	var target: Dictionary = WEATHER[WeatherState.kind]
	_cover = target["cover"]
	_fog = target["fog"]
	_rain_amount = target["rain"]
	_wet = target["rain"]
	update_now()


func _sun_dir(h: float) -> Vector3:
	# 06:00 doğu, 12:00 güney (Haliç yönü, +z), 18:00 batı. İstanbul kışın alçak güneş.
	var t := (h - 6.0) / 12.0 * PI
	var max_el := deg_to_rad(52.0)
	var y := sin(t) * sin(max_el)
	var horiz := sqrt(maxf(0.0, 1.0 - y * y))
	var az := t   # 0 = doğu, PI/2 = güney, PI = batı
	return Vector3(cos(az) * horiz, y, sin(az) * horiz).normalized()


func _orient(light: DirectionalLight3D, to_light: Vector3) -> void:
	var fwd := -to_light
	var up := Vector3.UP if absf(fwd.y) < 0.98 else Vector3.FORWARD
	light.global_transform = Transform3D(Basis.looking_at(fwd, up), Vector3.ZERO)


func update_now() -> void:
	var h: float = GameClock.hour
	var sd := _sun_dir(h)
	sun_elevation = sd.y
	var md := -_sun_dir(h + 0.7)
	md.y = absf(md.y) * 0.8 + 0.25
	md = md.normalized()
	_orient(sun, sd)
	_orient(moon, md)

	var e := sd.y
	night_factor = clampf(1.0 - smoothstep(-0.14, 0.06, e), 0.0, 1.0)
	var day := smoothstep(0.0, 0.35, e)
	var golden := smoothstep(-0.05, 0.08, e) * (1.0 - smoothstep(0.1, 0.32, e))
	var cover := _cover
	var dark: float = lerpf(0.0, WEATHER[WeatherState.kind]["dark"], 1.0)

	# gökyüzü renkleri
	var z_day := Color(0.2, 0.42, 0.76)
	var h_day := Color(0.66, 0.77, 0.88)
	var z_gold := Color(0.24, 0.32, 0.55)
	var h_gold := Color(0.98, 0.6, 0.36)
	var z_night := Color(0.012, 0.02, 0.045)
	var h_night := Color(0.04, 0.06, 0.1)
	var zen := z_night.lerp(z_day, day).lerp(z_gold, golden * 0.7)
	var hor := h_night.lerp(h_day, smoothstep(-0.12, 0.3, e)).lerp(h_gold, golden)
	# bulutlu: renkler griye kayar
	var grey := Color(0.5, 0.53, 0.56) * (0.15 + 0.85 * smoothstep(-0.12, 0.3, e))
	zen = zen.lerp(grey * 0.85, cover * 0.75)
	hor = hor.lerp(grey, cover * 0.65)
	sky_mat.set_shader_parameter("zenith_color", zen)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", hor.darkened(0.55))
	sky_mat.set_shader_parameter("sun_glow_color", Color(1.0, 0.72, 0.42).lerp(Color(1.0, 0.92, 0.8), day))
	sky_mat.set_shader_parameter("night", night_factor)
	sky_mat.set_shader_parameter("cloud_cover", cover)
	sky_mat.set_shader_parameter("cloud_dark", dark)
	var lit := Color(1.0, 0.98, 0.95).lerp(Color(1.0, 0.72, 0.55), golden)
	lit = lit * (0.08 + 0.92 * smoothstep(-0.12, 0.2, e))
	sky_mat.set_shader_parameter("cloud_lit", lit.lerp(lit * 0.7, dark))
	sky_mat.set_shader_parameter("cloud_shadow", (Color(0.5, 0.55, 0.64) * (0.06 + 0.94 * smoothstep(-0.12, 0.2, e))).lerp(Color(0.22, 0.24, 0.27), dark))
	sky_mat.set_shader_parameter("cloud_speed", 0.003 + WeatherState.kind * 0.0012)

	# güneş ışığı
	var sun_col := Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.95, 0.88), day)
	sun.light_color = sun_col
	var sun_vis := smoothstep(-0.03, 0.08, e)
	sun.light_energy = sun_vis * lerpf(1.35, 0.25, cover)
	sun.shadow_enabled = sun_vis > 0.05 and cover < 0.93
	sun.shadow_opacity = lerpf(1.0, 0.4, cover)
	moon.light_energy = night_factor * lerpf(0.12, 0.03, cover)

	# ortam
	env.ambient_light_energy = lerpf(0.28, 1.0, smoothstep(-0.15, 0.25, e)) * lerpf(1.0, 0.85, cover)
	env.background_energy_multiplier = lerpf(0.6, 1.0, smoothstep(-0.15, 0.2, e))
	var fog_base := Color(0.7, 0.76, 0.84).lerp(Color(0.95, 0.68, 0.5), golden * 0.6)
	fog_base = fog_base.lerp(Color(0.62, 0.65, 0.68), cover * 0.7)
	fog_base = fog_base * (0.06 + 0.94 * smoothstep(-0.14, 0.25, e))
	env.fog_light_color = fog_base
	env.fog_density = lerpf(0.0018, 0.004, cover) + _fog * 0.03
	env.fog_sky_affect = lerpf(0.2, 0.9, _fog)
	env.tonemap_exposure = lerpf(1.0, 1.25, night_factor)

	# yağmur
	rain.emitting = _rain_amount > 0.25
	rain.amount_ratio = clampf(_rain_amount, 0.0, 1.0)

	RenderingServer.global_shader_parameter_set("night_factor", night_factor)
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	RenderingServer.global_shader_parameter_set("puddle_amount", clampf(_wet * 1.2 - 0.2, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("wind_strength", 0.3 + cover * 0.4 + _rain_amount * 0.4)
