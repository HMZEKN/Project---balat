extends Node
## Oyun içi saat. Varsayılan: tam bir gün 30 gerçek dakika (1800 sn).

signal hour_changed(hour: float)
signal paused_changed(paused: bool)

const REAL_SECONDS_PER_DAY := 1800.0

var hour := 15.5            # 0..24
var paused := false
var speed := 1.0            # 1 = gün 30 dakika
var day := 1


func _process(delta: float) -> void:
	if paused:
		return
	advance(delta * speed * 24.0 / REAL_SECONDS_PER_DAY)


func advance(hours: float) -> void:
	hour += hours
	while hour >= 24.0:
		hour -= 24.0
		day += 1
	hour_changed.emit(hour)


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	hour_changed.emit(hour)


func set_paused(p: bool) -> void:
	paused = p
	paused_changed.emit(p)


func time_text() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0)
	return "%02d:%02d" % [h, m]


func period_name() -> String:
	if hour >= 5.0 and hour < 11.0:
		return "Sabah"
	if hour >= 11.0 and hour < 14.5:
		return "Öğle"
	if hour >= 14.5 and hour < 17.5:
		return "İkindi"
	if hour >= 17.5 and hour < 19.5:
		return "Gün batımı"
	if hour >= 19.5 and hour < 22.0:
		return "Akşam"
	return "Gece"
