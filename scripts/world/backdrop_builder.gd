class_name BackdropBuilder
extends RefCounted
## Mahallenin arkasındaki yamaç: arazi zemini, sade arka plan evleri (pencereli,
## kiremit çatılı), ağaçlar ve tepedeki kırmızı tuğla okul silüeti.
## Oyuncu bu bölgeye giremez; amaç ufku doldurmak ve harita kenarını gizlemek.

var lib: MaterialLibrary
var terrain: Terrain

const PALETTE := [
	Color(0.83, 0.66, 0.32), Color(0.62, 0.74, 0.82), Color(0.55, 0.2, 0.2), Color(0.72, 0.36, 0.26),
	Color(0.32, 0.62, 0.6), Color(0.9, 0.85, 0.72), Color(0.7, 0.78, 0.62), Color(0.88, 0.7, 0.7),
	Color(0.8, 0.78, 0.74), Color(0.66, 0.6, 0.52),
]
const CHUNK := 120.0


func _init(l: MaterialLibrary, t: Terrain) -> void:
	lib = l
	terrain = t


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


func _excluded(x: float, z: float, r: float) -> bool:
	# yokuş, yanındaki parseller ve meydan sıraları
	if x > -31.0 - r and x < 31.0 + r and z > -86.0 - r and z < 46.0:
		return true
	# park
	if x > 70.0 - r and x < 124.0 + r and z > 16.0 - r and z < 46.0:
		return true
	# sahil sıraları
	if x > -75.0 - r and x < 75.0 + r and z > 31.0 - r and z < 46.0:
		return true
	return z > 44.0 - r


