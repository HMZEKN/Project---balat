class_name MaterialLibrary
extends RefCounted
## Tüm malzemeler burada tanımlanır. Dokular CI'da Poly Haven'dan (CC0) indirilir:
## res://assets/textures/ph/<yuva>/{albedo,normal,rough,ao}.jpg

const TEX_ROOT := "res://assets/textures/ph/"

var _cache := {}
var _tex_cache := {}
var mask_noise: NoiseTexture2D
var wave_a: NoiseTexture2D
var wave_b: NoiseTexture2D
var quality := 1
var missing_textures: Array[String] = []

## MeshKit için doku boyları (metre)
const TILES := {
	"plaster": 2.4, "plaster_side": 3.0, "brick": 1.6, "wood_paint": 1.4, "wood": 1.2,
	"frame": 0.8, "stone": 1.6, "roof": 1.8, "metal": 1.0, "zinc": 1.0, "concrete": 2.0,
	"curb": 1.0, "cobble": 1.8, "fabric": 1.2, "plastic": 1.0, "dark": 1.0, "sign": 1.0,
	"stone_step": 1.2, "lamp": 1.0, "bark": 1.5, "leaves": 1.0, "rubber": 1.0, "chrome": 1.0,
	"car_paint": 1.0, "glass_car": 1.0, "terracotta": 0.6, "fur": 1.0, "foliage": 1.0,
}


func _init(q := 1) -> void:
	quality = q
	mask_noise = _make_noise(512, 0.012, 5, false, 1)
	wave_a = _make_noise(256, 0.03, 3, true, 7)
	wave_b = _make_noise(256, 0.05, 2, true, 13)


