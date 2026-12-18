class_name StreetBuilder
extends RefCounted
## Ana yokuş: Arnavut kaldırımı yol, ortada taş su kanalı, bordür, kaldırım,
## rögar kapakları, babalar (demir direkler), duvar lambaları, elektrik kabloları, çamaşır ipleri.
## Yol 10 m'lik parçalara bölünür: mobil ışık sınırı (nesne başına 8 ışık) ve görüş alanı kırpması için.

const ROAD_HALF := 2.7
const CHANNEL := 0.25
const CURB_W := 0.16
const CURB_H := 0.17
const WALK_OUT := 3.95
const FACADE := 3.8

var lib: MaterialLibrary
var terrain: Terrain
var lamp_nodes: Array[Node3D] = []
var chunk_len := 10.0
var gaps := {}   # taraf -> [[za, zb], ...] ara sokak ağızları (kablo bağlanmaz)


func _init(l: MaterialLibrary, t: Terrain) -> void:
	lib = l
	terrain = t


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func _profile(l: float) -> float:
	var a := absf(l)
	if a <= CHANNEL:
		return -0.03
	if a <= ROAD_HALF:
		return (a - CHANNEL) * 0.02
	return CURB_H + (a - ROAD_HALF) * 0.012


func _pt(z: float, l: float) -> Vector3:
	var c := terrain.street_point(z)
	var n := terrain.street_normal(z)
	var p := c + n * l
	p.y = terrain.height(p.x, p.z) + _profile(l)
	return p


func _strip(kit: MeshKit, key: String, z0: float, z1: float, la: float, lb: float, uv_world := false) -> void:
	var a0 := _pt(z0, la)
	var b0 := _pt(z0, lb)
	var a1 := _pt(z1, la)
	var b1 := _pt(z1, lb)
	var tl := kit.tile_of(key)
	var uvs := [Vector2(la, -z1) / tl, Vector2(lb, -z1) / tl, Vector2(lb, -z0) / tl, Vector2(la, -z0) / tl]
	kit.quad(key, a1, b1, b0, a0, uvs, [Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)])


