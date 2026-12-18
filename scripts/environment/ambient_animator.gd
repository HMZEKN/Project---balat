class_name AmbientAnimator
extends Node
## Canlı dünya hareketleri: tekne sallanması, vapur, martılar,
## gece sokak lambaları (oyuncuya en yakın N lamba açılır, mobil ışık sınırı yüzünden).

var animated: Array[Node3D] = []
var lamps: Array[Node3D] = []
var max_lamps := 6
var viewer: Node3D
var sky: SkyController
var _t := 0.0
var _lamp_timer := 0.0
var _lit: Array[Node3D] = []


func setup(anim: Array[Node3D], lamp_list: Array[Node3D]) -> void:
	animated = anim
	lamps = lamp_list


func _process(delta: float) -> void:
	_t += delta
	for n in animated:
		if not is_instance_valid(n):
			continue
		if n.has_meta("bob"):
			var b: Dictionary = n.get_meta("bob")
			var ph: float = b["phase"]
			n.position.y = b["base_y"] + sin(_t * 1.1 + ph) * b["amp"]
			n.rotation.z = sin(_t * 0.9 + ph * 1.3) * 0.035
			n.rotation.x = sin(_t * 0.7 + ph) * 0.02
		elif n.has_meta("swing"):
			var sw: Dictionary = n.get_meta("swing")
			var wind: float = float(SkyController.WEATHER[WeatherState.kind]["cover"])
			n.rotation.z = sin(_t * 1.6 + float(sw["phase"])) * float(sw["amp"]) * (0.5 + wind)
		elif n.has_meta("ferry"):
			var f: Dictionary = n.get_meta("ferry")
			n.position.x += f["speed"] * delta
			if n.position.x > f["x_max"]:
				n.position.x = f["x_min"]
		elif n.has_meta("gull"):
			var g: Dictionary = n.get_meta("gull")
			var a: float = g["phase"] + _t * g["speed"]
			var c: Vector3 = g["center"]
			var r: float = g["radius"]
			var p := c + Vector3(cos(a) * r, sin(_t * 0.5 + g["phase"]) * 1.5, sin(a) * r)
			var tangent := Vector3(-sin(a), 0, cos(a)) * signf(g["speed"])
			n.position = p
			n.look_at(p + tangent, Vector3.UP)
			var flap := sin(_t * 7.0 + g["phase"]) * 0.45
			(g["lw"] as Node3D).rotation.z = flap
			(g["rw"] as Node3D).rotation.z = -flap
	_lamp_timer -= delta
	if _lamp_timer <= 0.0:
		_lamp_timer = 0.4
		_update_lamps()


func _update_lamps() -> void:
	var nf: float = sky.night_factor if sky else 0.0
	if nf < 0.25 or viewer == null:
		for l in _lit:
			l.visible = false
		_lit.clear()
		return
	var vp := viewer.global_position
	var sorted := lamps.duplicate()
	sorted.sort_custom(func(a: Node3D, b: Node3D): return a.global_position.distance_squared_to(vp) < b.global_position.distance_squared_to(vp))
	var keep: Array[Node3D] = []
	for i in mini(max_lamps, sorted.size()):
		keep.append(sorted[i])
	for l in _lit:
		if not keep.has(l):
			l.visible = false
	for l in keep:
		var ol := l as OmniLight3D
		if ol:
			ol.visible = true
			ol.light_energy = 2.2 * smoothstep(0.25, 0.7, nf)
	_lit = keep