func _make_noise(size: int, freq: float, oct: int, normal: bool, seed: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = oct
	n.seed = seed
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	return t


func tex(slot: String, map: String) -> Texture2D:
	var key := slot + "/" + map
	if _tex_cache.has(key):
		return _tex_cache[key]
	var t: Texture2D = null
	for ext: String in ["jpg", "png"]:
		var p := TEX_ROOT + slot + "/" + map + "." + ext
		if ResourceLoader.exists(p):
			t = load(p)
			break
	if t == null and map == "albedo":
		missing_textures.append(slot)
	_tex_cache[key] = t
	return t


func has_texture(slot: String) -> bool:
	return tex(slot, "albedo") != null


func _shader(path: String, two_sided := false) -> Shader:
	var key := path + ("#2s" if two_sided else "")
	if _cache.has(key):
		return _cache[key]
	var sh: Shader = load(path)
	if two_sided:
		var s2 := Shader.new()
		s2.code = sh.code.replace("cull_back", "cull_disabled")
		sh = s2
	_cache[key] = sh
	return sh


func _surface(slot: String, params := {}, two_sided := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("res://shaders/surface.gdshader", two_sided)
	if slot != "":
		var a := tex(slot, "albedo")
		if a:
			m.set_shader_parameter("albedo_tex", a)
		var n := tex(slot, "normal")
		if n and quality >= 1:
			m.set_shader_parameter("normal_tex", n)
			m.set_shader_parameter("has_normal", true)
		var r := tex(slot, "rough")
		if r:
			m.set_shader_parameter("rough_tex", r)
		var ao := tex(slot, "ao")
		if ao:
			m.set_shader_parameter("ao_tex", ao)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _ground(slot: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("res://shaders/ground.gdshader")
	var a := tex(slot, "albedo")
	if a:
		m.set_shader_parameter("albedo_tex", a)
	var n := tex(slot, "normal")
	if n and quality >= 1:
		m.set_shader_parameter("normal_tex", n)
		m.set_shader_parameter("has_normal", true)
	var r := tex(slot, "rough")
	if r:
		m.set_shader_parameter("rough_tex", r)
	var ao := tex(slot, "ao")
	if ao:
		m.set_shader_parameter("ao_tex", ao)
	m.set_shader_parameter("mask_tex", mask_noise)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _facade(slot: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("res://shaders/facade.gdshader")
	var a := tex(slot, "albedo")
	if a:
		m.set_shader_parameter("albedo_tex", a)
	var n := tex(slot, "normal")
	if n and quality >= 1:
		m.set_shader_parameter("normal_tex", n)
		m.set_shader_parameter("has_normal", true)
	var r := tex(slot, "rough")
	if r:
		m.set_shader_parameter("rough_tex", r)
	var ba := tex("brick", "albedo")
	if ba:
		m.set_shader_parameter("brick_albedo", ba)
	var bn := tex("brick", "normal")
	if bn:
		m.set_shader_parameter("brick_normal", bn)
	m.set_shader_parameter("use_reveal", quality >= 1 and ba != null)
	m.set_shader_parameter("mask_tex", mask_noise)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func get_material(key: String) -> Material:
	if _cache.has("m:" + key):
		return _cache["m:" + key]
	var m: Material
	match key:
		"plaster":
			m = _facade("plaster", {"tex_mean": 0.62, "reveal_amount": 0.2, "brick_scale": 1.45})
		"plaster_side":
			m = _facade("plaster2", {"tex_mean": 0.55, "reveal_amount": 0.32, "tint_strength": 0.7, "brick_scale": 1.9})
		"brick":
			m = _surface("brick", {"tint_strength": 0.18, "tex_mean": 0.35, "grime_strength": 0.35, "grime_height": 1.8})
		"wood_paint":
			m = _surface("wood_paint", {"tint_strength": 0.85, "tex_mean": 0.5, "grime_strength": 0.25})
		"wood":
			m = _surface("wood", {"tint_strength": 0.45, "tex_mean": 0.35, "grime_strength": 0.2, "porosity": 0.5})
		"frame":
			m = _surface("wood_paint", {"tint_strength": 0.95, "tex_mean": 0.5, "grime_strength": 0.0, "roughness_mul": 0.8})
		"stone", "stone_step":
			m = _surface("stone", {"tint_strength": 0.25, "tex_mean": 0.45, "grime_strength": 0.35, "grime_height": 1.0})
		"roof":
			m = _surface("roof", {"tint_strength": 0.4, "tex_mean": 0.4, "grime_strength": 0.0, "porosity": 0.5})
		"metal":
			m = _surface("metal", {"tint_strength": 0.9, "tex_mean": 0.4, "metallic": 0.4, "roughness_mul": 0.8, "grime_strength": 0.0})
		"zinc":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "metallic": 0.6, "roughness_add": -0.45, "grime_strength": 0.1})
		"concrete":
			m = _ground("concrete", {"tile_size": 2.0, "macro_strength": 0.2, "puddle_factor": 0.6})
		"paving":
			m = _ground("paving", {"tile_size": 2.0, "macro_strength": 0.2})
		"curb":
			m = _surface("stone", {"tint_strength": 0.35, "tex_mean": 0.45, "grime_strength": 0.0})
		"cobble":
			m = _ground("cobble", {"tile_size": 1.8, "macro_strength": 0.3, "normal_strength": 1.3})
		"asphalt":
			m = _ground("asphalt", {"tile_size": 3.0, "macro_strength": 0.25, "puddle_factor": 0.8})
		"grass":
			m = _ground("grass", {"tile_size": 2.5, "macro_strength": 0.3, "puddle_factor": 0.0})
		"soil":
			m = _ground("soil", {"tile_size": 2.5, "macro_strength": 0.3, "puddle_factor": 0.4})
		"fabric":
			m = _surface("fabric", {"tint_strength": 0.95, "tex_mean": 0.5, "grime_strength": 0.0, "porosity": 0.8}, true)
		"plastic":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": -0.55, "grime_strength": 0.0, "porosity": 0.1})
		"fur":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": 0.25, "grime_strength": 0.0, "porosity": 0.2, "specular_amt": 0.2})
		"rubber":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": -0.15, "base_color": Color(0.05, 0.05, 0.05)})
		"chrome":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "metallic": 1.0, "roughness_add": -0.85})
		"car_paint":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "metallic": 0.5, "roughness_add": -0.72, "specular_amt": 0.6, "porosity": 0.1})
		"glass_car":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "metallic": 0.2, "roughness_add": -0.95, "specular_amt": 0.8, "base_color": Color(0.05, 0.06, 0.07)})
		"terracotta":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": -0.15, "base_color": Color(0.62, 0.32, 0.2)})
		"dark":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "base_color": Color(0.05, 0.05, 0.05)})
		"sign":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": -0.45, "grime_strength": 0.0})
		"bark":
			m = _surface("wood", {"tint_strength": 0.6, "tex_mean": 0.35})
		"leaves":
			m = _surface("", {"tint_strength": 1.0, "tex_mean": 1.0, "roughness_add": -0.3}, true)
		"glass":
			var g := ShaderMaterial.new()
			g.shader = _shader("res://shaders/window.gdshader")
			m = g
		"barber":
			var bp := ShaderMaterial.new()
			bp.shader = _shader("res://shaders/barber_pole.gdshader")
			m = bp
		"farwin":
			var fw := ShaderMaterial.new()
			fw.shader = _shader("res://shaders/far_window.gdshader")
			m = fw
		"foliage":
			var fo := ShaderMaterial.new()
			fo.shader = _shader("res://shaders/foliage.gdshader")
			fo.set_shader_parameter("leaf_tex", load("res://assets/textures/foliage/leaf_cluster.png"))
			m = fo
		"lamp":
			var l := ShaderMaterial.new()
			l.shader = _shader("res://shaders/lamp.gdshader")
			m = l
		"water":
			var w := ShaderMaterial.new()
			w.shader = _shader("res://shaders/water.gdshader")
			w.set_shader_parameter("wave_a", wave_a)
			w.set_shader_parameter("wave_b", wave_b)
			m = w
		_:
			push_warning("Bilinmeyen malzeme: " + key)
			m = _surface("", {})
	_cache["m:" + key] = m
	return m


func configure_kit(kit: MeshKit) -> void:
	for k in TILES:
		kit.tiles[k] = TILES[k]