func build(parent: Node3D, z_top: float, z_bot: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "KiremitYokusu"
	parent.add_child(root)
	var z := z_top
	var idx := 0
	while z < z_bot - 0.01:
		var ze := minf(z + chunk_len, z_bot)
		_build_chunk(root, z, ze, idx, rng)
		z = ze
		idx += 1
	_build_cables(root, z_top, z_bot, rng)
	Registry.register("BLT-ST-01", "street", root, {"name": "Kiremit Yokuşu", "from": z_top, "to": z_bot})


func _build_chunk(root: Node3D, z0: float, z1: float, idx: int, rng: RandomNumberGenerator) -> void:
	var kit := _kit()
	kit.color = Color(1, 1, 1, rng.randf())
	var step := 1.0
	var z := z0
	while z < z1 - 0.01:
		var ze := minf(z + step, z1)
		# yol (iki yarı) ve ortadaki kanal
		for side: float in [-1.0, 1.0]:
			var pts := [CHANNEL, 0.8, 1.6, ROAD_HALF]
			for i in pts.size() - 1:
				var la: float = pts[i] * side
				var lb: float = pts[i + 1] * side
				_strip(kit, "cobble", z, ze, minf(la, lb), maxf(la, lb))
		kit.color = Color(0.85, 0.83, 0.8, kit.color.a)
		_strip(kit, "curb", z, ze, -CHANNEL, CHANNEL)
		# bordür üstü + kaldırım
		for side: float in [-1.0, 1.0]:
			var c0 := ROAD_HALF * side
			var c0u := (ROAD_HALF + 0.001) * side
			var c1 := (ROAD_HALF + CURB_W) * side
			var w1 := WALK_OUT * side
			kit.color = Color(0.82, 0.8, 0.76, kit.color.a)
			_strip(kit, "curb", z, ze, minf(c0u, c1), maxf(c0u, c1))
			_strip(kit, "concrete", z, ze, minf(c1, w1), maxf(c1, w1))
			# bordür dik yüzü
			var r0 := _pt(z, c0)
			var r1 := _pt(ze, c0)
			var t0 := r0 + Vector3(0, CURB_H - (ROAD_HALF - CHANNEL) * 0.02, 0)
			var t1 := r1 + Vector3(0, CURB_H - (ROAD_HALF - CHANNEL) * 0.02, 0)
			r0.y -= 0.01
			r1.y -= 0.01
			var tl := kit.tile_of("curb")
			if side > 0.0:
				kit.quad("curb", r0, r1, t1, t0, [Vector2(z, 0) / tl, Vector2(ze, 0) / tl, Vector2(ze, -0.17) / tl, Vector2(z, -0.17) / tl])
			else:
				kit.quad("curb", r1, r0, t0, t1, [Vector2(-ze, 0) / tl, Vector2(-z, 0) / tl, Vector2(-z, -0.17) / tl, Vector2(-ze, -0.17) / tl])
		z = ze
	var mi := MeshInstance3D.new()
	mi.name = "Road_%02d" % idx
	mi.mesh = kit.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)
	body.set_meta("surface", "stone")

	# ayrıntılar: rögar, ızgara, babalar, lamba
	var dk := _kit()
	dk.color = Color(1, 1, 1, 0.5)
	var zc := (z0 + z1) * 0.5
	if idx % 2 == 0:
		var l := rng.randf_range(-1.8, 1.8)
		var p := _pt(zc + rng.randf_range(-3, 3), l)
		dk.color = Color(0.22, 0.21, 0.2, 0.3)
		dk.cylinder("metal", p + Vector3(0, -0.02, 0), p + Vector3(0, 0.025, 0), 0.34, 14, null, true)
	for side: float in [-1.0, 1.0]:
		var gp := _pt(z0 + rng.randf_range(1, 9), (ROAD_HALF - 0.25) * side)
		dk.color = Color(0.1, 0.1, 0.1, 0.6)
		dk.box("metal", Transform3D(Basis(), gp + Vector3(0, 0.005, 0)), Vector3(0.45, 0.03, 0.3))
		# babalar (kaldırım kenarı demir direkler)
		if rng.randf() < 0.6:
			var nb := 5
			var bz0 := z0 + rng.randf_range(0.5, 3.0)
			dk.color = Color(0.06, 0.06, 0.06, 0.5)
			for i in nb:
				var bp := _pt(bz0 + i * 1.3, (ROAD_HALF + 0.35) * side)
				if bp.z > z1:
					break
				dk.cylinder("metal", bp, bp + Vector3(0, 0.75, 0), 0.055, 8, null, true)
				dk.sphere("metal", bp + Vector3(0, 0.78, 0), Vector3(0.07, 0.06, 0.07), 6, 3)
	if dk.has_geometry():
		var dmi := MeshInstance3D.new()
		dmi.name = "RoadDetails_%02d" % idx
		dmi.mesh = dk.commit(lib)
		dmi.visibility_range_end = 60.0
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(dmi)
	# duvar lambası: her parçada bir, taraf değiştirerek
	var lside := 1.0 if idx % 2 == 0 else -1.0
	_wall_lamp(root, zc, lside, idx)


func _wall_lamp(root: Node3D, z: float, side: float, idx: int) -> void:
	var base := _pt(z, FACADE * side)
	base.y = terrain.height(base.x, base.z) + 4.9
	var n := terrain.street_normal(z) * -side   # sokağa doğru
	var lamp := Node3D.new()
	lamp.name = "WallLamp_%02d" % idx
	root.add_child(lamp)
	var k := _kit()
	k.color = Color(0.05, 0.05, 0.05, 0.5)
	var tip := base + n * 0.75
	k.cylinder("metal", base, tip + Vector3(0, 0.1, 0), 0.025, 6)
	k.cylinder("metal", base + Vector3(0, -0.4, 0), base + n * 0.45 + Vector3(0, 0.02, 0), 0.018, 5)
	k.aabox("metal", base + Vector3(-0.1, -0.15, -0.1) - n * 0.02, base + Vector3(0.1, 0.15, 0.1) - n * 0.02)
	# fener gövdesi
	var c := tip + Vector3(0, -0.12, 0)
	k.cylinder("metal", c + Vector3(0, 0.2, 0), c + Vector3(0, 0.36, 0), 0.2, 6, null, true, 0.04)
	k.color = Color(1, 1, 1, 0.5)
	k.cylinder("lamp", c + Vector3(0, -0.12, 0), c + Vector3(0, 0.2, 0), 0.12, 6, null, true, 0.17)
	k.color = Color(0.05, 0.05, 0.05, 0.5)
	k.cylinder("metal", c + Vector3(0, -0.16, 0), c + Vector3(0, -0.12, 0), 0.1, 6, null, true)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(mi)
	var light := OmniLight3D.new()
	light.position = c
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 0.0
	light.omni_range = 13.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 10.0
	light.visible = false
	light.set_meta("street_light", true)
	lamp.add_child(light)
	lamp_nodes.append(light)
	Registry.register("BLT-ST-01-LAMP-%02d" % idx, "street_lamp", lamp)


