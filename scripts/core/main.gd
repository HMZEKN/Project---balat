extends Node
## Uygulama akışı: yükleme (mahalle adım adım kurulur) -> ana menü (canlı sinematik
## kamera) -> oyun (birinci şahıs, dokunmatik HUD) -> duraklatma menüsü.
## "-- --shots" argümanıyla açılırsa gerçek oyundan ekran görüntüleri alıp kapanır.

const DISTRICT := "res://data/districts/balat_v1.json"

var world: Node3D
var lib: MaterialLibrary
var builder: DistrictBuilder
var sky: SkyController
var animator: AmbientAnimator
var audio: AudioManager
var critters: CritterAnimator
var graphics: GraphicsManager
var player: Player
var cine_cam: Camera3D
var hud: Hud
var menus: Menus
var _loading: Control
var _load_bar: ProgressBar
var _load_label: Label
var _total_jobs := 1
var _built := false
var _playing := false
var _cine_t := 0.0
var _shots_mode := false
var build_ms := 0

# menü arkasındaki sinematik kamera yolu: [konum, bakılan nokta]
const CINE := [
	[Vector3(-30, 30, 105), Vector3(0, 6, 20)],
	[Vector3(25, 9, 75), Vector3(-5, 4, 30)],
	[Vector3(4, 4.5, 46), Vector3(0, 6, -10)],
	[Vector3(-2, 7.5, -10), Vector3(2, 2, 40)],
	[Vector3(60, 14, 85), Vector3(0, 4, 40)],
]


func _ready() -> void:
	_shots_mode = "--shots" in OS.get_cmdline_user_args()
	get_tree().quit_on_go_back = false
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	sky = SkyController.new()
	sky.name = "Sky"
	sky.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(sky)
	cine_cam = Camera3D.new()
	cine_cam.name = "CinematicCamera"
	cine_cam.far = 3000.0
	cine_cam.fov = 60.0
	world.add_child(cine_cam)
	cine_cam.position = CINE[0][0]
	cine_cam.look_at(CINE[0][1], Vector3.UP)
	cine_cam.make_current()
	lib = MaterialLibrary.new(Settings.quality())
	builder = DistrictBuilder.new(lib, DISTRICT)
	builder.plan(world)
	_total_jobs = maxi(1, builder.job_count())
	animator = AmbientAnimator.new()
	animator.name = "Animator"
	animator.sky = sky
	add_child(animator)
	audio = AudioManager.new()
	audio.name = "Audio"
	audio.sky = sky
	add_child(audio)
	critters = CritterAnimator.new()
	critters.name = "Critters"
	critters.audio = audio
	add_child(critters)
	graphics = GraphicsManager.new()
	graphics.name = "Graphics"
	graphics.sky = sky
	graphics.animator = animator
	add_child(graphics)
	_build_ui()
	graphics.apply()
	if _shots_mode:
		GameClock.set_paused(true)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = Hud.new()
	hud.name = "Hud"
	hud.visible = false
	hud.pause_pressed.connect(_pause)
	ui.add_child(hud)
	var ml := CanvasLayer.new()
	ml.layer = 10
	ml.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ml)
	menus = Menus.new()
	menus.name = "Menus"
	menus.visible = false
	menus.enter_pressed.connect(_enter)
	menus.resume_pressed.connect(_resume)
	menus.main_menu_pressed.connect(_to_main_menu)
	menus.reset_pressed.connect(func():
		player.reset_to_spawn()
		_resume())
	ml.add_child(menus)
	# yükleme ekranı
	_loading = Control.new()
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.theme = ThemeFactory.make()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.06, 1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(640, 0)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 18)
	var t := Label.new()
	t.text = "PROJECT BALAT"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 56)
	v.add_child(t)
	_load_bar = ProgressBar.new()
	_load_bar.custom_minimum_size = Vector2(0, 22)
	_load_bar.show_percentage = false
	_load_bar.max_value = 1.0
	v.add_child(_load_bar)
	_load_label = Label.new()
	_load_label.text = "Mahalle kuruluyor..."
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label.add_theme_font_size_override("font_size", 24)
	v.add_child(_load_label)
	_loading.add_child(v)
	ml.add_child(_loading)


func _process(delta: float) -> void:
	if not _built:
		_build_step()
		return
	if not _playing and not _shots_mode:
		_update_cine(delta)


