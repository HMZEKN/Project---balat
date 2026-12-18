class_name BuildingGenerator
extends RefCounted
## Balat tipi bitişik nizam evleri modüler parçalardan üretir.
## Her bina tohumdan (seed) üretilir; aynı tohum hep aynı binayı verir.
## Yerel eksenler: X = sokak boyunca (0..genişlik), Y = yukarı, Z = sokağa doğru (cephe z=0'da).

const PALETTE := [
	Color(0.80, 0.62, 0.25),  # hardal sarısı
	Color(0.55, 0.68, 0.78),  # pastel mavi
	Color(0.52, 0.18, 0.18),  # bordo
	Color(0.70, 0.33, 0.22),  # kiremit kırmızısı
	Color(0.27, 0.58, 0.58),  # turkuaz
	Color(0.88, 0.82, 0.68),  # krem
	Color(0.58, 0.68, 0.52),  # soluk yeşil
	Color(0.86, 0.66, 0.64),  # pudra pembesi
	Color(0.74, 0.70, 0.62),  # kirli bej
	Color(0.62, 0.48, 0.60),  # soluk mor (Balat'ta sık)
]
const FRAME_COLORS := [
	Color(0.92, 0.91, 0.88), Color(0.92, 0.91, 0.88), Color(0.22, 0.32, 0.24),
	Color(0.36, 0.24, 0.16), Color(0.30, 0.42, 0.52), Color(0.70, 0.66, 0.58),
]
const DOOR_COLORS := [
	Color(0.30, 0.19, 0.12), Color(0.20, 0.30, 0.22), Color(0.22, 0.30, 0.42),
	Color(0.45, 0.14, 0.12), Color(0.25, 0.22, 0.20), Color(0.55, 0.40, 0.25),
]

var lib: MaterialLibrary
var terrain: Terrain
var detail_range := 70.0
var stats := {"buildings": 0, "verts": 0}


func _init(l: MaterialLibrary, t: Terrain) -> void:
	lib = l
	terrain = t


func _kit() -> MeshKit:
	var k := MeshKit.new()
	lib.configure_kit(k)
	return k


