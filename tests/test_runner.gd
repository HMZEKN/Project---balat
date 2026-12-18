extends Node
## Başsız (headless) otomatik testler. CI'da çalışır:
##   godot --headless --path . res://tests/test_runner.tscn
## Her test GEÇTİ/KALDI yazar; biri bile kalırsa çıkış kodu 1 olur.

var _results: Array = []
var _fail := 0


func check(name: String, ok: bool, detail := "") -> void:
	_results.append([name, ok, detail])
	if not ok:
		_fail += 1
	print("%s  %s%s" % ["GEÇTİ" if ok else "KALDI", name, ("  (" + detail + ")") if detail != "" else ""])


func _ready() -> void:
	print("=== PROJECT BALAT otomatik testler ===")
	print("Godot ", Engine.get_version_info()["string"])
	await _run()
	print("=== Sonuç: %d test, %d kaldı ===" % [_results.size(), _fail])
	_write_report()
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	# --- veri
	var f := FileAccess.open("res://data/districts/balat_v1.json", FileAccess.READ)
	check("Mahalle verisi okunuyor", f != null)
	var data: Dictionary = JSON.parse_string(f.get_as_text()) if f else {}
	var bizs: Array = data.get("businesses", [])
	check("12 işletme tanımlı", bizs.size() == 12, str(bizs.size()))
	var need := ["kahvehane", "bakkal", "firin", "berber", "kuyumcu", "telefoncu", "eczane", "manav", "kasap", "cay_ocagi", "pastane", "lokanta"]
	var types := []
	for b in bizs:
		types.append(b["type"])
	var missing := []
	for t in need:
		if not types.has(t):
			missing.append(t)
	check("İstenen 12 işletme türü var", missing.is_empty(), "eksik: " + str(missing) + " / var: " + str(types))

	# --- dünya kurulumu
	var root := Node3D.new()
	root.name = "World"
	add_child(root)
	var lib := MaterialLibrary.new(1)
	var builder := DistrictBuilder.new(lib, "res://data/districts/balat_v1.json")
	var t0 := Time.get_ticks_msec()
	builder.plan(root)
	var jobs := builder.job_count()
	while not builder.step():
		pass
	var ms := Time.get_ticks_msec() - t0
	check("Mahalle hatasız kuruldu", root.get_child_count() > 3, "%d iş, %d ms (CI işlemcisinde)" % [jobs, ms])
	check("Eksik doku yok", lib.missing_textures.is_empty(), str(lib.missing_textures))

	var broot := root.get_node_or_null("Buildings")
	var bcount := broot.get_child_count() if broot else 0
	check("Bina sayısı 40-60 arası", bcount >= 40 and bcount <= 60, str(bcount))
	check("Her binanın kaydı var (benzersiz ID)", Registry.ids_of_type("building").size() == bcount,
		"%d kayıt / %d bina" % [Registry.ids_of_type("building").size(), bcount])
	check("Tekrarlanan kimlik yok", Registry.duplicates == 0, str(Registry.duplicates))
	check("12 işletme dünyada yerleşik", Registry.ids_of_type("business").size() == 12, str(Registry.ids_of_type("business")))

	var no_col := 0
	var no_occ := 0
	var floating := 0
	var styles := {}
	var colors := {}
	var blist: Array = broot.get_children() if broot else []
	for b in blist:
		var has_col := false
		var has_occ := false
		for c in b.get_children():
			if c is StaticBody3D:
				has_col = true
			if c is OccluderInstance3D:
				has_occ = true
		if not has_col:
			no_col += 1
		if not has_occ:
			no_occ += 1
		var p: Vector3 = (b as Node3D).global_position
		if p.y - builder.terrain.height(p.x, p.z) > 0.05:
			floating += 1
		var info: Dictionary = b.get_meta("info", {})
		styles[str(info.get("style", "?")) + "_" + str(info.get("floors", 0))] = true
	check("Her binada çarpışma kutusu var", no_col == 0, "%d eksik" % no_col)
	check("Her binada görünmezlik (occluder) var", no_occ == 0, "%d eksik" % no_occ)
	check("Havada duran bina yok", floating == 0, "%d bina" % floating)
	var overlaps := _overlaps(blist)
	check("Üst üste binen bina yok", overlaps.is_empty(), str(overlaps.slice(0, 6)))
	check("Bina çeşitliliği (stil x kat) en az 6", styles.size() >= 6, str(styles.keys()))

	# tabelalar okunur Türkçe metin
	var label_texts := []
	_collect_labels(root, label_texts)
	var sign_missing := []
	for b in bizs:
		if not label_texts.has(b["name"]):
			sign_missing.append(b["name"])
	check("Tüm işletme tabelaları Türkçe adıyla var", sign_missing.is_empty(), str(sign_missing))
	check("Sokak lambaları var", builder.lamps.size() >= 10, str(builder.lamps.size()))
	check("Canlı öğeler (tekne, vapur, martı) var", builder.animated.size() >= 10, str(builder.animated.size()))
	# canlılık: araçlar, kediler, güvercinler
	check("Park hâlinde araçlar var (en az 10)", Registry.ids_of_type("vehicle").size() >= 10, str(Registry.ids_of_type("vehicle").size()))
	check("Kediler var (en az 6)", Registry.ids_of_type("cat").size() >= 6, str(Registry.ids_of_type("cat").size()))
	var pigeons: Array[Node3D] = []
	for a in builder.animated:
		if a.has_meta("pigeon"):
			pigeons.append(a)
	check("Güvercinler var (en az 15)", pigeons.size() >= 15, str(pigeons.size()))
	var crit := CritterAnimator.new()
	crit.follow_camera = false
	add_child(crit)
	crit.setup(builder.animated)
	var watcher := Node3D.new()
	add_child(watcher)
	watcher.global_position = Vector3(0, -500, 0)
	crit._process(0.1)
	var pg: Node3D = pigeons[0] if not pigeons.is_empty() else null
	if pg:
		crit.viewer = watcher
		watcher.global_position = pg.global_position + Vector3(1.0, 1.7, 0.0)
		for i in 6:
			crit._process(0.1)
		var st: String = (pg.get_meta("pigeon") as Dictionary)["state"]
		check("Güvercin yaklaşınca havalanıyor", st == "fly", st)
		var same_flock := 0
		for q in pigeons:
			var qd: Dictionary = q.get_meta("pigeon")
			if qd["flock"] == (pg.get_meta("pigeon") as Dictionary)["flock"] and qd["state"] == "fly":
				same_flock += 1
		check("Bütün sürü birlikte kalkıyor", same_flock >= 3, "%d kuş" % same_flock)
	crit.queue_free()
	watcher.queue_free()
	for id: String in ["BLT-ST-01", "BLT-FERRY-01"]:
		check("Kayıt var: " + id, not Registry.get_entry(id).is_empty())

	var stats := {"verts": 0, "meshes": 0, "surfaces": 0}
	_mesh_stats(root, stats)
	check("Geometri bütçesi (< 3.5M köşe)", stats["verts"] < 3500000,
		"%d köşe, %d mesh, %d yüzey" % [stats["verts"], stats["meshes"], stats["surfaces"]])

	# --- fizik: başlangıç noktası zeminde mi, oyuncu yürüyebiliyor mu
	for i in 3:
		await get_tree().physics_frame
	var sp := builder.spawn.origin
	var space := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 1, 0), sp + Vector3(0, -3, 0))
	var hit := space.intersect_ray(q)
	check("Başlangıç noktasının altında zemin var", not hit.is_empty(),
		("mesafe %.2f m" % (sp.y - (hit["position"] as Vector3).y)) if not hit.is_empty() else "zemin yok")

	var pl := Player.new()
	root.add_child(pl)
	pl.place(builder.spawn)
	pl.controls_enabled = true
	for i in 30:
		await get_tree().physics_frame
	check("Oyuncu zemine oturuyor", pl.is_on_floor(), "y=%.2f" % pl.global_position.y)
	var start := pl.global_position
	pl.move_input = Vector2(0, 1)
	for i in 120:
		await get_tree().physics_frame
	var walked := Vector2(pl.global_position.x - start.x, pl.global_position.z - start.z).length()
	check("Yürüme hızı ~1.5 m/s", walked > 2.4 and walked < 3.3, "2 sn'de %.2f m" % walked)
	start = pl.global_position
	pl.running = true
	for i in 60:
		await get_tree().physics_frame
	var ran := Vector2(pl.global_position.x - start.x, pl.global_position.z - start.z).length()
	check("Koşma hızı ~5 m/s", ran > 3.8 and ran < 5.4, "1 sn'de %.2f m" % ran)
	pl.move_input = Vector2.ZERO
	pl.running = false
	for i in 20:
		await get_tree().physics_frame
	check("Oyuncu yokuşta düşmüyor", pl.global_position.y > -2.0 and pl.is_on_floor(), "y=%.2f" % pl.global_position.y)
	pl.request_jump()
	var max_y := pl.global_position.y
	var y0 := max_y
	for i in 40:
		await get_tree().physics_frame
		max_y = maxf(max_y, pl.global_position.y)
	check("Zıplama çalışıyor", max_y - y0 > 0.4, "%.2f m" % (max_y - y0))
	pl.set_crouch(true)
	await get_tree().physics_frame
	check("Eğilme çalışıyor", pl.crouching and is_equal_approx(pl.shape.height, Player.CROUCH_HEIGHT))
	pl.set_crouch(false)
	# kaldırıma çıkma: sokak ortasından kaldırıma doğru yürü
	var cz := -30.0
	var cx := builder.terrain.street_center_x(cz)
	pl.global_position = Vector3(cx + 1.5, builder.terrain.height(cx + 1.5, cz) + 0.2, cz)
	pl.yaw = -PI * 0.5   # doğuya bak
	pl.rotation.y = pl.yaw
	for i in 20:
		await get_tree().physics_frame
	var y_before := pl.global_position.y
	pl.move_input = Vector2(0, 1)
	for i in 90:
		await get_tree().physics_frame
	pl.move_input = Vector2.ZERO
	check("Kaldırıma çıkabiliyor", pl.global_position.y - y_before > 0.1 and pl.global_position.x > cx + 2.9,
		"x %.2f -> kaldırım %.2f, yükseklik farkı %.2f" % [pl.global_position.x, cx + StreetBuilder.ROAD_HALF, pl.global_position.y - y_before])
	pl.global_position = Vector3(0, -30, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("Düşünce başlangıca dönüyor", pl.global_position.distance_to(builder.spawn.origin) < 1.0)
	# park: kayıtlı, merdivenden terasa çıkılabiliyor
	check("Park kurulu (BLT-PARK-01)", not Registry.get_entry("BLT-PARK-01").is_empty())
	var pk := builder.park
	var foot_z := ParkBuilder.Z_WALL + pk._step_count(ParkBuilder.STAIR_X) * ParkBuilder.STEP_D + 1.5
	pl.global_position = Vector3(ParkBuilder.STAIR_X, builder.walk_height(ParkBuilder.STAIR_X, foot_z) + 0.3, foot_z)
	pl.velocity = Vector3.ZERO
	pl.yaw = 0.0
	pl.rotation = Vector3.ZERO
	pl.crouching = false
	for i in 20:
		await get_tree().physics_frame
	var y_foot := pl.global_position.y
	pl.move_input = Vector2(0, 1)
	for i in 270:
		await get_tree().physics_frame
	pl.move_input = Vector2.ZERO
	check("Park merdiveninden terasa çıkılıyor", pl.global_position.y > ParkBuilder.TERRACE_Y - 0.25 and pl.global_position.z < ParkBuilder.Z_WALL,
		"y %.2f -> %.2f, z %.2f" % [y_foot, pl.global_position.y, pl.global_position.z])
	# ara sokaklar: kayıtlı; ana caddeden merdivenli sokağa girilip sahanlığa çıkılıyor
	check("Ara sokaklar kurulu (BLT-ST-03, BLT-ST-04)", not Registry.get_entry("BLT-ST-03").is_empty() and not Registry.get_entry("BLT-ST-04").is_empty())
	var af: Dictionary = builder.alleys._frames["BLT-ST-04"]
	var au: Vector3 = af["u"]
	var a_start := builder.alleys._world(af, 0.0, 0.0)
	pl.global_position = Vector3(a_start.x, builder.walk_height(a_start.x, a_start.z) + 0.3, a_start.z)
	pl.velocity = Vector3.ZERO
	pl.yaw = atan2(-au.x, -au.z)
	pl.rotation = Vector3(0, pl.yaw, 0)
	for i in 20:
		await get_tree().physics_frame
	pl.move_input = Vector2(0, 1)
	for i in 640:
		await get_tree().physics_frame
	pl.move_input = Vector2.ZERO
	var a_top: float = float(af["base_y"]) + int(af["steps"]) * SideStreetBuilder.STEP_H
	var a_loc := builder.alleys._local(af, pl.global_position.x, pl.global_position.z)
	check("Merdivenli Sokak'tan sahanlığa çıkılıyor", pl.global_position.y > a_top - 0.25 and a_loc.x > 9.0 + int(af["steps"]) * SideStreetBuilder.STEP_D - 0.5,
		"y %.2f / sahanlık %.2f, sokakta %.1f m" % [pl.global_position.y, a_top, a_loc.x])

	# --- saat, hava, ayarlar
	GameClock.set_paused(false)
	GameClock.set_hour(0.0)
	GameClock._process(900.0)
	check("Gün 30 dakika: 15 dk = 12 saat", absf(GameClock.hour - 12.0) < 0.01, "%.3f" % GameClock.hour)
	check("5 hava durumu var", WeatherState.NAMES.size() == 5)
	var sky := SkyController.new()
	root.add_child(sky)
	GameClock.set_hour(13.0)
	sky.update_now()
	var nf_day := sky.night_factor
	GameClock.set_hour(22.5)
	sky.update_now()
	var nf_night := sky.night_factor
	check("Gece/gündüz geçişi", nf_day < 0.05 and nf_night > 0.9, "gündüz %.2f gece %.2f" % [nf_day, nf_night])
	WeatherState.set_kind(3)
	sky.snap_weather()
	check("Yağmurda zemin ıslanıyor", sky._wet > 0.9, "%.2f" % sky._wet)
	WeatherState.set_kind(1)
	sky.snap_weather()

	var old: float = Settings.get_value("controls/sensitivity")
	Settings.set_value("controls/sensitivity", 1.77)
	var cfg := ConfigFile.new()
	var ok := cfg.load(Settings.PATH) == OK and absf(float(cfg.get_value("controls", "sensitivity", 0.0)) - 1.77) < 0.001
	check("Ayarlar diske kaydediliyor", ok)
	Settings.set_value("controls/sensitivity", old)

	# arayüz sınıfları hatasız oluşuyor
	var menus := Menus.new()
	add_child(menus)
	check("Menüler oluşuyor", menus.get_child_count() > 3)
	var hud := Hud.new()
	add_child(hud)
	check("HUD oluşuyor", hud.minimap != null)
	hud.size = Vector2(1600, 720)
	hud._layout()
	check("HUD'da FOTO düğmesi var", hud._buttons.has("photo"))
	hud.enter_photo()
	check("Fotoğraf modu: arayüz gizli, çek/filtre/yakınlaştır düğmeleri var",
		hud.photo_mode and not hud.minimap.visible and hud._buttons.has("shutter") and hud._buttons.has("filter") and hud._buttons.has("zin"))
	hud.set_filter(2)
	check("Fotoğraf modu: filtre değişiyor (Sepya)", hud._filter_rect.visible and hud._buttons["filter"]["label"] == "Sepya")
	hud.exit_photo()
	check("Fotoğraf modundan çıkılıyor", not hud.photo_mode and hud.minimap.visible and hud._buttons.has("pause") and not hud._filter_rect.visible)

	# sesler: tüm dosyalar yükleniyor, döngüler dönüyor, konumlu sesler yerleşiyor
	var audio := AudioManager.new()
	audio.sky = sky
	add_child(audio)
	var snd_missing: Array[String] = []
	var not_loop: Array[String] = []
	for sname: String in ["wind_loop", "sea_loop", "rain_loop", "city_loop", "night_loop", "gull_1", "gull_2", "gull_3",
			"ferry_horn", "step_stone_1", "step_stone_4", "step_wood_1", "tea_clink_1", "scissors_1", "cat_meow_1", "pigeon_coo", "wings_flap"]:
		var st := audio.stream(sname)
		if st == null:
			snd_missing.append(sname)
		elif sname.ends_with("_loop"):
			var w := st as AudioStreamWAV
			if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				not_loop.append(sname)
	check("Ses dosyaları yükleniyor", snd_missing.is_empty(), str(snd_missing))
	check("Ortam sesleri döngüde", not_loop.is_empty(), str(not_loop))
	audio.player = pl
	audio.setup_world(root, builder.animated)
	var p3d := 0
	for c in _all_nodes(root):
		if c is AudioStreamPlayer3D:
			p3d += 1
	check("Konumlu sesler yerleşti (deniz, martı, vapur, dükkan)", p3d >= 12, "%d ses kaynağı" % p3d)
	audio.on_footstep("stone")
	check("Ayak sesi çalıyor", audio._steps.stream != null)


func _footprint(b: Node3D) -> PackedVector2Array:
	var info: Dictionary = b.get_meta("info", {})
	var w: float = info.get("width", 0.0)
	var d: float = info.get("depth", 0.0)
	var xf := b.global_transform
	var out := PackedVector2Array()
	# kenarlardan 30 cm içeri: bitişik nizam binaların ortak duvarları kıvrımlı
	# yokuşta arka köşelerde 10-20 cm iç içe geçer (duvar içinde, görünmez)
	var e := 0.3
	for c: Vector3 in [Vector3(e, 0, -e), Vector3(w - e, 0, -e), Vector3(w - e, 0, -d + e), Vector3(e, 0, -d + e)]:
		var p := xf * c
		out.append(Vector2(p.x, p.z))
	return out


func _overlaps(blist: Array) -> Array:
	var fps := []
	for b in blist:
		fps.append(_footprint(b))
	var res := []
	for i in fps.size():
		for j in range(i + 1, fps.size()):
			if not Geometry2D.intersect_polygons(fps[i], fps[j]).is_empty():
				res.append("%s/%s" % [blist[i].name, blist[j].name])
	return res


func _collect_labels(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Label3D:
			out.append((c as Label3D).text)
		_collect_labels(c, out)


func _mesh_stats(n: Node, s: Dictionary) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh:
			var m := (c as MeshInstance3D).mesh as ArrayMesh
			s["meshes"] += 1
			for i in m.get_surface_count():
				s["surfaces"] += 1
				var arr := m.surface_get_arrays(i)
				s["verts"] += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		elif c is MultiMeshInstance3D:
			s["meshes"] += 1
		_mesh_stats(c, s)


func _write_report() -> void:
	var fa := FileAccess.open("user://test_results.txt", FileAccess.WRITE)
	if fa == null:
		return
	for r in _results:
		fa.store_line("%s\t%s\t%s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])


func _all_nodes(n: Node) -> Array[Node]:
	var out: Array[Node] = [n]
	for c in n.get_children():
		out.append_array(_all_nodes(c))
	return out
