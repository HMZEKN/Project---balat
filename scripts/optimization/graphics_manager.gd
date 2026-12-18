class_name GraphicsManager
extends Node
## Kalite ön ayarları (Düşük/Orta/Yüksek/Ultra), çözünürlük ölçeği ve
## dinamik çözünürlük. Ayarlar Settings üzerinden kalıcıdır.

const SCALE := [0.6, 0.75, 0.9, 1.0]
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
const LAMPS := [3, 6, 8, 12]
const DETAIL_RANGE := [40.0, 65.0, 90.0, 130.0]

var sky: SkyController
var animator: AmbientAnimator
var world_root: Node3D
var _dyn_scale := 1.0
var _fps_acc := 0.0
var _fps_n := 0
var _timer := 0.0


func _ready() -> void:
	Settings.changed.connect(_on_setting)


func _on_setting(key: String) -> void:
	if key.begins_with("graphics/"):
		apply()


func apply() -> void:
	var q := Settings.quality()
	var vp := get_viewport()
	vp.msaa_3d = MSAA[q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_dyn_scale = 1.0
	_apply_scale()
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048, 4096][q], true)
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][q]
	if sky:
		sky.apply_quality(q)
	if animator:
		animator.max_lamps = LAMPS[q]
	if world_root:
		_set_detail_range(world_root, DETAIL_RANGE[q])


func target_scale() -> float:
	var rs := float(Settings.get_value("graphics/render_scale"))
	return rs if rs > 0.05 else SCALE[Settings.quality()]


func _apply_scale() -> void:
	get_viewport().scaling_3d_scale = clampf(target_scale() * _dyn_scale, 0.4, 1.0)


func _set_detail_range(n: Node, r: float) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and c.name.begins_with("Details"):
			(c as GeometryInstance3D).visibility_range_end = r
		_set_detail_range(c, r)


func _process(delta: float) -> void:
	if not bool(Settings.get_value("graphics/dynamic_resolution")):
		return
	_fps_acc += delta
	_fps_n += 1
	_timer += delta
	if _timer < 2.0:
		return
	var fps := _fps_n / maxf(_fps_acc, 0.001)
	_timer = 0.0
	_fps_acc = 0.0
	_fps_n = 0
	var old := _dyn_scale
	if fps < 26.0:
		_dyn_scale = maxf(0.6, _dyn_scale - 0.08)
	elif fps > 40.0:
		_dyn_scale = minf(1.0, _dyn_scale + 0.05)
	if not is_equal_approx(old, _dyn_scale):
		_apply_scale()
