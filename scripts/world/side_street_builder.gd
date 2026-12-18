class_name SideStreetBuilder
extends RefCounted
## Ana yokuştan ayrılan dar ara sokaklar. Her biri iki parsel arasındaki boşluktan
## yamaca doğru gider: Arnavut kaldırımı zemin, bahçe duvarları, kapılar, saksılar,
## sokak lambası, kablolar ve çamaşır ipleri. Biri çeşmeyle biten çıkmaz, diğeri
## merdivenle yükselen bir sokak.

const WALL_H := 6.6   # sokağa sırtını veren ev duvarları
const STEP_H := 0.165
const STEP_D := 0.4

## id, ad, taraf (+1 doğu, -1 batı), parsel boşluğunun z aralığı, sokak uzunluğu (cepheden), tür.
## Sokak, ortasındaki noktada ana yokuşa dik doğrultuda gider; geometri yerel eksende kurulur:
## yerel x = cepheden dışarı (sokak boyunca), yerel z = sokak genişliği.
const ALLEYS := [
	{"id": "BLT-ST-03", "name": "Çeşme Sokağı", "side": 1.0, "za": -13.8, "zb": -10.2, "length": 22.0, "kind": "fountain"},
	{"id": "BLT-ST-04", "name": "Merdivenli Sokak", "side": -1.0, "za": -47.0, "zb": -43.4, "length": 21.0, "kind": "stairs", "steps": 12},
]
const INSET := 0.08   # yan duvarlar komşu bina yüzüne binmesin

var lib: MaterialLibrary
var terrain: Terrain
var streets: StreetBuilder
var lamp_nodes: Array[Node3D] = []
var _frames := {}     # id -> {o, u, w, hw, len, stairs, x_step, steps, base_y}


func _init(l: MaterialLibrary, t: Terrain, s: StreetBuilder) -> void:
	lib = l
	terrain = t
	streets = s
	for a: Dictionary in ALLEYS:
		var zm := (float(a["za"]) + float(a["zb"])) * 0.5
		var side: float = a["side"]
		var u := terrain.street_normal(zm) * side
		var w := u.cross(Vector3.UP)
		var o := terrain.street_point(zm) + terrain.street_normal(zm) * side * (StreetBuilder.FACADE - 0.25)
		o.y = 0.0
		var f := {"o": o, "u": u, "w": w, "hw": (float(a["zb"]) - float(a["za"])) * 0.5, "len": float(a["length"]),
			"stairs": String(a["kind"]) == "stairs", "steps": int(a.get("steps", 0)), "x_step": 9.0}
		_frames[a["id"]] = f
		if f["stairs"]:
			f["base_y"] = _floor_y_f(f, 9.0, 0.0)


static func gaps_for(side: float) -> Array:
	var out := []
	for a: Dictionary in ALLEYS:
		if float(a["side"]) == side:
			out.append([float(a["za"]), float(a["zb"])])
	return out


func _world(f: Dictionary, lx: float, lz: float) -> Vector3:
	return (f["o"] as Vector3) + (f["u"] as Vector3) * lx + (f["w"] as Vector3) * lz


func _local(f: Dictionary, x: float, z: float) -> Vector2:
	var d := Vector3(x, 0, z) - (f["o"] as Vector3)
	return Vector2(d.dot(f["u"]), d.dot(f["w"]))


func _floor_y_f(f: Dictionary, lx: float, lz: float) -> float:
	var p := _world(f, lx, lz)
	return terrain.height(p.x, p.z) + StreetBuilder.CURB_H


## Ara sokakta yürünen yükseklik; nokta hiçbir ara sokağın içinde değilse NAN
func height(x: float, z: float) -> float:
	for id in _frames:
		var f: Dictionary = _frames[id]
		var l := _local(f, x, z)
		if l.x < 0.3 or l.x > float(f["len"]) or absf(l.y) > float(f["hw"]):
			continue
		return _ground(f, l.x, l.y)
	return NAN


