class_name AudioManager
extends Node3D
## Mahallenin sesleri: rüzgâr, şehir uğultusu, yağmur, deniz, martılar,
## vapur düdüğü, ayak sesleri, dükkan sesleri (çay kaşığı, makas).
## Tüm sesler tools/make_sounds.py ile projede üretildi.

const DIR := "res://assets/sounds/"

var sky: SkyController
var player: Player
var listener_node: Node3D        # etkin kamera (her karede güncellenir)
var _streams := {}
var _wind: AudioStreamPlayer
var _city: AudioStreamPlayer
var _night: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _steps: AudioStreamPlayer
var _gulls: Array[AudioStreamPlayer3D] = []
var _ferry: AudioStreamPlayer3D
var _shops: Array[Dictionary] = []     # {"player": AudioStreamPlayer3D, "kind": String, "t": float}
var _gull_t := 4.0
var _ferry_t := 25.0
var _rng := RandomNumberGenerator.new()
var _rain_vol := 0.0


func _ready() -> void:
	_rng.seed = 7
	if AudioServer.get_bus_index("Ortam") < 0:
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Ortam")
		AudioServer.set_bus_send(bi, "Master")
	_wind = _loop_2d("wind_loop", -14.0)
	_city = _loop_2d("city_loop", -20.0)
	_night = _loop_2d("night_loop", -80.0)
	_rain = _loop_2d("rain_loop", -80.0)
	_steps = AudioStreamPlayer.new()
	_steps.volume_db = -9.0
	add_child(_steps)
	Settings.changed.connect(_on_setting)
	apply_volume()


func _on_setting(k: String) -> void:
	if k.begins_with("audio/"):
		apply_volume()


func apply_volume() -> void:
	var m: float = float(Settings.get_value("audio/master"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(m, 0.0001)))
	AudioServer.set_bus_mute(0, m <= 0.001)
	var a: float = float(Settings.get_value("audio/ambience"))
	var bi := AudioServer.get_bus_index("Ortam")
	if bi >= 0:
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(a, 0.0001)))
		AudioServer.set_bus_mute(bi, a <= 0.001)


func stream(key: String) -> AudioStream:
	if _streams.has(key):
		return _streams[key]
	var path := DIR + key + ".wav"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	_streams[key] = s
	return s


func _make_loop(s: AudioStream) -> void:
	var w := s as AudioStreamWAV
	if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)


