class_name MeshKit
extends RefCounted
## Çalışma zamanında birleştirilmiş (malzeme başına tek yüzey) mesh üretici.
## Godot 4'te ön yüzler saat yönünde sarılır: p0=sol-alt, p1=sağ-alt, p2=sağ-üst, p3=sol-üst
## (önden bakıldığında) verilir, normal = sağ x yukarı.

var color := Color(1, 1, 1, 0.5)   # rgb: renk tonu, a: rastgele tohum
var base_y := 0.0                  # UV2.x = köşe yüksekliği - base_y (kir/aşınma için)
var tiles := {}                    # malzeme anahtarı -> doku boyu (metre)
var _s := {}


func tile_of(key: String) -> float:
	return tiles.get(key, 2.0)


func _surf(key: String) -> Dictionary:
	if not _s.has(key):
		_s[key] = {
			"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(),
			"uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(),
			"i": PackedInt32Array(),
		}
	return _s[key]


func has_geometry() -> bool:
	return not _s.is_empty()


func vertex_count() -> int:
	var n := 0
	for k in _s:
		n += _s[k]["v"].size()
	return n


## Dört köşeli yüz. uvs: 4 elemanlı dizi. uv2s verilmezse yükseklikten hesaplanır.
func quad(key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		uvs: Array, uv2s: Array = [], col = null) -> void:
	var s := _surf(key)
	var right := p1 - p0
	var up := p3 - p0
	if right.length_squared() < 1e-10:
		right = p2 - p3
	if up.length_squared() < 1e-10:
		up = p2 - p1
	var n := right.cross(up).normalized()
	var t := right.normalized()
	var b: int = s["v"].size()
	var c: Color = color if col == null else col
	var pts := [p0, p1, p2, p3]
	for k in 4:
		s["v"].append(pts[k])
		s["n"].append(n)
		s["t"].append_array([t.x, t.y, t.z, 1.0])
		s["uv"].append(uvs[k])
		if uv2s.is_empty():
			s["uv2"].append(Vector2(pts[k].y - base_y, 0.0))
		else:
			s["uv2"].append(uv2s[k])
		s["c"].append(c)
	s["i"].append_array([b, b + 2, b + 1, b, b + 3, b + 2])


func tri(key: String, p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, col = null) -> void:
	var s := _surf(key)
	var n := (p1 - p0).cross(p2 - p0).normalized()
	var t := (p1 - p0).normalized()
	var b: int = s["v"].size()
	var c: Color = color if col == null else col
	for p: Vector3 in [p0, p1, p2]:
		s["v"].append(p)
		s["n"].append(n)
		s["t"].append_array([t.x, t.y, t.z, 1.0])
		s["uv2"].append(Vector2(p.y - base_y, 0.0))
		s["c"].append(c)
	s["uv"].append_array([uv0, uv1, uv2])
	# p0,p1,p2 saat yönünün tersi verilir (normal = (p1-p0)x(p2-p0)); saat yönüne çevir.
	s["i"].append_array([b, b + 2, b + 1])


## Düzlemsel UV: yüzey üzerindeki noktanın sağ/yukarı eksenlere izdüşümü.
func planar_quad(key: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col = null, tile := -1.0) -> void:
	var tl := tile if tile > 0.0 else tile_of(key)
	var right := (p1 - p0)
	if right.length_squared() < 1e-10:
		right = p2 - p3
	right = right.normalized()
	var n := right.cross(p3 - p0).normalized()
	var up := n.cross(right).normalized()
	var uvs := []
	for p: Vector3 in [p0, p1, p2, p3]:
		uvs.append(Vector2(p.dot(right), -p.dot(up)) / tl)
	quad(key, p0, p1, p2, p3, uvs, [], col)


## Kutu: merkez + yarı boyut verilmez; xf kutunun merkez dönüşümü, size tam boy.
## skip: atlanacak yüzler ("bottom","top","front","back","left","right")
func box(key: String, xf: Transform3D, size: Vector3, col = null, skip: Array = [], tile := -1.0) -> void:
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var w := []
	for p in c:
		w.append(xf * p)
	# front (+z)
	if not skip.has("front"):
		planar_quad(key, w[4], w[5], w[6], w[7], col, tile)
	if not skip.has("back"):
		planar_quad(key, w[1], w[0], w[3], w[2], col, tile)
	if not skip.has("right"):
		planar_quad(key, w[5], w[1], w[2], w[6], col, tile)
	if not skip.has("left"):
		planar_quad(key, w[0], w[4], w[7], w[3], col, tile)
	if not skip.has("top"):
		planar_quad(key, w[7], w[6], w[2], w[3], col, tile)
	if not skip.has("bottom"):
		planar_quad(key, w[0], w[1], w[5], w[4], col, tile)