func _ground(f: Dictionary, lx: float, lz: float) -> float:
	if f["stairs"] and lx >= float(f["x_step"]):
		var i := mini(int((lx - float(f["x_step"])) / STEP_D), int(f["steps"]))
		return float(f["base_y"]) + i * STEP_H
	return _floor_y_f(f, lx, lz)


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
	root.name = "SideStreets"
	parent.add_child(root)
	for a: Dictionary in ALLEYS:
		_alley(root, a, rng)


## Yerel koordinatlarda kurulan sokak: x 0 (cephe) -> L (uç), z -hw..+hw, y dünya yüksekliği
func _alley(root: Node3D, a: Dictionary, rng: RandomNumberGenerator) -> void:
	var f: Dictionary = _frames[a["id"]]
	var node := Node3D.new()
	node.name = String(a["id"]).replace("-", "_")
	var u: Vector3 = f["u"]
	node.transform = Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), f["o"])
	root.add_child(node)
	var hw: float = f["hw"]
	var L: float = f["len"]
	var stairs: bool = f["stairs"]
	var steps: int = f["steps"]
	var x_step: float = f["x_step"]
	var base_y: float = f.get("base_y", 0.0)
	var top_y := base_y + steps * STEP_H
	var land0 := x_step + steps * STEP_D

	# --- zemin: Arnavut kaldırımı, ortada taş su yolu ---
	var fk := _kit()
	fk.color = Color(0.72, 0.7, 0.66, 0.5)
	var tl := fk.tile_of("cobble")
	var flat_end := x_step if stairs else L
	var x := -0.2
	while x < flat_end - 0.01:
		var x2 := minf(x + 2.0, flat_end)
		var pa := Vector3(x, _floor_y_f(f, x, -hw), -hw)
		var pb := Vector3(x2, _floor_y_f(f, x2, -hw), -hw)
		var pc := Vector3(x2, _floor_y_f(f, x2, hw), hw)
		var pd := Vector3(x, _floor_y_f(f, x, hw), hw)
		fk.quad("cobble", pd, pc, pb, pa,
			[Vector2(pd.x, pd.z) / tl, Vector2(pc.x, pc.z) / tl, Vector2(pb.x, pb.z) / tl, Vector2(pa.x, pa.z) / tl])
		x = x2
	_add(node, fk, "Floor", true, 120.0, false)
	var dk := _kit()
	dk.color = Color(0.6, 0.58, 0.55, 0.5)
	x = 0.0
	while x < flat_end - 0.01:
		var x2 := minf(x + 2.0, flat_end)
		var y0 := _floor_y_f(f, x, 0.0) + 0.012
		var y1 := _floor_y_f(f, x2, 0.0) + 0.012
		dk.quad("stone", Vector3(x, y0, 0.18), Vector3(x2, y1, 0.18), Vector3(x2, y1, -0.18), Vector3(x, y0, -0.18),
			[Vector2(x / 1.6, 0), Vector2(x2 / 1.6, 0), Vector2(x2 / 1.6, 0.25), Vector2(x / 1.6, 0.25)])
		x = x2

	# --- merdiven ve üst sahanlık ---
	if stairs:
		var sk := _kit()
		sk.color = Color(0.78, 0.75, 0.7, 0.5)
		for i in steps:
			var top := base_y + (i + 1) * STEP_H
			sk.aabox("stone_step", Vector3(x_step + i * STEP_D, base_y - 0.5, -hw), Vector3(x_step + (i + 1) * STEP_D, top, hw), null, ["bottom"])
		sk.color = Color(0.74, 0.71, 0.66, 0.5)
		sk.aabox("stone_step", Vector3(land0, base_y - 0.5, -hw), Vector3(L + 0.1, top_y, hw), null, ["bottom"])
		# tırabzan: duvara tutturulmuş demir boru
		sk.color = Color(0.07, 0.08, 0.08, 0.5)
		var zr := hw - INSET - 0.12
		var ra := Vector3(x_step - 0.3, base_y + 0.95, zr)
		var rb := Vector3(land0 + 0.3, top_y + 0.95, zr)
		sk.cylinder("metal", ra, rb, 0.028, 6, null, true)
		for fi in 5:
			var pp := ra.lerp(rb, fi / 4.0)
			sk.cylinder("metal", pp, pp + Vector3(0, 0, 0.12), 0.02, 4)
		_add(node, sk, "Stairs", true, 120.0)
		Registry.register(String(a["id"]) + "-STAIRS", "stairs", node, {"steps": steps})

	# --- yan duvarlar (binaların arkasından sokağın ucuna kadar) ---
	var wk := _kit()
	var wall_start := 8.4
	var wall_col := [Color(0.92, 0.78, 0.55), Color(0.82, 0.55, 0.45), Color(0.62, 0.74, 0.68), Color(0.9, 0.86, 0.74), Color(0.72, 0.62, 0.78)]
	for wsign: float in [-1.0, 1.0]:
		var wz := wsign * (hw - INSET)
		var c: Color = wall_col[rng.randi() % wall_col.size()]
		c.a = rng.randf()
		wk.color = c
		var xx := wall_start
		while xx < L - 0.01:
			var x2 := minf(xx + 1.0, L)
			var g0 := _ground(f, xx, wz)
			var g1 := _ground(f, x2 - 0.001, wz)
			var h0 := g0 + WALL_H
			var h1 := g1 + WALL_H
			var q := [Vector3(xx, g0 - 0.6, wz), Vector3(x2, g1 - 0.6, wz), Vector3(x2, h1, wz), Vector3(xx, h0, wz)]
			if wsign > 0.0:
				q = [q[1], q[0], q[3], q[2]]
			wk.quad("plaster", q[0], q[1], q[2], q[3],
				[Vector2(q[0].x, q[0].y) / 2.0, Vector2(q[1].x, q[1].y) / 2.0, Vector2(q[2].x, q[2].y) / 2.0, Vector2(q[3].x, q[3].y) / 2.0])
			# taş duvar başlığı
			var zc0 := minf(wz, wz + wsign * 0.5)
			var zc1 := maxf(wz, wz + wsign * 0.5)
			wk.aabox("stone", Vector3(xx, minf(h0, h1) - 0.04, zc0 - wsign * 0.04), Vector3(x2, maxf(h0, h1) + 0.12, zc1), null, ["bottom"])
			xx = x2
	# pencereler: üst katta sık, zemin katta demir parmaklıklı ve seyrek
	var gk := _kit()
	for wsign: float in [-1.0, 1.0]:
		var wz := wsign * (hw - INSET)
		var wx := wall_start + rng.randf_range(1.2, 2.2)
		while wx < L - 1.0:
			var g := _ground(f, wx, wz)
			_window(gk, wx, g + 3.9, wz, -wsign, 0.85, 1.35, rng, false)
			if rng.randf() < 0.35:
				_window(gk, wx, g + 1.35, wz, -wsign, 0.7, 0.9, rng, true)
			wx += rng.randf_range(2.6, 3.6)
	_add(node, gk, "Windows", false, 70.0)
	# uç duvar
	var end_base := top_y if stairs else _floor_y_f(f, L, 0.0)
	wk.color = Color(0.8, 0.76, 0.68, rng.randf())
	wk.aabox("plaster_side", Vector3(L, end_base - 0.6, -hw - 0.5), Vector3(L + 0.5, end_base + WALL_H + 0.3, hw + 0.5))
	_add(node, wk, "Walls", true, 150.0)

	# --- kapılar, saksılar, lamba ---
	var pk := _kit()
	var door_x := wall_start + rng.randf_range(2.0, 4.0)
	for wsign: float in [-1.0, 1.0]:
		if not stairs or door_x < x_step - 0.8 or door_x > land0 + 0.8:
			_door(pk, Vector3(door_x, _ground(f, door_x, 0.0), wsign * (hw - INSET)), wsign, rng)
		door_x += rng.randf_range(3.5, 6.5)
		if door_x > L - 1.5:
			door_x = L - 1.5
	var pots := rng.randi_range(5, 7)
	for i in pots:
		var px := rng.randf_range(1.0, L - 1.0)
		if stairs and px > x_step - 0.5 and px < land0 + 0.3:
			continue
		var pz := (-hw + INSET + 0.32) if rng.randf() < 0.5 else (hw - INSET - 0.32)
		_pot(pk, Vector3(px, _ground(f, px, 0.0), pz), rng)
	if String(a["kind"]) == "fountain":
		_fountain(node, pk, Vector3(L, end_base, 0.0))
	else:
		# sahanlıkta bank ve saksılar
		var bx := L - 0.6
		pk.color = Color(0.36, 0.22, 0.13, 0.5)
		pk.aabox("wood", Vector3(bx - 0.25, top_y + 0.42, -hw + 0.7), Vector3(bx + 0.25, top_y + 0.48, hw - 0.7))
		pk.aabox("wood", Vector3(bx + 0.14, top_y + 0.5, -hw + 0.7), Vector3(bx + 0.22, top_y + 0.95, hw - 0.7))
		pk.color = Color(0.1, 0.1, 0.1, 0.5)
		for bz: float in [-hw + 0.85, hw - 0.85]:
			pk.aabox("metal", Vector3(bx - 0.22, top_y, bz - 0.03), Vector3(bx + 0.22, top_y + 0.42, bz + 0.03))
		_pot(pk, Vector3(L - 0.45, top_y, -hw + INSET + 0.3), rng)
		_pot(pk, Vector3(L - 0.45, top_y, hw - INSET - 0.3), rng)
	_add(node, pk, "Props", true, 70.0)
	_add(node, dk, "Details", false, 70.0, false)
	_lamp(node, Vector3(L - 2.2, end_base + 3.0, hw - INSET), -1.0, a)
	_lamp(node, Vector3(wall_start + 1.2, _floor_y_f(f, wall_start + 1.2, 0.0) + 3.0, -hw + INSET), 1.0, a)
	_cables(node, f, wall_start, rng)
	# sokak tabelası: köşe binasının yan duvarında mavi emaye levha
	var py0 := _floor_y_f(f, 0.9, hw) + 2.7
	var pz0 := hw - INSET - 0.03
	var plate_bg := _kit()
	plate_bg.color = Color(0.08, 0.22, 0.55, 0.5)
	plate_bg.aabox("metal", Vector3(0.25, py0 - 0.17, pz0), Vector3(1.55, py0 + 0.17, pz0 + 0.025))
	_add(node, plate_bg, "Plate", false, 40.0, false)
	var plate := Label3D.new()
	plate.text = String(a["name"]).to_upper()
	plate.font_size = 44
	plate.pixel_size = 0.0045
	plate.outline_size = 0
	plate.modulate = Color(0.97, 0.97, 0.97)
	plate.position = Vector3(0.9, py0, pz0 - 0.01)
	plate.rotation.y = PI
	plate.visibility_range_end = 40.0
	node.add_child(plate)
	Registry.register(String(a["id"]), "street", node, {"name": a["name"], "kind": a["kind"]})