## spec: id, p0, p1 (cephe sol/sağ köşe, dünya), depth, floors, seed, business (sözlük), number
func build(spec: Dictionary) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 1))
	var p0: Vector3 = spec["p0"]
	var p1: Vector3 = spec["p1"]
	var flat := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var w := flat.length()
	var right := flat / w
	var out := right.cross(Vector3.UP)
	var h0 := terrain.height(p0.x, p0.z)
	var h1 := terrain.height(p1.x, p1.z)
	var oy := minf(h0, h1)
	var g0 := h0 - oy
	var g1 := h1 - oy
	var depth: float = spec.get("depth", 10.0)
	var floors: int = spec.get("floors", 3)
	var biz: Dictionary = spec.get("business", {})
	var is_shop := not biz.is_empty()

	var root := Node3D.new()
	root.name = String(spec["id"]).replace("-", "_")
	root.transform = Transform3D(Basis(right, Vector3.UP, out), Vector3(p0.x, oy, p0.z))

	var kit := _kit()
	var dk := _kit()
	kit.base_y = 0.0
	dk.base_y = 0.0
	var seed_a := rng.randf()
	kit.color = Color(1, 1, 1, seed_a)
	dk.color = kit.color

	# --- stil ---
	var r_style := rng.randf()
	var style := "plaster"
	if r_style < 0.2:
		style = "wood"
	elif r_style < 0.38:
		style = "brick"
	if spec.has("style"):
		style = spec["style"]
	var wall_key: String = {"plaster": "plaster", "wood": "wood_paint", "brick": "brick"}[style]
	var base_col: Color = PALETTE[rng.randi() % PALETTE.size()]
	base_col = base_col.lerp(Color(0.8, 0.78, 0.74), rng.randf_range(0.0, 0.25))
	base_col = base_col * rng.randf_range(0.9, 1.05)
	base_col.a = seed_a
	var trim_col := base_col.lerp(Color(0.92, 0.9, 0.86), 0.65)
	trim_col.a = seed_a
	var frame_col: Color = FRAME_COLORS[rng.randi() % FRAME_COLORS.size()]
	frame_col.a = seed_a
	if style == "brick":
		base_col = Color(1, 1, 1, seed_a)

	# --- katlar ---
	var gmax := maxf(g0, g1)
	var f0 := gmax + (0.14 if is_shop else rng.randf_range(0.3, 0.5))
	var hg := 3.9 if is_shop else rng.randf_range(3.3, 3.6)
	var hf := rng.randf_range(2.95, 3.25)
	var levels: Array[float] = [f0, f0 + hg]
	for i in range(2, floors + 1):
		levels.append(levels[-1] + hf)
	var top: float = levels[floors]

	# --- cephe düzeni ---
	var bays := clampi(int(w / 1.75), 2, 5)
	var bay_w := w / bays
	var ww := minf(1.05, bay_w * 0.6)
	var wh := rng.randf_range(1.6, 1.85)
	if hf < 3.05:
		wh = minf(wh, 1.7)
	var sill := 0.85

	var has_cumba := floors >= 2 and w >= 4.8 and rng.randf() < (0.85 if style == "wood" else 0.55)
	var cx0 := 0.0
	var cx1 := 0.0
	var cp := rng.randf_range(0.7, 0.95)
	var cumba_bays: Array[int] = []
	if has_cumba:
		if bays >= 3:
			var c_from := 1 if bays <= 4 else rng.randi_range(1, 2)
			var c_to := bays - 2 if bays <= 4 else c_from + 1
			for b in range(c_from, c_to + 1):
				cumba_bays.append(b)
			cx0 = c_from * bay_w + 0.25
			cx1 = (c_to + 1) * bay_w - 0.25
		else:
			cx0 = w * 0.15
			cx1 = w * 0.85
			cumba_bays = [0, 1]

	# Zemin kat: kapı yeri
	var door_bay := 0 if rng.randf() < 0.5 else bays - 1
	var holes: Array = []
	var windows: Array = []   # {rect, floor, kind}
	var dw := rng.randf_range(1.1, 1.3)
	var dh := minf(2.55, hg - 0.55)
	var door_rect: Rect2
	var shop_rect: Rect2
	if is_shop:
		# dükkân vitrini + üst katlara çıkan dar kapı
		var side_door := floors >= 2 and w >= 5.0
		var sx0 := 0.35
		var sx1 := w - 0.35
		if side_door:
			if door_bay == 0:
				door_rect = Rect2(0.35, 0.0, 1.0, dh)
				sx0 = 1.75
			else:
				door_rect = Rect2(w - 1.35, 0.0, 1.0, dh)
				sx1 = w - 1.75
		shop_rect = Rect2(sx0, 0.12, sx1 - sx0, 2.85)
		holes.append(shop_rect)
		if side_door:
			holes.append(door_rect)
	else:
		var dcx := (door_bay + 0.5) * bay_w
		door_rect = Rect2(dcx - dw * 0.5, 0.0, dw, dh)
		holes.append(door_rect)
		for b in bays:
			if b == door_bay:
				continue
			var cx := (b + 0.5) * bay_w
			var r := Rect2(cx - ww * 0.5, sill + 0.1, ww, minf(wh, hg - sill - 0.7))
			holes.append(r)
			windows.append({"rect": r, "floor": 0, "kind": "ground"})
	# Üst katlar
	var balcony_floors := []
	if not has_cumba and floors >= 2:
		for fl in range(1, floors):
			if rng.randf() < 0.45:
				balcony_floors.append(fl)
	var balcony_bay := clampi(int(bays / 2), 0, bays - 1)
	for fl in range(1, floors):
		var ly: float = levels[fl] - f0
		for b in bays:
			if has_cumba and b in cumba_bays:
				continue
			var cx := (b + 0.5) * bay_w
			if fl in balcony_floors and b == balcony_bay:
				var r := Rect2(cx - ww * 0.55, ly + 0.02, ww * 1.1, minf(2.35, hf - 0.45))
				holes.append(r)
				windows.append({"rect": r, "floor": fl, "kind": "balcony_door"})
			else:
				var r := Rect2(cx - ww * 0.5, ly + sill, ww, wh)
				holes.append(r)
				windows.append({"rect": r, "floor": fl, "kind": "upper"})

	# --- kaide (taş) ---
	kit.color = Color(0.85, 0.82, 0.76, seed_a)
	kit.aabox("stone", Vector3(-0.0, -1.0, -depth), Vector3(w, f0, 0.05), null, ["back", "left", "right", "bottom"])
	# --- ön cephe duvarı ---
	kit.color = base_col
	kit.wall(wall_key, Vector3(0, f0, 0), Vector3.RIGHT, Vector3.UP, w, top - f0, holes, wall_key, 0.24, 0.0, f0)
	# --- yan ve arka duvarlar ---
	var side_col := base_col.lerp(Color(0.75, 0.72, 0.66), 0.5)
	side_col.a = seed_a
	kit.color = side_col
	var sk := "plaster_side" if style != "brick" else "brick"
	kit.planar_quad(sk, Vector3(0, -1, -depth), Vector3(0, -1, 0), Vector3(0, top, 0), Vector3(0, top, -depth))
	kit.planar_quad(sk, Vector3(w, -1, 0), Vector3(w, -1, -depth), Vector3(w, top, -depth), Vector3(w, top, 0))
	kit.planar_quad(sk, Vector3(w, -1, -depth), Vector3(0, -1, -depth), Vector3(0, top, -depth), Vector3(w, top, -depth))

	# --- kat silmeleri ve korniş ---
	dk.color = trim_col if style != "brick" else Color(0.85, 0.82, 0.75, seed_a)
	var trim_key := "plaster" if style == "plaster" else ("stone" if style == "brick" else "wood_paint")
	for fl in range(1, floors):
		var ly: float = levels[fl]
		dk.aabox(trim_key, Vector3(-0.0, ly - 0.07, 0.0), Vector3(w, ly + 0.12, 0.07), null, ["back", "bottom"])
	kit.color = dk.color
	kit.aabox(trim_key, Vector3(0, top - 0.32, 0), Vector3(w, top - 0.12, 0.12), null, ["back"])
	kit.aabox(trim_key, Vector3(0, top - 0.12, 0), Vector3(w, top, 0.22), null, ["back"])

	# --- cumba ---
	if has_cumba:
		_build_cumba(kit, dk, rng, levels, floors, f0, cx0, cx1, cp, wall_key, base_col, frame_col, trim_col, wh, sill, seed_a)

	# --- pencereler ---
	for win in windows:
		_build_window(kit, dk, rng, win["rect"], f0, win["kind"], frame_col, trim_col, style, seed_a)
	# --- balkonlar ---
	for fl in balcony_floors:
		var ly: float = levels[fl]
		var cx := (balcony_bay + 0.5) * bay_w
		var bw := minf(bay_w * rng.randf_range(1.3, 2.2), w - 0.4)
		_build_balcony(dk, rng, cx - bw * 0.5, cx + bw * 0.5, ly, seed_a)

	# --- kapı ---
	var gdoor := lerpf(g0, g1, clampf((door_rect.position.x + door_rect.size.x * 0.5) / w, 0.0, 1.0))
	if door_rect.size.x > 0.0:
		_build_door(kit, dk, rng, door_rect, f0, gdoor, frame_col, seed_a, int(spec.get("number", 1)), is_shop)
	if is_shop:
		_build_shop(kit, dk, rng, shop_rect, f0, levels[1], w, biz, seed_a, root, g0, g1)

	# --- çatı ---
	var eave := 0.5
	if has_cumba:
		eave = maxf(eave, cp + 0.3)
	_build_roof(kit, dk, rng, w, depth, top, eave, style, side_col, seed_a)

	# --- iklim cihazı, uydu anteni, oluk borusu ---
	_build_utilities(dk, rng, w, levels, floors, top, eave, windows, has_cumba, cx0, cx1, seed_a, g0, g1)

	# --- mesh düğümleri ---
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = kit.commit(lib)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(shell)
	if dk.has_geometry():
		var det := MeshInstance3D.new()
		det.name = "Details"
		det.mesh = dk.commit(lib)
		det.visibility_range_end = detail_range
		det.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(det)
	for lbl in dk.get_meta("labels", []):
		root.add_child(lbl)
	stats["buildings"] += 1
	stats["verts"] += kit.vertex_count() + dk.vertex_count()

	# --- çarpışma ve örtücü ---
	var body := StaticBody3D.new()
	body.name = "Collision"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, top + 1.0, depth)
	cs.shape = bs
	cs.position = Vector3(w * 0.5, (top - 1.0) * 0.5, -depth * 0.5)
	body.add_child(cs)
	root.add_child(body)
	var occ := OccluderInstance3D.new()
	var bo := BoxOccluder3D.new()
	bo.size = Vector3(w - 0.2, top - 0.5, depth - 0.4)
	occ.occluder = bo
	occ.position = Vector3(w * 0.5, top * 0.5, -depth * 0.5 - 0.1)
	root.add_child(occ)

	root.set_meta("info", {"floors": floors, "style": style, "width": w, "depth": depth, "top": top,
		"business": biz, "shop_rect": shop_rect, "f0": f0, "door_rect": door_rect})
	return root