## Elektrik kabloları ve çamaşır ipleri (karşılıklı cepheler arası sarkan eğriler)
func _build_cables(root: Node3D, z_top: float, z_bot: float, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	var z := z_top + 4.0
	while z < z_bot - 6.0:
		var za := z + rng.randf_range(-1.5, 1.5)
		var zb := z + rng.randf_range(-2.5, 2.5)
		var a := _pt(za, -FACADE)
		var b := _pt(zb, FACADE)
		var kind := rng.randf()
		if _in_gap(-1.0, za) or _in_gap(1.0, zb):
			z += rng.randf_range(5.0, 9.0)
			continue
		if kind < 0.55:
			a.y = terrain.height(a.x, a.z) + rng.randf_range(6.5, 8.0)
			b.y = terrain.height(b.x, b.z) + rng.randf_range(6.5, 8.0)
			k.color = Color(0.03, 0.03, 0.03, 0.5)
			_catenary(k, "dark", a, b, rng.randf_range(0.4, 0.9), 0.012, 10)
			if rng.randf() < 0.5:
				var a2 := a + Vector3(0, 0.25, 0.4)
				var b2 := b + Vector3(0, -0.2, -0.3)
				_catenary(k, "dark", a2, b2, rng.randf_range(0.5, 1.0), 0.01, 10)
		else:
			# çamaşır ipi
			var hy := rng.randf_range(7.5, 10.5)
			a.y = terrain.height(a.x, a.z) + hy
			b.y = terrain.height(b.x, b.z) + hy + rng.randf_range(-0.5, 0.5)
			k.color = Color(0.85, 0.85, 0.8, 0.5)
			var sag := rng.randf_range(0.35, 0.6)
			var pts := _catenary(k, "plastic", a, b, sag, 0.006, 12)
			var ncl := rng.randi_range(4, 9)
			var used := {}
			for i in ncl:
				var ti := rng.randi_range(1, pts.size() - 3)
				if used.has(ti):
					continue
				used[ti] = true
				var p0: Vector3 = pts[ti]
				var p1: Vector3 = pts[ti + 1]
				var cw := rng.randf_range(0.35, 0.7)
				var ch := rng.randf_range(0.4, 0.9)
				var dirv := (p1 - p0).normalized()
				var q0 := p0
				var q1 := p0 + dirv * cw
				var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.7), rng.randf_range(0.45, 0.95), 0.5)
				k.color = cc
				var swing := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
				k.quad("fabric", q0 + Vector3(0, -ch, 0) + swing, q1 + Vector3(0, -ch, 0) + swing, q1, q0,
					[Vector2(0, ch), Vector2(cw, ch), Vector2(cw, 0), Vector2(0, 0)])
		z += rng.randf_range(5.0, 9.0)
	var mi := MeshInstance3D.new()
	mi.name = "CablesAndLaundry"
	mi.mesh = k.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 90.0
	root.add_child(mi)


func _in_gap(side: float, z: float) -> bool:
	for g: Array in gaps.get(side, []):
		if z > float(g[0]) - 0.6 and z < float(g[1]) + 0.6:
			return true
	return false


func _catenary(k: MeshKit, key: String, a: Vector3, b: Vector3, sag: float, r: float, seg: int) -> Array:
	var pts := []
	for i in seg + 1:
		var t := float(i) / seg
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	for i in seg:
		k.cylinder(key, pts[i], pts[i + 1], r, 3)
	return pts
