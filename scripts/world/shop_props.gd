class_name ShopProps
extends RefCounted
## İşletmelere özgü dış mekân ayrıntıları: kahvehane masaları, çay bardakları, tavla,
## manav kasaları, berber direği, fırın tezgâhı, eczane "E" levhası...
## Hepsi bina yerel koordinatında üretilir (cephe z=0, sokak +z yönünde).

var lib: MaterialLibrary
var ground_fn: Callable   # (world_x, world_z) -> yürünebilir yüzey yüksekliği


func _init(l: MaterialLibrary, gf: Callable) -> void:
	lib = l
	ground_fn = gf


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func add(root: Node3D, rng: RandomNumberGenerator) -> void:
	var info: Dictionary = root.get_meta("info", {})
	var biz: Dictionary = info.get("business", {})
	if biz.is_empty():
		return
	var r: Rect2 = info["shop_rect"]
	var k := _kit()
	var gy := func(lx: float, lz: float) -> float:
		var wp := root.transform * Vector3(lx, 0, lz)
		return ground_fn.call(wp.x, wp.z) - root.position.y
	var cx := r.position.x + r.size.x * 0.5
	var blockers: Array[AABB] = []
	match biz.get("type", ""):
		"kahvehane":
			for i in 3:
				var tx := r.position.x + 0.8 + i * (r.size.x - 1.6) / 2.0
				var tz := 2.0 + (i % 2) * 1.4
				_tea_table(k, rng, Vector3(tx, gy.call(tx, tz), tz), i == 1)
				blockers.append(AABB(Vector3(tx - 0.5, 0, tz - 0.5), Vector3(1.0, 1.0, 1.0)))
		"cay_ocagi":
			for i in 2:
				var sx := cx - 0.6 + i * 1.2
				_stool(k, Vector3(sx, gy.call(sx, 0.55), 0.55))
			k.color = Color(0.75, 0.75, 0.72, 0.5)
			_tray(k, Vector3(cx, gy.call(cx, 0.55) + 0.42, 0.55))
		"manav":
			var n := clampi(int(r.size.x / 0.62), 3, 7)
			for i in n:
				var x := r.position.x + 0.35 + i * 0.6
				_crate(k, rng, Vector3(x, gy.call(x, 0.55), 0.5), i)
			blockers.append(AABB(Vector3(r.position.x, 0, 0.1), Vector3(n * 0.6 + 0.4, 1.0, 0.8)))
		"firin":
			var bx := cx
			_bread_stand(k, rng, Vector3(bx, gy.call(bx, 0.45), 0.45))
			blockers.append(AABB(Vector3(bx - 0.8, 0, 0.1), Vector3(1.6, 1.2, 0.7)))
		"berber":
			var px := r.end.x + 0.25
			var py: float = info["f0"] + 1.6
			k.color = Color(0.75, 0.75, 0.75, 0.5)
			k.cylinder("chrome", Vector3(px, py - 0.08, 0.18), Vector3(px, py, 0.18), 0.1, 10, null, true)
			k.cylinder("chrome", Vector3(px, py + 0.9, 0.18), Vector3(px, py + 0.98, 0.18), 0.1, 10, null, true)
			k.aabox("chrome", Vector3(px - 0.03, py + 0.3, 0.0), Vector3(px + 0.03, py + 0.4, 0.18))
			k.cylinder("barber", Vector3(px, py, 0.18), Vector3(px, py + 0.9, 0.18), 0.075, 12)
		"bakkal":
			for i in 2:
				var x := r.position.x + 0.5 + i * 0.5
				var y: float = gy.call(x, 0.4)
				for lvl in 3:
					_bottle_crate(k, Vector3(x, y + lvl * 0.27, 0.4), rng)
			blockers.append(AABB(Vector3(r.position.x + 0.2, 0, 0.15), Vector3(1.1, 1.0, 0.5)))
		"eczane":
			var ex := r.end.x + 0.1
			var ey: float = info["f0"] + 3.2
			k.color = Color(0.95, 0.95, 0.95, 0.5)
			k.aabox("lamp", Vector3(ex - 0.03, ey, 0.05), Vector3(ex + 0.03, ey + 0.6, 0.65))
			var l := Label3D.new()
			l.text = "E"
			l.font_size = 128
			l.pixel_size = 0.004
			l.modulate = Color(0.85, 0.05, 0.05)
			l.position = Vector3(ex + 0.035, ey + 0.3, 0.35)
			l.rotation.y = PI * 0.5
			l.shaded = false
			root.add_child(l)
			var l2 := l.duplicate() as Label3D
			l2.position.x = ex - 0.035
			l2.rotation.y = -PI * 0.5
			root.add_child(l2)
		"lokanta":
			var mx := r.end.x - 0.3
			_menu_board(k, Vector3(mx, gy.call(mx, 0.7), 0.7), root)
			blockers.append(AABB(Vector3(mx - 0.35, 0, 0.45), Vector3(0.7, 1.2, 0.5)))
	if k.has_geometry():
		var mi := MeshInstance3D.new()
		mi.name = "ShopProps"
		mi.mesh = k.commit(lib)
		mi.visibility_range_end = 55.0
		root.add_child(mi)
	if not blockers.is_empty():
		var body := StaticBody3D.new()
		for b in blockers:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = b.size
			cs.shape = bs
			var c := b.position + b.size * 0.5
			c.y = gy.call(c.x, c.z) + b.size.y * 0.5
			cs.position = c
			body.add_child(cs)
		root.add_child(body)


