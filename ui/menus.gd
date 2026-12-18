class_name Menus
extends Control
## Ana menü, duraklatma menüsü ve ayar ekranları (hepsi Türkçe).
## Ana menünün arkasında canlı sinematik kamera döner (main.gd).

signal enter_pressed
signal resume_pressed
signal main_menu_pressed
signal reset_pressed

var _screens := {}
var _back_target := "main"
var _title: Control
var in_game := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = ThemeFactory.make()
	_build_title()
	_screens["main"] = _screen_main()
	_screens["pause"] = _screen_pause()
	_screens["settings"] = _screen_settings()
	_screens["graphics"] = _screen_graphics()
	_screens["controls"] = _screen_controls()
	_screens["time"] = _screen_time()
	show_screen("main")


func _build_title() -> void:
	var v := VBoxContainer.new()
	v.position = Vector2(70, 60)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Label.new()
	t.text = "PROJECT BALAT"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	t.add_theme_constant_override("shadow_offset_x", 2)
	t.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(t)
	var s := Label.new()
	s.text = "İstanbul  ·  Haliç kıyısında bir mahalle"
	s.add_theme_font_size_override("font_size", 26)
	s.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	s.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	s.add_theme_constant_override("shadow_offset_x", 1)
	s.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(s)
	add_child(v)
	_title = v


func show_screen(name: String) -> void:
	for k in _screens:
		(_screens[k] as Control).visible = k == name
	_title.visible = name == "main"
	visible = true
	var scr: Control = _screens[name]
	var first := _first_button(scr)
	if first:
		first.grab_focus.call_deferred()


func _first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button:
			return c
		var r := _first_button(c)
		if r:
			return r
	return null


func _panel(anchor_left: bool, width := 560.0) -> VBoxContainer:
	var p := PanelContainer.new()
	if anchor_left:
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		p.offset_left = 70
		p.offset_right = 70 + width
		p.offset_top = 70
		p.offset_bottom = 70
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
	else:
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		p.custom_minimum_size = Vector2(width, 0)
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(width - 52, 0)
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	sc.add_child(v)
	p.set_meta("vbox", v)
	p.set_meta("scroll", sc)
	return v


func _fit(v: VBoxContainer, max_h := 560.0) -> void:
	var sc := v.get_parent() as ScrollContainer
	sc.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, max_h)


func _button(v: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 66)
	b.pressed.connect(cb)
	v.add_child(b)
	return b


func _header(v: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.55))
	v.add_child(l)


func _slider(v: Control, text: String, mn: float, mx: float, step: float, value: float, fmt: String, cb: Callable) -> HSlider:
	var row := VBoxContainer.new()
	var l := Label.new()
	l.text = text + ": " + fmt % value
	l.add_theme_font_size_override("font_size", 24)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 44)
	s.value_changed.connect(func(x: float):
		l.text = text + ": " + fmt % x
		cb.call(x))
	row.add_child(s)
	v.add_child(row)
	return s


