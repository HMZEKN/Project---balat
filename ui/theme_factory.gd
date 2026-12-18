class_name ThemeFactory
extends RefCounted
## Arayüz teması kodla üretilir (yarı saydam koyu paneller, büyük dokunmatik butonlar).


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 26
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.06, 0.06, 0.07, 0.78)
	panel.set_corner_radius_all(18)
	panel.set_content_margin_all(26)
	t.set_stylebox("panel", "PanelContainer", panel)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(1, 1, 1, 0.08)
	n.border_color = Color(1, 1, 1, 0.18)
	n.set_border_width_all(2)
	n.set_corner_radius_all(14)
	n.set_content_margin_all(16)
	n.content_margin_left = 30
	n.content_margin_right = 30
	var hv := n.duplicate() as StyleBoxFlat
	hv.bg_color = Color(1, 1, 1, 0.16)
	var pr := n.duplicate() as StyleBoxFlat
	pr.bg_color = Color(0.85, 0.62, 0.25, 0.55)
	pr.border_color = Color(0.95, 0.75, 0.4, 0.9)
	var fo := n.duplicate() as StyleBoxFlat
	fo.border_color = Color(0.95, 0.75, 0.4, 0.9)
	for s: String in ["normal", "disabled"]:
		t.set_stylebox(s, "Button", n)
	t.set_stylebox("hover", "Button", hv)
	t.set_stylebox("pressed", "Button", pr)
	t.set_stylebox("hover_pressed", "Button", pr)
	t.set_stylebox("focus", "Button", fo)
	t.set_color("font_color", "Button", Color(0.95, 0.94, 0.9))
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_color", "Label", Color(0.95, 0.94, 0.9))
	t.set_font_size("font_size", "Button", 28)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.95, 0.75, 0.4)
	grab.set_corner_radius_all(6)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(1, 1, 1, 0.18)
	sl.set_corner_radius_all(6)
	sl.content_margin_top = 6
	sl.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	t.set_icon("grabber", "HSlider", _circle(34, Color(1, 1, 1)))
	t.set_icon("grabber_highlight", "HSlider", _circle(38, Color(1, 0.9, 0.7)))
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(1, 1, 1, 0.12)
	pb_bg.set_corner_radius_all(8)
	var pb_fg := StyleBoxFlat.new()
	pb_fg.bg_color = Color(0.95, 0.75, 0.4)
	pb_fg.set_corner_radius_all(8)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fg)
	return t


static func _circle(size: int, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)
