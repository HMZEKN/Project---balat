class_name LifeBuilder
extends RefCounted
## Mahallenin canlılığı: park hâlindeki arabalar ve motosikletler, kediler,
## güvercin sürüleri. Hepsi kodla üretilir; her biri benzersiz ID ile kaydedilir.
## Kedi ve güvercin hareketleri CritterAnimator'da.

var lib: MaterialLibrary
var terrain: Terrain
var walk_height: Callable          # (x, z) -> yürüme yüzeyi yüksekliği
var animated: Array[Node3D] = []   # kediler ve güvercinler
var cars: Array[Node3D] = []

const CAR_COLORS := [
	Color(0.86, 0.86, 0.84), Color(0.55, 0.56, 0.58), Color(0.12, 0.12, 0.13),
	Color(0.42, 0.08, 0.08), Color(0.12, 0.18, 0.32), Color(0.75, 0.73, 0.66),
	Color(0.2, 0.3, 0.26), Color(0.62, 0.62, 0.6),
]
const CAT_COATS := [
	[Color(0.82, 0.5, 0.22), Color(0.95, 0.9, 0.82)],   # sarman
	[Color(0.07, 0.07, 0.08), Color(0.07, 0.07, 0.08)], # kara
	[Color(0.55, 0.55, 0.55), Color(0.93, 0.93, 0.9)],  # gri beyaz
	[Color(0.38, 0.3, 0.24), Color(0.85, 0.8, 0.7)],    # tekir
	[Color(0.95, 0.94, 0.9), Color(0.95, 0.94, 0.9)],   # beyaz
	[Color(0.2, 0.17, 0.15), Color(0.95, 0.92, 0.85)],  # siyah beyaz
]

var _pigeon_body: ArrayMesh
var _pigeon_wing: ArrayMesh


func _init(l: MaterialLibrary, t: Terrain, wh: Callable) -> void:
	lib = l
	terrain = t
	walk_height = wh


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func build(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Life"
	parent.add_child(root)
	_build_cars(root, rng)
	_build_scooters(root, rng)
	_build_cats(root, rng)
	_build_pigeons(root, rng)


# ------------------------------------------------------------------ yüz yardımcısı

## Dörtgeni dışa bakacak şekilde ekler (merkeze göre yönü kendisi düzeltir).
func _face(k: MeshKit, key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, center: Vector3) -> void:
	var n := (p1 - p0).cross(p3 - p0)
	var fc := (p0 + p1 + p2 + p3) * 0.25
	if n.dot(fc - center) < 0.0:
		var tmp := p1
		p1 = p3
		p3 = tmp
	var w := p0.distance_to(p1)
	var h := p0.distance_to(p3)
	k.quad(key, p0, p1, p2, p3, [Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0)])


## Bölümler arasında gövde (x boyunca): her bölüm [x, y0, y1, yarı genişlik]
func _loft(k: MeshKit, key: String, sec: Array, center: Vector3, top := true, caps := true) -> void:
	for i in sec.size() - 1:
		var a: Array = sec[i]
		var b: Array = sec[i + 1]
		var xa: float = a[0]
		var xb: float = b[0]
		var a0: float = a[1]
		var a1: float = a[2]
		var aw: float = a[3]
		var b0: float = b[1]
		var b1: float = b[2]
		var bw: float = b[3]
		for sz: float in [1.0, -1.0]:
			_face(k, key, Vector3(xa, a0, aw * sz), Vector3(xb, b0, bw * sz), Vector3(xb, b1, bw * sz), Vector3(xa, a1, aw * sz), center)
		if top:
			_face(k, key, Vector3(xa, a1, -aw), Vector3(xa, a1, aw), Vector3(xb, b1, bw), Vector3(xb, b1, -bw), center)
		_face(k, key, Vector3(xa, a0, aw), Vector3(xa, a0, -aw), Vector3(xb, b0, -bw), Vector3(xb, b0, bw), center)
	if caps:
		for e: int in [0, sec.size() - 1]:
			var s: Array = sec[e]
			var x: float = s[0]
			var y0: float = s[1]
			var y1: float = s[2]
			var w: float = s[3]
			_face(k, key, Vector3(x, y0, w), Vector3(x, y0, -w), Vector3(x, y1, -w), Vector3(x, y1, w), center)