## Eksen hizalı kutu (min/max köşelerle), yerel uzayda.
func aabox(key: String, mn: Vector3, mx: Vector3, col = null, skip: Array = [], tile := -1.0) -> void:
	box(key, Transform3D(Basis(), (mn + mx) * 0.5), mx - mn, col, skip, tile)


## a'dan b'ye silindir (boru, direk, parmaklık).
func cylinder(key: String, a: Vector3, b: Vector3, r: float, seg := 6, col = null, caps := false, r2 := -1.0) -> void:
	var axis := b - a
	var len := axis.length()
	if len < 1e-5:
		return
	var dir := axis / len
	var ref := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var u := dir.cross(ref).normalized()
	var v := dir.cross(u).normalized()
	var rb := r if r2 < 0.0 else r2
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := u * cos(a0) + v * sin(a0)
		var o1 := u * cos(a1) + v * sin(a1)
		var tl := tile_of(key)
		var u0 := float(i) / seg * TAU * r / tl
		var u1 := float(i + 1) / seg * TAU * r / tl
		quad(key, a + o1 * r, a + o0 * r, b + o0 * rb, b + o1 * rb,
			[Vector2(u1, 0), Vector2(u0, 0), Vector2(u0, -len / tl), Vector2(u1, -len / tl)], [], col)
		if caps:
			tri(key, b, b + o0 * rb, b + o1 * rb, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1), col)
			tri(key, a, a + o1 * r, a + o0 * r, Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1), col)


## Delikli duvar. origin: sol-alt köşe, right/up birim vektörler, w/h boyut.
## holes: Rect2 dizisi (duvar yerel koordinatı, y yukarı). Delik kenarlarına derinlik (reveal) ekler.
## u0/v0: UV başlangıç kaydırması (metre).
func wall(key: String, origin: Vector3, right: Vector3, up: Vector3, w: float, h: float,
		holes: Array = [], reveal_key := "", reveal_depth := 0.22, u0 := 0.0, v0 := 0.0, col = null) -> void:
	var tl := tile_of(key)
	var n := right.cross(up)
	var xs := [0.0, w]
	var ys := [0.0, h]
	for r in holes:
		var rr: Rect2 = r
		xs.append(clampf(rr.position.x, 0.0, w))
		xs.append(clampf(rr.end.x, 0.0, w))
		ys.append(clampf(rr.position.y, 0.0, h))
		ys.append(clampf(rr.end.y, 0.0, h))
	xs.sort()
	ys.sort()
	xs = _uniq(xs)
	ys = _uniq(ys)
	for yi in ys.size() - 1:
		var y0: float = ys[yi]
		var y1: float = ys[yi + 1]
		var run_start := -1.0
		for xi in xs.size() - 1:
			var x0: float = xs[xi]
			var x1: float = xs[xi + 1]
			var cx := (x0 + x1) * 0.5
			var cy := (y0 + y1) * 0.5
			var inside := false
			for r in holes:
				if (r as Rect2).has_point(Vector2(cx, cy)):
					inside = true
					break
			if not inside and run_start < 0.0:
				run_start = x0
			if (inside or xi == xs.size() - 2) and run_start >= 0.0:
				var xe: float = x0 if inside else x1
				_wall_cell(key, origin, right, up, run_start, xe, y0, y1, tl, u0, v0, col)
				run_start = -1.0
	if reveal_key != "":
		for r in holes:
			var rr: Rect2 = r
			var bl := origin + right * rr.position.x + up * rr.position.y
			var br := origin + right * rr.end.x + up * rr.position.y
			var tr := origin + right * rr.end.x + up * rr.end.y
			var tlp := origin + right * rr.position.x + up * rr.end.y
			var d := -n * reveal_depth
			var rt := tile_of(reveal_key)
			# alt (pencere içi denizlik), üst, sol, sağ - normaller deliğin ortasına bakar
			planar_quad(reveal_key, bl + d, br + d, br, bl, col, rt)
			planar_quad(reveal_key, tlp, tr, tr + d, tlp + d, col, rt)
			planar_quad(reveal_key, bl + d, bl, tlp, tlp + d, col, rt)
			planar_quad(reveal_key, br, br + d, tr + d, tr, col, rt)


func _wall_cell(key: String, o: Vector3, right: Vector3, up: Vector3, x0: float, x1: float,
		y0: float, y1: float, tl: float, u0: float, v0: float, col) -> void:
	if x1 - x0 < 1e-4 or y1 - y0 < 1e-4:
		return
	var p0 := o + right * x0 + up * y0
	var p1 := o + right * x1 + up * y0
	var p2 := o + right * x1 + up * y1
	var p3 := o + right * x0 + up * y1
	quad(key, p0, p1, p2, p3, [
		Vector2(u0 + x0, -(v0 + y0)) / tl, Vector2(u0 + x1, -(v0 + y0)) / tl,
		Vector2(u0 + x1, -(v0 + y1)) / tl, Vector2(u0 + x0, -(v0 + y1)) / tl], [], col)


