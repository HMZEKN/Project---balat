extends Node
## Hava durumu durumu. Görsel uygulama WeatherController (dünya içinde) tarafından yapılır.

signal weather_changed(kind: int)

enum Kind { SUNNY, PARTLY_CLOUDY, OVERCAST, RAINY, FOGGY }
const NAMES := ["Güneşli", "Parçalı bulutlu", "Kapalı", "Yağmurlu", "Sisli"]

var kind: int = Kind.PARTLY_CLOUDY


func set_kind(k: int) -> void:
	kind = clampi(k, 0, NAMES.size() - 1)
	weather_changed.emit(kind)


func name_text() -> String:
	return NAMES[kind]