func _check(v: Control, text: String, value: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = value
	c.custom_minimum_size = Vector2(0, 56)
	c.toggled.connect(cb)
	v.add_child(c)
	return c


func _back(v: Control) -> void:
	_button(v, "Geri", func(): show_screen(_back_target))


func _root_of(v: Control) -> Control:
	return v.get_parent().get_parent() as Control


func _screen_main() -> Control:
	var v := _panel(true, 470)
	_button(v, "Mahalleye Gir", func(): enter_pressed.emit())
	_button(v, "Ayarlar", func(): _open("settings", "main"))
	_button(v, "Grafik Ayarları", func(): _open("graphics", "main"))
	_button(v, "Kontroller", func(): _open("controls", "main"))
	_button(v, "Çıkış", func(): get_tree().quit())
	_fit(v)
	return _root_of(v)


func _screen_pause() -> Control:
	var v := _panel(false, 560)
	_header(v, "Duraklatıldı")
	_button(v, "Devam Et", func(): resume_pressed.emit())
	_button(v, "Saat ve Hava Durumu", func(): _open("time", "pause"))
	_button(v, "Ayarlar", func(): _open("settings", "pause"))
	_button(v, "Grafik Ayarları", func(): _open("graphics", "pause"))
	_button(v, "Takıldım: Başlangıca Dön", func(): reset_pressed.emit())
	_button(v, "Ana Menü", func(): main_menu_pressed.emit())
	_fit(v)
	return _root_of(v)


func _open(name: String, back: String) -> void:
	_back_target = back
	show_screen(name)


func _screen_settings() -> Control:
	var v := _panel(false, 640)
	_header(v, "Ayarlar")
	_slider(v, "Bakış hassasiyeti", 0.3, 3.0, 0.05, float(Settings.get_value("controls/sensitivity")), "%.2f",
		func(x): Settings.set_value("controls/sensitivity", x))
	_check(v, "Dikey bakışı ters çevir", bool(Settings.get_value("controls/invert_y")),
		func(x): Settings.set_value("controls/invert_y", x))
	_slider(v, "Görüş açısı (FOV)", 55.0, 95.0, 1.0, float(Settings.get_value("view/fov")), "%d°",
		func(x): Settings.set_value("view/fov", x))
	_check(v, "Yürürken kafa sallanması", bool(Settings.get_value("view/head_bob")),
		func(x): Settings.set_value("view/head_bob", x))
	_slider(v, "Ses düzeyi", 0.0, 1.0, 0.05, float(Settings.get_value("audio/master")), "%.2f",
		func(x): Settings.set_value("audio/master", x))
	_slider(v, "Ortam sesleri (rüzgâr, deniz, yağmur)", 0.0, 1.0, 0.05, float(Settings.get_value("audio/ambience")), "%.2f",
		func(x): Settings.set_value("audio/ambience", x))
	_back(v)
	_fit(v)
	return _root_of(v)


func _screen_graphics() -> Control:
	var v := _panel(false, 640)
	_header(v, "Grafik Ayarları")
	var info := Label.new()
	info.add_theme_font_size_override("font_size", 22)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for i in Settings.QUALITY_NAMES.size():
		var b := Button.new()
		b.text = Settings.QUALITY_NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = Settings.quality() == i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 62)
		b.add_theme_font_size_override("font_size", 22)
		var qi := i
		b.pressed.connect(func():
			Settings.set_value("graphics/quality", qi)
			info.text = _quality_info(qi))
		row.add_child(b)
	v.add_child(row)
	info.text = _quality_info(Settings.quality())
	v.add_child(info)
	_slider(v, "Çözünürlük ölçeği (0 = kaliteye göre)", 0.0, 1.0, 0.05, float(Settings.get_value("graphics/render_scale")), "%.2f",
		func(x): Settings.set_value("graphics/render_scale", x))
	_check(v, "Dinamik çözünürlük (FPS düşünce otomatik)", bool(Settings.get_value("graphics/dynamic_resolution")),
		func(x): Settings.set_value("graphics/dynamic_resolution", x))
	_check(v, "FPS göster", bool(Settings.get_value("graphics/show_fps")),
		func(x): Settings.set_value("graphics/show_fps", x))
	_back(v)
	_fit(v)
	return _root_of(v)


func _quality_info(q: int) -> String:
	return [
		"Düşük: %60 çözünürlük, kısa gölge mesafesi, az lamba ışığı, kısa detay mesafesi.",
		"Orta: %75 çözünürlük, yumuşak gölgeler, parlama efekti. Redmi Note 12S için önerilen.",
		"Yüksek: %90 çözünürlük, uzun gölge mesafesi, 2x MSAA, daha çok lamba.",
		"Ultra: tam çözünürlük, 4 kademeli gölge, 4x MSAA. Güçlü cihazlar için.",
	][q]


func _screen_controls() -> Control:
	var v := _panel(false, 700)
	_header(v, "Kontroller")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 24)
	l.text = "Ekranın sol tarafına dokunup sürükle: yürü (joystick parmağın değdiği yerde çıkar).\n" \
		+ "Sağ tarafta sürükle: etrafa bak.\n" \
		+ "KOŞ: koşmayı açar/kapatır (5 m/s). Yürüyüş 1,5 m/s.\n" \
		+ "ZIPLA: zıplar.  EĞİL: eğilmeyi açar/kapatır.\n" \
		+ "II: oyunu duraklatır. Saat, hava durumu ve ayarlar oradadır.\n" \
		+ "Bir yere takılırsan: Duraklat > Takıldım: Başlangıca Dön.\n\n" \
		+ "Bilgisayarda: W A S D yürü, Shift koş, Boşluk zıpla, C eğil, fareyle bak (ekrana tıkla)."
	v.add_child(l)
	_back(v)
	_fit(v)
	return _root_of(v)


func _screen_time() -> Control:
	var v := _panel(false, 660)
	_header(v, "Saat ve Hava Durumu")
	var hs := _slider(v, "Saat", 0.0, 23.99, 0.05, GameClock.hour, "%.1f",
		func(x): GameClock.set_hour(x))
	_check(v, "Saati durdur", GameClock.paused, func(x): GameClock.set_paused(x))
	var l := Label.new()
	l.text = "Gün süresi: 30 gerçek dakika"
	l.add_theme_font_size_override("font_size", 22)
	v.add_child(l)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for i in WeatherState.NAMES.size():
		var b := Button.new()
		b.text = WeatherState.NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = WeatherState.kind == i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 60)
		var k := i
		b.pressed.connect(func(): WeatherState.set_kind(k))
		grid.add_child(b)
	v.add_child(grid)
	_back(v)
	_fit(v, 600)
	var root := _root_of(v)
	root.visibility_changed.connect(func(): hs.set_value_no_signal(GameClock.hour))
	return root