func _uniq(a: Array) -> Array:
	var out := []
	for x in a:
		if out.is_empty() or absf(x - out[-1]) > 1e-4:
			out.append(x)
	return out


## Kaba küre (bitki tepeleri, meyve, lamba glob).
func sphere(key: String, c: Vector3, r: Vector3, seg := 8, rings := 5, col = null) -> void:
	for j in rings:
		var t0 := PI * j / rings - PI * 0.5
		var t1 := PI * (j + 1) / rings - PI * 0.5
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p00 := c + Vector3(cos(t0) * cos(a0) * r.x, sin(t0) * r.y, cos(t0) * sin(a0) * r.z)
			var p10 := c + Vector3(cos(t0) * cos(a1) * r.x, sin(t0) * r.y, cos(t0) * sin(a1) * r.z)
			var p11 := c + Vector3(cos(t1) * cos(a1) * r.x, sin(t1) * r.y, cos(t1) * sin(a1) * r.z)
			var p01 := c + Vector3(cos(t1) * cos(a0) * r.x, sin(t1) * r.y, cos(t1) * sin(a0) * r.z)
			var uvs := [Vector2(float(i) / seg, float(j) / rings), Vector2(float(i + 1) / seg, float(j) / rings),
				Vector2(float(i + 1) / seg, float(j + 1) / rings), Vector2(float(i) / seg, float(j + 1) / rings)]
			# dışa bakan normal için sıra: p00, p01, p11, p10 (saat yönünde dışarıdan)
			_sphere_quad(key, p00, p10, p11, p01, uvs, c, col)


func _sphere_quad(key: String, a: Vector3, b: Vector3, cc: Vector3, d: Vector3, uvs: Array, center: Vector3, col) -> void:
	var s := _surf(key)
	var base: int = s["v"].size()
	var colr: Color = color if col == null else col
	var pts := [a, b, cc, d]
	for k in 4:
		var p: Vector3 = pts[k]
		var n := (p - center).normalized()
		var t := Vector3.UP.cross(n).normalized()
		if t.length_squared() < 0.1:
			t = Vector3.RIGHT
		s["v"].append(p)
		s["n"].append(n)
		s["t"].append_array([t.x, t.y, t.z, 1.0])
		s["uv"].append(uvs[k])
		s["uv2"].append(Vector2(p.y - base_y, 0.0))
		s["c"].append(colr)
	var fn := (b - a).cross(d - a)
	if fn.dot(a - center) > 0.0:
		s["i"].append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	else:
		s["i"].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## Malzeme kütüphanesi ile ArrayMesh oluşturur.
## Yaprak kartları: bir elipsoidin kabuğuna rastgele yönlü kare kartlar (alfa dokulu taç için)
func leaf_cards(key: String, center: Vector3, radii: Vector3, n: int, size: float, rng: RandomNumberGenerator) -> void:
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1))
		if d.length() < 0.05:
			d = Vector3.UP
		d = d.normalized()
		var r := pow(rng.randf(), 0.35)
		var p := center + Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * r
		var nrm := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1), rng.randf_range(-1, 1)).normalized()
		nrm = (nrm + d * 0.8).normalized()
		var t := nrm.cross(Vector3.UP if absf(nrm.y) < 0.95 else Vector3.RIGHT).normalized()
		var b := nrm.cross(t)
		var rot := rng.randf() * TAU
		var tt := t * cos(rot) + b * sin(rot)
		var bb := nrm.cross(tt)
		var hs := size * rng.randf_range(0.75, 1.25) * 0.5
		var p0 := p - tt * hs - bb * hs
		var p1 := p + tt * hs - bb * hs
		var p2 := p + tt * hs + bb * hs
		var p3 := p - tt * hs + bb * hs
		quad(key, p0, p1, p2, p3, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


func commit(lib) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in _s:
		var s: Dictionary = _s[key]
		if s["i"].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s["v"]
		arr[Mesh.ARRAY_NORMAL] = s["n"]
		arr[Mesh.ARRAY_TANGENT] = s["t"]
		arr[Mesh.ARRAY_TEX_UV] = s["uv"]
		arr[Mesh.ARRAY_TEX_UV2] = s["uv2"]
		arr[Mesh.ARRAY_COLOR] = s["c"]
		arr[Mesh.ARRAY_INDEX] = s["i"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, lib.get_material(key))
	return mesh


func clear() -> void:
	_s.clear()