func build(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Backdrop"
	parent.add_child(root)
	_ground(root)
	var chunks := {}
	var trees := _kit()
	# kıyı yolu boyunca, oynanabilir alanın dışındaki sıralar (Haliç'e bakar)
	for side: float in [-1.0, 1.0]:
		var x := 76.0 if side < 0.0 else 122.0
		while x < 200.0:
			var w := rng.randf_range(6.0, 9.0)
			var cx := side * (x + w * 0.5)
			_house(_chunk_kit(chunks, cx, 39.0), rng, Vector3(cx, 0, 43.6), w, rng.randf_range(9, 11), rng.randi_range(3, 5), 0.0)
			x += w
	# yamaçtaki evler: güneye (denize) bakan sıralar
	var z := 30.0
	while z > -250.0:
		var row_d := rng.randf_range(10.0, 13.0)
		var x := -205.0 + rng.randf_range(0.0, 6.0)
		while x < 205.0:
			var w := rng.randf_range(6.0, 10.5)
			var cx := x + w * 0.5
			var r := maxf(w, row_d) * 0.6
			if not _excluded(cx, z - row_d * 0.5, r):
				if rng.randf() < 0.13:
					_tree(trees, rng, Vector3(cx + rng.randf_range(-2, 2), 0, z - row_d * 0.5 + rng.randf_range(-2, 2)))
				else:
					var d := row_d - rng.randf_range(0.5, 2.0)
					var floors := rng.randi_range(2, 5)
					_house(_chunk_kit(chunks, cx, z), rng, Vector3(cx, 0, z - rng.randf_range(0.0, 1.2)), w, d, floors, rng.randf_range(-0.05, 0.05))
			x += w + (rng.randf_range(2.0, 5.0) if rng.randf() < 0.12 else 0.0)
		z -= row_d + rng.randf_range(2.5, 5.0)   # sıralar arası dar sokak
	# tepede kırmızı tuğla okul silüeti (yamaç ufkunda belirgin bir nirengi)
	var lk := _kit()
	_landmark(lk, Vector3(-55, 0, -230))
	_commit(root, lk, "Landmark")
	for key in chunks:
		_commit(root, chunks[key], "BackdropHouses_" + str(key))
	_commit(root, trees, "BackdropTrees")


func _chunk_kit(chunks: Dictionary, x: float, z: float) -> MeshKit:
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if not chunks.has(key):
		chunks[key] = _kit()
	return chunks[key]


func _commit(root: Node3D, k: MeshKit, name: String) -> void:
	if not k.has_geometry():
		return
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = k.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _ground(root: Node3D) -> void:
	var k := _kit()
	k.color = Color(0.62, 0.6, 0.45, 0.5)
	var step := 8.0
	var x0 := -216.0
	var z0 := -272.0
	var nx := int(432.0 / step)
	var nz := int((44.0 - z0) / step)
	for iz in nz:
		for ix in nx:
			var xa := x0 + ix * step
			var xb := xa + step
			var za := z0 + iz * step
			var zb := minf(za + step, 44.0)
			# yokuş koridorunun altı zaten kaplı, yine de biraz aşağıda kalsın
			var pa := Vector3(xa, terrain.height(xa, zb) - 0.12, zb)
			var pb := Vector3(xb, terrain.height(xb, zb) - 0.12, zb)
			var pc := Vector3(xb, terrain.height(xb, za) - 0.12, za)
			var pd := Vector3(xa, terrain.height(xa, za) - 0.12, za)
			k.planar_quad("grass", pa, pb, pc, pd)
	var mi := MeshInstance3D.new()
	mi.name = "HillGround"
	mi.mesh = k.commit(lib)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Sade ev: front = güney yüzü (z+), merkez x = c.x, ön cephe z = c.z
func _house(k: MeshKit, rng: RandomNumberGenerator, c: Vector3, w: float, d: float, floors: int, yaw: float) -> void:
	var xa := c.x - w * 0.5
	var xb := c.x + w * 0.5
	var zf := c.z
	var zb := c.z - d
	var hmin := minf(minf(terrain.height(xa, zf), terrain.height(xb, zf)), minf(terrain.height(xa, zb), terrain.height(xb, zb)))
	var hmax := maxf(maxf(terrain.height(xa, zf), terrain.height(xb, zf)), maxf(terrain.height(xa, zb), terrain.height(xb, zb)))
	var base := hmin - 0.4
	var fh := rng.randf_range(2.9, 3.2)
	var top := hmax + 0.4 + floors * fh
	k.base_y = base
	var col: Color = PALETTE[rng.randi() % PALETTE.size()]
	col = col * rng.randf_range(0.85, 1.05)
	col.a = rng.randf()
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 0, c.z - d * 0.5))
	k.box("plaster_side", Transform3D(xf.basis, xf.origin + Vector3(0, (base + top) * 0.5, 0)), Vector3(w, top - base, d), col, ["bottom"])
	# pencereler (dört yüz)
	var gy := hmax + 0.4
	var ncol := maxi(1, int(w / 2.3))
	var nside := maxi(1, int(d / 2.6))
	var lit_tone := Color(1.0, 0.8, 0.52)
	for f in floors:
		var y0 := gy + f * fh + 0.85
		var y1 := y0 + 1.35
		for i in ncol:
			var u := (i + 0.5) / ncol * w - w * 0.5
			_win(k, xf, Vector3(u, 0, d * 0.5 + 0.03), Vector3.RIGHT, y0, y1, 0.5, rng, lit_tone)
			if rng.randf() < 0.8:
				_win(k, xf, Vector3(-u, 0, -d * 0.5 - 0.03), Vector3.LEFT, y0, y1, 0.5, rng, lit_tone)
		for i in nside:
			var u := (i + 0.5) / nside * d - d * 0.5
			if rng.randf() < 0.55:
				_win(k, xf, Vector3(w * 0.5 + 0.03, 0, -u), Vector3.FORWARD, y0, y1, 0.45, rng, lit_tone)
			if rng.randf() < 0.55:
				_win(k, xf, Vector3(-w * 0.5 - 0.03, 0, u), Vector3.BACK, y0, y1, 0.45, rng, lit_tone)
	# çatı
	if rng.randf() < 0.18:
		# düz çatı, su deposu
		k.box("concrete", Transform3D(xf.basis, xf.origin + Vector3(0, top + 0.2, 0)), Vector3(w + 0.1, 0.4, d + 0.1), Color(0.7, 0.7, 0.68, col.a))
		k.box("metal", Transform3D(xf.basis, xf * Vector3(w * 0.2, 0, 0) - xf.origin + xf.origin + Vector3(0, top + 1.0, 0)), Vector3(1.0, 1.2, 1.0), Color(0.75, 0.75, 0.78, 0.5))
	else:
		var rc := Color(0.62, 0.3, 0.2, col.a) * rng.randf_range(0.75, 1.1)
		rc.a = col.a
		var o := 0.35
		var rh := minf(d, 11.0) * 0.28
		var l0 := xf * Vector3(-w * 0.5 - o, top, d * 0.5 + o)
		var l1 := xf * Vector3(w * 0.5 + o, top, d * 0.5 + o)
		var l2 := xf * Vector3(w * 0.5 + o, top + rh, 0)
		var l3 := xf * Vector3(-w * 0.5 - o, top + rh, 0)
		k.planar_quad("roof", l0, l1, l2, l3, rc)
		var b0 := xf * Vector3(w * 0.5 + o, top, -d * 0.5 - o)
		var b1 := xf * Vector3(-w * 0.5 - o, top, -d * 0.5 - o)
		k.planar_quad("roof", b0, b1, l3, l2, rc)
		# alın üçgenleri
		var gl := xf * Vector3(-w * 0.5, top, -d * 0.5)
		var gr := xf * Vector3(-w * 0.5, top, d * 0.5)
		var gt := xf * Vector3(-w * 0.5, top + rh - 0.05, 0)
		k.tri("plaster_side", gl, gr, gt, Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0), col)
		var gl2 := xf * Vector3(w * 0.5, top, d * 0.5)
		var gr2 := xf * Vector3(w * 0.5, top, -d * 0.5)
		var gt2 := xf * Vector3(w * 0.5, top + rh - 0.05, 0)
		k.tri("plaster_side", gl2, gr2, gt2, Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0), col)
		if rng.randf() < 0.6:
			var cp := xf * Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0, -d * 0.2)
			k.aabox("brick", Vector3(cp.x - 0.3, top, cp.z - 0.3), Vector3(cp.x + 0.3, top + rh + 0.9, cp.z + 0.3), Color(0.6, 0.35, 0.28, 0.5))


