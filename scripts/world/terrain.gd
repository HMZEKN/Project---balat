class_name Terrain
extends RefCounted
## Mahallenin arazi biçimi: kıyıdan kuzeye doğru yükselen İstanbul yamacı.
## Tüm yükseklik sorguları buradan yapılır; yeni mahalleler kendi Terrain'ini tanımlayabilir.

const COAST_Z := 44.0        # bu çizginin güneyi düz kıyı şeridi
const QUAY_Z := 66.0         # rıhtım kenarı
const WATER_Y := -1.7
const PROMENADE_Y := 0.15
const SLOPE := 0.085


func height(x: float, z: float) -> float:
	if z >= COAST_Z:
		return 0.0
	var d := COAST_Z - z
	var ramp := clampf(d / 12.0, 0.0, 1.0)
	return d * SLOPE * ramp + (1.0 - ramp) * d * SLOPE * 0.5 + 0.22 * sin(x * 0.07 + 0.6) * clampf(d / 25.0, 0.0, 1.0)


## Ana yokuşun (Kiremit Yokuşu) orta çizgisi
func street_center_x(z: float) -> float:
	return 2.2 * sin((z + 20.0) * 0.035)


func street_point(z: float) -> Vector3:
	var x := street_center_x(z)
	return Vector3(x, height(x, z), z)


## Orta çizgiye dik (doğuya bakan) birim vektör
func street_normal(z: float) -> Vector3:
	var dx := street_center_x(z + 0.5) - street_center_x(z - 0.5)
	var t := Vector3(dx, 0.0, 1.0).normalized()
	return Vector3(t.z, 0.0, -t.x)