# ------------------------------------------------------------------ arabalar

func _car_mesh(k: MeshKit, paint: Color, rng: RandomNumberGenerator, taxi: bool) -> void:
	var c := Vector3(0, 0.7, 0)
	var L := rng.randf_range(3.9, 4.4)
	var hl := L * 0.5
	var sd := rng.randf()
	# gövde (yan profil)
	k.color = Color(paint.r, paint.g, paint.b, sd)
	_loft(k, "car_paint", [
		[-hl, 0.36, 0.8, 0.8], [-hl + 0.08, 0.3, 0.92, 0.85], [-hl + 0.9, 0.27, 0.94, 0.865],
		[hl - 1.1, 0.27, 0.92, 0.865], [hl - 0.35, 0.29, 0.83, 0.85], [hl, 0.38, 0.72, 0.8]], c)
	# kabin: ön cam, arka cam, yan camlar, tavan
	var r0 := -hl + 0.75
	var r1 := -hl + 1.2
	var f1 := hl - 1.55
	var f0 := hl - 0.95
	var yb := 0.93
	var yt := rng.randf_range(1.38, 1.46)
	var wb := 0.8
	var wt := 0.66
	k.color = Color(1, 1, 1, sd)
	_face(k, "glass_car", Vector3(f0, yb, wb), Vector3(f0, yb, -wb), Vector3(f1, yt, -wt), Vector3(f1, yt, wt), c)
	_face(k, "glass_car", Vector3(r0, yb, -wb), Vector3(r0, yb, wb), Vector3(r1, yt, wt), Vector3(r1, yt, -wt), c)
	for sz: float in [1.0, -1.0]:
		_face(k, "glass_car", Vector3(r0, yb, wb * sz), Vector3(f0, yb, wb * sz), Vector3(f1, yt, wt * sz), Vector3(r1, yt, wt * sz), c)
	k.color = Color(paint.r, paint.g, paint.b, sd)
	_face(k, "car_paint", Vector3(r1, yt, -wt), Vector3(r1, yt, wt), Vector3(f1, yt, wt), Vector3(f1, yt, -wt), c)
	# direkler (B direği ve kapı çizgisi)
	var bx := (r1 + f1) * 0.5 - 0.1
	for sz: float in [1.0, -1.0]:
		k.box("car_paint", Transform3D(Basis(Vector3.RIGHT, -0.18 * sz), Vector3(bx, (yb + yt) * 0.5, (wb + wt) * 0.5 * sz + 0.01 * sz)), Vector3(0.09, yt - yb + 0.02, 0.03))
		k.color = Color(0.05, 0.05, 0.05, sd)
		k.aabox("dark", Vector3(bx - 0.01, 0.35, 0.866 * sz - 0.005), Vector3(bx + 0.01, 0.9, 0.866 * sz + 0.005))
		# ayna
		k.box("car_paint", Transform3D(Basis(), Vector3(f0 - 0.05, 1.0, (wb + 0.1) * sz)), Vector3(0.12, 0.1, 0.16))
		k.color = Color(paint.r, paint.g, paint.b, sd)
	# tekerlekler ve jantlar
	for wx: float in [hl - 0.82, -hl + 0.78]:
		for sz: float in [1.0, -1.0]:
			k.color = Color(0.04, 0.04, 0.04, sd)
			k.cylinder("rubber", Vector3(wx, 0.31, 0.68 * sz), Vector3(wx, 0.31, 0.9 * sz), 0.31, 14, null, true)
			k.color = Color(0.7, 0.7, 0.72, sd)
			k.cylinder("chrome", Vector3(wx, 0.31, 0.9 * sz), Vector3(wx, 0.31, 0.915 * sz), 0.19, 10, null, true)
			# çamurluk boşluğu (karanlık)
			k.color = Color(0.02, 0.02, 0.02, sd)
			k.aabox("dark", Vector3(wx - 0.36, 0.3, 0.84 * sz - 0.02), Vector3(wx + 0.36, 0.66, 0.84 * sz + 0.02), null, [])
	# tamponlar, ızgara, farlar, stoplar, plakalar
	k.color = Color(0.09, 0.09, 0.1, sd)
	k.aabox("plastic", Vector3(hl - 0.04, 0.28, -0.82), Vector3(hl + 0.06, 0.48, 0.82))
	k.aabox("plastic", Vector3(-hl - 0.06, 0.3, -0.82), Vector3(-hl + 0.04, 0.5, 0.82))
	k.aabox("dark", Vector3(hl - 0.01, 0.5, -0.42), Vector3(hl + 0.02, 0.64, 0.42))
	for sz: float in [1.0, -1.0]:
		k.color = Color(0.95, 0.95, 0.92, sd)
		k.aabox("plastic", Vector3(hl - 0.05, 0.56, 0.48 * sz - 0.16), Vector3(hl + 0.01, 0.66, 0.48 * sz + 0.16))
		k.color = Color(0.7, 0.05, 0.04, sd)
		k.aabox("plastic", Vector3(-hl - 0.01, 0.58, 0.6 * sz - 0.14), Vector3(-hl + 0.05, 0.72, 0.6 * sz + 0.14))
	k.color = Color(0.95, 0.95, 0.95, sd)
	k.aabox("plastic", Vector3(hl + 0.06, 0.32, -0.26), Vector3(hl + 0.07, 0.43, 0.26))
	k.aabox("plastic", Vector3(-hl - 0.07, 0.52, -0.26), Vector3(-hl - 0.06, 0.63, 0.26))
	if taxi:
		k.color = Color(0.98, 0.82, 0.1, sd)
		k.aabox("plastic", Vector3(-0.25, yt, -0.22), Vector3(0.15, yt + 0.16, 0.22))


