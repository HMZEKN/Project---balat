class_name CritterAnimator
extends Node
## Kediler ve güvercinler.
## Kedi: kuyruğunu sallar, oyuncu yaklaşınca başını çevirir, yakındayken arada miyavlar.
## Güvercin: gagalar, küçük adımlarla dolaşır; oyuncu yaklaşınca ya da koşarak gelince
## bütün sürü havalanır, bir süre sonra yerine geri konar.

var critters: Array[Node3D] = []
var viewer: Node3D
var audio: AudioManager
var follow_camera := true      # izleyici = etkin kamera
var _t := 0.0
var _last_viewer := Vector3.ZERO
var _viewer_speed := 0.0
var _flock_alarm := {}       # sürü no -> havalanma zamanı
var _rng := RandomNumberGenerator.new()

const FLEE_DIST := 3.2
const FLEE_DIST_RUN := 6.5
const AWAY_TIME := 22.0


func setup(list: Array[Node3D]) -> void:
	critters.clear()
	for n in list:
		if n.has_meta("cat") or n.has_meta("pigeon"):
			critters.append(n)
	_rng.seed = 99


func _process(delta: float) -> void:
	_t += delta
	var vp := Vector3(0, -1000, 0)
	if follow_camera and is_inside_tree():
		viewer = get_viewport().get_camera_3d()
	if viewer and is_instance_valid(viewer):
		vp = viewer.global_position
		_viewer_speed = lerpf(_viewer_speed, vp.distance_to(_last_viewer) / maxf(delta, 0.001), clampf(delta * 4.0, 0.0, 1.0))
		_last_viewer = vp
	for n in critters:
		if not is_instance_valid(n):
			continue
		if n.has_meta("cat"):
			_cat(n, vp, delta)
		else:
			_pigeon(n, vp, delta)


func _cat(n: Node3D, vp: Vector3, delta: float) -> void:
	var c: Dictionary = n.get_meta("cat")
	var ph: float = c["phase"]
	var tail := c["tail"] as Node3D
	var head := c["head"] as Node3D
	var pose: String = c["pose"]
	var d := n.global_position.distance_to(vp)
	if d > 45.0:
		return
	var sway := sin(_t * (2.2 if d < 4.0 else 1.1) + ph)
	if pose == "stand":
		tail.rotation.z = 0.2 + sway * 0.25
		tail.rotation.y = sway * 0.3
	else:
		tail.rotation.y = sway * 0.35
	var target_yaw := sin(_t * 0.23 + ph) * 0.6
	var target_pitch := 0.0
	if d < 7.0:
		var local := n.global_transform.affine_inverse() * vp
		var to := local - head.position
		target_yaw = clampf(atan2(-to.z, to.x), -1.3, 1.3)
		target_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.6)
	head.rotation.y = lerp_angle(head.rotation.y, target_yaw, clampf(delta * 3.0, 0.0, 1.0))
	head.rotation.z = lerpf(head.rotation.z, target_pitch, clampf(delta * 3.0, 0.0, 1.0))
	var mt: float = float(c["meow_t"]) - delta
	if mt <= 0.0:
		mt = _rng.randf_range(7.0, 16.0)
		if d < 4.5 and audio:
			audio.play_at(n, "cat_meow_%d" % _rng.randi_range(1, 2), Vector3(0.2, 0.3, 0), -6.0, 2.5, 18.0, _rng.randf_range(0.9, 1.15))
	c["meow_t"] = mt


func _pigeon(n: Node3D, vp: Vector3, delta: float) -> void:
	var p: Dictionary = n.get_meta("pigeon")
	var state: String = p["state"]
	var ph: float = p["phase"]
	var fi: int = p["flock"]
	var home: Vector3 = p["home"]
	var wl := p["wl"] as Node3D
	var wr := p["wr"] as Node3D
	var t: float = float(p["t"]) + delta
	match state:
		"idle":
			var d := n.position.distance_to(vp)
			var run := _viewer_speed > 3.0
			if d < FLEE_DIST or (run and d < FLEE_DIST_RUN) or (_flock_alarm.has(fi) and _t - float(_flock_alarm[fi]) < 1.0):
				if not _flock_alarm.has(fi) or _t - float(_flock_alarm[fi]) > 3.0:
					_flock_alarm[fi] = _t
					if audio:
						audio.play_at(n, "wings_flap", Vector3.ZERO, 2.0, 6.0, 40.0)
				var away := n.position - vp
				away.y = 0.0
				if away.length() < 0.1:
					away = Vector3(cos(ph), 0, sin(ph))
				away = away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
				p["dir"] = away
				state = "fly"
				t = 0.0
				n.rotation.y = atan2(-away.z, away.x)
			else:
				if n.position.distance_to(vp) > 40.0:
					p["t"] = t
					return
				if d < 10.0 and audio and _rng.randf() < delta * 0.025:
					audio.play_at(n, "pigeon_coo", Vector3(0, 0.15, 0), -8.0, 2.0, 14.0, _rng.randf_range(0.92, 1.08))
				# gagalama ve küçük adımlar
				var peck := maxf(0.0, sin(_t * 3.0 + ph * 3.0)) ** 6
				n.rotation.z = -peck * 0.7
				wl.rotation.x = 0.0
				wr.rotation.x = PI
				var tgt: Vector3 = p["target"]
				var to := tgt - n.position
				to.y = 0.0
				if to.length() > 0.05:
					var step := minf(to.length(), delta * 0.35)
					n.position += to.normalized() * step
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.z, to.x), clampf(delta * 5.0, 0.0, 1.0))
				elif t > 2.5:
					t = 0.0
					p["target"] = home + Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0))
		"fly":
			var dir: Vector3 = p["dir"]
			n.position += (dir * 6.5 + Vector3.UP * (3.5 + t * 1.5)) * delta
			n.rotation.z = 0.35
			var g := sin(_t * 26.0 + ph) * 0.9
			wl.rotation.x = -g
			wr.rotation.x = PI + g
			if t > 4.0:
				n.visible = false
				state = "away"
				t = 0.0
		"away":
			if t > AWAY_TIME + ph:
				var hp := home + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
				p["home_now"] = hp
				var from := hp + Vector3(cos(ph) * 10.0, 9.0, sin(ph) * 10.0)
				p["from"] = from
				n.position = from
				n.visible = true
				state = "land"
				t = 0.0
		"land":
			var from: Vector3 = p["from"]
			var to: Vector3 = p.get("home_now", home)
			var f := clampf(t / 3.0, 0.0, 1.0)
			var e := 1.0 - (1.0 - f) * (1.0 - f)
			n.position = from.lerp(to, e)
			var dir := to - from
			n.rotation.y = atan2(-dir.z, dir.x)
			n.rotation.z = -0.2 * (1.0 - f)
			var g := sin(_t * 20.0 + ph) * 0.7 * (1.0 - f * 0.7)
			wl.rotation.x = -g
			wr.rotation.x = PI + g
			if f >= 1.0 and n.position.distance_to(vp) > FLEE_DIST:
				state = "idle"
				t = 0.0
				p["target"] = n.position
	p["state"] = state
	p["t"] = t