func _build_step() -> void:
	var t0 := Time.get_ticks_msec()
	var done := false
	# kare başına ~28 ms iş: yükleme ekranı akıcı kalır
	while Time.get_ticks_msec() - t0 < 28:
		done = builder.step()
		if done:
			break
	build_ms += Time.get_ticks_msec() - t0
	var f := 1.0 - float(builder.job_count()) / float(_total_jobs)
	_load_bar.value = f
	_load_label.text = "Mahalle kuruluyor... %%%d" % int(f * 100.0)
	if done:
		_on_built()


func _on_built() -> void:
	_built = true
	print("BALAT: dünya kuruldu, %d ms (iş süresi), %d kayıt" % [build_ms, Registry.count()])
	player = Player.new()
	player.name = "Player"
	world.add_child(player)
	player.place(builder.spawn)
	hud.player = player
	var broot := world.get_node_or_null("Buildings") as Node3D
	if broot:
		var st: Dictionary = builder.data["streets"][0]
		hud.minimap.collect(broot, builder.terrain, st["z_top"], st["z_bottom"])
	animator.setup(builder.animated, builder.lamps)
	critters.setup(builder.animated)
	animator.viewer = cine_cam
	audio.player = player
	audio.setup_world(world, builder.animated)
	player.footstep.connect(audio.on_footstep)
	graphics.world_root = world
	graphics.apply()
	sky.set_follow(cine_cam)
	_loading.visible = false
	if _shots_mode:
		_run_shots()
	else:
		menus.in_game = false
		menus.show_screen("main")


func _update_cine(delta: float) -> void:
	_cine_t += delta / 14.0
	var n := CINE.size()
	var i := int(floor(_cine_t)) % n
	var j := (i + 1) % n
	var f := smoothstep(0.0, 1.0, fposmod(_cine_t, 1.0))
	# her bölümün ilk kısmında kamera neredeyse durur, sonra sonraki noktaya süzülür
	var pa: Vector3 = CINE[i][0]
	var pb: Vector3 = CINE[j][0]
	var la: Vector3 = CINE[i][1]
	var lb: Vector3 = CINE[j][1]
	var g := smoothstep(0.55, 1.0, f)
	var drift := Vector3(sin(_cine_t * 2.1), 0.0, cos(_cine_t * 1.7)) * 1.2
	cine_cam.position = pa.lerp(pb, g) + drift
	cine_cam.look_at(la.lerp(lb, g), Vector3.UP)


func _enter() -> void:
	_playing = true
	menus.visible = false
	hud.visible = true
	hud.reset_controls()
	player.camera.make_current()
	player.controls_enabled = true
	animator.viewer = player
	sky.set_follow(player)


func _pause() -> void:
	if not _playing:
		return
	get_tree().paused = true
	hud.reset_controls()
	menus.in_game = true
	menus.show_screen("pause")


func _resume() -> void:
	get_tree().paused = false
	menus.visible = false
	hud.reset_controls()


func _to_main_menu() -> void:
	get_tree().paused = false
	_playing = false
	player.controls_enabled = false
	hud.visible = false
	cine_cam.make_current()
	animator.viewer = cine_cam
	sky.set_follow(cine_cam)
	menus.in_game = false
	menus.show_screen("main")


func _unhandled_input(event: InputEvent) -> void:
	# masaüstünde Esc ile duraklat
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and _playing and not get_tree().paused:
		_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _playing and not get_tree().paused:
			_pause()
		elif _playing:
			_resume()
		elif _built:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _playing and not get_tree().paused:
		_pause()


# ---------------------------------------------------------------- ekran görüntüleri

func _shot_cam(pos: Vector3, look: Vector3, fov := 62.0) -> void:
	cine_cam.make_current()
	cine_cam.fov = fov
	cine_cam.position = pos
	cine_cam.look_at(look, Vector3.UP)
	animator.viewer = cine_cam
	sky.set_follow(cine_cam)