func _plate_text(rng: RandomNumberGenerator) -> String:
	var letters := "ABCDEFGHJKLMNPRSTUVYZ"
	var s := ""
	for i in rng.randi_range(1, 3):
		s += letters[rng.randi() % letters.length()]
	return "34 %s %d" % [s, rng.randi_range(10, 9999)]


func _add_car(root: Node3D, pos: Vector3, yaw: float, idx: int, rng: RandomNumberGenerator, taxi := false) -> void:
	var k := _kit()
	var paint: Color = Color(0.98, 0.78, 0.08) if taxi else CAR_COLORS[rng.randi() % CAR_COLORS.size()]
	_car_mesh(k, paint, rng, taxi)
	var n := Node3D.new()
	n.name = "Car_%02d" % idx
	n.position = pos
	n.rotation.y = yaw
	root.add_child(n)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(lib)
	mi.visibility_range_end = 140.0
	n.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.2, 1.4, 1.8)
	cs.shape = box
	cs.position = Vector3(0, 0.72, 0)
	body.add_child(cs)
	n.add_child(body)
	var plate := Label3D.new()
	plate.text = _plate_text(rng)
	plate.font_size = 40
	plate.pixel_size = 0.0028
	plate.modulate = Color(0.05, 0.05, 0.08)
	plate.outline_size = 0
	plate.position = Vector3(-mi.mesh.get_aabb().size.x * 0.5 - 0.075, 0.575, 0)
	plate.rotation.y = -PI * 0.5
	plate.visibility_range_end = 14.0
	n.add_child(plate)
	if taxi:
		var tl := Label3D.new()
		tl.text = "TAKSİ"
		tl.font_size = 40
		tl.pixel_size = 0.004
		tl.modulate = Color(0.05, 0.05, 0.05)
		tl.outline_size = 0
		tl.position = Vector3(-0.05, 1.53, 0.226)
		tl.visibility_range_end = 40.0
		n.add_child(tl)
		var tl2 := tl.duplicate() as Label3D
		tl2.position.z = -0.226
		tl2.rotation.y = PI
		n.add_child(tl2)
	cars.append(n)
	Registry.register("BLT-CAR-%02d" % idx, "vehicle", n, {"kind": "taxi" if taxi else "car", "plate": plate.text})