func _glass(kit: MeshKit, r: Rect2, f0: float, z: float, rng: RandomNumberGenerator, shop := false) -> void:
	var y0 := f0 + r.position.y
	var y1 := y0 + r.size.y
	var x0 := r.position.x
	var x1 := r.end.x
	var lit := 1.0 if rng.randf() < 0.38 else 0.0
	var cov := rng.randf_range(0.25, 0.75) if rng.randf() < 0.8 else 0.0
	var col := Color(rng.randf(), lit, 1.0 if shop else 0.0, cov)
	var uv2 := Vector2(r.size.x, r.size.y)
	kit.quad("glass", Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z),
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [uv2, uv2, uv2, uv2], col)


func _build_window(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, r: Rect2, f0: float, kind: String,
		frame_col: Color, trim_col: Color, style: String, sa: float) -> void:
	var zg := -0.17
	_glass(kit, r, f0, zg, rng)
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := f0 + r.position.y
	var y1 := y0 + r.size.y
	var f := 0.065
	dk.color = frame_col
	# kasa
	dk.aabox("frame", Vector3(x0, y0, zg - 0.02), Vector3(x0 + f, y1, zg + 0.07), null, ["back"])
	dk.aabox("frame", Vector3(x1 - f, y0, zg - 0.02), Vector3(x1, y1, zg + 0.07), null, ["back"])
	dk.aabox("frame", Vector3(x0, y1 - f, zg - 0.02), Vector3(x1, y1, zg + 0.07), null, ["back"])
	dk.aabox("frame", Vector3(x0, y0, zg - 0.02), Vector3(x1, y0 + f, zg + 0.07), null, ["back"])
	var cxm := (x0 + x1) * 0.5
	var ty := y0 + r.size.y * (0.72 if kind != "balcony_door" else 0.78)
	dk.aabox("frame", Vector3(cxm - 0.03, y0, zg - 0.01), Vector3(cxm + 0.03, ty, zg + 0.05), null, ["back"])
	dk.aabox("frame", Vector3(x0, ty - 0.03, zg - 0.01), Vector3(x1, ty + 0.03, zg + 0.05), null, ["back"])
	if kind == "balcony_door":
		dk.aabox("frame", Vector3(x0, y0, zg - 0.01), Vector3(x1, y0 + 0.55, zg + 0.04), null, ["back"])
	# denizlik
	if kind != "balcony_door":
		dk.color = Color(0.82, 0.8, 0.74, sa)
		dk.aabox("stone", Vector3(x0 - 0.07, y0 - 0.07, -0.2), Vector3(x1 + 0.07, y0, 0.07), null, ["back"])
	# lento / pencere üstü silme
	dk.color = trim_col if style != "brick" else Color(0.82, 0.8, 0.74, sa)
	var tk := "stone" if style == "brick" else ("plaster" if style == "plaster" else "wood_paint")
	dk.aabox(tk, Vector3(x0 - 0.1, y1, 0.0), Vector3(x1 + 0.1, y1 + 0.16, 0.06), null, ["back"])
	if style == "wood":
		dk.aabox("wood_paint", Vector3(x0 - 0.08, y0 - 0.05, 0.0), Vector3(x0, y1, 0.04), null, ["back"])
		dk.aabox("wood_paint", Vector3(x1, y0 - 0.05, 0.0), Vector3(x1 + 0.08, y1, 0.04), null, ["back"])
	# zemin kat demir parmaklık
	if kind == "ground":
		dk.color = Color(0.08, 0.08, 0.08, sa)
		var n := maxi(int(r.size.x / 0.13), 4)
		for i in range(1, n):
			var bx := x0 + r.size.x * i / n
			dk.cylinder("metal", Vector3(bx, y0, 0.05), Vector3(bx, y1, 0.05), 0.011, 4)
		for yy: float in [y0 + 0.12, y1 - 0.12, (y0 + y1) * 0.5]:
			dk.aabox("metal", Vector3(x0, yy - 0.015, 0.03), Vector3(x1, yy + 0.015, 0.07))
	# panjur (ahşap kepenk)
	elif kind == "upper" and rng.randf() < 0.3:
		var sc: Color = [Color(0.22, 0.34, 0.24), Color(0.38, 0.26, 0.16), Color(0.3, 0.42, 0.5)][rng.randi() % 3]
		sc.a = sa
		dk.color = sc
		var lw := r.size.x * 0.5
		var open_l := rng.randf() < 0.85
		if open_l:
			dk.aabox("wood_paint", Vector3(x0 - lw - 0.02, y0, 0.01), Vector3(x0 - 0.02, y1, 0.05))
			dk.aabox("wood_paint", Vector3(x1 + 0.02, y0, 0.01), Vector3(x1 + lw + 0.02, y1, 0.05))
		else:
			dk.aabox("wood_paint", Vector3(x0, y0, -0.05), Vector3(x1, y1, -0.01), null, ["back"])


