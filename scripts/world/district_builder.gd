class_name DistrictBuilder
extends RefCounted
## data/districts/*.json dosyasından bir mahalleyi kurar: sokak, parseller, binalar,
## işletmeler, meydan ve sahil. Kurulum adım adım yapılır (yükleme ekranı akıcı kalsın diye).

signal progress(fraction: float, text: String)

var lib: MaterialLibrary
var terrain: Terrain
var data: Dictionary
var buildings: BuildingGenerator
var streets: StreetBuilder
var coast: CoastBuilder
var backdrop: BackdropBuilder
var life: LifeBuilder
var park: ParkBuilder
var alleys: SideStreetBuilder
var props: ShopProps
var lamps: Array[Node3D] = []
var animated: Array[Node3D] = []
var spawn := Transform3D()
var _jobs: Array = []


func _init(l: MaterialLibrary, path: String) -> void:
	lib = l
	terrain = Terrain.new()
	var f := FileAccess.open(path, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text()) if f else {}
	buildings = BuildingGenerator.new(lib, terrain)
	streets = StreetBuilder.new(lib, terrain)
	alleys = SideStreetBuilder.new(lib, terrain, streets)
	streets.gaps = {1.0: SideStreetBuilder.gaps_for(1.0), -1.0: SideStreetBuilder.gaps_for(-1.0)}
	coast = CoastBuilder.new(lib, terrain)
	backdrop = BackdropBuilder.new(lib, terrain)
	park = ParkBuilder.new(lib, terrain, coast)
	life = LifeBuilder.new(lib, terrain, walk_height)
	props = ShopProps.new(lib, walk_height)


## Yürünebilir yüzey yüksekliği (kaldırım dahil) - sahne öğeleri yerleştirmek için
func walk_height(x: float, z: float) -> float:
	if park and ParkBuilder.contains(x, z):
		return park.height(x, z)
	if alleys:
		var sh := alleys.height(x, z)
		if not is_nan(sh):
			return sh
	if z >= 44.0 and z < 45.84:
		return 0.15
	if z >= 53.0:
		return terrain.PROMENADE_Y
	if z >= 45.84:
		return 0.0
	if z < 31.5:
		var c := terrain.street_center_x(z)
		if absf(x - c) > StreetBuilder.ROAD_HALF:
			return terrain.height(x, z) + StreetBuilder.CURB_H
	return terrain.height(x, z)


func _biz_for(where: String, idx: int, count: int) -> Dictionary:
	for b in data.get("businesses", []):
		if b["where"] != where:
			continue
		var li: int = int(b["lot"])
		if li < 0:
			li += count
		if li == idx:
			var out: Dictionary = b.duplicate()
			out["color"] = _col(b.get("color", [0.1, 0.2, 0.35]))
			if b.has("awning_color"):
				out["awning_color"] = _col(b["awning_color"])
			if b.has("text_color"):
				out["text_color"] = _col(b["text_color"])
			return out
	return {}