func _build_cars(root: Node3D, rng: RandomNumberGenerator) -> void:
	# sahil yolunun iki kenarı (yaya geçidi ve meydan önü boş)
	var north: Array[float] = [-112.0, -104.5, -84.0, -61.0, -53.5, -37.0, 22.0, 29.5, 52.0, 74.0, 81.5, 101.0]
	var south: Array[float] = [-92.0, -44.0, 38.0, 66.0, 112.0]
	var idx := 1
	var taxi_at := rng.randi_range(0, north.size() - 1)
	for i in north.size():
		if rng.randf() < 0.18:
			continue
		var x: float = north[i] + rng.randf_range(-0.6, 0.6)
		_add_car(root, Vector3(x, 0.0, 47.05), PI + rng.randf_range(-0.03, 0.03), idx, rng, i == taxi_at)
		idx += 1
	for x: float in south:
		_add_car(root, Vector3(x + rng.randf_range(-0.6, 0.6), 0.0, 51.95), rng.randf_range(-0.03, 0.03), idx, rng)
		idx += 1


# ------------------------------------------------------------------ motosikletler

func _scooter_mesh(k: MeshKit, col: Color, sd: float) -> void:
	var c := Vector3(0, 0.6, 0)
	k.color = Color(0.05, 0.05, 0.05, sd)
	for wx: float in [0.62, -0.55]:
		k.cylinder("rubber", Vector3(wx, 0.24, -0.06), Vector3(wx, 0.24, 0.06), 0.24, 12, null, true)
	k.color = Color(col.r, col.g, col.b, sd)
	# gövde: arka kaporta ve ön kalkan
	_loft(k, "car_paint", [[-0.8, 0.3, 0.62, 0.12], [-0.55, 0.26, 0.72, 0.17], [-0.05, 0.28, 0.66, 0.15], [0.05, 0.25, 0.32, 0.1]], c)
	k.box("car_paint", Transform3D(Basis(Vector3.BACK, -0.25), Vector3(0.5, 0.65, 0)), Vector3(0.08, 0.75, 0.36))
	k.aabox("car_paint", Vector3(0.05, 0.25, -0.12), Vector3(0.48, 0.32, 0.12))
	# sele
	k.color = Color(0.08, 0.07, 0.06, sd)
	k.aabox("rubber", Vector3(-0.62, 0.72, -0.15), Vector3(-0.08, 0.8, 0.15))
	# gidon, far, ayna
	k.color = Color(0.6, 0.6, 0.62, sd)
	k.cylinder("chrome", Vector3(0.58, 0.6, 0), Vector3(0.56, 1.05, 0), 0.025, 6)
	k.cylinder("chrome", Vector3(0.56, 1.05, -0.32), Vector3(0.56, 1.05, 0.32), 0.02, 6)
	k.color = Color(0.95, 0.95, 0.9, sd)
	k.aabox("plastic", Vector3(0.58, 0.98, -0.07), Vector3(0.64, 1.08, 0.07))


func _build_scooters(root: Node3D, rng: RandomNumberGenerator) -> void:
	var spots := [[-30.0, 1.0], [-4.0, -1.0], [14.0, 1.0], [24.0, -1.0]]
	var cols := [Color(0.85, 0.15, 0.12), Color(0.2, 0.45, 0.6), Color(0.9, 0.88, 0.8), Color(0.3, 0.32, 0.3)]
	var i := 0
	for s in spots:
		var z: float = s[0]
		var side: float = s[1]
		var p := terrain.street_point(z) + terrain.street_normal(z) * (StreetBuilder.ROAD_HALF + 0.75) * side
		p.y = float(walk_height.call(p.x, p.z))
		var k := _kit()
		_scooter_mesh(k, cols[i % cols.size()], rng.randf())
		var n := Node3D.new()
		n.name = "Scooter_%02d" % (i + 1)
		n.position = p
		n.rotation.y = rng.randf_range(-0.4, 0.4) + (PI * 0.5 if side > 0.0 else -PI * 0.5)
		n.rotation.z = 0.08 * side   # yan sehpaya yaslı
		root.add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(lib)
		mi.visibility_range_end = 70.0
		n.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 1.1, 0.5)
		cs.shape = box
		cs.position = Vector3(0, 0.55, 0)
		body.add_child(cs)
		n.add_child(body)
		Registry.register("BLT-SCOOTER-%02d" % (i + 1), "vehicle", n, {"kind": "scooter"})
		i += 1