func _build_cumba(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, levels: Array[float], floors: int, f0: float,
		cx0: float, cx1: float, cp: float, wall_key: String, base_col: Color, frame_col: Color, trim_col: Color,
		wh: float, sill: float, sa: float) -> void:
	var yb: float = levels[1]
	var yt: float = levels[floors]
	var cw := cx1 - cx0
	# ön yüz: her katta pencereler
	var holes := []
	var nwin := clampi(int(cw / 1.05), 2, 4)
	var side_holes := []
	for fl in range(1, floors):
		var ly: float = levels[fl] - yb
		for i in nwin:
			var cx := cw * (i + 0.5) / nwin
			var pw := minf(0.85, cw / nwin * 0.72)
			holes.append(Rect2(cx - pw * 0.5, ly + sill - 0.05, pw, wh))
		if cp > 0.65:
			side_holes.append(Rect2(cp * 0.5 - 0.22, ly + sill - 0.05, 0.44, wh))
	kit.color = base_col
	kit.wall(wall_key, Vector3(cx0, yb, cp), Vector3.RIGHT, Vector3.UP, cw, yt - yb, holes, wall_key, 0.12, cx0, yb)
	# yan yüzler (sol: normal -x, sağ: +x)
	kit.wall(wall_key, Vector3(cx0, yb, 0.0), Vector3.BACK, Vector3.UP, cp, yt - yb, side_holes, wall_key, 0.12, 0.0, yb)
	kit.wall(wall_key, Vector3(cx1, yb, cp), Vector3.FORWARD, Vector3.UP, cp, yt - yb, side_holes, wall_key, 0.12, 0.0, yb)
	# eğimli alt yüz (cumba altı) ve konsollar
	var drop := 0.55
	kit.color = trim_col
	kit.quad(wall_key, Vector3(cx0, yb - drop, 0.0), Vector3(cx1, yb - drop, 0.0), Vector3(cx1, yb, cp), Vector3(cx0, yb, cp),
		[Vector2(0, 0), Vector2(cw / 2.0, 0), Vector2(cw / 2.0, 0.4), Vector2(0, 0.4)])
	kit.tri(wall_key, Vector3(cx0, yb - drop, 0.0), Vector3(cx0, yb, cp), Vector3(cx0, yb, 0.0), Vector2.ZERO, Vector2(0.4, 0.3), Vector2(0, 0.3))
	kit.tri(wall_key, Vector3(cx1, yb - drop, 0.0), Vector3(cx1, yb, 0.0), Vector3(cx1, yb, cp), Vector2.ZERO, Vector2(0, 0.3), Vector2(0.4, 0.3))
	dk.color = Color(0.36, 0.26, 0.18, sa)
	var nk := maxi(2, int(cw / 1.2) + 1)
	for i in nk:
		var kx := lerpf(cx0 + 0.12, cx1 - 0.12, float(i) / (nk - 1))
		dk.quad("wood", Vector3(kx - 0.06, yb - drop - 0.25, 0.0), Vector3(kx + 0.06, yb - drop - 0.25, 0.0),
			Vector3(kx + 0.06, yb - 0.02, cp - 0.05), Vector3(kx - 0.06, yb - 0.02, cp - 0.05),
			[Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 1), Vector2(0, 1)])
		dk.aabox("wood", Vector3(kx - 0.06, yb - drop - 0.25, 0.0), Vector3(kx + 0.06, yb - drop, 0.12))
	# kat silmeleri cumba üzerinde
	dk.color = trim_col
	for fl in range(1, floors + 1):
		var ly: float = levels[fl]
		if fl == floors:
			ly -= 0.15
		dk.aabox(wall_key, Vector3(cx0 - 0.05, ly - 0.06, cp), Vector3(cx1 + 0.05, ly + 0.09, cp + 0.07), null, ["back"])
	# pencere ayrıntıları
	for h in holes:
		var r: Rect2 = h
		var rr := Rect2(r.position.x + cx0, r.position.y + yb - f0, r.size.x, r.size.y)
		_cumba_window(kit, dk, rng, rr, f0, cp, frame_col, sa)
	for h in side_holes:
		var r: Rect2 = h
		var y0 := yb + r.position.y
		_side_glass(kit, rng, cx0 + 0.1, r.position.x, y0, r.size, true)
		_side_glass(kit, rng, cx1 - 0.1, cp - r.end.x, y0, r.size, false)


