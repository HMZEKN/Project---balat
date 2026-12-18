class_name ParkBuilder
extends RefCounted
## Balat Parkı: sahil yolunun doğu ucunda, yamaca yaslanan mahalle parkı.
## Çimen, çınar ağaçları, yürüyüş yolları, süs havuzu ve çiçek tarhı,
## çocuk oyun alanı, banklar, lambalar ve merdivenle çıkılan çay bahçesi terası.

const X0 := 76.0
const X1 := 120.0
const Z_TOP := 20.0          # terasın kuzey kenarı
const Z_WALL := 27.0         # istinat duvarı (teras önü)
const Z_SOUTH := 43.8        # parkın güney çiti (kaldırım kenarı)
const TERRACE_Y := 2.6
const STAIR_X := 98.0
const STAIR_W := 3.2
const STEP_H := 0.165
const STEP_D := 0.4
const PLAZA_C := Vector2(98.0, 36.0)

var lib: MaterialLibrary
var terrain: Terrain
var coast: CoastBuilder
var lamp_nodes: Array[Node3D] = []
var animated: Array[Node3D] = []
var _lamp_idx := 1


func _init(l: MaterialLibrary, t: Terrain, c: CoastBuilder) -> void:
	lib = l
	terrain = t
	coast = c


static func contains(x: float, z: float) -> bool:
	return x > X0 - 0.5 and x < X1 + 0.5 and z > Z_TOP - 0.5 and z < Z_SOUTH + 0.2


## Parkta yürüme yüzeyi yüksekliği (merdiven dahil)
func height(x: float, z: float) -> float:
	if z <= Z_WALL:
		return TERRACE_Y
	var base := terrain.height(x, z)
	if absf(x - STAIR_X) < STAIR_W * 0.5:
		var n := _step_count(STAIR_X)
		var run := n * STEP_D
		if z < Z_WALL + run:
			var sb := terrain.height(STAIR_X, Z_WALL + 2.0)
			var i := int(floor((z - Z_WALL) / STEP_D))
			return TERRACE_Y - (i + 1) * ((TERRACE_Y - sb) / (n + 1))
	return base