# ------------------------------------------------------------------ kediler

func _cat(root: Node3D, pos: Vector3, yaw: float, pose: String, coat: Array, idx: int, rng: RandomNumberGenerator) -> void:
	var main: Color = coat[0]
	var belly: Color = coat[1]
	var sd := rng.randf()
	var n := Node3D.new()
	n.name = "Cat_%02d" % idx
	n.position = pos
	n.rotation.y = yaw
	root.add_child(n)
	var body := _kit()
	body.color = Color(main.r, main.g, main.b, sd)
	var head_pos := Vector3(0.2, 0.26, 0)
	var tail_pos := Vector3(-0.2, 0.12, 0)
	if pose == "sit":
		body.sphere("fur", Vector3(-0.04, 0.15, 0), Vector3(0.13, 0.15, 0.1), 10, 7)
		body.sphere("fur", Vector3(0.04, 0.24, 0), Vector3(0.09, 0.12, 0.08), 10, 6)
		body.color = Color(belly.r, belly.g, belly.b, sd)
		body.sphere("fur", Vector3(0.09, 0.2, 0), Vector3(0.05, 0.08, 0.06), 8, 5)
		for sz: float in [1.0, -1.0]:
			body.cylinder("fur", Vector3(0.08, 0.0, 0.045 * sz), Vector3(0.07, 0.16, 0.04 * sz), 0.022, 6, null, true)
			body.sphere("fur", Vector3(-0.05, 0.05, 0.08 * sz), Vector3(0.09, 0.05, 0.04), 8, 4)
		head_pos = Vector3(0.08, 0.38, 0)
		tail_pos = Vector3(-0.15, 0.03, 0)
	elif pose == "loaf":
		body.sphere("fur", Vector3(0, 0.1, 0), Vector3(0.2, 0.1, 0.11), 10, 7)
		body.color = Color(belly.r, belly.g, belly.b, sd)
		for sz: float in [1.0, -1.0]:
			body.sphere("fur", Vector3(0.17, 0.035, 0.05 * sz), Vector3(0.05, 0.03, 0.03), 6, 4)
		head_pos = Vector3(0.19, 0.18, 0)
		tail_pos = Vector3(-0.18, 0.04, 0.06)
	else:  # ayakta
		body.sphere("fur", Vector3(0, 0.27, 0), Vector3(0.21, 0.09, 0.08), 10, 7)
		for lx: float in [0.13, -0.13]:
			for sz: float in [1.0, -1.0]:
				body.cylinder("fur", Vector3(lx, 0.0, 0.045 * sz), Vector3(lx, 0.26, 0.045 * sz), 0.022, 6, null, true)
		body.color = Color(belly.r, belly.g, belly.b, sd)
		body.sphere("fur", Vector3(0.02, 0.22, 0), Vector3(0.12, 0.04, 0.06), 8, 4)
		head_pos = Vector3(0.22, 0.36, 0)
		tail_pos = Vector3(-0.2, 0.3, 0)
	var bmi := MeshInstance3D.new()
	bmi.mesh = body.commit(lib)
	bmi.visibility_range_end = 40.0
	n.add_child(bmi)
	# kafa (ayrı düğüm, oyuncuya döner)
	var hk := _kit()
	hk.color = Color(main.r, main.g, main.b, sd)
	hk.sphere("fur", Vector3.ZERO, Vector3(0.075, 0.065, 0.075), 10, 6)
	hk.sphere("fur", Vector3(0.05, -0.015, 0), Vector3(0.04, 0.03, 0.045), 8, 4)
	for sz: float in [1.0, -1.0]:
		var e0 := Vector3(0.0, 0.04, 0.025 * sz)
		var e1 := Vector3(0.0, 0.04, 0.07 * sz)
		var e2 := Vector3(0.0, 0.11, 0.05 * sz)
		hk.tri("fur", e0, e1, e2, Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0))
		hk.tri("fur", e1, e0, e2, Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0))
		hk.color = Color(0.55, 0.7, 0.2, sd) if main.r > 0.3 or main.g > 0.3 else Color(0.85, 0.65, 0.1, sd)
		hk.sphere("plastic", Vector3(0.062, 0.015, 0.03 * sz), Vector3(0.013, 0.013, 0.013), 6, 4)
		hk.color = Color(main.r, main.g, main.b, sd)
	hk.color = Color(0.85, 0.5, 0.5, sd)
	hk.sphere("plastic", Vector3(0.088, -0.005, 0), Vector3(0.009, 0.007, 0.011), 5, 3)
	var head := MeshInstance3D.new()
	head.mesh = hk.commit(lib)
	head.position = head_pos
	head.visibility_range_end = 40.0
	n.add_child(head)
	# kuyruk (ayrı düğüm, sallanır)
	var tk := _kit()
	tk.color = Color(main.r, main.g, main.b, sd)
	var pts: Array[Vector3] = []
	for i in 6:
		var u := i / 5.0
		if pose == "sit":
			pts.append(Vector3(-u * 0.05, 0.0, u * 0.22))
		elif pose == "loaf":
			pts.append(Vector3(u * 0.12, 0.0, u * 0.17))
		else:
			pts.append(Vector3(-u * 0.12, u * 0.2 - u * u * 0.05, 0.0))
	for i in pts.size() - 1:
		tk.cylinder("fur", pts[i], pts[i + 1], 0.022 - i * 0.002, 6, null, i == pts.size() - 2)
	var tail := MeshInstance3D.new()
	tail.mesh = tk.commit(lib)
	tail.position = tail_pos
	tail.visibility_range_end = 40.0
	n.add_child(tail)
	n.set_meta("cat", {"head": head, "tail": tail, "pose": pose, "phase": rng.randf() * TAU, "meow_t": rng.randf_range(2.0, 6.0)})
	animated.append(n)
	Registry.register("BLT-CAT-%02d" % idx, "cat", n, {"pose": pose})