func _win(k: MeshKit, xf: Transform3D, p: Vector3, right: Vector3, y0: float, y1: float, hw: float, rng: RandomNumberGenerator, tone: Color) -> void:
	var lit := rng.randf() < 0.38
	var c := tone * rng.randf_range(0.75, 1.1)
	c.a = 1.0 if lit else 0.0
	var a := xf * (p - right * hw)
	var b := xf * (p + right * hw)
	k.quad("farwin", Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z),
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [], c)


func _tree(k: MeshKit, rng: RandomNumberGenerator, p: Vector3) -> void:
	var y := terrain.height(p.x, p.z) - 0.1
	var h := rng.randf_range(5.0, 9.0)
	k.color = Color(0.4, 0.33, 0.26, 0.5)
	k.cylinder("bark", Vector3(p.x, y, p.z), Vector3(p.x, y + h * 0.55, p.z), 0.22, 5)
	var g := Color(0.22, 0.32, 0.14, rng.randf()) * rng.randf_range(0.8, 1.15)
	var r := rng.randf_range(2.2, 3.4)
	k.sphere("leaves", Vector3(p.x, y + h * 0.62, p.z), Vector3(r, r * 0.8, r), 7, 4, g)
	k.sphere("leaves", Vector3(p.x + r * 0.4, y + h * 0.8, p.z - r * 0.2), Vector3(r * 0.75, r * 0.65, r * 0.75), 6, 4, g * 1.08)


func _landmark(k: MeshKit, c: Vector3) -> void:
	var y := terrain.height(c.x, c.z) - 0.5
	var brick := Color(0.62, 0.22, 0.16, 0.5)
	k.base_y = y
	k.aabox("brick", Vector3(c.x - 36, y, c.z - 12), Vector3(c.x + 36, y + 20, c.z + 12), brick)
	k.aabox("brick", Vector3(c.x - 10, y, c.z - 14), Vector3(c.x + 10, y + 30, c.z + 14), brick)
	# kubbe ve köşe kuleleri
	k.cylinder("brick", Vector3(c.x, y + 30, c.z), Vector3(c.x, y + 36, c.z), 7.0, 12, brick, false)
	k.sphere("zinc", Vector3(c.x, y + 36, c.z), Vector3(7, 6, 7), 12, 6, Color(0.35, 0.42, 0.42, 0.5))
	for dx: float in [-36.0, 36.0]:
		k.cylinder("brick", Vector3(c.x + dx, y, c.z + 12), Vector3(c.x + dx, y + 26, c.z + 12), 3.2, 10, brick, true)
		k.cylinder("zinc", Vector3(c.x + dx, y + 26, c.z + 12), Vector3(c.x + dx, y + 31, c.z + 12), 3.4, 10, Color(0.35, 0.42, 0.42, 0.5), false, 0.05)
	# cephe pencere sıraları
	for f in 4:
		for i in 18:
			var x := c.x - 33 + i * 3.9
			if absf(x - c.x) < 11.0 and f < 4:
				continue
			var y0 := y + 2.5 + f * 4.4
			k.quad("farwin", Vector3(x - 0.7, y0, c.z + 12.05), Vector3(x + 0.7, y0, c.z + 12.05), Vector3(x + 0.7, y0 + 2.2, c.z + 12.05), Vector3(x - 0.7, y0 + 2.2, c.z + 12.05),
				[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [], Color(1.0, 0.85, 0.6, 1.0 if (i + f) % 3 == 0 else 0.0))