func _cumba_window(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, r: Rect2, f0: float, cp: float, frame_col: Color, sa: float) -> void:
	var zg := cp - 0.08
	_glass(kit, r, f0, zg, rng)
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := f0 + r.position.y
	var y1 := y0 + r.size.y
	var f := 0.055
	dk.color = frame_col
	dk.aabox("frame", Vector3(x0, y0, zg - 0.02), Vector3(x0 + f, y1, zg + 0.05), null, ["back"])
	dk.aabox("frame", Vector3(x1 - f, y0, zg - 0.02), Vector3(x1, y1, zg + 0.05), null, ["back"])
	dk.aabox("frame", Vector3(x0, y1 - f, zg - 0.02), Vector3(x1, y1, zg + 0.05), null, ["back"])
	dk.aabox("frame", Vector3(x0, y0, zg - 0.02), Vector3(x1, y0 + f, zg + 0.05), null, ["back"])
	var ty := y0 + r.size.y * 0.7
	dk.aabox("frame", Vector3(x0, ty - 0.025, zg - 0.01), Vector3(x1, ty + 0.025, zg + 0.04), null, ["back"])
	dk.color = Color(0.82, 0.8, 0.74, sa)
	dk.aabox("stone", Vector3(x0 - 0.05, y0 - 0.06, cp - 0.1), Vector3(x1 + 0.05, y0, cp + 0.06), null, ["back"])


func _side_glass(kit: MeshKit, rng: RandomNumberGenerator, x: float, z0: float, y0: float, size: Vector2, left: bool) -> void:
	var lit := 1.0 if rng.randf() < 0.38 else 0.0
	var col := Color(rng.randf(), lit, 0.0, rng.randf_range(0.2, 0.6))
	var uv2 := size
	var y1 := y0 + size.y
	var za := z0
	var zb := z0 + size.x
	if left:
		kit.quad("glass", Vector3(x, y0, za), Vector3(x, y0, zb), Vector3(x, y1, zb), Vector3(x, y1, za),
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [uv2, uv2, uv2, uv2], col)
	else:
		kit.quad("glass", Vector3(x, y0, zb), Vector3(x, y0, za), Vector3(x, y1, za), Vector3(x, y1, zb),
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [uv2, uv2, uv2, uv2], col)


func _build_balcony(dk: MeshKit, rng: RandomNumberGenerator, x0: float, x1: float, ly: float, sa: float) -> void:
	var d := rng.randf_range(0.7, 0.95)
	dk.color = Color(0.78, 0.76, 0.72, sa)
	dk.aabox("stone", Vector3(x0, ly - 0.16, 0.0), Vector3(x1, ly, d), null, ["back"])
	# ferforje korkuluk
	dk.color = Color(0.07, 0.07, 0.07, sa)
	var hr := 1.0
	dk.aabox("metal", Vector3(x0, ly + hr - 0.04, d - 0.05), Vector3(x1, ly + hr, d), null, ["back"])
	dk.aabox("metal", Vector3(x0, ly + 0.08, d - 0.04), Vector3(x1, ly + 0.11, d - 0.01))
	dk.aabox("metal", Vector3(x0, ly + hr - 0.04, 0.0), Vector3(x0 + 0.04, ly + hr, d))
	dk.aabox("metal", Vector3(x1 - 0.04, ly + hr - 0.04, 0.0), Vector3(x1, ly + hr, d))
	var n := int((x1 - x0) / 0.11)
	for i in range(1, n):
		var bx := x0 + (x1 - x0) * i / n
		dk.aabox("metal", Vector3(bx - 0.009, ly, d - 0.035), Vector3(bx + 0.009, ly + hr - 0.04, d - 0.017))
	# süsleme: ortada daireler (ferforje kıvrımı hissi)
	var nc := int((x1 - x0) / 0.45)
	for i in nc:
		var cx := x0 + (x1 - x0) * (i + 0.5) / nc
		for k in 6:
			var a0 := TAU * k / 6.0
			var a1 := TAU * (k + 1) / 6.0
			var pa := Vector3(cx + cos(a0) * 0.12, ly + 0.55 + sin(a0) * 0.12, d - 0.026)
			var pb := Vector3(cx + cos(a1) * 0.12, ly + 0.55 + sin(a1) * 0.12, d - 0.026)
			dk.cylinder("metal", pa, pb, 0.008, 3)
	var nside := int(d / 0.11)
	for side_x: float in [x0 + 0.02, x1 - 0.02]:
		for i in range(1, nside):
			var bz := d * i / nside
			dk.aabox("metal", Vector3(side_x - 0.009, ly, bz - 0.009), Vector3(side_x + 0.009, ly + hr - 0.04, bz + 0.009))
	# saksılar
	var pots := rng.randi_range(0, 3)
	for i in pots:
		var px := rng.randf_range(x0 + 0.25, x1 - 0.25)
		var pz := rng.randf_range(0.2, d - 0.2)
		dk.color = Color(1, 1, 1, sa)
		dk.cylinder("terracotta", Vector3(px, ly, pz), Vector3(px, ly + 0.28, pz), 0.11, 7, null, false, 0.15)
		var g := Color(0.18, 0.34, 0.12, sa).lerp(Color(0.32, 0.42, 0.14, sa), rng.randf())
		dk.sphere("leaves", Vector3(px, ly + 0.42, pz), Vector3(0.22, 0.2, 0.22), 7, 4, g)
		if rng.randf() < 0.4:
			dk.sphere("leaves", Vector3(px + 0.05, ly + 0.55, pz), Vector3(0.06, 0.05, 0.06), 5, 3, Color(0.8, 0.15, 0.2, sa))