func _build_cats(root: Node3D, rng: RandomNumberGenerator) -> void:
	var spots: Array = []
	# ana caddede kapı önleri
	for z: float in [-52.0, -18.0, 6.0, 20.0]:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := terrain.street_point(z) + terrain.street_normal(z) * (StreetBuilder.ROAD_HALF + 1.1) * side
		spots.append([p, rng.randf() * TAU])
	# meydan, sahil yolu kaldırımı, iskele ucu
	spots.append([Vector3(-3.4, 0, 39.9), 0.6])
	spots.append([Vector3(-20.0, 0, 44.9), 1.2])
	spots.append([Vector3(12.0, 0, 57.0), 2.4])
	spots.append([Vector3(38.5, 0, 72.0), -1.0])
	# parkta: terasta ve havuz yanında
	spots.append([Vector3(84.0, 0, 25.6), 1.6])
	spots.append([Vector3(94.6, 0, 39.6), 2.2])
	var poses := ["sit", "loaf", "stand", "sit", "loaf", "sit", "stand", "loaf", "sit", "loaf"]
	for i in spots.size():
		var p: Vector3 = spots[i][0]
		p.y = float(walk_height.call(p.x, p.z))
		_cat(root, p, float(spots[i][1]), poses[i % poses.size()], CAT_COATS[i % CAT_COATS.size()], i + 1, rng)
	# park hâlindeki bir arabanın kaputunda uyuyan kedi
	if not cars.is_empty():
		var car: Node3D = cars[rng.randi() % cars.size()]
		var cp := car.transform * Vector3(1.4, 0.93, 0.1)
		_cat(root, cp, car.rotation.y + PI, "loaf", CAT_COATS[0], spots.size() + 1, rng)


