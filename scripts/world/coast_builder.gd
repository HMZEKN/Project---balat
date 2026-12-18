class_name CoastBuilder
extends RefCounted
## Meydan, sahil yolu, yürüyüş yolu, rıhtım, Haliç suyu, vapur iskelesi,
## balıkçı tekneleri, karşı kıyı silüeti, köprü ve hareket eden vapur.

var lib: MaterialLibrary
var terrain: Terrain
var lamp_nodes: Array[Node3D] = []
var animated: Array[Node3D] = []   # tekneler, vapur, martılar (dünya _process ile oynatır)


func _init(l: MaterialLibrary, t: Terrain) -> void:
	lib = l
	terrain = t


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func _add_mesh(parent: Node3D, kit: MeshKit, name: String, collide := false, range_end := 0.0, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = kit.commit(lib)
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


## Yüksekliği araziyi izleyen düz yüzey ızgarası (yukarı bakar)
func _ground_grid(kit: MeshKit, key: String, x0: float, x1: float, z0: float, z1: float, step: float, y_off := 0.0, flat_y = null) -> void:
	var nx := maxi(1, int(ceil((x1 - x0) / step)))
	var nz := maxi(1, int(ceil((z1 - z0) / step)))
	for iz in nz:
		for ix in nx:
			var xa := lerpf(x0, x1, float(ix) / nx)
			var xb := lerpf(x0, x1, float(ix + 1) / nx)
			var za := lerpf(z0, z1, float(iz) / nz)
			var zb := lerpf(z0, z1, float(iz + 1) / nz)
			var f := func(x: float, z: float) -> Vector3:
				var y: float = flat_y if flat_y != null else terrain.height(x, z)
				return Vector3(x, y + y_off, z)
			var tl := kit.tile_of(key)
			kit.quad(key, f.call(xa, zb), f.call(xb, zb), f.call(xb, za), f.call(xa, za),
				[Vector2(xa, -zb) / tl, Vector2(xb, -zb) / tl, Vector2(xb, -za) / tl, Vector2(xa, -za) / tl],
				[Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)])


