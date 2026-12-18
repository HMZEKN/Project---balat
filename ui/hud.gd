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
var photo_mode := false
var _filter_idx := 0
var _filter_rect: ColorRect
var _flash := 0.0
var _toast := ""
var _toast_t := 0.0
var _capturing := false
var _top: HBoxContainer
const FILTERS := ["Normal", "Siyah-Beyaz", "Sepya", "Sıcak", "Soğuk"]
const FILTER_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform int mode = 0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	if (mode == 1) { c = vec3(l) * 1.05; }
	else if (mode == 2) { c = vec3(l * 1.07 + 0.05, l * 0.88 + 0.02, l * 0.64); }
	else if (mode == 3) { c = c * vec3(1.08, 1.0, 0.85) + vec3(0.03, 0.012, 0.0); }
	else if (mode == 4) { c = c * vec3(0.9, 0.98, 1.1) + vec3(0.0, 0.0, 0.02); }
	vec2 d = SCREEN_UV - 0.5;
	COLOR = vec4(c * (1.0 - dot(d, d) * 0.8), 1.0);
}
"""
var _btn_touch := {} # dokunuş indeksi -> buton adı
const JOY_RADIUS := 110.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# fotoğraf filtresi: HUD'un altındaki ayrı katman (fotoğrafa da girer)
	var fl := CanvasLayer.new()
	fl.layer = 4
	add_child(fl)
	_filter_rect = ColorRect.new()
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FILTER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_filter_rect.material = mat
	_filter_rect.visible = false
	fl.add_child(_filter_rect)
	var top := HBoxContainer.new()
	_top = top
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
	if photo_mode:
		_buttons = {
			"exit": {"rect": Rect2(s.x - 130, 18, 110, 64), "label": "ÇIK", "toggle": false},
			"filter": {"rect": Rect2(s.x - 330, 18, 180, 64), "label": FILTERS[_filter_idx], "toggle": false},
			"shutter": {"rect": Rect2(s.x - 210, s.y * 0.5 - 76, 152, 152), "label": "ÇEK", "toggle": false},
			"zin": {"rect": Rect2(s.x - 180, s.y * 0.5 - 200, 92, 92), "label": "+", "toggle": false},
			"zout": {"rect": Rect2(s.x - 180, s.y * 0.5 + 108, 92, 92), "label": "−", "toggle": false},
		}
		queue_redraw()
		return
	_buttons = {
		"pause": {"rect": Rect2(s.x - 96, 18, 76, 64), "label": "II", "toggle": false},
		"photo": {"rect": Rect2(s.x - 96, 94, 76, 56), "label": "FOTO", "toggle": false},
		"jump": {"rect": Rect2(s.x - 190, s.y - 200, r * 2, r * 2), "label": "ZIPLA", "toggle": false},
		"run": {"rect": Rect2(s.x - 330, s.y - 150, r * 2, r * 2), "label": "KOŞ", "toggle": true},
		"crouch": {"rect": Rect2(s.x - 190, s.y - 360, r * 2, r * 2), "label": "EĞİL", "toggle": true},
	}
	minimap.position = Vector2(s.x - 96 - 20 - 230, 14)
	queue_redraw()


func _process(_delta: float) -> void:
	_flash = maxf(_flash - _delta * 2.5, 0.0)
	_toast_t = maxf(_toast_t - _delta, 0.0)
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
			if minimap.visible and minimap.get_rect().has_point(p):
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
		"photo":
			enter_photo()
		"exit":
			exit_photo()
		"shutter":
			take_photo()
		"filter":
			set_filter((_filter_idx + 1) % FILTERS.size())
		"zin":
			if player:
				player.camera.fov = maxf(player.camera.fov - 8.0, 20.0)
		"zout":
			if player:
				player.camera.fov = minf(player.camera.fov + 8.0, float(Settings.get_value("view/fov")))


## Fotoğraf modu: arayüz gizlenir, filtre ve yakınlaştırma seçilir, ÇEK ile kaydedilir.
func enter_photo() -> void:
	photo_mode = true
	_top.visible = false
	minimap.visible = false
	reset_controls()
	_layout()


func exit_photo() -> void:
	photo_mode = false
	_top.visible = true
	minimap.visible = true
	set_filter(0)
	if player:
		player.camera.fov = float(Settings.get_value("view/fov"))
	reset_controls()
	_layout()


func set_filter(i: int) -> void:
	_filter_idx = i
	_filter_rect.visible = i != 0
	(_filter_rect.material as ShaderMaterial).set_shader_parameter("mode", i)
	if _buttons.has("filter"):
		_buttons["filter"]["label"] = FILTERS[i]


func take_photo() -> void:
	if _capturing:
		return
	_capturing = true
	visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	visible = true
	_capturing = false
	if img == null:
		_show_toast("Fotoğraf çekilemedi")
		return
	DirAccess.make_dir_recursive_absolute("user://photos")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "user://photos/balat_%s.png" % stamp
	if img.save_png(path) == OK:
		_flash = 1.0
		_show_toast("Fotoğraf kaydedildi")
	else:
		_show_toast("Fotoğraf kaydedilemedi")


func _show_toast(t: String) -> void:
	_toast = t
	_toast_t = 2.5


func _draw() -> void:
	# joystick
	if _joy_touch != -1:
		draw_circle(_joy_origin, JOY_RADIUS, Color(1, 1, 1, 0.1))
		draw_arc(_joy_origin, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
		draw_circle(_joy_pos, 46, Color(1, 1, 1, 0.45))
	elif not photo_mode:
		var hint := Vector2(200, size.y - 190)
		draw_arc(hint, JOY_RADIUS * 0.8, 0, TAU, 48, Color(1, 1, 1, 0.18), 3.0, true)
		draw_circle(hint, 34, Color(1, 1, 1, 0.16))
	var font := get_theme_default_font()
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		var r: Rect2 = b["rect"]
		var on := bool(b.get("on", false)) or bool(b.get("down", false))
		var bg := Color(0.95, 0.72, 0.35, 0.6) if on else Color(0, 0, 0, 0.38)
		if name in ["pause", "photo", "exit", "filter"]:
			draw_rect(r, bg, true)
		else:
			draw_circle(r.get_center(), r.size.x * 0.5, bg)
			draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.5, true)
		var fs := 30 if name in ["pause", "shutter", "zin", "zout"] else 22
		var txt: String = b["label"]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, r.get_center() + Vector2(-tw * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash * 0.8), true)
	if _toast_t > 0.0:
		var tf := get_theme_default_font()
		var tw2 := tf.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var tr := Rect2(size.x * 0.5 - tw2 * 0.5 - 22, 24, tw2 + 44, 52)
		draw_rect(tr, Color(0, 0, 0, 0.55 * minf(_toast_t, 1.0)), true)
		draw_string(tf, Vector2(size.x * 0.5 - tw2 * 0.5, 59), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, minf(_toast_t, 1.0)))