func _loop_2d(key: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ortam"
	var s := stream(key)
	if s:
		_make_loop(s)
		p.stream = s
	p.volume_db = db
	p.autoplay = s != null
	add_child(p)
	return p


func _loop_3d(parent: Node3D, key: String, pos: Vector3, db: float, unit: float, max_d: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ortam"
	var s := stream(key)
	if s:
		_make_loop(s)
		p.stream = s
	p.position = pos
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = max_d
	p.attenuation_filter_cutoff_hz = 6000.0
	parent.add_child(p)
	if s:
		p.play(_rng.randf() * s.get_length())
	return p


func _one_shot_3d(parent: Node3D, pos: Vector3, db: float, unit: float, max_d: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = max_d
	parent.add_child(p)
	return p


## Tek seferlik konumlu ses: çalınca kendini siler.
func play_at(parent: Node3D, key: String, offset: Vector3, db: float, unit: float, max_d: float, pitch := 1.0) -> void:
	var s := stream(key)
	if s == null or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.position = offset
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = max_d
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()


## Dünya kurulduktan sonra çağrılır: konumlu sesleri yerleştirir.
func setup_world(world: Node3D, animated: Array) -> void:
	# deniz: rıhtım boyunca ve iskele ucunda
	for x: float in [-66.0, -33.0, 0.0, 33.0, 66.0]:
		_loop_3d(world, "sea_loop", Vector3(x, 0.5, 67.0), -6.0, 9.0, 70.0)
	_loop_3d(world, "sea_loop", Vector3(38.0, 0.5, 93.0), -4.0, 10.0, 80.0)
	# martılar ve vapur
	for n in animated:
		var node := n as Node3D
		if node == null:
			continue
		if node.has_meta("gull"):
			var gp := _one_shot_3d(node, Vector3.ZERO, 2.0, 14.0, 160.0)
			_gulls.append(gp)
		elif node.has_meta("ferry"):
			_ferry = _one_shot_3d(node, Vector3(0, 8, 0), 12.0, 60.0, 1500.0)
			_ferry.stream = stream("ferry_horn")
			_ferry.attenuation_filter_cutoff_hz = 3000.0
	# dükkanlar: kahvehane ve çay ocağında çay kaşığı, berberde makas
	for id in Registry.ids_of_type("business"):
		var e: Dictionary = Registry.get_entry(id)
		var data: Dictionary = e.get("data", {})
		var kind: String = str(data.get("type", ""))
		var b := e.get("node") as Node3D
		if b == null or not (kind in ["kahvehane", "cay_ocagi", "berber"]):
			continue
		var p := _one_shot_3d(world, b.global_position + Vector3(0, 1.4, 0), -4.0, 3.0, 22.0)
		_shops.append({"player": p, "kind": kind, "t": _rng.randf_range(1.0, 5.0)})


## Oyuncunun ayak sesi sinyaline bağlanır.
func on_footstep(_surface: String) -> void:
	if player == null:
		return
	var lp := player.global_position
	var wood := lp.x > 30.0 and lp.x < 46.0 and lp.z > 65.6 and lp.z < 92.0
	var key: String = ("step_wood_%d" % _rng.randi_range(1, 3)) if wood else ("step_stone_%d" % _rng.randi_range(1, 4))
	var s := stream(key)
	if s == null:
		return
	_steps.stream = s
	_steps.pitch_scale = _rng.randf_range(0.88, 1.12)
	var db := -6.0 if player.running else -10.0
	if player.crouching:
		db -= 8.0
	_steps.volume_db = db + _rng.randf_range(-1.5, 1.0)
	_steps.play()


func _process(delta: float) -> void:
	if sky == null:
		return
	listener_node = get_viewport().get_camera_3d()
	var night: float = sky.night_factor
	var rain_target: float = float(SkyController.WEATHER[WeatherState.kind]["rain"])
	var fog: float = float(SkyController.WEATHER[WeatherState.kind]["fog"])
	_rain_vol = move_toward(_rain_vol, rain_target, delta * 0.4)
	_rain.volume_db = linear_to_db(maxf(_rain_vol, 0.0001)) - 6.0
	var h := 0.0
	if listener_node:
		h = clampf(listener_node.global_position.y / 30.0, 0.0, 1.0)
	var wind := 0.35 + 0.4 * float(SkyController.WEATHER[WeatherState.kind]["cover"]) + 0.3 * h + 0.3 * _rain_vol
	_wind.volume_db = linear_to_db(clampf(wind, 0.05, 1.2)) - 16.0
	_city.volume_db = linear_to_db(1.0 - 0.6 * night) - 20.0
	_night.volume_db = linear_to_db(maxf(night * (1.0 - _rain_vol), 0.0001)) - 18.0

	# martılar: gündüz, yağmurda ve sisde seyrek
	_gull_t -= delta
	if _gull_t <= 0.0:
		var quiet := night > 0.5 or _rain_vol > 0.5
		_gull_t = _rng.randf_range(4.0, 11.0) * (3.0 if fog > 0.5 else 1.0)
		if not quiet and not _gulls.is_empty():
			var g := _gulls[_rng.randi() % _gulls.size()]
			g.stream = stream("gull_%d" % _rng.randi_range(1, 3))
			g.pitch_scale = _rng.randf_range(0.9, 1.12)
			g.play()

	# vapur düdüğü: arada bir, sisli havada daha sık
	_ferry_t -= delta
	if _ferry_t <= 0.0:
		_ferry_t = _rng.randf_range(70.0, 130.0) * (0.4 if fog > 0.5 else 1.0)
		if _ferry and _ferry.stream:
			_ferry.play()

	# dükkan sesleri yalnızca yakındayken ve dükkanlar açıkken (07-23)
	var open := GameClock.hour >= 7.0 and GameClock.hour < 23.0
	for d in _shops:
		var t: float = float(d["t"]) - delta
		if t <= 0.0:
			var kind: String = d["kind"]
			t = _rng.randf_range(2.5, 7.0) if kind != "berber" else _rng.randf_range(3.0, 9.0)
			var p := d["player"] as AudioStreamPlayer3D
			if open and listener_node and listener_node.global_position.distance_to(p.global_position) < 24.0:
				p.stream = stream(("scissors_%d" % _rng.randi_range(1, 2)) if kind == "berber" else ("tea_clink_%d" % _rng.randi_range(1, 3)))
				p.pitch_scale = _rng.randf_range(0.93, 1.07)
				p.play()
		d["t"] = t