func build(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Coast"
	parent.add_child(root)
	_build_plaza(root, rng)
	_build_coast_road(root, rng)
	_build_promenade(root, rng)
	_build_water(root)
	_build_pier(root, rng)
	_build_boats(root, rng)
	_build_far_shore(root, rng)
	_build_ferry(root)
	_build_gulls(root, rng)


func _build_plaza(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	_ground_grid(k, "paving", -16.5, 16.5, 31.5, 44.0, 1.5)
	_add_mesh(root, k, "PlazaGround", true, 0.0, false)
	Registry.register("BLT-SQ-01", "square", root, {"name": "Çınaraltı Meydanı"})
	# çeşme (Osmanlı tipi duvar çeşmesi, meydanın ortasında serbest duran)
	var d := _kit()
	var c := Vector3(-6.0, terrain.height(-6.0, 38.0), 38.0)
	d.color = Color(0.9, 0.88, 0.82, 0.3)
	d.aabox("stone", c + Vector3(-1.4, -0.3, -0.6), c + Vector3(1.4, 2.8, 0.6))
	d.aabox("stone", c + Vector3(-1.6, 2.8, -0.8), c + Vector3(1.6, 3.05, 0.8))
	d.cylinder("roof", c + Vector3(0, 3.05, 0), c + Vector3(0, 3.6, 0), 1.1, 10, null, true, 0.15)
	d.color = Color(0.72, 0.7, 0.65, 0.3)
	d.aabox("stone", c + Vector3(-0.7, -0.2, 0.6), c + Vector3(0.7, 0.45, 1.25))
	d.color = Color(0.35, 0.36, 0.38, 0.3)
	d.aabox("dark", c + Vector3(-0.6, 0.4, 0.62), c + Vector3(0.6, 0.43, 1.2))
	d.color = Color(0.7, 0.6, 0.35, 0.3)
	d.cylinder("chrome", c + Vector3(0, 1.0, 0.6), c + Vector3(0, 1.0, 0.82), 0.025, 6)
	# kemer niş
	d.color = Color(0.8, 0.78, 0.72, 0.3)
	d.aabox("stone", c + Vector3(-0.9, 0.5, 0.6), c + Vector3(-0.75, 2.2, 0.68))
	d.aabox("stone", c + Vector3(0.75, 0.5, 0.6), c + Vector3(0.9, 2.2, 0.68))
	d.aabox("stone", c + Vector3(-0.9, 2.2, 0.6), c + Vector3(0.9, 2.4, 0.68))
	var mi := _add_mesh(root, d, "Cesme")
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 3.5, 2.6)
	cs.shape = bs
	cs.position = c + Vector3(0, 1.4, 0.3)
	body.add_child(cs)
	mi.add_child(body)
	Registry.register("BLT-SQ-01-CESME", "fountain", mi)
	# banklar
	var b := _kit()
	for i in 3:
		var bp := Vector3(6.0 + i * 3.0, 0, 41.5)
		bp.y = terrain.height(bp.x, bp.z)
		bench(b, bp, 0.0, rng)
	_add_mesh(root, b, "PlazaBenches", false, 70.0)


func bench(k: MeshKit, p: Vector3, yaw: float, _rng: RandomNumberGenerator) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var xf := func(v: Vector3) -> Vector3: return p + bs * v
	k.color = Color(0.06, 0.06, 0.06, 0.4)
	for sx: float in [-0.75, 0.75]:
		k.box("metal", Transform3D(bs, xf.call(Vector3(sx, 0.22, 0))), Vector3(0.06, 0.44, 0.5))
		k.box("metal", Transform3D(bs, xf.call(Vector3(sx, 0.62, -0.2))), Vector3(0.05, 0.42, 0.05))
	k.color = Color(0.55, 0.38, 0.24, 0.4)
	for i in 4:
		k.box("wood", Transform3D(bs, xf.call(Vector3(0, 0.45, -0.2 + i * 0.13))), Vector3(1.8, 0.04, 0.1))
	for i in 3:
		k.box("wood", Transform3D(bs * Basis(Vector3.RIGHT, -0.2), xf.call(Vector3(0, 0.6 + i * 0.13, -0.26))), Vector3(1.8, 0.1, 0.035))


func _build_coast_road(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	_ground_grid(k, "asphalt", -130, 130, 46.0, 53.0, 10.0, 0.0, 0.0)
	# kuzey kaldırımı (meydan önü hariç değil: alçak kaldırım)
	k.color = Color(0.82, 0.8, 0.76, 0.5)
	_ground_grid(k, "concrete", -130, 130, 44.0, 45.84, 10.0, 0.15, 0.0)
	for zz: float in [45.84, 53.0]:
		var face_z: float = zz
		var tl := k.tile_of("curb")
		if zz < 50.0:
			k.quad("curb", Vector3(-130, -0.01, face_z + 0.16), Vector3(130, -0.01, face_z + 0.16), Vector3(130, 0.15, face_z + 0.16), Vector3(-130, 0.15, face_z + 0.16),
				[Vector2(-130, 0) / tl, Vector2(130, 0) / tl, Vector2(130, -0.16) / tl, Vector2(-130, -0.16) / tl])
			k.quad("curb", Vector3(-130, 0.15, face_z + 0.16), Vector3(130, 0.15, face_z + 0.16), Vector3(130, 0.15, face_z), Vector3(-130, 0.15, face_z),
				[Vector2(-130, 0) / tl, Vector2(130, 0) / tl, Vector2(130, -0.16) / tl, Vector2(-130, -0.16) / tl])
		else:
			k.quad("curb", Vector3(130, -0.01, face_z), Vector3(-130, -0.01, face_z), Vector3(-130, 0.15, face_z), Vector3(130, 0.15, face_z),
				[Vector2(130, 0) / tl, Vector2(-130, 0) / tl, Vector2(-130, -0.16) / tl, Vector2(130, -0.16) / tl])
	# yol çizgileri (kesik orta şerit)
	k.color = Color(0.92, 0.92, 0.88, 0.5)
	var x := -128.0
	while x < 128.0:
		k.quad("plastic", Vector3(x, 0.006, 49.6), Vector3(x + 3.0, 0.006, 49.6), Vector3(x + 3.0, 0.006, 49.45), Vector3(x, 0.006, 49.45),
			[Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		x += 7.0
	# yaya geçidi (meydan önü)
	for i in 8:
		var zx := -3.2 + i * 0.9
		k.quad("plastic", Vector3(zx, 0.006, 52.8), Vector3(zx + 0.5, 0.006, 52.8), Vector3(zx + 0.5, 0.006, 46.2), Vector3(zx, 0.006, 46.2),
			[Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_add_mesh(root, k, "CoastRoad", true, 0.0, false)
	Registry.register("BLT-ST-02", "street", null, {"name": "Abdülezel Paşa Caddesi (sahil yolu)"})
	# trafik levhası ve yangın musluğu
	var d := _kit()
	d.color = Color(0.5, 0.5, 0.5, 0.5)
	var sp := Vector3(4.6, 0.15, 45.3)
	d.cylinder("zinc", sp, sp + Vector3(0, 2.6, 0), 0.035, 6)
	d.color = Color(0.85, 0.85, 0.85, 0.5)
	d.cylinder("sign", sp + Vector3(0, 2.3, 0.04), sp + Vector3(0, 2.3, 0.06), 0.32, 16, null, true)
	d.color = Color(0.75, 0.08, 0.08, 0.5)
	d.cylinder("sign", sp + Vector3(0, 2.3, 0.061), sp + Vector3(0, 2.3, 0.07), 0.3, 16, null, true)
	d.color = Color(0.95, 0.95, 0.95, 0.5)
	d.box("sign", Transform3D(Basis(), sp + Vector3(0, 2.3, 0.075)), Vector3(0.36, 0.08, 0.01))
	var hp := Vector3(-5.2, 0.15, 45.2)
	d.color = Color(0.72, 0.1, 0.08, 0.5)
	d.cylinder("metal", hp, hp + Vector3(0, 0.65, 0), 0.09, 10, null, true)
	d.sphere("metal", hp + Vector3(0, 0.66, 0), Vector3(0.1, 0.08, 0.1), 8, 3)
	d.cylinder("metal", hp + Vector3(0, 0.45, 0), hp + Vector3(0.16, 0.45, 0), 0.04, 6, null, true)
	d.cylinder("metal", hp + Vector3(0, 0.45, 0), hp + Vector3(-0.16, 0.45, 0), 0.04, 6, null, true)
	# çöp konteyneri
	var cp := Vector3(-9.5, 0.15, 45.0)
	d.color = Color(0.25, 0.32, 0.28, 0.5)
	d.aabox("plastic", cp + Vector3(-0.7, 0.2, -0.5), cp + Vector3(0.7, 1.25, 0.5))
	d.color = Color(0.2, 0.26, 0.22, 0.5)
	d.aabox("plastic", cp + Vector3(-0.72, 1.25, -0.55), cp + Vector3(0.72, 1.33, 0.52))
	d.color = Color(0.05, 0.05, 0.05, 0.5)
	for wx: float in [-0.55, 0.55]:
		for wz: float in [-0.38, 0.38]:
			d.cylinder("rubber", cp + Vector3(wx - 0.04, 0.09, wz), cp + Vector3(wx + 0.04, 0.09, wz), 0.09, 8, null, true)
	_add_mesh(root, d, "CoastProps", false, 80.0)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.5, 1.4, 1.1)
	cs.shape = bs
	cs.position = cp + Vector3(0, 0.75, 0)
	body.add_child(cs)
	root.add_child(body)


func _build_promenade(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	_ground_grid(k, "paving", -130, 130, 53.0, 65.6, 10.0, 0.0, terrain.PROMENADE_Y)
	# çim şeridi ve ağaç dipleri
	_add_mesh(root, k, "Promenade", true, 0.0, false)
	# rıhtım taşı ve rıhtım duvarı
	var q := _kit()
	q.color = Color(0.85, 0.83, 0.78, 0.5)
	q.aabox("stone", Vector3(-130, -3.0, 65.6), Vector3(130, terrain.PROMENADE_Y + 0.12, 66.2), null, ["back", "bottom", "left", "right"])
	_add_mesh(root, q, "QuayWall", false, 0.0, false)
	# korkuluk
	var r := _kit()
	r.color = Color(0.12, 0.16, 0.18, 0.5)
	var x := -128.0
	var y0 := terrain.PROMENADE_Y + 0.12
	while x <= 128.0:
		if x > 29.0 and x < 47.0:
			x += 2.0
			continue
		r.cylinder("metal", Vector3(x, y0, 65.85), Vector3(x, y0 + 1.05, 65.85), 0.035, 6, null, true)
		x += 2.0
	for seg: Array in [[-128.0, 29.0], [47.0, 128.0]]:
		for hy: float in [0.35, 0.7, 1.02]:
			r.cylinder("metal", Vector3(seg[0], y0 + hy, 65.85), Vector3(seg[1], y0 + hy, 65.85), 0.022 if hy < 1.0 else 0.03, 6)
	_add_mesh(root, r, "Railing", false, 120.0)
	var body := StaticBody3D.new()
	for seg: Array in [[-130.0, 29.0], [47.0, 130.0]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(seg[1] - seg[0], 3.0, 0.3)
		cs.shape = bs
		cs.position = Vector3((seg[0] + seg[1]) * 0.5, 1.5, 65.9)
		body.add_child(cs)
	root.add_child(body)
	# banklar ve lamba direkleri
	var b := _kit()
	var lx := -60.0
	var li := 0
	while lx <= 60.0:
		bench(b, Vector3(lx + 4.0, terrain.PROMENADE_Y, 64.6), PI, rng)
		_post_lamp(root, b, Vector3(lx, terrain.PROMENADE_Y, 64.9), li)
		lx += 12.0
		li += 1
	_add_mesh(root, b, "PromenadeFurniture", false, 90.0)
	# çınar/akasya yerine şimdilik ağaç dipleri; ağaçlar sonraki aşamada (yaprak kartları)


func _post_lamp(root: Node3D, k: MeshKit, p: Vector3, idx: int) -> void:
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
	Registry.register("BLT-PR-LAMP-%02d" % idx, "street_lamp", light)


func _build_water(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Halic"
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 1800)
	pm.subdivide_width = 60
	pm.subdivide_depth = 30
	mi.mesh = pm
	mi.material_override = lib.get_material("water")
	mi.position = Vector3(0, terrain.WATER_Y, 66.0 + 900.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	Registry.register("BLT-WATER-HALIC", "water", mi)


func _build_pier(root: Node3D, rng: RandomNumberGenerator) -> void:
	var k := _kit()
	var y := terrain.PROMENADE_Y
	k.color = Color(0.5, 0.42, 0.34, 0.5)
	k.aabox("wood", Vector3(30, y - 0.25, 65.6), Vector3(46, y, 92), null, ["bottom"])
	k.color = Color(0.3, 0.3, 0.3, 0.5)
	var pz := 68.0
	while pz < 92.0:
		for px: float in [30.4, 38.0, 45.6]:
			k.cylinder("metal", Vector3(px, terrain.WATER_Y - 2.0, pz), Vector3(px, y - 0.25, pz), 0.2, 8)
		pz += 4.0
	# iskele binası
	var bx0 := 32.0
	var bx1 := 44.0
	var bz0 := 74.0
	var bz1 := 88.0
	var bh := 4.2
	k.color = Color(0.92, 0.9, 0.84, 0.4)
	var holes_front := [Rect2(5.0, 0.0, 2.0, 2.8), Rect2(1.0, 1.0, 2.5, 1.7), Rect2(8.5, 1.0, 2.5, 1.7)]
	k.wall("wood_paint", Vector3(bx1, y, bz0), Vector3.LEFT, Vector3.UP, bx1 - bx0, bh, holes_front, "wood_paint", 0.15)
	k.wall("wood_paint", Vector3(bx0, y, bz1), Vector3.RIGHT, Vector3.UP, bx1 - bx0, bh, [Rect2(5.0, 0.0, 2.0, 2.8)], "wood_paint", 0.15)
	k.wall("wood_paint", Vector3(bx0, y, bz0), Vector3.BACK, Vector3.UP, bz1 - bz0, bh, [Rect2(3, 1.0, 2.5, 1.7), Rect2(8.5, 1.0, 2.5, 1.7)], "wood_paint", 0.15)
	k.wall("wood_paint", Vector3(bx1, y, bz1), Vector3.FORWARD, Vector3.UP, bz1 - bz0, bh, [Rect2(3, 1.0, 2.5, 1.7), Rect2(8.5, 1.0, 2.5, 1.7)], "wood_paint", 0.15)
	k.color = Color(0.55, 0.3, 0.22, 0.4)
	var ry := y + bh
	k.quad("roof", Vector3(bx0 - 0.8, ry, bz0 - 0.8), Vector3(bx1 + 0.8, ry, bz0 - 0.8), Vector3(38.5, ry + 2.2, 81), Vector3(37.5, ry + 2.2, 81),
		[Vector2(0, 4), Vector2(8, 4), Vector2(4.5, 0), Vector2(3.5, 0)])
	k.quad("roof", Vector3(bx1 + 0.8, ry, bz1 + 0.8), Vector3(bx0 - 0.8, ry, bz1 + 0.8), Vector3(37.5, ry + 2.2, 81), Vector3(38.5, ry + 2.2, 81),
		[Vector2(0, 4), Vector2(8, 4), Vector2(4.5, 0), Vector2(3.5, 0)])
	k.tri("roof", Vector3(bx0 - 0.8, ry, bz1 + 0.8), Vector3(bx0 - 0.8, ry, bz0 - 0.8), Vector3(37.5, ry + 2.2, 81), Vector2(0, 0), Vector2(8, 0), Vector2(4, 3))
	k.tri("roof", Vector3(bx1 + 0.8, ry, bz0 - 0.8), Vector3(bx1 + 0.8, ry, bz1 + 0.8), Vector3(38.5, ry + 2.2, 81), Vector2(0, 0), Vector2(8, 0), Vector2(4, 3))
	# cam (iskele bekleme salonu)
	var g := _kit()
	for hr in holes_front:
		var rr: Rect2 = hr
		if rr.position.y < 0.5:
			continue
		var xa := bx1 - rr.end.x
		var xb := bx1 - rr.position.x
		var col := Color(rng.randf(), 1.0, 1.0, 0.0)
		var uv2 := rr.size
		g.quad("glass", Vector3(xb, y + rr.position.y, bz0 + 0.12), Vector3(xa, y + rr.position.y, bz0 + 0.12),
			Vector3(xa, y + rr.end.y, bz0 + 0.12), Vector3(xb, y + rr.end.y, bz0 + 0.12),
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [uv2, uv2, uv2, uv2], col)
	# tabela
	k.color = Color(0.1, 0.2, 0.42, 0.4)
	k.aabox("sign", Vector3(34.5, y + 3.0, bz0 - 0.15), Vector3(41.5, y + 3.8, bz0))
	var mi := _add_mesh(root, k, "Iskele", true)
	_add_mesh(root, g, "IskeleGlass", false, 0.0, false)
	var lbl := Label3D.new()
	lbl.text = "BALAT İSKELESİ"
	lbl.font_size = 96
	lbl.pixel_size = 0.006
	lbl.outline_size = 8
	lbl.modulate = Color(1, 1, 1)
	lbl.position = Vector3(38.0, y + 3.4, bz0 - 0.17)
	lbl.rotation.y = PI
	lbl.shaded = false
	root.add_child(lbl)
	Registry.register("BLT-PIER-01", "pier", mi, {"name": "Balat İskelesi"})


func _boat_mesh(k: MeshKit, len: float, beam: float, hull_col: Color, stripe: Color, rng: RandomNumberGenerator) -> void:
	# basit loft gövde: kesitler boyunca
	var n := 10
	var prev := []
	for i in n + 1:
		var t := float(i) / n
		var z := (t - 0.5) * len
		var w := beam * 0.5 * sin(PI * clampf(t * 1.05, 0.0, 1.0)) ** 0.6
		if t > 0.85:
			w *= (1.0 - (t - 0.85) / 0.15 * 0.9)
		var sheer := 0.65 + 0.25 * pow(absf(t - 0.5) * 2.0, 2.0)
		var keel := -0.35 + 0.1 * pow(absf(t - 0.5) * 2.0, 2.0)
		var sec := [Vector3(-w, sheer, z), Vector3(-w * 0.85, 0.1, z), Vector3(0, keel, z), Vector3(w * 0.85, 0.1, z), Vector3(w, sheer, z)]
		if not prev.is_empty():
			for j in 4:
				var a: Vector3 = prev[j]
				var b: Vector3 = prev[j + 1]
				var c: Vector3 = sec[j + 1]
				var d: Vector3 = sec[j]
				var col := hull_col if (j == 0 or j == 3) else hull_col * 0.6
				col.a = 0.5
				k.quad("wood_paint", b, a, d, c, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [], col)
				k.quad("wood_paint", a, b, c, d, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [], Color(0.55, 0.45, 0.35, 0.5))
			# şerit
			k.color = stripe
			k.quad("plastic", prev[4] + Vector3(0.01, -0.12, 0), sec[4] + Vector3(0.01, -0.12, 0), sec[4] + Vector3(0.01, -0.02, 0), prev[4] + Vector3(0.01, -0.02, 0), [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			k.quad("plastic", sec[0] + Vector3(-0.01, -0.12, 0), prev[0] + Vector3(-0.01, -0.12, 0), prev[0] + Vector3(-0.01, -0.02, 0), sec[0] + Vector3(-0.01, -0.02, 0), [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		prev = sec
	# küçük kabin
	if rng.randf() < 0.6:
		k.color = Color(0.92, 0.92, 0.9, 0.5)
		k.aabox("wood_paint", Vector3(-beam * 0.3, 0.3, -0.2), Vector3(beam * 0.3, 1.3, 0.9))
		k.color = Color(0.1, 0.12, 0.14, 0.5)
		k.aabox("glass_car", Vector3(-beam * 0.25, 0.9, 0.89), Vector3(beam * 0.25, 1.2, 0.92))


func _build_boats(root: Node3D, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.9, 0.9, 0.88), Color(0.2, 0.35, 0.6), Color(0.85, 0.8, 0.65), Color(0.6, 0.15, 0.12)]
	for i in 5:
		var k := _kit()
		var hull: Color = cols[rng.randi() % cols.size()]
		var stripe: Color = [Color(0.75, 0.12, 0.1, 0.5), Color(0.1, 0.3, 0.6, 0.5), Color(0.9, 0.7, 0.1, 0.5)][rng.randi() % 3]
		_boat_mesh(k, rng.randf_range(5.0, 7.5), rng.randf_range(1.8, 2.3), hull, stripe, rng)
		var n := Node3D.new()
		n.name = "Boat_%d" % i
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(lib)
		n.add_child(mi)
		n.position = Vector3(-40.0 + i * 11.0 + rng.randf_range(-2, 2), terrain.WATER_Y + 0.05, 69.5 + rng.randf_range(0, 2))
		n.rotation.y = PI * 0.5 + rng.randf_range(-0.15, 0.15)
		n.set_meta("bob", {"phase": rng.randf() * TAU, "base_y": n.position.y, "amp": 0.06})
		root.add_child(n)
		animated.append(n)
		Registry.register("BLT-BOAT-%02d" % i, "boat", n)


func _build_far_shore(root: Node3D, rng: RandomNumberGenerator) -> void:
	# karşı kıyı tepeleri
	var k := _kit()
	var z0 := 620.0
	var nx := 60
	var nz := 6
	var hfun := func(x: float, z: float) -> float:
		var t := (z - z0) / 500.0
		return terrain.WATER_Y + 2.0 + t * 140.0 * (0.6 + 0.4 * sin(x * 0.004 + 1.3)) + 18.0 * sin(x * 0.011) * t
	for iz in nz:
		for ix in nx:
			var xa := lerpf(-2200, 2200, float(ix) / nx)
			var xb := lerpf(-2200, 2200, float(ix + 1) / nx)
			var za := lerpf(z0, z0 + 500, float(iz) / nz)
			var zb := lerpf(z0, z0 + 500, float(iz + 1) / nz)
			k.quad("soil", Vector3(xa, hfun.call(xa, za), za), Vector3(xb, hfun.call(xb, za), za),
				Vector3(xb, hfun.call(xb, zb), zb), Vector3(xa, hfun.call(xa, zb), zb),
				[Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var hills := _add_mesh(root, k, "FarHills", false, 0.0, false)
	hills.extra_cull_margin = 100.0
	# binalar: MultiMesh kutular (uzakta sis içinde mahalle dokusu)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	mm.mesh = bm
	var count := 1400
	mm.instance_count = count
	var lights: Array[Transform3D] = []
	var light_cols: Array[Color] = []
	for i in count:
		var x := rng.randf_range(-1900, 1900)
		var z := rng.randf_range(z0 + 15, z0 + 380)
		var y: float = hfun.call(x, z)
		var w := rng.randf_range(8, 22)
		var h := rng.randf_range(8, 24)
		var d := rng.randf_range(8, 16)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3(w, h, d)), Vector3(x, y + h * 0.5 - 2.0, z))
		mm.set_instance_transform(i, xf)
		var c: Color = [Color(0.86, 0.82, 0.74), Color(0.8, 0.72, 0.62), Color(0.9, 0.88, 0.84), Color(0.72, 0.55, 0.45), Color(0.66, 0.66, 0.66)][rng.randi() % 5]
		mm.set_instance_color(i, c * rng.randf_range(0.8, 1.05))
		# gece pencere ışıkları (karşı kıyıdan bakan yüzde)
		for j in rng.randi_range(1, 4):
			var lp := Vector3(x + rng.randf_range(-w, w) * 0.4, y - 2.0 + rng.randf_range(2.0, h - 1.0), z - d * 0.5 - 0.5)
			var ls := rng.randf_range(1.6, 3.0)
			lights.append(Transform3D(Basis().scaled(Vector3(ls, ls, ls)), lp))
			light_cols.append(Color(1.0, 0.78, 0.5) * rng.randf_range(0.6, 1.0) if rng.randf() < 0.8 else Color(0.85, 0.9, 1.0) * 0.8)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "FarCity"
	mmi.multimesh = mm
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.9
	mmi.material_override = fm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 100.0
	root.add_child(mmi)
	var lm := MultiMesh.new()
	lm.transform_format = MultiMesh.TRANSFORM_3D
	lm.use_colors = true
	var lq := QuadMesh.new()
	lq.size = Vector2(1, 1)
	lm.mesh = lq
	lm.instance_count = lights.size()
	for i in lights.size():
		lm.set_instance_transform(i, lights[i])
		lm.set_instance_color(i, light_cols[i])
	var lmi := MultiMeshInstance3D.new()
	lmi.name = "FarCityLights"
	lmi.multimesh = lm
	var lmat := ShaderMaterial.new()
	lmat.shader = load("res://shaders/far_lights.gdshader")
	lmi.material_override = lmat
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lmi.extra_cull_margin = 200.0
	root.add_child(lmi)
	# camiler (silüet): kubbe + yarım kubbeler + minareler
	var mq := _kit()
	var mosques := [Vector2(-420, 760), Vector2(260, 820), Vector2(900, 700), Vector2(-1100, 820)]
	for m in mosques:
		var y: float = hfun.call(m.x, m.y) + 4.0
		var c := Vector3(m.x, y, m.y)
		var s := rng.randf_range(0.8, 1.3)
		mq.color = Color(0.82, 0.8, 0.76, 0.5)
		mq.aabox("stone", c + Vector3(-22, 0, -22) * s, c + Vector3(22, 18, 22) * s)
		mq.color = Color(0.55, 0.6, 0.62, 0.5)
		mq.sphere("zinc", c + Vector3(0, 18, 0) * s, Vector3(16, 16, 16) * s, 14, 7)
		for dx: float in [-1.0, 1.0]:
			mq.sphere("zinc", c + Vector3(dx * 16, 16, 0) * s, Vector3(8, 8, 8) * s, 10, 5)
		mq.color = Color(0.85, 0.83, 0.8, 0.5)
		for corner: Vector2 in [Vector2(-26, -26), Vector2(26, -26), Vector2(-26, 26), Vector2(26, 26)]:
			var mp := c + Vector3(corner.x, 0, corner.y) * s
			mq.cylinder("stone", mp, mp + Vector3(0, 52, 0) * s, 2.0 * s, 8)
			mq.cylinder("stone", mp + Vector3(0, 40, 0) * s, mp + Vector3(0, 41.5, 0) * s, 3.0 * s, 8, null, true)
			mq.color = Color(0.5, 0.55, 0.58, 0.5)
			mq.cylinder("zinc", mp + Vector3(0, 52, 0) * s, mp + Vector3(0, 62, 0) * s, 2.2 * s, 8, null, false, 0.05)
			mq.color = Color(0.85, 0.83, 0.8, 0.5)
	# köprü silüeti (doğuda, Haliç üzerinde)
	mq.color = Color(0.7, 0.72, 0.74, 0.5)
	var bx := 1250.0
	mq.aabox("zinc", Vector3(bx - 8, terrain.WATER_Y + 12, 0), Vector3(bx + 8, terrain.WATER_Y + 14, 660))
	for tz: float in [220.0, 440.0]:
		mq.aabox("zinc", Vector3(bx - 2, terrain.WATER_Y, tz - 2), Vector3(bx + 2, terrain.WATER_Y + 70, tz + 2))
		for k2 in 8:
			var off := 18.0 + k2 * 12.0
			mq.cylinder("zinc", Vector3(bx, terrain.WATER_Y + 66 - k2 * 3, tz), Vector3(bx, terrain.WATER_Y + 14, tz - off), 0.3, 3)
			mq.cylinder("zinc", Vector3(bx, terrain.WATER_Y + 66 - k2 * 3, tz), Vector3(bx, terrain.WATER_Y + 14, tz + off), 0.3, 3)
	var mqm := _add_mesh(root, mq, "FarLandmarks", false, 0.0, false)
	mqm.extra_cull_margin = 100.0


func _build_ferry(root: Node3D) -> void:
	var k := _kit()
	var L := 48.0
	var B := 10.0
	k.color = Color(0.12, 0.12, 0.14, 0.5)
	k.aabox("car_paint", Vector3(-L * 0.5, -1.5, -B * 0.5), Vector3(L * 0.5, 1.2, B * 0.5))
	k.color = Color(0.92, 0.92, 0.9, 0.5)
	k.aabox("car_paint", Vector3(-L * 0.45, 1.2, -B * 0.48), Vector3(L * 0.45, 4.0, B * 0.48))
	k.aabox("car_paint", Vector3(-L * 0.3, 4.0, -B * 0.42), Vector3(L * 0.3, 6.4, B * 0.42))
	k.color = Color(0.1, 0.12, 0.15, 0.5)
	k.aabox("glass_car", Vector3(-L * 0.44, 2.2, -B * 0.485), Vector3(L * 0.44, 3.3, B * 0.485))
	k.aabox("glass_car", Vector3(-L * 0.29, 4.8, -B * 0.425), Vector3(L * 0.29, 5.8, B * 0.425))
	k.color = Color(0.9, 0.9, 0.88, 0.5)
	k.cylinder("car_paint", Vector3(0, 6.4, 0), Vector3(0, 10.0, 0), 1.3, 10, null, true)
	k.color = Color(0.1, 0.1, 0.1, 0.5)
	k.cylinder("car_paint", Vector3(0, 9.0, 0), Vector3(0, 10.05, 0), 1.33, 10, null, true)
	var n := Node3D.new()
	n.name = "Vapur"
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n.position = Vector3(-600, terrain.WATER_Y + 0.2, 330)
	n.set_meta("ferry", {"speed": 6.0, "x_min": -1400.0, "x_max": 1400.0})
	root.add_child(n)
	animated.append(n)
	Registry.register("BLT-FERRY-01", "ferry", n)


func _build_gulls(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var k := _kit()
		k.color = Color(0.92, 0.92, 0.9, 0.5)
		# gövde ve kanatlar
		k.sphere("plastic", Vector3.ZERO, Vector3(0.09, 0.08, 0.28), 6, 3)
		k.color = Color(0.85, 0.86, 0.86, 0.5)
		var lw := [Vector3(0, 0, -0.08), Vector3(0, 0, 0.1), Vector3(-0.55, 0.06, 0.02), Vector3(-0.55, 0.06, -0.1)]
		var rw := [Vector3(0, 0, 0.1), Vector3(0, 0, -0.08), Vector3(0.55, 0.06, -0.1), Vector3(0.55, 0.06, 0.02)]
		var lnode := MeshInstance3D.new()
		var rnode := MeshInstance3D.new()
		var lk := _kit()
		lk.color = k.color
		lk.quad("leaves", lw[0], lw[1], lw[2], lw[3], [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		var rk := _kit()
		rk.color = k.color
		rk.quad("leaves", rw[0], rw[1], rw[2], rw[3], [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		lnode.mesh = lk.commit(lib)
		rnode.mesh = rk.commit(lib)
		var n := Node3D.new()
		n.name = "Gull_%d" % i
		var body := MeshInstance3D.new()
		body.mesh = k.commit(lib)
		n.add_child(body)
		n.add_child(lnode)
		n.add_child(rnode)
		var center := Vector3(rng.randf_range(-60, 60), rng.randf_range(9, 22), rng.randf_range(62, 110))
		n.set_meta("gull", {"center": center, "radius": rng.randf_range(8, 22), "speed": rng.randf_range(0.25, 0.45) * (1 if rng.randf() < 0.5 else -1), "phase": rng.randf() * TAU, "lw": lnode, "rw": rnode})
		n.position = center
		for c: MeshInstance3D in [body, lnode, rnode]:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)
		animated.append(n)