func _build_door(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, r: Rect2, f0: float, gdoor: float,
		frame_col: Color, sa: float, number: int, is_shop: bool) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := f0
	var y1 := f0 + r.size.y
	var rec := 0.3
	var dc: Color = DOOR_COLORS[rng.randi() % DOOR_COLORS.size()]
	dc.a = sa
	# kapı kanadı + üstte camlı bölüm
	var leaf_top := y1 - 0.5
	kit.color = dc
	kit.aabox("wood", Vector3(x0, y0, -rec - 0.06), Vector3(x1, leaf_top, -rec), null, ["back"])
	var tr := Rect2(x0, leaf_top - f0 + 0.06, r.size.x, y1 - leaf_top - 0.06)
	_glass(kit, tr, f0, -rec - 0.02, rng)
	dk.color = dc * 0.8
	dk.color.a = sa
	# kapı panelleri
	var mid := (x0 + x1) * 0.5
	dk.aabox("wood", Vector3(mid - 0.02, y0, -rec), Vector3(mid + 0.02, leaf_top, -rec + 0.03))
	for px: Array in [[x0 + 0.1, mid - 0.08], [mid + 0.08, x1 - 0.1]]:
		dk.aabox("wood", Vector3(px[0], y0 + 0.25, -rec), Vector3(px[1], y0 + 0.9, -rec + 0.025))
		dk.aabox("wood", Vector3(px[0], y0 + 1.05, -rec), Vector3(px[1], leaf_top - 0.15, -rec + 0.025))
	dk.aabox("wood", Vector3(x0, leaf_top, -rec - 0.02), Vector3(x1, leaf_top + 0.06, -rec + 0.03))
	dk.color = Color(0.75, 0.62, 0.35, sa)
	dk.aabox("chrome", Vector3(mid + 0.06, y0 + 1.0, -rec), Vector3(mid + 0.09, y0 + 1.16, -rec + 0.06))
	dk.aabox("chrome", Vector3(mid - 0.09, y0 + 1.0, -rec), Vector3(mid - 0.06, y0 + 1.16, -rec + 0.06))
	# taş kapı söveleri
	dk.color = Color(0.8, 0.78, 0.72, sa)
	dk.aabox("stone", Vector3(x0 - 0.16, y0, -0.02), Vector3(x0, y1 + 0.2, 0.08), null, ["back"])
	dk.aabox("stone", Vector3(x1, y0, -0.02), Vector3(x1 + 0.16, y1 + 0.2, 0.08), null, ["back"])
	dk.aabox("stone", Vector3(x0 - 0.2, y1, -0.02), Vector3(x1 + 0.2, y1 + 0.24, 0.1), null, ["back"])
	# eşik ve basamaklar
	kit.color = Color(0.78, 0.76, 0.7, sa)
	kit.aabox("stone_step", Vector3(x0, y0 - 0.05, -rec), Vector3(x1, y0, 0.0), null, ["back"])
	var rise := f0 - gdoor
	var n := clampi(ceili(rise / 0.18), 0, 4)
	if n > 0:
		var step_h := rise / n
		for i in n:
			var top_y := f0 - step_h * (i + 1) + step_h
			var zf := 0.32 * (i + 1)
			kit.aabox("stone_step", Vector3(x0 - 0.1, top_y - step_h - 0.5, 0.0), Vector3(x1 + 0.1, top_y - step_h, zf), null, ["back"])
	# kapı numarası (mavi emaye levha) ve zil paneli
	dk.color = Color(0.1, 0.22, 0.55, sa)
	var nx := x1 + 0.3
	dk.aabox("sign", Vector3(nx, y0 + 1.95, 0.0), Vector3(nx + 0.24, y0 + 2.12, 0.02))
	dk.color = Color(0.7, 0.7, 0.68, sa)
	dk.aabox("chrome", Vector3(nx + 0.02, y0 + 1.2, 0.0), Vector3(nx + 0.12, y0 + 1.5, 0.025))
	dk.color = Color(0.25, 0.27, 0.28, sa)
	if not is_shop and rng.randf() < 0.6:
		dk.aabox("metal", Vector3(nx - 0.05, y0 + 0.9, 0.0), Vector3(nx + 0.3, y0 + 1.15, 0.12))
	var lbl := Label3D.new()
	lbl.text = str(number)
	lbl.font_size = 64
	lbl.pixel_size = 0.0018
	lbl.outline_size = 0
	lbl.modulate = Color(0.95, 0.95, 0.95)
	lbl.position = Vector3(nx + 0.12, y0 + 2.035, 0.026)
	lbl.shaded = true
	lbl.set_meta("pending_label", true)
	dk.set_meta("labels", dk.get_meta("labels", []) + [lbl])


