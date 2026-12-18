extends Node
## Kalıcı kullanıcı ayarları (user://settings.cfg).
## Uygulama kapatılıp açıldığında grafik ve kontrol ayarları korunur.

signal changed(key: String)

const PATH := "user://settings.cfg"

enum Quality { LOW, MEDIUM, HIGH, ULTRA }
const QUALITY_NAMES := ["Düşük", "Orta", "Yüksek", "Ultra"]

var defaults := {
	"graphics/quality": Quality.MEDIUM,
	"graphics/render_scale": 0.0,        # 0 = kaliteye göre otomatik
	"graphics/dynamic_resolution": true,
	"graphics/show_fps": false,
	"controls/sensitivity": 1.0,
	"controls/invert_y": false,
	"view/fov": 72.0,
	"view/head_bob": true,
	"audio/master": 0.85,
	"audio/ambience": 1.0,
}

var _values := {}
var _first_run := true


func _ready() -> void:
	_values = defaults.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		_first_run = false
		for k in defaults.keys():
			var parts: PackedStringArray = (k as String).split("/")
			if cfg.has_section_key(parts[0], parts[1]):
				_values[k] = cfg.get_value(parts[0], parts[1])
	else:
		_values["graphics/quality"] = _guess_quality()


func is_first_run() -> bool:
	return _first_run


func get_value(key: String) -> Variant:
	return _values.get(key, defaults.get(key))


func set_value(key: String, value: Variant, save_now := true) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	if save_now:
		save()
	changed.emit(key)


func save() -> void:
	var cfg := ConfigFile.new()
	for k in _values.keys():
		var parts: PackedStringArray = (k as String).split("/")
		cfg.set_value(parts[0], parts[1], _values[k])
	cfg.save(PATH)


func quality() -> int:
	return int(get_value("graphics/quality"))


func _guess_quality() -> int:
	# İlk açılışta kaba bir tahmin: masaüstünde Yüksek, mobilde Orta.
	if OS.has_feature("mobile"):
		return Quality.MEDIUM
	return Quality.HIGH