func _window(k: MeshKit, x: float, y: float, wz: float, inward: float, w: float, h: float, rng: RandomNumberGenerator, bars: bool) -> void:
	var z0 := wz + inward * 0.005
	var x0 := x - w * 0.5
	var x1 := x + w * 0.5
	k.color = Color(1, 1, 1, rng.randf())
	var gz := wz + inward * 0.01
	var q := [Vector3(x0, y, gz), Vector3(x1, y, gz), Vector3(x1, y + h, gz), Vector3(x0, y + h, gz)]
	if inward < 0.0:
		q = [q[1], q[0], q[3], q[2]]
	k.quad("glass", q[0], q[1], q[2], q[3], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var fz0 := minf(z0, z0 + inward * 0.09)
	var fz1 := maxf(z0, z0 + inward * 0.09)
	var fc := Color(0.92, 0.9, 0.84, 0.5) if rng.randf() < 0.6 else Color(0.35, 0.22, 0.14, 0.5)
	k.color = fc
	var t := 0.06
	k.aabox("frame", Vector3(x0 - t, y - t, fz0), Vector3(x0, y + h + t, fz1))
	k.aabox("frame", Vector3(x1, y - t, fz0), Vector3(x1 + t, y + h + t, fz1))
	k.aabox("frame", Vector3(x0, y + h, fz0), Vector3(x1, y + h + t, fz1))
	k.aabox("frame", Vector3(x - 0.025, y, fz0), Vector3(x + 0.025, y + h, fz1))
	k.color = Color(0.8, 0.78, 0.72, 0.5)
	k.aabox("stone", Vector3(x0 - 0.1, y - t - 0.07, minf(z0, z0 + inward * 0.16)), Vector3(x1 + 0.1, y - t, maxf(z0, z0 + inward * 0.16)))
	if bars:
		k.color = Color(0.06, 0.06, 0.06, 0.5)
		var nb := 5
		for i in nb:
			var bx := lerpf(x0 + 0.08, x1 - 0.08, i / float(nb - 1))
			var bz := z0 + inward * 0.12
			k.cylinder("metal", Vector3(bx, y, bz), Vector3(bx, y + h, bz), 0.012, 4)
	elif rng.randf() < 0.75:
		# ahşap panjurlar (açık)
		var sc := Color.from_hsv(rng.randf_range(0.25, 0.6), rng.randf_range(0.25, 0.5), rng.randf_range(0.25, 0.45), 0.5)
		k.color = sc
		var sz0 := minf(z0, z0 + inward * 0.04)
		var sz1 := maxf(z0, z0 + inward * 0.04)
		k.aabox("wood_paint", Vector3(x0 - t - w * 0.5, y - 0.02, sz0), Vector3(x0 - t - 0.02, y + h + 0.02, sz1))
		k.aabox("wood_paint", Vector3(x1 + t + 0.02, y - 0.02, sz0), Vector3(x1 + t + w * 0.5, y + h + 0.02, sz1))


func _door(k: MeshKit, p: Vector3, out: float, rng: RandomNumberGenerator) -> void:
	# out: duvardan sokağa doğru değil, duvarın normali sokağın tersine; kapı sokağa bakar
	var inward := -out
	var w := 1.05
	var h := 2.15
	var zf := p.z + inward * 0.02
	k.color = Color(0.7, 0.67, 0.6, 0.5)
	k.aabox("stone", Vector3(p.x - w * 0.5 - 0.14, p.y, minf(zf, zf + inward * 0.06)), Vector3(p.x + w * 0.5 + 0.14, p.y + h + 0.16, maxf(zf, zf + inward * 0.06)))
	var cols := [Color(0.18, 0.28, 0.22), Color(0.35, 0.16, 0.12), Color(0.22, 0.25, 0.35), Color(0.3, 0.22, 0.14)]
	var c: Color = cols[rng.randi() % cols.size()]
	c.a = 0.5
	k.color = c
	var zd := zf + inward * 0.07
	k.aabox("wood_paint", Vector3(p.x - w * 0.5, p.y, minf(zd, zd + inward * 0.04)), Vector3(p.x + w * 0.5, p.y + h, maxf(zd, zd + inward * 0.04)))
	k.color = Color(0.75, 0.6, 0.25, 0.5)
	var hz := zd + inward * 0.06
	k.sphere("metal", Vector3(p.x + w * 0.32, p.y + 1.05, hz), Vector3(0.035, 0.035, 0.035), 6, 3)
	# kapı önü basamağı
	k.color = Color(0.7, 0.68, 0.64, 0.5)
	k.aabox("stone_step", Vector3(p.x - w * 0.5 - 0.1, p.y - 0.05, minf(p.z, p.z + inward * 0.38)), Vector3(p.x + w * 0.5 + 0.1, p.y + 0.12, maxf(p.z, p.z + inward * 0.38)))


func _pot(k: MeshKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.16, 0.27)
	var h := rng.randf_range(0.28, 0.5)
	k.color = Color(0.62, 0.32, 0.2, 0.5) if rng.randf() < 0.7 else Color(0.85, 0.85, 0.82, 0.5)
	k.cylinder("plastic", p, p + Vector3(0, h, 0), r * 0.78, 8, null, true, r)
	var leaf := Color.from_hsv(rng.randf_range(0.22, 0.36), rng.randf_range(0.45, 0.75), rng.randf_range(0.25, 0.45), 0.5)
	k.color = leaf
	k.sphere("leaves", p + Vector3(0, h + r * 0.7, 0), Vector3(r * 1.25, r * 1.2, r * 1.25), 7, 4)
	if rng.randf() < 0.5:
		k.color = Color.from_hsv(rng.randf_range(0.85, 1.05), 0.7, 0.85, 0.5)
		k.sphere("leaves", p + Vector3(0, h + r * 1.5, 0), Vector3(r * 0.45, r * 0.3, r * 0.45), 6, 3)


## Osmanlı tarzı duvar çeşmesi: mermer ayna taşı, kemer, lüle, yalak
func _fountain(node: Node3D, k: MeshKit, p: Vector3) -> void:
	var dir_x := -1.0
	var fx := p.x
	var front := fx + dir_x * 0.35
	k.color = Color(0.9, 0.88, 0.84, 0.5)
	k.aabox("stone", Vector3(minf(fx, front), p.y, p.z - 0.95), Vector3(maxf(fx, front), p.y + 2.7, p.z + 0.95))
	# kemerli niş (koyu iç yüz)
	k.color = Color(0.58, 0.56, 0.52, 0.5)
	var niche := front + dir_x * 0.01
	k.aabox("stone", Vector3(minf(niche, niche - dir_x * 0.02), p.y + 0.75, p.z - 0.55), Vector3(maxf(niche, niche - dir_x * 0.02), p.y + 2.05, p.z + 0.55))
	k.color = Color(0.9, 0.88, 0.84, 0.5)
	k.cylinder("stone", Vector3(niche, p.y + 2.05, p.z), Vector3(niche + dir_x * 0.02, p.y + 2.05, p.z), 0.55, 12, null, true)
	# saçak
	k.color = Color(0.82, 0.8, 0.76, 0.5)
	k.aabox("stone", Vector3(minf(fx, front + dir_x * 0.2), p.y + 2.7, p.z - 1.1), Vector3(maxf(fx, front + dir_x * 0.2), p.y + 2.85, p.z + 1.1))
	# lüle
	k.color = Color(0.7, 0.55, 0.25, 0.5)
	k.cylinder("metal", Vector3(niche, p.y + 1.05, p.z), Vector3(niche + dir_x * 0.18, p.y + 1.0, p.z), 0.025, 6, null, true)
	# yalak (taş tekne) ve içindeki su
	k.color = Color(0.85, 0.83, 0.78, 0.5)
	var t0 := front
	var t1 := front + dir_x * 0.55
	var ty := p.y + 0.45
	var tx0 := minf(t0, t1)
	var tx1 := maxf(t0, t1)
	k.aabox("stone", Vector3(tx0, p.y, p.z - 0.6), Vector3(tx1, p.y + 0.12, p.z + 0.6))
	k.aabox("stone", Vector3(tx0, p.y, p.z - 0.6), Vector3(tx1, ty, p.z - 0.5))
	k.aabox("stone", Vector3(tx0, p.y, p.z + 0.5), Vector3(tx1, ty, p.z + 0.6))
	k.aabox("stone", Vector3(minf(t1, t1 - dir_x * 0.08), p.y, p.z - 0.6), Vector3(maxf(t1, t1 - dir_x * 0.08), ty, p.z + 0.6))
	var wmi := MeshInstance3D.new()
	var wk := _kit()
	wk.color = Color(1, 1, 1, 0.5)
	var wy := ty - 0.06
	wk.quad("water", Vector3(tx0, wy, p.z + 0.5), Vector3(tx1, wy, p.z + 0.5), Vector3(tx1, wy, p.z - 0.5), Vector3(tx0, wy, p.z - 0.5),
		[Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 1)])
	if wk.has_geometry():
		wmi.mesh = wk.commit(lib)
		wmi.name = "FountainWater"
		wmi.visibility_range_end = 40.0
		node.add_child(wmi)
	# kitabe (yazıt)
	var ins := Label3D.new()
	ins.text = "HAYRÂT\n1311"
	ins.font_size = 40
	ins.pixel_size = 0.004
	ins.modulate = Color(0.25, 0.22, 0.18)
	ins.outline_size = 0
	ins.position = Vector3(front + dir_x * 0.012, p.y + 2.38, p.z)
	ins.rotation.y = PI * 0.5 if dir_x > 0.0 else -PI * 0.5
	ins.visibility_range_end = 25.0
	node.add_child(ins)
	Registry.register("BLT-ST-03-CESME", "fountain", node, {"name": "Çeşme"})