func _chair(k: MeshKit, p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var f := func(v: Vector3) -> Vector3: return p + bs * v
	k.color = Color(0.42, 0.28, 0.17, 0.5)
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.18, 0.18]:
			k.cylinder("wood", f.call(Vector3(lx, 0, lz)), f.call(Vector3(lx, 0.44, lz)), 0.018, 5)
	for lx: float in [-0.18, 0.18]:
		k.cylinder("wood", f.call(Vector3(lx, 0.44, -0.18)), f.call(Vector3(lx * 0.95, 0.9, -0.22)), 0.018, 5)
	k.box("wood", Transform3D(bs, f.call(Vector3(0, 0.86, -0.215))), Vector3(0.38, 0.06, 0.025))
	k.box("wood", Transform3D(bs, f.call(Vector3(0, 0.7, -0.205))), Vector3(0.38, 0.04, 0.02))
	k.color = Color(0.7, 0.58, 0.35, 0.5)
	k.box("fabric", Transform3D(bs, f.call(Vector3(0, 0.455, 0))), Vector3(0.42, 0.035, 0.42))


func _tea_table(k: MeshKit, rng: RandomNumberGenerator, p: Vector3, tavla: bool) -> void:
	k.color = Color(0.35, 0.24, 0.15, 0.5)
	for lx: float in [-0.26, 0.26]:
		for lz: float in [-0.26, 0.26]:
			k.cylinder("wood", p + Vector3(lx, 0, lz), p + Vector3(lx, 0.68, lz), 0.02, 5)
	k.aabox("wood", p + Vector3(-0.32, 0.68, -0.32), p + Vector3(0.32, 0.71, 0.32))
	k.color = Color(0.82, 0.78, 0.7, 0.5)
	k.aabox("fabric", p + Vector3(-0.36, 0.71, -0.36), p + Vector3(0.36, 0.715, 0.36))
	var seats := rng.randi_range(2, 4)
	var angles := [0.0, PI, PI * 0.5, -PI * 0.5]
	for i in seats:
		var a: float = angles[i]
		var off := Vector3(sin(a), 0, cos(a)) * 0.62
		_chair(k, p + off, a + PI)
	# çay bardakları (ince belli) ve tabaklar
	var ng := rng.randi_range(1, 3)
	for i in ng:
		var gp := p + Vector3(rng.randf_range(-0.2, 0.2), 0.715, rng.randf_range(-0.2, 0.2))
		k.color = Color(0.95, 0.95, 0.95, 0.5)
		k.cylinder("plastic", gp, gp + Vector3(0, 0.008, 0), 0.055, 10, null, true)
		k.color = Color(0.55, 0.12, 0.04, 0.5)
		k.cylinder("glass_car", gp + Vector3(0, 0.008, 0), gp + Vector3(0, 0.045, 0), 0.022, 8, null, false, 0.017)
		k.cylinder("plastic", gp + Vector3(0, 0.045, 0), gp + Vector3(0, 0.09, 0), 0.017, 8, null, true, 0.025)
	if tavla:
		var tp := p + Vector3(0, 0.715, 0)
		k.color = Color(0.45, 0.28, 0.14, 0.5)
		k.aabox("wood", tp + Vector3(-0.25, 0, -0.17), tp + Vector3(0.25, 0.035, 0.17))
		k.color = Color(0.7, 0.55, 0.35, 0.5)
		k.aabox("wood", tp + Vector3(-0.23, 0.035, -0.15), tp + Vector3(-0.01, 0.038, 0.15))
		k.aabox("wood", tp + Vector3(0.01, 0.035, -0.15), tp + Vector3(0.23, 0.038, 0.15))
		for i in 10:
			k.color = Color(0.92, 0.9, 0.85, 0.5) if i % 2 == 0 else Color(0.15, 0.1, 0.08, 0.5)
			var cp := tp + Vector3(-0.2 + rng.randf() * 0.4, 0.038, -0.12 + rng.randf() * 0.24)
			k.cylinder("plastic", cp, cp + Vector3(0, 0.01, 0), 0.017, 8, null, true)