func _step_count(x: float) -> int:
	var base := terrain.height(x, Z_WALL + 2.0)
	return maxi(3, int(round((TERRACE_Y - base) / STEP_H)) - 1)


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func _add(parent: Node3D, k: MeshKit, name: String, collide := false, range_end := 0.0, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = k.commit(lib)
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	return mi


func build(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Park"
	parent.add_child(root)
	_ground(root)
	_terrace(root, rng)
	_paths(root)
	_fountain(root)
	_playground(root)
	_trees(root, rng)
	_furniture(root, rng)
	_fence(root)
	Registry.register("BLT-PARK-01", "park", root, {"name": "Balat Parkı"})


# ------------------------------------------------------------------ zemin

func _ground(root: Node3D) -> void:
	var k := _kit()
	k.color = Color(0.55, 0.68, 0.38, 0.5)
	var step := 2.0
	var z := Z_WALL
	while z < Z_SOUTH - 0.01:
		var z2 := minf(z + step, Z_SOUTH)
		var x := X0
		while x < X1 - 0.01:
			var x2 := minf(x + step, X1)
			var p0 := Vector3(x, terrain.height(x, z2), z2)
			var p1 := Vector3(x2, terrain.height(x2, z2), z2)
			var p2 := Vector3(x2, terrain.height(x2, z), z)
			var p3 := Vector3(x, terrain.height(x, z), z)
			k.quad("grass", p0, p1, p2, p3, [Vector2(x, z2) / 2.5, Vector2(x2, z2) / 2.5, Vector2(x2, z) / 2.5, Vector2(x, z) / 2.5])
			x = x2
		z = z2
	_add(root, k, "ParkGrass", true, 0.0, false)
	# son binayla park arasındaki çimen şerit (yalnızca görüntü)
	var g := _kit()
	g.color = Color(0.5, 0.62, 0.36, 0.5)
	var zz := 30.0
	while zz < Z_SOUTH - 0.01:
		var z2 := minf(zz + 2.0, Z_SOUTH)
		g.quad("grass", Vector3(72.0, terrain.height(72.0, z2), z2), Vector3(X0, terrain.height(X0, z2), z2),
			Vector3(X0, terrain.height(X0, zz), zz), Vector3(72.0, terrain.height(72.0, zz), zz),
			[Vector2(72.0, z2) / 2.5, Vector2(X0, z2) / 2.5, Vector2(X0, zz) / 2.5, Vector2(72.0, zz) / 2.5])
		zz = z2
	_add(root, g, "ParkGrassStrip", false, 0.0, false)


# ------------------------------------------------------------------ teras ve merdiven

func _terrace(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	var y := TERRACE_Y
	# teras döşemesi
	k.color = Color(0.8, 0.77, 0.72, 0.5)
	var tl := k.tile_of("paving")
	k.quad("paving", Vector3(X0, y, Z_WALL), Vector3(X1, y, Z_WALL), Vector3(X1, y, Z_TOP), Vector3(X0, y, Z_TOP),
		[Vector2(X0, Z_WALL) / tl, Vector2(X1, Z_WALL) / tl, Vector2(X1, Z_TOP) / tl, Vector2(X0, Z_TOP) / tl])
	# istinat duvarı (merdiven boşluğu hariç)
	var wk := _kit()
	wk.color = Color(0.72, 0.68, 0.6, 0.5)
	for seg: Array in [[X0, STAIR_X - STAIR_W * 0.5], [STAIR_X + STAIR_W * 0.5, X1]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var x := a
		while x < b - 0.01:
			var x2 := minf(x + 4.0, b)
			var g0 := terrain.height(x, Z_WALL) - 0.3
			var g1 := terrain.height(x2, Z_WALL) - 0.3
			wk.quad("stone", Vector3(x, g0, Z_WALL), Vector3(x2, g1, Z_WALL), Vector3(x2, y, Z_WALL), Vector3(x, y, Z_WALL),
				[Vector2(x, g0) / 1.6, Vector2(x2, g1) / 1.6, Vector2(x2, y) / 1.6, Vector2(x, y) / 1.6])
			x = x2
		# duvar başlığı (korkuluk taşı)
		wk.aabox("stone", Vector3(a, y, Z_WALL - 0.05), Vector3(b, y + 0.45, Z_WALL + 0.3))
	# merdiven basamakları
	var n := _step_count(STAIR_X)
	var base := terrain.height(STAIR_X, Z_WALL + 2.0)
	var rise := (y - base) / (n + 1)
	var sk := _kit()
	sk.color = Color(0.78, 0.75, 0.7, 0.5)
	for i in n:
		var top := y - (i + 1) * rise
		var z0 := Z_WALL + i * STEP_D
		sk.aabox("stone_step", Vector3(STAIR_X - STAIR_W * 0.5, base - 0.4, z0), Vector3(STAIR_X + STAIR_W * 0.5, top, z0 + STEP_D), null, ["bottom"])
	# yanak duvarları ve tırabzan
	var run := n * STEP_D
	for sx: float in [-1.0, 1.0]:
		var xw := STAIR_X + sx * (STAIR_W * 0.5 + 0.15)
		wk.aabox("stone", Vector3(xw - 0.15, base - 0.4, Z_WALL), Vector3(xw + 0.15, y + 0.45, Z_WALL + 0.3))
		var pa := Vector3(xw, y + 0.95, Z_WALL + 0.2)
		var pb := Vector3(xw, base + rise + 0.95, Z_WALL + run)
		k.color = Color(0.08, 0.09, 0.09, 0.5)
		k.cylinder("metal", pa, pb, 0.03, 6, null, true)
		for f in 4:
			var u := f / 3.0
			var pp := pa.lerp(pb, u)
			k.cylinder("metal", Vector3(pp.x, pp.y - 0.95 + 0.02, pp.z), pp, 0.022, 6)
	_add(root, k, "Terrace", true, 0.0, false)
	_add(root, wk, "TerraceWall", true, 150.0)
	_add(root, sk, "TerraceStairs", true, 120.0)
	Registry.register("BLT-PARK-STAIRS-01", "stairs", null, {"steps": n})
	# çay bahçesi: büfe, masalar, tabureler, şemsiyeler
	var ck := _kit()
	var kx := 112.0
	ck.color = Color(0.86, 0.82, 0.72, 0.5)
	ck.aabox("plaster", Vector3(kx - 3.5, y, Z_TOP + 0.5), Vector3(kx + 3.5, y + 2.9, Z_TOP + 3.5))
	ck.color = Color(0.45, 0.22, 0.16, 0.5)
	ck.aabox("roof", Vector3(kx - 4.0, y + 2.9, Z_TOP + 0.2), Vector3(kx + 4.0, y + 3.1, Z_TOP + 4.4))
	ck.color = Color(0.32, 0.2, 0.12, 0.5)
	ck.aabox("wood_paint", Vector3(kx - 2.6, y + 0.9, Z_TOP + 3.5), Vector3(kx + 2.6, y + 1.1, Z_TOP + 3.9))
	ck.color = Color(1, 1, 1, 0.5)
	ck.aabox("glass", Vector3(kx - 2.6, y + 1.1, Z_TOP + 3.49), Vector3(kx + 2.6, y + 2.5, Z_TOP + 3.51))
	var tk := _kit()
	var tables: Array[Vector3] = []
	var tx := 80.0
	while tx < 118.0:
		if absf(tx - STAIR_X) > 3.5 and absf(tx - kx) > 5.0:
			tables.append(Vector3(tx + rng.randf_range(-0.4, 0.4), y, 24.0 + rng.randf_range(-0.6, 0.6)))
		tx += 3.6
	for t in tables:
		tk.color = Color(0.9, 0.9, 0.88, 0.5)
		tk.cylinder("plastic", t + Vector3(0, 0.68, 0), t + Vector3(0, 0.72, 0), 0.4, 12, null, true)
		tk.color = Color(0.2, 0.2, 0.2, 0.5)
		tk.cylinder("metal", t, t + Vector3(0, 0.68, 0), 0.035, 6)
		for a in 3:
			var ang := a * TAU / 3.0 + rng.randf() * 0.5
			var sp := t + Vector3(cos(ang), 0, sin(ang)) * 0.75
			tk.color = Color(0.5, 0.3, 0.18, 0.5)
			tk.cylinder("wood", sp + Vector3(0, 0.38, 0), sp + Vector3(0, 0.42, 0), 0.17, 8, null, true)
			tk.color = Color(0.15, 0.15, 0.15, 0.5)
			tk.cylinder("metal", sp, sp + Vector3(0, 0.38, 0), 0.02, 4)
	_add(root, ck, "TeaKiosk", true, 140.0)
	_add(root, tk, "TeaTables", false, 60.0)
	var sign := Label3D.new()
	sign.text = "PARK ÇAY BAHÇESİ"
	sign.font_size = 72
	sign.pixel_size = 0.005
	sign.outline_size = 6
	sign.modulate = Color(0.98, 0.92, 0.75)
	sign.position = Vector3(kx, y + 2.62, Z_TOP + 3.92)
	sign.visibility_range_end = 60.0
	root.add_child(sign)
	Registry.register("BLT-PARK-CAY-01", "tea_garden", root, {"name": "Park Çay Bahçesi"})


# ------------------------------------------------------------------ yollar

func _path(k: MeshKit, pts: Array[Vector2], w: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x) * w * 0.5
		var segs := maxi(1, int(ceil(a.distance_to(b) / 2.0)))
		for s in segs:
			var pa := a.lerp(b, float(s) / segs)
			var pb := a.lerp(b, float(s + 1) / segs)
			var c := [pa - nrm, pa + nrm, pb + nrm, pb - nrm]
			var v: Array[Vector3] = []
			for q: Vector2 in c:
				v.append(Vector3(q.x, terrain.height(q.x, q.y) + 0.03, q.y))
			k.quad("paving", v[0], v[1], v[2], v[3], [c[0] / 1.5, c[1] / 1.5, c[2] / 1.5, c[3] / 1.5])
			k.quad("paving", v[3], v[2], v[1], v[0], [c[3] / 1.5, c[2] / 1.5, c[1] / 1.5, c[0] / 1.5])


func _paths(root: Node3D) -> void:
	var k := _kit()
	k.color = Color(0.82, 0.76, 0.66, 0.5)
	var c := PLAZA_C
	_path(k, [Vector2(87.5, Z_SOUTH), Vector2(91.0, 40.5), c], 2.4)
	_path(k, [Vector2(109.5, Z_SOUTH), Vector2(105.0, 40.5), c], 2.4)
	_path(k, [c, Vector2(STAIR_X, Z_WALL + _step_count(STAIR_X) * STEP_D)], 3.0)
	_path(k, [c, Vector2(108.0, 33.0)], 2.0)
	# havuz çevresi yuvarlak meydan
	var r := 5.2
	var seg := 24
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := c + Vector2(cos(a0), sin(a0)) * r
		var o1 := c + Vector2(cos(a1), sin(a1)) * r
		var pc := Vector3(c.x, terrain.height(c.x, c.y) + 0.035, c.y)
		var v0 := Vector3(o0.x, terrain.height(o0.x, o0.y) + 0.035, o0.y)
		var v1 := Vector3(o1.x, terrain.height(o1.x, o1.y) + 0.035, o1.y)
		k.tri("paving", pc, v1, v0, c / 1.5, o1 / 1.5, o0 / 1.5)
		k.tri("paving", pc, v0, v1, c / 1.5, o0 / 1.5, o1 / 1.5)
	_add(root, k, "ParkPaths", false, 0.0, false)


# ------------------------------------------------------------------ havuz, çiçekler

func _fountain(root: Node3D) -> void:
	var k := _kit()
	var c := Vector3(PLAZA_C.x, terrain.height(PLAZA_C.x, PLAZA_C.y), PLAZA_C.y)
	k.color = Color(0.82, 0.78, 0.7, 0.5)
	k.cylinder("stone", c + Vector3(0, -0.2, 0), c + Vector3(0, 0.55, 0), 2.4, 20, null, false)
	k.cylinder("stone", c + Vector3(0, 0.55, 0), c + Vector3(0, 0.62, 0), 2.55, 20, null, true, 2.55)
	k.cylinder("stone", c + Vector3(0, 0.0, 0), c + Vector3(0, 1.3, 0), 0.32, 10, null, false, 0.22)
	k.cylinder("stone", c + Vector3(0, 1.3, 0), c + Vector3(0, 1.45, 0), 0.9, 14, null, true, 0.9)
	k.cylinder("stone", c + Vector3(0, 1.45, 0), c + Vector3(0, 1.9, 0), 0.12, 8, null, true, 0.05)
	_add(root, k, "ParkFountain", true, 140.0)
	var wk := _kit()
	wk.color = Color(1, 1, 1, 0.5)
	wk.cylinder("water", c + Vector3(0, 0.4, 0), c + Vector3(0, 0.42, 0), 2.35, 20, null, true)
	wk.cylinder("water", c + Vector3(0, 1.36, 0), c + Vector3(0, 1.38, 0), 0.85, 14, null, true)
	_add(root, wk, "ParkFountainWater", false, 100.0, false)
	# çiçek tarhı halkası
	var fk := _kit()
	var cols := [Color(0.85, 0.15, 0.2), Color(0.95, 0.8, 0.2), Color(0.95, 0.95, 0.92), Color(0.75, 0.3, 0.7), Color(0.95, 0.45, 0.15)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var bc := Vector2(PLAZA_C.x, PLAZA_C.y) + Vector2(cos(a), sin(a)) * 6.6
		var by := terrain.height(bc.x, bc.y)
		fk.color = Color(0.7, 0.65, 0.58, 0.5)
		fk.cylinder("stone", Vector3(bc.x, by - 0.1, bc.y), Vector3(bc.x, by + 0.25, bc.y), 0.9, 10, null, false)
		fk.color = Color(0.35, 0.25, 0.18, 0.5)
		fk.cylinder("soil", Vector3(bc.x, by + 0.2, bc.y), Vector3(bc.x, by + 0.22, bc.y), 0.85, 10, null, true)
		for f in 14:
			var fa := rng.randf() * TAU
			var fr := sqrt(rng.randf()) * 0.75
			var fp := Vector3(bc.x + cos(fa) * fr, by + 0.3 + rng.randf() * 0.1, bc.y + sin(fa) * fr)
			fk.color = Color(0.25, 0.45, 0.2, 0.5)
			fk.cylinder("leaves", fp - Vector3(0, 0.1, 0), fp, 0.012, 3)
			var col: Color = cols[(i + f) % cols.size()] if rng.randf() < 0.8 else cols[rng.randi() % cols.size()]
			fk.color = col
			fk.sphere("plastic", fp, Vector3(0.06, 0.04, 0.06), 5, 3)
	_add(root, fk, "FlowerBeds", false, 55.0, false)


# ------------------------------------------------------------------ oyun alanı

func _playground(root: Node3D) -> void:
	var k := _kit()
	var o := Vector3(113.0, 0, 33.5)
	o.y = terrain.height(o.x, o.z)
	# kauçuk zemin
	k.color = Color(0.55, 0.25, 0.2, 0.5)
	k.aabox("rubber", o + Vector3(-5.5, -0.1, -3.5), o + Vector3(5.5, 0.06, 3.5), null, ["bottom"])
	# salıncak çerçevesi
	var sx := o + Vector3(-2.5, 0, 0)
	k.color = Color(0.15, 0.4, 0.6, 0.5)
	for ex: float in [-1.6, 1.6]:
		for ez: float in [-0.9, 0.9]:
			k.cylinder("metal", sx + Vector3(ex, 0, ez), sx + Vector3(ex, 2.4, 0), 0.05, 6)
	k.cylinder("metal", sx + Vector3(-1.7, 2.4, 0), sx + Vector3(1.7, 2.4, 0), 0.06, 8, null, true)
	_add(root, k, "Playground", true, 120.0)
	for i in 2:
		var sw := Node3D.new()
		sw.name = "Swing_%d" % (i + 1)
		sw.position = sx + Vector3(-0.75 + i * 1.5, 2.4, 0)
		root.add_child(sw)
		var s := _kit()
		s.color = Color(0.6, 0.6, 0.6, 0.5)
		for cz: float in [-0.22, 0.22]:
			s.cylinder("chrome", Vector3(0, 0, cz), Vector3(0, -1.85, cz), 0.01, 4)
		s.color = Color(0.1, 0.1, 0.1, 0.5)
		s.aabox("rubber", Vector3(-0.2, -1.92, -0.25), Vector3(0.2, -1.85, 0.25))
		var mi := MeshInstance3D.new()
		mi.mesh = s.commit(lib)
		mi.visibility_range_end = 60.0
		sw.add_child(mi)
		sw.set_meta("swing", {"phase": i * 1.7, "amp": 0.06})
		animated.append(sw)
	# kaydırak
	var sl := _kit()
	var px := o + Vector3(2.6, 0, -0.5)
	sl.color = Color(0.9, 0.75, 0.15, 0.5)
	for ex: float in [-0.5, 0.5]:
		for ez: float in [-0.5, 0.5]:
			sl.cylinder("metal", px + Vector3(ex, 0, ez), px + Vector3(ex, 1.6, ez), 0.05, 6)
	sl.aabox("plastic", px + Vector3(-0.55, 1.5, -0.55), px + Vector3(0.55, 1.6, 0.55))
	sl.color = Color(0.85, 0.2, 0.15, 0.5)
	sl.aabox("plastic", px + Vector3(-0.55, 1.6, -0.6), px + Vector3(0.55, 2.4, -0.55))
	sl.aabox("plastic", px + Vector3(-0.55, 1.6, 0.55), px + Vector3(0.55, 2.4, 0.6))
	# kayma yüzeyi (eğimli)
	var b := Basis(Vector3.FORWARD, 0.0) * Basis(Vector3.BACK, -0.62)
	sl.box("plastic", Transform3D(b, px + Vector3(1.75, 0.85, 0)), Vector3(2.75, 0.06, 0.6))
	for side: float in [-1.0, 1.0]:
		sl.box("plastic", Transform3D(b, px + Vector3(1.75, 0.98, 0.31 * side)), Vector3(2.75, 0.22, 0.04))
	# merdiven
	sl.color = Color(0.15, 0.4, 0.6, 0.5)
	for r in 5:
		sl.cylinder("metal", px + Vector3(-0.75, 0.3 + r * 0.3, -0.35), px + Vector3(-0.75, 0.3 + r * 0.3, 0.35), 0.025, 6)
	sl.cylinder("metal", px + Vector3(-0.75, 0, -0.35), px + Vector3(-0.55, 1.6, -0.35), 0.04, 6)
	sl.cylinder("metal", px + Vector3(-0.75, 0, 0.35), px + Vector3(-0.55, 1.6, 0.35), 0.04, 6)
	# tahterevalli
	sl.color = Color(0.2, 0.55, 0.25, 0.5)
	var tp := o + Vector3(0.6, 0, 2.3)
	sl.aabox("metal", tp + Vector3(-0.1, 0, -0.15), tp + Vector3(0.1, 0.45, 0.15))
	sl.box("plastic", Transform3D(Basis(Vector3.BACK, 0.2), tp + Vector3(0, 0.5, 0)), Vector3(3.2, 0.06, 0.28))
	_add(root, sl, "Slide", true, 120.0)


# ------------------------------------------------------------------ ağaçlar

func _plane_tree(k: MeshKit, p: Vector3, rng: RandomNumberGenerator, scale: float) -> void:
	var h := rng.randf_range(4.5, 6.0) * scale
	k.color = Color(0.55, 0.5, 0.42, rng.randf())
	k.cylinder("bark", p + Vector3(0, -0.2, 0), p + Vector3(0, h, 0), 0.36 * scale, 10, null, false, 0.26 * scale)
	# ana dallar
	var tops: Array[Vector3] = []
	for i in 4:
		var a := rng.randf() * TAU
		var tip := p + Vector3(cos(a) * 1.8 * scale, h + rng.randf_range(1.2, 2.2) * scale, sin(a) * 1.8 * scale)
		k.cylinder("bark", p + Vector3(0, h * 0.8, 0), tip, 0.16 * scale, 6, null, false, 0.07 * scale)
		tops.append(tip)
	# taç: içte koyu yaprak kütlesi, dışta alfa dokulu yaprak kartları
	var g := rng.randf_range(0.85, 1.1)
	var seed_a := rng.randf()
	for t in tops:
		k.color = Color(0.17 * g, 0.27 * g, 0.1 * g, seed_a)
		k.sphere("leaves", t, Vector3(1.55, 1.15, 1.55) * scale, 8, 5)
		k.color = Color(0.82 * g, 0.9 * g, 0.72 * g, seed_a)
		k.leaf_cards("foliage", t, Vector3(2.4, 1.8, 2.4) * scale, 34, 1.5 * scale, rng)
	var crown := p + Vector3(0, h + 2.6 * scale, 0)
	k.color = Color(0.18 * g, 0.28 * g, 0.1 * g, seed_a)
	k.sphere("leaves", crown, Vector3(2.1, 1.5, 2.1) * scale, 9, 5)
	k.color = Color(0.88 * g, 0.95 * g, 0.75 * g, seed_a)
	k.leaf_cards("foliage", crown, Vector3(3.1, 2.2, 3.1) * scale, 46, 1.7 * scale, rng)


func _trees(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	var body := StaticBody3D.new()
	body.name = "ParkTreeTrunks"
	var spots: Array[Vector2] = [
		Vector2(80.0, 31.0), Vector2(80.5, 42.0), Vector2(86.0, 33.5), Vector2(92.5, 30.5),
		Vector2(104.0, 30.0), Vector2(117.5, 41.0), Vector2(100.5, 42.0), Vector2(94.0, 42.5),
		Vector2(118.0, 28.5), Vector2(84.5, 28.6), Vector2(79.0, 23.0), Vector2(90.0, 21.5),
		Vector2(104.0, 21.6), Vector2(119.0, 22.0),
	]
	for s in spots:
		var y := height(s.x, s.y)
		var p := Vector3(s.x, y, s.y)
		var big := s.y > Z_WALL
		_plane_tree(k, p, rng, rng.randf_range(0.95, 1.25) if big else rng.randf_range(0.75, 0.9))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 2.0, 0)
		body.add_child(cs)
	root.add_child(body)
	_add(root, k, "ParkTrees", false, 220.0)


# ------------------------------------------------------------------ banklar, lambalar, çöp kutuları, tabela

func _lamp(root: Node3D, k: MeshKit, p: Vector3) -> void:
	k.color = Color(0.05, 0.06, 0.06, 0.5)
	k.cylinder("metal", p, p + Vector3(0, 0.5, 0), 0.12, 8, null, false, 0.08)
	k.cylinder("metal", p + Vector3(0, 0.5, 0), p + Vector3(0, 3.6, 0), 0.06, 8, null, false, 0.045)
	k.cylinder("metal", p + Vector3(0, 3.6, 0), p + Vector3(0, 3.75, 0), 0.09, 8, null, true)
	var c := p + Vector3(0, 4.05, 0)
	k.color = Color(1, 1, 1, 0.5)
	k.cylinder("lamp", c + Vector3(0, -0.3, 0), c + Vector3(0, 0.15, 0), 0.14, 6, null, true, 0.21)
	k.color = Color(0.05, 0.06, 0.06, 0.5)
	k.cylinder("metal", c + Vector3(0, 0.15, 0), c + Vector3(0, 0.38, 0), 0.26, 6, null, true, 0.03)
	var light := OmniLight3D.new()
	light.position = c
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 0.0
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 50.0
	light.distance_fade_length = 10.0
	light.visible = false
	root.add_child(light)
	lamp_nodes.append(light)
	Registry.register("BLT-PARK-LAMP-%02d" % _lamp_idx, "street_lamp", light)
	_lamp_idx += 1


func _furniture(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	# havuz çevresinde banklar (havuza bakar)
	for i in 6:
		var a := TAU * i / 6.0 + 0.26
		var bp := Vector2(PLAZA_C.x, PLAZA_C.y) + Vector2(cos(a), sin(a)) * 4.6
		var yaw := atan2(cos(a), sin(a)) + PI
		coast.bench(k, Vector3(bp.x, terrain.height(bp.x, bp.y) + 0.03, bp.y), yaw, rng)
	# terasta Haliç'e bakan banklar
	for x: float in [80.0, 86.0, 104.0, 108.0]:
		coast.bench(k, Vector3(x, TERRACE_Y, Z_WALL - 0.9), PI, rng)
	# lambalar
	for lp: Vector2 in [Vector2(88.5, 41.0), Vector2(108.5, 41.0), Vector2(92.0, 35.0), Vector2(104.0, 37.0),
			Vector2(96.0, 29.5), Vector2(100.0, 29.5), Vector2(82.0, 24.5), Vector2(117.0, 24.5), Vector2(80.0, 37.0)]:
		_lamp(root, k, Vector3(lp.x, height(lp.x, lp.y), lp.y))
	# çöp kutuları
	for tp: Vector2 in [Vector2(90.0, 42.0), Vector2(106.5, 42.0), Vector2(101.0, 31.0), Vector2(93.0, 25.5)]:
		var y := height(tp.x, tp.y)
		k.color = Color(0.2, 0.32, 0.22, 0.5)
		k.cylinder("metal", Vector3(tp.x, y, tp.y), Vector3(tp.x, y + 0.85, tp.y), 0.24, 10, null, true)
	# giriş tabelası
	var gx := 87.5
	k.color = Color(0.08, 0.09, 0.09, 0.5)
	for ex: float in [-1.6, 1.6]:
		k.cylinder("metal", Vector3(gx + ex, 0.1, Z_SOUTH - 0.4), Vector3(gx + ex, 2.9, Z_SOUTH - 0.4), 0.05, 6)
	k.color = Color(0.12, 0.3, 0.2, 0.5)
	k.aabox("sign", Vector3(gx - 1.7, 2.35, Z_SOUTH - 0.45), Vector3(gx + 1.7, 3.0, Z_SOUTH - 0.35))
	_add(root, k, "ParkFurniture", true, 110.0)
	var lbl := Label3D.new()
	lbl.text = "BALAT PARKI"
	lbl.font_size = 96
	lbl.pixel_size = 0.0055
	lbl.outline_size = 6
	lbl.modulate = Color(0.98, 0.95, 0.85)
	lbl.position = Vector3(gx, 2.68, Z_SOUTH - 0.34)
	lbl.visibility_range_end = 70.0
	root.add_child(lbl)


# ------------------------------------------------------------------ çit

func _fence(root: Node3D) -> void:
	var k := _kit()
	k.color = Color(0.06, 0.07, 0.07, 0.5)
	var runs := [
		[Vector2(X0, Z_SOUTH), Vector2(85.8, Z_SOUTH)],
		[Vector2(89.2, Z_SOUTH), Vector2(107.8, Z_SOUTH)],
		[Vector2(111.2, Z_SOUTH), Vector2(X1, Z_SOUTH)],
		[Vector2(X0, Z_WALL + 0.3), Vector2(X0, Z_SOUTH)],
	]
	for r in runs:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var len := a.distance_to(b)
		var n := maxi(1, int(len / 0.14))
		var ya := terrain.height(a.x, a.y)
		var yb := terrain.height(b.x, b.y)
		# alt taş bordür
		k.color = Color(0.75, 0.72, 0.66, 0.5)
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var yaw := atan2(-dir.y, dir.x)
		k.box("stone", Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, (ya + yb) * 0.5 + 0.1, mid.y)), Vector3(len, 0.5, 0.28))
		k.color = Color(0.06, 0.07, 0.07, 0.5)
		var top_a := Vector3(a.x, ya + 1.1, a.y)
		var top_b := Vector3(b.x, yb + 1.1, b.y)
		k.cylinder("metal", top_a, top_b, 0.025, 4)
		k.cylinder("metal", top_a - Vector3(0, 0.6, 0), top_b - Vector3(0, 0.6, 0), 0.02, 4)
		for i in n + 1:
			var u := float(i) / n
			var p := a.lerp(b, u)
			var y := lerpf(ya, yb, u) + 0.35
			k.cylinder("metal", Vector3(p.x, y, p.y), Vector3(p.x, y + 0.85, p.y), 0.011, 3)
	_add(root, k, "ParkFence", true, 90.0)