func _lamp(node: Node3D, p: Vector3, dirz: float, a: Dictionary) -> void:
	var k := _kit()
	var n := Vector3(0, 0, dirz)    # duvardan sokağın içine
	k.color = Color(0.05, 0.05, 0.05, 0.5)
	var tip := p + n * 0.6
	k.cylinder("metal", p, tip + Vector3(0, 0.08, 0), 0.022, 6)
	k.aabox("metal", p + Vector3(-0.08, -0.12, -0.08), p + Vector3(0.08, 0.12, 0.08))
	var c := tip + Vector3(0, -0.12, 0)
	k.cylinder("metal", c + Vector3(0, 0.18, 0), c + Vector3(0, 0.32, 0), 0.17, 6, null, true, 0.04)
	k.color = Color(1, 1, 1, 0.5)
	k.cylinder("lamp", c + Vector3(0, -0.1, 0), c + Vector3(0, 0.18, 0), 0.1, 6, null, true, 0.15)
	_add(node, k, "Lamp", false, 60.0, false)
	var light := OmniLight3D.new()
	light.position = c
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 0.0
	light.omni_range = 10.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 35.0
	light.distance_fade_length = 8.0
	light.visible = false
	light.set_meta("street_light", true)
	node.add_child(light)
	lamp_nodes.append(light)
	Registry.register("%s-LAMP-%02d" % [a["id"], lamp_nodes.size()], "street_lamp", light)