# ------------------------------------------------------------------ güvercinler

func _make_pigeon_meshes() -> void:
	var k := _kit()
	var s := 0.3
	k.color = Color(0.5, 0.53, 0.6, s)
	k.sphere("fur", Vector3(0, 0.1, 0), Vector3(0.11, 0.07, 0.065), 8, 6)
	k.color = Color(0.38, 0.42, 0.48, s)
	k.sphere("fur", Vector3(0.1, 0.19, 0), Vector3(0.04, 0.045, 0.04), 8, 5)
	k.color = Color(0.3, 0.45, 0.4, s)
	k.sphere("fur", Vector3(0.07, 0.15, 0), Vector3(0.045, 0.04, 0.05), 8, 4)
	k.color = Color(0.32, 0.34, 0.4, s)
	k.box("fur", Transform3D(Basis(Vector3.BACK, 0.25), Vector3(-0.13, 0.09, 0)), Vector3(0.12, 0.015, 0.06))
	k.color = Color(0.85, 0.35, 0.3, s)
	for sz: float in [1.0, -1.0]:
		k.cylinder("plastic", Vector3(0.0, 0.0, 0.025 * sz), Vector3(0.0, 0.05, 0.025 * sz), 0.007, 4)
	k.color = Color(0.2, 0.18, 0.15, s)
	k.cylinder("plastic", Vector3(0.135, 0.19, 0), Vector3(0.165, 0.18, 0), 0.008, 4, null, true)
	_pigeon_body = k.commit(lib)
	var w := _kit()
	w.color = Color(0.45, 0.48, 0.55, s)
	w.box("fur", Transform3D(Basis(), Vector3(-0.02, 0, 0.09)), Vector3(0.14, 0.012, 0.18))
	w.color = Color(0.2, 0.2, 0.24, s)
	w.box("fur", Transform3D(Basis(), Vector3(-0.08, 0.001, 0.12)), Vector3(0.04, 0.012, 0.14))
	_pigeon_wing = w.commit(lib)


func _build_pigeons(root: Node3D, rng: RandomNumberGenerator) -> void:
	_make_pigeon_meshes()
	var flocks := [[Vector3(4.0, 0, 37.0), 9], [Vector3(-14.0, 0, 58.5), 7], [Vector3(-8.0, 0, 18.0), 5], [Vector3(91.0, 0, 39.8), 6]]
	var idx := 1
	for fi in flocks.size():
		var c: Vector3 = flocks[fi][0]
		var count: int = flocks[fi][1]
		for j in count:
			var home := c + Vector3(rng.randf_range(-2.2, 2.2), 0, rng.randf_range(-1.6, 1.6))
			if fi == 2:
				home.x = terrain.street_center_x(home.z) + rng.randf_range(-1.5, 1.5)
			home.y = float(walk_height.call(home.x, home.z))
			var n := Node3D.new()
			n.name = "Pigeon_%02d" % idx
			n.position = home
			n.rotation.y = rng.randf() * TAU
			root.add_child(n)
			var bm := MeshInstance3D.new()
			bm.mesh = _pigeon_body
			bm.visibility_range_end = 45.0
			bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(bm)
			var wings: Array[Node3D] = []
			for sz: float in [1.0, -1.0]:
				var wn := MeshInstance3D.new()
				wn.mesh = _pigeon_wing
				wn.position = Vector3(0.02, 0.13, 0.03 * sz)
				if sz < 0.0:
					wn.rotation.x = PI
				wn.visibility_range_end = 45.0
				wn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(wn)
				wings.append(wn)
			n.set_meta("pigeon", {"home": home, "flock": fi, "phase": rng.randf() * TAU, "state": "idle",
				"t": 0.0, "target": home, "wl": wings[0], "wr": wings[1], "dir": Vector3.ZERO, "body": bm})
			animated.append(n)
			idx += 1
		Registry.register("BLT-PIGEON-FLOCK-%02d" % (fi + 1), "pigeon_flock", null, {"count": count})
