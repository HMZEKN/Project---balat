class_name Minimap
extends Control
## Basit, ucuz mini harita: bina tabanları, yokuş, meydan, sahil ve oyuncu oku.
## Ek kamera kullanmaz (mobilde performans için 2B çizim).

var player_pos := Vector3.ZERO
var player_yaw := 0.0
var footprints: Array = []   # her biri PackedVector2Array (dünya XZ)
var shops: Array = []        # Vector2 (dünya XZ)
var street_line := PackedVector2Array()
var alley_lines: Array = []   # [başlangıç, bitiş] (dünya x,z)
var scale_m := 1.35          # piksel / metre
var _bg := Color(0.08, 0.09, 0.1, 0.62)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Dünyadan çizim verisini toplar (kurulum bittikten sonra bir kez)
func collect(buildings_root: Node3D, terrain: Terrain, z_top: float, z_bot: float) -> void:
	footprints.clear()
	shops.clear()
	for b in buildings_root.get_children():
		if not b.has_meta("info"):
			continue
		var info: Dictionary = b.get_meta("info")
		var w: float = info["width"]
		var d: float = info["depth"]
		var xf: Transform3D = (b as Node3D).global_transform
		var pts := PackedVector2Array()
		for c: Vector3 in [Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, -d), Vector3(0, 0, -d)]:
			var p: Vector3 = xf * c
			pts.append(Vector2(p.x, p.z))
		footprints.append(pts)
		if not (info.get("business", {}) as Dictionary).is_empty():
			var c2: Vector3 = xf * Vector3(w * 0.5, 0, 0.5)
			shops.append(Vector2(c2.x, c2.z))
	alley_lines.clear()
	for a: Dictionary in SideStreetBuilder.ALLEYS:
		var zm := (float(a["za"]) + float(a["zb"])) * 0.5
		var sd: float = a["side"]
		var n := terrain.street_normal(zm) * sd
		var o := terrain.street_point(zm)
		var e := o + n * (StreetBuilder.FACADE + float(a["length"]))
		alley_lines.append([Vector2(o.x, o.z), Vector2(e.x, e.z)])
	street_line.clear()
	var z := z_top
	while z <= z_bot:
		street_line.append(Vector2(terrain.street_center_x(z), z))
		z += 4.0


func _w2m(p: Vector2) -> Vector2:
	# harita oyuncuya göre döner: yukarısı bakış yönü
	var rel := p - Vector2(player_pos.x, player_pos.z)
	rel = rel.rotated(player_yaw)
	return size * 0.5 + rel * scale_m


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = _bg
	sb.set_corner_radius_all(18)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	# deniz (z >= 66)
	var sea := PackedVector2Array()
	for q: Vector2 in [Vector2(-400, 66), Vector2(400, 66), Vector2(400, 600), Vector2(-400, 600)]:
		sea.append(_w2m(q))
	draw_colored_polygon(sea, Color(0.18, 0.35, 0.45, 0.85))
	# sahil yolu ve meydan
	_rect_world(Rect2(-120, 45.84, 240, 7.2), Color(0.32, 0.32, 0.34, 0.9))
	_rect_world(Rect2(-16.5, 31.5, 33, 12.5), Color(0.55, 0.5, 0.42, 0.9))
	_rect_world(Rect2(76, 20, 44, 23.8), Color(0.3, 0.5, 0.28, 0.9))
	_rect_world(Rect2(30, 66, 16, 26), Color(0.5, 0.4, 0.3, 0.9))
	if street_line.size() > 1:
		var pl := PackedVector2Array()
		for p in street_line:
			pl.append(_w2m(p))
		draw_polyline(pl, Color(0.55, 0.5, 0.42, 0.95), 7.6 * scale_m, true)
		for al in alley_lines:
			draw_line(_w2m(al[0]), _w2m(al[1]), Color(0.55, 0.5, 0.42, 0.95), 3.6 * scale_m, true)
	for fp in footprints:
		var poly := PackedVector2Array()
		for p in fp:
			poly.append(_w2m(p))
		draw_colored_polygon(poly, Color(0.78, 0.72, 0.62, 0.92))
	for s in shops:
		draw_circle(_w2m(s), 3.5, Color(0.95, 0.6, 0.2))
	# oyuncu oku
	var a := PackedVector2Array([c + Vector2(0, -11), c + Vector2(7, 8), c + Vector2(0, 4), c + Vector2(-7, 8)])
	draw_colored_polygon(a, Color(1, 1, 1))
	var bd := StyleBoxFlat.new()
	bd.draw_center = false
	bd.border_color = Color(1, 1, 1, 0.4)
	bd.set_border_width_all(2)
	bd.set_corner_radius_all(18)
	draw_style_box(bd, Rect2(Vector2.ZERO, size))
	# kuzey işareti
	var n := Vector2(0, -1).rotated(player_yaw) * (size.x * 0.5 - 14) + c
	draw_string(get_theme_default_font(), n + Vector2(-6, 7), "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.85, 0.5))


func _rect_world(r: Rect2, col: Color) -> void:
	var poly := PackedVector2Array()
	for q: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
		poly.append(_w2m(q))
	draw_colored_polygon(poly, col)