func _cables(node: Node3D, f: Dictionary, wall_start: float, rng: RandomNumberGenerator) -> void:
	var hw: float = f["hw"] - INSET
	var L: float = f["len"]
	var k := _kit()
	var xx := 1.5
	while xx < L - 1.5:
		var g := _ground(f, xx, 0.0)
		var hy := rng.randf_range(3.6, 5.6) if xx > wall_start else rng.randf_range(4.5, 7.5)
		var pa := Vector3(xx + rng.randf_range(-0.4, 0.4), g + hy, -hw)
		var pb := Vector3(xx + rng.randf_range(-0.4, 0.4), g + hy + rng.randf_range(-0.2, 0.2), hw)
		if rng.randf() < 0.45:
			k.color = Color(0.85, 0.85, 0.8, 0.5)
			var pts := streets._catenary(k, "plastic", pa, pb, 0.25, 0.006, 8)
			for i in range(1, pts.size() - 2):
				if rng.randf() < 0.55:
					var q0: Vector3 = pts[i]
					var q1: Vector3 = pts[i + 1]
					var ch := rng.randf_range(0.35, 0.75)
					k.color = Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.7), rng.randf_range(0.5, 0.95), 0.5)
					k.quad("fabric", q0 + Vector3(0, -ch, 0), q1 + Vector3(0, -ch, 0), q1, q0,
						[Vector2(0, ch), Vector2(0.4, ch), Vector2(0.4, 0), Vector2(0, 0)])
					k.quad("fabric", q1 + Vector3(0, -ch, 0), q0 + Vector3(0, -ch, 0), q0, q1,
						[Vector2(0, ch), Vector2(0.4, ch), Vector2(0.4, 0), Vector2(0, 0)])
		else:
			k.color = Color(0.03, 0.03, 0.03, 0.5)
			streets._catenary(k, "dark", pa, pb, rng.randf_range(0.15, 0.35), 0.011, 8)
		xx += rng.randf_range(2.0, 3.6)
	if k.has_geometry():
		_add(node, k, "Cables", false, 60.0, true)