func _build_shop(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, r: Rect2, f0: float, l1: float, w: float,
		biz: Dictionary, sa: float, root: Node3D, g0: float, g1: float) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := f0 + r.position.y
	var y1 := y0 + r.size.y
	var zg := -0.2
	_glass(kit, r, f0, zg, rng, true)
	# alüminyum / koyu metal doğramalar
	dk.color = Color(0.2, 0.2, 0.2, sa) if rng.randf() < 0.6 else Color(0.55, 0.56, 0.57, sa)
	var n := maxi(2, int(r.size.x / 1.3))
	for i in n + 1:
		var bx := lerpf(x0, x1, float(i) / n)
		dk.aabox("metal", Vector3(bx - 0.035, y0, zg - 0.02), Vector3(bx + 0.035, y1, zg + 0.06), null, ["back"])
	dk.aabox("metal", Vector3(x0, y1 - 0.06, zg - 0.02), Vector3(x1, y1, zg + 0.06), null, ["back"])
	dk.aabox("metal", Vector3(x0, y0, zg - 0.02), Vector3(x1, y0 + 0.25, zg + 0.06), null, ["back"])
	# kepenk kutusu
	kit.color = Color(0.5, 0.51, 0.5, sa)
	kit.aabox("zinc", Vector3(x0 - 0.05, y1, -0.05), Vector3(x1 + 0.05, y1 + 0.32, 0.18))
	# tabela
	var bc: Color = biz.get("color", Color(0.12, 0.2, 0.35))
	bc.a = sa
	kit.color = bc
	var sy0 := y1 + 0.35
	var sy1 := minf(sy0 + 0.75, l1 - 0.15)
	kit.aabox("sign", Vector3(x0 - 0.1, sy0, 0.0), Vector3(x1 + 0.1, sy1, 0.12), null, ["back"])
	var lbl := Label3D.new()
	lbl.text = biz.get("name", "DÜKKAN")
	lbl.font_size = 96
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0, 0, 0, 0.5)
	var avail := (x1 - x0)
	lbl.pixel_size = clampf(avail / maxf(lbl.text.length(), 4) / 52.0, 0.002, 0.0062)
	lbl.modulate = biz.get("text_color", Color(1.0, 0.95, 0.8))
	lbl.position = Vector3((x0 + x1) * 0.5, (sy0 + sy1) * 0.5, 0.125)
	lbl.shaded = false
	lbl.set_meta("glow", true)
	dk.set_meta("labels", dk.get_meta("labels", []) + [lbl])
	# tente
	if biz.get("awning", false):
		var ac: Color = biz.get("awning_color", Color(0.6, 0.15, 0.12))
		ac.a = sa
		dk.color = ac
		var ay0 := y1 + 0.3
		var ad := 1.35
		var ah := 0.6
		dk.quad("fabric", Vector3(x0 - 0.1, ay0 - ah, ad), Vector3(x1 + 0.1, ay0 - ah, ad), Vector3(x1 + 0.1, ay0, 0.02), Vector3(x0 - 0.1, ay0, 0.02),
			[Vector2(0, 0), Vector2((x1 - x0) / 1.2, 0), Vector2((x1 - x0) / 1.2, 1.2), Vector2(0, 1.2)])
		dk.quad("fabric", Vector3(x0 - 0.1, ay0 - ah - 0.25, ad), Vector3(x1 + 0.1, ay0 - ah - 0.25, ad), Vector3(x1 + 0.1, ay0 - ah, ad), Vector3(x0 - 0.1, ay0 - ah, ad),
			[Vector2(0, 0), Vector2((x1 - x0) / 1.2, 0), Vector2((x1 - x0) / 1.2, 0.2), Vector2(0, 0.2)])
		dk.color = Color(0.6, 0.6, 0.6, sa)
		dk.cylinder("zinc", Vector3(x0 - 0.05, ay0 - ah, ad), Vector3(x1 + 0.05, ay0 - ah, ad), 0.02, 5)
	# dükkân önü ışığı (gece)
	dk.color = Color(1, 1, 1, sa)
	dk.aabox("lamp", Vector3((x0 + x1) * 0.5 - 0.3, sy0 - 0.08, 0.15), Vector3((x0 + x1) * 0.5 + 0.3, sy0 - 0.02, 0.35))


func _build_roof(kit: MeshKit, dk: MeshKit, rng: RandomNumberGenerator, w: float, depth: float, top: float, eave: float,
		style: String, side_col: Color, sa: float) -> void:
	var pitch := deg_to_rad(rng.randf_range(22.0, 30.0))
	var tn := tan(pitch)
	var back_e := 0.35
	var zr := -depth * 0.5
	var yr := top + (depth * 0.5) * tn
	var yf := top - eave * tn
	var yb := top - back_e * tn
	var ext := 0.06
	var rc := Color(0.95, 0.9, 0.85, sa).lerp(Color(0.8, 0.75, 0.7, sa), rng.randf())
	rc.a = sa
	kit.color = rc
	var x0 := -ext
	var x1 := w + ext
	# ön eğim
	var fl := Vector2(eave - zr, yr - yf).length()
	var tl := kit.tile_of("roof")
	var uoff := rng.randf() * 3.0
	kit.quad("roof", Vector3(x0, yf + 0.12, eave), Vector3(x1, yf + 0.12, eave), Vector3(x1, yr + 0.12, zr), Vector3(x0, yr + 0.12, zr),
		[Vector2(uoff + x0 / tl, fl / tl), Vector2(uoff + x1 / tl, fl / tl), Vector2(uoff + x1 / tl, 0), Vector2(uoff + x0 / tl, 0)])
	var bl := Vector2(depth + back_e + zr, yr - yb).length()
	kit.quad("roof", Vector3(x1, yb + 0.12, -depth - back_e), Vector3(x0, yb + 0.12, -depth - back_e), Vector3(x0, yr + 0.12, zr), Vector3(x1, yr + 0.12, zr),
		[Vector2(uoff + x1 / tl, bl / tl), Vector2(uoff + x0 / tl, bl / tl), Vector2(uoff + x0 / tl, 0), Vector2(uoff + x1 / tl, 0)])
	# mahya
	kit.color = rc * 0.9
	kit.color.a = sa
	kit.cylinder("roof", Vector3(x0, yr + 0.14, zr), Vector3(x1, yr + 0.14, zr), 0.11, 6)
	# saçak altı ve alın tahtası
	var soffit := Color(0.42, 0.32, 0.24, sa) if style == "wood" else side_col
	kit.color = soffit
	var sk := "wood" if style == "wood" else "plaster_side"
	kit.quad(sk, Vector3(x0, top, 0.0), Vector3(x1, top, 0.0), Vector3(x1, yf, eave), Vector3(x0, yf, eave),
		[Vector2(0, 0), Vector2(w / 1.2, 0), Vector2(w / 1.2, eave / 1.2), Vector2(0, eave / 1.2)])
	kit.color = Color(0.36, 0.28, 0.2, sa) if style == "wood" else side_col.lerp(Color(0.9, 0.88, 0.84, sa), 0.5)
	kit.aabox("wood" if style == "wood" else "plaster_side", Vector3(x0, yf - 0.06, eave - 0.04), Vector3(x1, yf + 0.18, eave + 0.02), null, ["back"])
	# kalkan duvarları (yanlar)
	kit.color = side_col
	var gk := "plaster_side" if style != "brick" else "brick"
	kit.tri(gk, Vector3(0, top, 0), Vector3(0, top, -depth), Vector3(0, yr, zr), Vector2(0, 0), Vector2(depth / 3.0, 0), Vector2(depth / 6.0, (yr - top) / 3.0))
	kit.tri(gk, Vector3(w, top, -depth), Vector3(w, top, 0), Vector3(w, yr, zr), Vector2(0, 0), Vector2(depth / 3.0, 0), Vector2(depth / 6.0, (yr - top) / 3.0))
	# oluk
	dk.color = Color(0.62, 0.63, 0.62, sa)
	dk.aabox("zinc", Vector3(x0, yf - 0.02, eave + 0.02), Vector3(x1, yf + 0.1, eave + 0.14))
	# bacalar
	var nch := rng.randi_range(1, 2)
	for i in nch:
		var cxp := rng.randf_range(0.6, w - 0.6)
		var czp := rng.randf_range(zr + 0.4, -0.8)
		var roof_y := yr - (czp - zr) * tn
		var chh := rng.randf_range(0.9, 1.5)
		kit.color = Color(1, 1, 1, sa) if rng.randf() < 0.5 else side_col
		var ck := "brick" if rng.randf() < 0.6 else "plaster_side"
		kit.aabox(ck, Vector3(cxp - 0.28, roof_y - 0.4, czp - 0.25), Vector3(cxp + 0.28, roof_y + chh, czp + 0.25), null, ["bottom"])
		kit.color = Color(0.6, 0.58, 0.55, sa)
		kit.aabox("stone", Vector3(cxp - 0.34, roof_y + chh, czp - 0.31), Vector3(cxp + 0.34, roof_y + chh + 0.08, czp + 0.31))
		dk.color = Color(0.3, 0.3, 0.3, sa)
		dk.cylinder("zinc", Vector3(cxp, roof_y + chh + 0.08, czp), Vector3(cxp, roof_y + chh + 0.45, czp), 0.07, 6)