func _run_shots() -> void:
	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var sp := builder.spawn.origin
	var eye := Vector3(0, 1.75, 0)
	var list := [
		# ad, saat, hava, kamera konumu, bakış, ui
		["01_menu", 16.5, 1, CINE[0][0], CINE[0][1], "menu"],
		["02_street_day", 15.0, 0, sp + eye, sp + eye + Vector3(0, -0.6, 10), ""],
		["03_street_uphill", 10.0, 1, Vector3(1.2, 0, 22), Vector3(0, 0, -20), "street"],
		["04_square", 16.0, 1, Vector3(9, 0.15, 42.5), Vector3(-12, 2.2, 35), "ground"],
		["05_coast", 16.5, 1, Vector3(-6, 0.15, 60), Vector3(38, 1.5, 76), "ground"],
		["06_pier_view", 11.0, 0, Vector3(45.3, 2.0, 71), Vector3(0, 7, 25), "abs"],
		["07_aerial", 15.5, 1, Vector3(70, 48, 120), Vector3(0, 0, 0), "abs"],
		["08_sunset_coast", 17.7, 1, Vector3(20, 0.15, 59), Vector3(-60, 3, 70), "ground"],
		["09_night_street", 21.5, 0, sp + eye, sp + eye + Vector3(0, -0.6, 10), ""],
		["10_night_coast", 21.5, 0, Vector3(-6, 0.15, 60), Vector3(38, 1.5, 76), "ground"],
		["11_rain_street", 13.0, 3, Vector3(1.2, 0, 22), Vector3(0, 0, -20), "street"],
		["12_fog_square", 9.0, 4, Vector3(9, 0.15, 42.5), Vector3(-12, 2.2, 35), "ground"],
		["13_hud_play", 15.0, 1, Vector3.ZERO, Vector3.ZERO, "hud"],
		["14_park", 16.0, 1, Vector3(88, 0.3, 41), Vector3(100, 3.5, 24), "ground"],
		["15_park_terrace", 11.0, 0, Vector3(108, 2.75, 22), Vector3(60, 0, 60), "ground"],
		["16_plaza_life", 10.5, 1, Vector3(10, 0.15, 41), Vector3(-4, 0.4, 37.5), "ground"],
		["17_photo_mode", 16.8, 1, Vector3.ZERO, Vector3.ZERO, "photo"],
		# ara sokaklar: konum ve bakış sokağın yerel ekseninde (x boyunca, z yanlara)
		["18_alley_stairs", 15.5, 1, Vector3(1.0, 0, -0.6), Vector3(16.0, 2.4, 0.3), "alley:BLT-ST-04"],
		["19_alley_fountain", 11.5, 0, Vector3(2.0, 0, 0.5), Vector3(22.0, 1.0, -0.2), "alley:BLT-ST-03"],
		["20_alley_night", 21.8, 0, Vector3(6.0, 0, 0.6), Vector3(22.0, 1.4, -0.3), "alley:BLT-ST-03"],
	]
	for s in list:
		var name: String = s[0]
		GameClock.set_hour(s[1])
		WeatherState.set_kind(s[2])
		sky.snap_weather()
		menus.visible = false
		hud.visible = false
		var mode: String = s[5]
		var pos: Vector3 = s[3]
		var look: Vector3 = s[4]
		match mode:
			"menu":
				_shot_cam(pos, look, 60.0)
				menus.show_screen("main")
			"hud":
				player.camera.make_current()
				player.reset_to_spawn()
				animator.viewer = player
				sky.set_follow(player)
				hud.visible = true
			"photo":
				player.camera.make_current()
				player.reset_to_spawn()
				animator.viewer = player
				sky.set_follow(player)
				hud.visible = true
				hud.enter_photo()
				hud.set_filter(2)
			"street":
				pos.x = builder.terrain.street_center_x(pos.z) + pos.x
				pos.y = builder.walk_height(pos.x, pos.z) + 1.75
				look.x = builder.terrain.street_center_x(look.z)
				look.y = builder.terrain.height(look.x, look.z) + 3.0
				_shot_cam(pos, look)
			"ground":
				pos.y += 1.75
				_shot_cam(pos, look)
			_ when mode.begins_with("alley:"):
				var al := builder.alleys
				var af: Dictionary = al._frames[mode.substr(6)]
				var wp := al._world(af, pos.x, pos.z)
				wp.y = al._ground(af, pos.x, pos.z) + 1.7
				var wl := al._world(af, look.x, look.z)
				wl.y = al._ground(af, minf(look.x, float(af["len"]) - 0.1), look.z) + look.y
				_shot_cam(wp, wl)
			_:
				_shot_cam(pos, look)
		for i in 14:
			await get_tree().process_frame
		animator._update_lamps()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir + "/" + name + ".png")
		print("BALAT: ekran görüntüsü ", name, " ", img.get_size())
		if mode == "photo":
			# fotoğraf modunun kaydetme düğmesini gerçekten dene
			await hud.take_photo()
			var found := 0
			var pd := DirAccess.open("user://photos")
			if pd:
				for f in pd.get_files():
					if f.ends_with(".png"):
						found += 1
			print("BALAT: fotoğraf modu kaydı ", "TAMAM" if found > 0 else "YOK", " (", found, " dosya)")
			hud.exit_photo()
	get_tree().quit(0)