func _col(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


## Sokak boyunca parsel cephe köşeleri
func _street_lots(side: float, z0: float, z1: float, rng: RandomNumberGenerator) -> Array:
	var lots := []
	var gaps := SideStreetBuilder.gaps_for(side)
	var z := z0
	while z < z1 - 3.0:
		var wl := rng.randf_range(4.6, 7.4)
		var ze := minf(z + wl, z1)
		if z1 - ze < 4.0:
			ze = z1
		# ara sokak boşluğu: parsel boşluğun başında biter, sonraki boşluğun sonundan başlar
		var skip_to := -INF
		for g: Array in gaps:
			var ga: float = g[0]
			if ga > z and ga - ze < 4.0:
				ze = ga
				skip_to = g[1]
		var pa := terrain.street_point(z) + terrain.street_normal(z) * StreetBuilder.FACADE * side
		var pb := terrain.street_point(ze) + terrain.street_normal(ze) * StreetBuilder.FACADE * side
		if side > 0.0:
			lots.append({"p0": pa, "p1": pb, "z": (z + ze) * 0.5})
		else:
			lots.append({"p0": pb, "p1": pa, "z": (z + ze) * 0.5})
		z = ze if skip_to == -INF else skip_to
	return lots


func _line_lots(a: Vector3, b: Vector3, rng: RandomNumberGenerator, wmin := 5.0, wmax := 8.0) -> Array:
	var lots := []
	var total := a.distance_to(b)
	var dir := (b - a) / total
	var s := 0.0
	while s < total - 3.0:
		var wl := rng.randf_range(wmin, wmax)
		var se := minf(s + wl, total)
		if total - se < 4.0:
			se = total
		lots.append({"p0": a + dir * s, "p1": a + dir * se})
		s = se
	return lots


func plan(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data.get("seed", 1453))
	var st: Dictionary = data["streets"][0]
	var z_top: float = st["z_top"]
	var z_bot: float = st["z_bottom"]
	_jobs.append(func(): streets.build(parent, z_top, z_bot, rng))
	_jobs.append(func():
		var srng := RandomNumberGenerator.new()
		srng.seed = 1881
		alleys.build(parent, srng))
	_jobs.append(func(): coast.build(parent, rng))
	_jobs.append(func():
		var brng := RandomNumberGenerator.new()
		brng.seed = 777
		backdrop.build(parent, brng))
	_jobs.append(func():
		var prng := RandomNumberGenerator.new()
		prng.seed = 1923
		park.build(parent, prng))
	_jobs.append(func():
		var lrng := RandomNumberGenerator.new()
		lrng.seed = 2026
		life.build(parent, lrng))
	var number := 1
	var bidx := 0
	var bnode := Node3D.new()
	bnode.name = "Buildings"
	parent.add_child(bnode)
	var groups := []
	# yokuşun iki yakası
	for side: float in [1.0, -1.0]:
		var lots := _street_lots(side, z_top, z_bot, rng)
		var where := "street_e" if side > 0.0 else "street_w"
		for i in lots.size():
			var lot: Dictionary = lots[i]
			lot["where"] = where
			lot["idx"] = i
			lot["count"] = lots.size()
			lot["floors"] = rng.randi_range(2, 4)
			lot["depth"] = 12.5 if lot["z"] > 24.0 else rng.randf_range(9.0, 11.0)
			groups.append(lot)
	# yokuşun tepesindeki sıra (güneye bakar)
	for lot in _line_lots(Vector3(-16, 0, z_top), Vector3(16, 0, z_top), rng):
		lot["where"] = "top"
		lot["floors"] = rng.randi_range(3, 4)
		lot["depth"] = 10.0
		groups.append(lot)
	# meydanın yanları
	var pw := _line_lots(Vector3(-16, 0, 44.0), Vector3(-16, 0, 31.5), rng, 5.5, 7.0)
	for i in pw.size():
		pw[i]["where"] = "plaza_w"
		pw[i]["idx"] = i
		pw[i]["count"] = pw.size()
		pw[i]["floors"] = rng.randi_range(3, 4)
		pw[i]["depth"] = 12.0
		groups.append(pw[i])
	var pe := _line_lots(Vector3(16, 0, 31.5), Vector3(16, 0, 44.0), rng, 5.5, 7.0)
	for i in pe.size():
		pe[i]["where"] = "plaza_e"
		# meydana bakan sıra: kuzeyden güneye; işletme indeksini güney uca yakın say
		pe[i]["idx"] = pe.size() - 1 - i
		pe[i]["count"] = pe.size()
		pe[i]["floors"] = rng.randi_range(3, 4)
		pe[i]["depth"] = 12.0
		groups.append(pe[i])
	# sahil yolu sırası (Haliç'e bakar)
	var ce := _line_lots(Vector3(28.5, 0, 44.0), Vector3(72, 0, 44.0), rng, 5.5, 8.0)
	for i in ce.size():
		ce[i]["where"] = "coast"
		ce[i]["idx"] = i
		ce[i]["count"] = ce.size()
		ce[i]["floors"] = rng.randi_range(3, 5)
		ce[i]["depth"] = 10.0
		groups.append(ce[i])
	var cw := _line_lots(Vector3(-72, 0, 44.0), Vector3(-28.5, 0, 44.0), rng, 5.5, 8.0)
	for i in cw.size():
		cw[i]["where"] = "coast_w"
		cw[i]["idx"] = cw.size() - 1 - i
		cw[i]["count"] = cw.size()
		cw[i]["floors"] = rng.randi_range(3, 5)
		cw[i]["depth"] = 10.0
		groups.append(cw[i])
	for lot in groups:
		var spec := {
			"id": "BLT-B-%03d" % (bidx + 1),
			"p0": lot["p0"], "p1": lot["p1"],
			"depth": lot["depth"], "floors": lot["floors"],
			"seed": rng.randi(), "number": number,
			"business": _biz_for(lot["where"], lot.get("idx", -99), lot.get("count", 0)),
		}
		bidx += 1
		number += 1 + (rng.randi() % 2)
		_jobs.append(func():
			var b := buildings.build(spec)
			bnode.add_child(b)
			Registry.register(spec["id"], "building", b, b.get_meta("info"))
			var biz: Dictionary = spec["business"]
			if not biz.is_empty():
				props.add(b, rng)
				Registry.register(biz["id"], "business", b, biz)
		)
	_jobs.append(func():
		lamps.append_array(streets.lamp_nodes)
		lamps.append_array(coast.lamp_nodes)
		animated.append_array(coast.animated)
		animated.append_array(life.animated)
		animated.append_array(park.animated)
		lamps.append_array(park.lamp_nodes)
		lamps.append_array(alleys.lamp_nodes)
		_bounds(parent)
	)
	# başlangıç: yokuşun ortası, Haliç'e doğru bakış
	var sz := -38.0
	var sp := terrain.street_point(sz) + terrain.street_normal(sz) * 1.2
	sp.y = walk_height(sp.x, sp.z) + 0.1
	spawn = Transform3D(Basis(Vector3.UP, PI), sp)


func job_count() -> int:
	return _jobs.size()


## Bir sonraki işi çalıştırır; bitti mi?
func step() -> bool:
	if _jobs.is_empty():
		return true
	var j: Callable = _jobs.pop_front()
	j.call()
	return _jobs.is_empty()


## Görünmez sınırlar (oyuncu haritadan çıkmasın)
func _bounds(parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Bounds"
	var walls := [
		[Vector3(-72.6, 0, 52), Vector3(1, 30, 36)],
		[Vector3(120.3, 0, 45), Vector3(1, 30, 52)],    # doğu: parkın ve sahilin ucu
		[Vector3(98, 0, 19.5), Vector3(46, 30, 1)],     # park kuzeyi (teras arkası)
		[Vector3(73.9, 0, 31.65), Vector3(3.8, 30, 24.3)], # park batısı (son bina ile park arası)
		[Vector3(38, 0, 93), Vector3(18, 20, 1)],
		[Vector3(29.5, 0, 79), Vector3(1, 20, 28)],
		[Vector3(46.5, 0, 79), Vector3(1, 20, 28)],
	]
	for w in walls:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[1]
		cs.shape = bs
		cs.position = w[0]
		body.add_child(cs)
	parent.add_child(body)