func _stool(k: MeshKit, p: Vector3) -> void:
	k.color = Color(0.42, 0.28, 0.17, 0.5)
	for a in 3:
		var ang := TAU * a / 3.0
		k.cylinder("wood", p + Vector3(cos(ang) * 0.13, 0, sin(ang) * 0.13), p + Vector3(cos(ang) * 0.09, 0.4, sin(ang) * 0.09), 0.015, 4)
	k.color = Color(0.6, 0.45, 0.25, 0.5)
	k.cylinder("wood", p + Vector3(0, 0.4, 0), p + Vector3(0, 0.43, 0), 0.15, 10, null, true)


func _tray(k: MeshKit, p: Vector3) -> void:
	k.cylinder("chrome", p, p + Vector3(0, 0.01, 0), 0.18, 12, null, true)


func _crate(k: MeshKit, rng: RandomNumberGenerator, p: Vector3, i: int) -> void:
	# tezgâh ayağı
	k.color = Color(0.5, 0.4, 0.3, 0.5)
	k.aabox("wood", p + Vector3(-0.28, 0, -0.2), p + Vector3(0.28, 0.55, 0.2))
	var top := p + Vector3(0, 0.55, 0)
	k.color = Color(0.72, 0.58, 0.4, 0.5)
	k.aabox("wood", top + Vector3(-0.28, 0, -0.2), top + Vector3(0.28, 0.18, -0.18))
	k.aabox("wood", top + Vector3(-0.28, 0, 0.18), top + Vector3(0.28, 0.18, 0.2))
	k.aabox("wood", top + Vector3(-0.28, 0, -0.2), top + Vector3(-0.26, 0.18, 0.2))
	k.aabox("wood", top + Vector3(0.26, 0, -0.2), top + Vector3(0.28, 0.18, 0.2))
	var fruit := [
		[Color(0.95, 0.5, 0.05), 0.04], [Color(0.75, 0.08, 0.06), 0.038], [Color(0.55, 0.7, 0.15), 0.037],
		[Color(0.85, 0.12, 0.08), 0.035], [Color(0.95, 0.82, 0.2), 0.045], [Color(0.3, 0.15, 0.25), 0.03],
		[Color(0.25, 0.5, 0.12), 0.05]]
	var f: Array = fruit[i % fruit.size()]
	var rr: float = f[1]
	var nx := int(0.5 / (rr * 2.2))
	var nz := int(0.36 / (rr * 2.2))
	for ix in nx:
		for iz in nz:
			var c: Color = f[0] * rng.randf_range(0.85, 1.1)
			c.a = 0.5
			var fp := top + Vector3(-0.24 + (ix + 0.5) * rr * 2.2, 0.12 + rng.randf() * 0.03, -0.16 + (iz + 0.5) * rr * 2.2)
			k.sphere("plastic", fp, Vector3(rr, rr * 0.92, rr), 6, 4, c)
	# fiyat kartı
	k.color = Color(0.96, 0.96, 0.92, 0.5)
	k.box("sign", Transform3D(Basis(Vector3.RIGHT, -0.4), top + Vector3(0, 0.25, 0.21)), Vector3(0.14, 0.09, 0.005))