func _build_utilities(dk: MeshKit, rng: RandomNumberGenerator, w: float, levels: Array[float], floors: int, top: float,
		eave: float, windows: Array, has_cumba: bool, cx0: float, cx1: float, sa: float, g0: float, g1: float) -> void:
	# yağmur borusu
	var px := 0.12 if rng.randf() < 0.5 else w - 0.12
	var pz := 0.12
	var gy := lerpf(g0, g1, px / w)
	dk.color = Color(0.58, 0.59, 0.58, sa)
	var yf := top - eave * 0.45
	dk.cylinder("zinc", Vector3(px, yf, eave + 0.06), Vector3(px, top - 0.1, pz), 0.05, 6)
	dk.cylinder("zinc", Vector3(px, top - 0.1, pz), Vector3(px, gy + 0.3, pz), 0.05, 6)
	dk.cylinder("zinc", Vector3(px, gy + 0.3, pz), Vector3(px, gy + 0.05, pz + 0.18), 0.05, 6)
	for yy in range(int(gy) + 1, int(top), 2):
		dk.aabox("zinc", Vector3(px - 0.07, yy, 0.0), Vector3(px + 0.07, yy + 0.03, pz + 0.05))
	# klima dış üniteleri
	var uppers := windows.filter(func(x): return x["kind"] == "upper")
	var n_ac := 0
	if not uppers.is_empty():
		n_ac = rng.randi_range(0, 2) if rng.randf() < 0.65 else 0
	for i in n_ac:
		var win: Dictionary = uppers[rng.randi() % uppers.size()]
		var r: Rect2 = win["rect"]
		var ax := r.end.x + 0.12
		if ax + 0.85 > w - 0.1 or (has_cumba and ax + 0.85 > cx0 and ax < cx1):
			ax = r.position.x - 0.97
		if ax < 0.1:
			continue
		var ay: float = levels[0] + r.position.y - 0.2
		dk.color = Color(0.9, 0.9, 0.88, sa)
		dk.aabox("plastic", Vector3(ax, ay, 0.04), Vector3(ax + 0.82, ay + 0.56, 0.34))
		dk.color = Color(0.12, 0.12, 0.12, sa)
		dk.cylinder("dark", Vector3(ax + 0.52, ay + 0.28, 0.341), Vector3(ax + 0.52, ay + 0.28, 0.345), 0.2, 12)
		dk.aabox("dark", Vector3(ax + 0.06, ay + 0.06, 0.341), Vector3(ax + 0.28, ay + 0.5, 0.343))
		dk.color = Color(0.3, 0.3, 0.3, sa)
		dk.aabox("metal", Vector3(ax + 0.05, ay - 0.05, 0.0), Vector3(ax + 0.09, ay, 0.38))
		dk.aabox("metal", Vector3(ax + 0.73, ay - 0.05, 0.0), Vector3(ax + 0.77, ay, 0.38))
		dk.color = Color(0.85, 0.85, 0.85, sa)
		dk.cylinder("plastic", Vector3(ax + 0.7, ay, 0.2), Vector3(ax + 0.72, ay - 1.2, 0.08), 0.012, 4)
	# çanak anten
	if rng.randf() < 0.55:
		var dx := rng.randf_range(0.5, w - 0.5)
		var dy := top + 0.5
		var dz := -0.6
		dk.color = Color(0.85, 0.85, 0.83, sa)
		var c := Vector3(dx, dy + 0.45, dz)
		var face := Vector3(0.2, 0.25, 1.0).normalized()
		dk.cylinder("plastic", c - face * 0.12, c, 0.05, 10, null, true, 0.36)
		dk.color = Color(0.4, 0.4, 0.4, sa)
		dk.cylinder("metal", Vector3(dx, dy - 0.6, dz), c - face * 0.12, 0.025, 4)
		dk.cylinder("metal", c, c + face * 0.4, 0.012, 3)
