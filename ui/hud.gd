class_name Hud
extends Control
## Oyun içi dokunmatik arayüz (çoklu dokunuş):
## sol yarı: yüzen joystick, sağ yarı: sürükleyerek bakış,
## butonlar: Koş, Zıpla, Eğil, Duraklat. Üstte saat, hava durumu, mini harita.

signal pause_pressed

var player: Player
var minimap: Minimap
var _clock: Label
var _weather: Label
var _fps: Label
var _joy_touch := -1
var _joy_origin := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _look_touch := -1
var _look_last := Vector2.ZERO
var _buttons := {}   # ad -> {rect, label, toggled}
var _btn_touch := {} # dokunuş indeksi -> buton adı
const JOY_RADIUS := 110.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.position = Vector2(24, 16)
	top.add_theme_constant_override("separation", 18)
	add_child(top)
	_clock = _pill_label(top)
	_weather = _pill_label(top)
	_fps = _pill_label(top)
	_fps.visible = false
	minimap = Minimap.new()
	minimap.size = Vector2(230, 230)
	add_child(minimap)
	resized.connect(_layout)
	_layout()


func _pill_label(parent: Control) -> Label:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.42)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 24)
	p.add_child(l)
	parent.add_child(p)
	return l


func _layout() -> void:
	var s := size
	if s.x <= 0:
		return
	var r := 62.0
	_buttons = {
		"pause": {"rect": Rect2(s.x - 96, 18, 76, 64), "label": "II", "toggle": false},
		"jump": {"rect": Rect2(s.x - 190, s.y - 200, r * 2, r * 2), "label": "ZIPLA", "toggle": false},
		"run": {"rect": Rect2(s.x - 330, s.y - 150, r * 2, r * 2), "label": "KOŞ", "toggle": true},
		"crouch": {"rect": Rect2(s.x - 190, s.y - 360, r * 2, r * 2), "label": "EĞİL", "toggle": true},
	}
	minimap.position = Vector2(s.x - 96 - 20 - 230, 14)
	queue_redraw()


func _process(_delta: float) -> void:
	_clock.text = "%s  %s%s" % [GameClock.time_text(), GameClock.period_name(), "  (durdu)" if GameClock.paused else ""]
	_weather.text = WeatherState.name_text()
	_fps.visible = bool(Settings.get_value("graphics/show_fps"))
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if player:
		player.running = _is_on("run")
		var want_crouch := _is_on("crouch")
		if want_crouch != player.crouching:
			player.set_crouch(want_crouch)
			if player.crouching != want_crouch:
				_buttons["crouch"]["on"] = player.crouching
		minimap.player_pos = player.global_position
		minimap.player_yaw = player.yaw
	queue_redraw()


func _is_on(name: String) -> bool:
	return _buttons.has(name) and bool(_buttons[name].get("on", false))


func reset_controls() -> void:
	_joy_touch = -1
	_look_touch = -1
	_btn_touch.clear()
	for k in _buttons:
		_buttons[k]["on"] = false
		_buttons[k]["down"] = false
	if player:
		player.move_input = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if not visible or player == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var p := _to_local(t.position)
		if t.pressed:
			for name in _buttons:
				var b: Dictionary = _buttons[name]
				if (b["rect"] as Rect2).grow(10).has_point(p):
					_btn_touch[t.index] = name
					b["down"] = true
					_press(name)
					get_viewport().set_input_as_handled()
					return
			if minimap.get_rect().has_point(p):
				return
			if p.x < size.x * 0.42 and _joy_touch == -1:
				_joy_touch = t.index
				_joy_origin = p
				_joy_pos = p
			elif _look_touch == -1:
				_look_touch = t.index
				_look_last = p
		else:
			if _btn_touch.has(t.index):
				_buttons[_btn_touch[t.index]]["down"] = false
				_btn_touch.erase(t.index)
			if t.index == _joy_touch:
				_joy_touch = -1
				player.move_input = Vector2.ZERO
			if t.index == _look_touch:
				_look_touch = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		var p := _to_local(d.position)
		if d.index == _joy_touch:
			var v := p - _joy_origin
			if v.length() > JOY_RADIUS:
				# joystick parmağı takip eder
				_joy_origin = p - v.normalized() * JOY_RADIUS
				v = p - _joy_origin
			_joy_pos = p
			var n := v / JOY_RADIUS
			# küçük ölü bölge
			if n.length() < 0.12:
				n = Vector2.ZERO
			player.move_input = Vector2(n.x, -n.y)
		elif d.index == _look_touch:
			player.look((p - _look_last) * (1280.0 / maxf(size.x, 1.0)) * 1.4)
			_look_last = p


func _to_local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _press(name: String) -> void:
	var b: Dictionary = _buttons[name]
	if b["toggle"]:
		b["on"] = not bool(b.get("on", false))
	match name:
		"jump":
			player.request_jump()
		"pause":
			pause_pressed.emit()


func _draw() -> void:
	# joystick
	if _joy_touch != -1:
		draw_circle(_joy_origin, JOY_RADIUS, Color(1, 1, 1, 0.1))
		draw_arc(_joy_origin, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
		draw_circle(_joy_pos, 46, Color(1, 1, 1, 0.45))
	else:
		var hint := Vector2(200, size.y - 190)
		draw_arc(hint, JOY_RADIUS * 0.8, 0, TAU, 48, Color(1, 1, 1, 0.18), 3.0, true)
		draw_circle(hint, 34, Color(1, 1, 1, 0.16))
	var font := get_theme_default_font()
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		var r: Rect2 = b["rect"]
		var on := bool(b.get("on", false)) or bool(b.get("down", false))
		var bg := Color(0.95, 0.72, 0.35, 0.6) if on else Color(0, 0, 0, 0.38)
		if name == "pause":
			draw_rect(r, bg, true)
		else:
			draw_circle(r.get_center(), r.size.x * 0.5, bg)
			draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.5, true)
		var fs := 22 if name != "pause" else 30
		var txt: String = b["label"]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, r.get_center() + Vector2(-tw * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