func _bread_stand(k: MeshKit, rng: RandomNumberGenerator, p: Vector3) -> void:
	k.color = Color(0.45, 0.33, 0.22, 0.5)
	k.aabox("wood", p + Vector3(-0.75, 0, -0.3), p + Vector3(0.75, 0.75, 0.3))
	for lvl in 2:
		var ty := 0.75 + lvl * 0.32
		k.color = Color(0.55, 0.42, 0.3, 0.5)
		k.aabox("wood", p + Vector3(-0.75, ty, -0.3 + lvl * 0.1), p + Vector3(0.75, ty + 0.03, 0.3))
		if lvl == 1:
			k.cylinder("wood", p + Vector3(-0.72, 0.75, -0.25), p + Vector3(-0.72, ty, -0.25), 0.02, 4)
			k.cylinder("wood", p + Vector3(0.72, 0.75, -0.25), p + Vector3(0.72, ty, -0.25), 0.02, 4)
		for i in 7:
			var bp := p + Vector3(-0.6 + i * 0.2, ty + 0.07, -0.05 + lvl * 0.05 + rng.randf_range(-0.05, 0.05))
			var c := Color(0.72, 0.45, 0.2, 0.5).lerp(Color(0.55, 0.3, 0.12, 0.5), rng.randf())
			if lvl == 0:
				k.sphere("plastic", bp, Vector3(0.07, 0.055, 0.18), 7, 4, c)   # somun ekmek
			else:
				# simit (halka)
				for s in 8:
					var a0 := TAU * s / 8.0
					var a1 := TAU * (s + 1) / 8.0
					k.cylinder("plastic", bp + Vector3(cos(a0), 0, sin(a0)) * 0.06, bp + Vector3(cos(a1), 0, sin(a1)) * 0.06, 0.022, 5, Color(0.6, 0.32, 0.12, 0.5))


func _bottle_crate(k: MeshKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var c: Color = [Color(0.75, 0.1, 0.1, 0.5), Color(0.1, 0.3, 0.6, 0.5), Color(0.9, 0.75, 0.1, 0.5)][rng.randi() % 3]
	k.color = c
	k.aabox("plastic", p + Vector3(-0.22, 0, -0.16), p + Vector3(0.22, 0.25, 0.16))
	k.color = Color(0.6, 0.75, 0.85, 0.5)
	for ix in 3:
		for iz in 2:
			var bp := p + Vector3(-0.13 + ix * 0.13, 0.25, -0.07 + iz * 0.14)
			k.cylinder("glass_car", bp, bp + Vector3(0, 0.03, 0), 0.03, 6, null, true)


func _menu_board(k: MeshKit, p: Vector3, root: Node3D) -> void:
	k.color = Color(0.35, 0.24, 0.15, 0.5)
	k.box("wood", Transform3D(Basis(Vector3.RIGHT, 0.2), p + Vector3(0, 0.55, 0.1)), Vector3(0.6, 1.0, 0.04))
	k.box("wood", Transform3D(Basis(Vector3.RIGHT, -0.2), p + Vector3(0, 0.55, -0.1)), Vector3(0.6, 1.0, 0.04))
	k.color = Color(0.08, 0.1, 0.09, 0.5)
	k.box("sign", Transform3D(Basis(Vector3.RIGHT, 0.2), p + Vector3(0, 0.58, 0.125)), Vector3(0.5, 0.8, 0.01))
	var l := Label3D.new()
	l.text = "GÜNÜN MENÜSÜ\nMercimek\nKuru fasulye\nPilav\nKarnıyarık\nSütlaç"
	l.font_size = 36
	l.pixel_size = 0.0018
	l.modulate = Color(0.95, 0.95, 0.9)
	l.position = p + Vector3(0, 0.6, 0.135)
	l.rotation.x = -0.2
	l.shaded = true
	root.add_child(l)
