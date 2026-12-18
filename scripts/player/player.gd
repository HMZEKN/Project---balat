class_name Player
extends CharacterBody3D
## Birinci şahıs oyuncu. Yürüme 1.5 m/s, koşma 5 m/s, zıplama, eğilme,
## kaldırım/basamak çıkma, eğim, çarpışma, takılınca başlangıca dönme.

const WALK_SPEED := 1.5
const RUN_SPEED := 5.0
const CROUCH_SPEED := 0.9
const JUMP_VELOCITY := 4.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.75
const CROUCH_EYE := 1.15
const HEIGHT := 1.85
const CROUCH_HEIGHT := 1.25
const RADIUS := 0.3
const STEP_HEIGHT := 0.36

signal footstep(surface: String)

var camera: Camera3D
var shape: CapsuleShape3D
var move_input := Vector2.ZERO     # x sağ, y ileri (joystick)
var running := false
var crouching := false
var controls_enabled := false
var spawn := Transform3D()
var yaw := 0.0
var pitch := 0.0
var _jump_req := false
var _bob_t := 0.0
var _eye := EYE_HEIGHT
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _step_dist := 0.0
var fly_mode := false


func _ready() -> void:
	shape = CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = HEIGHT * 0.5
	cs.name = "Shape"
	add_child(cs)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.position.y = EYE_HEIGHT
	camera.near = 0.05
	camera.far = 3000.0
	add_child(camera)
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.45
	floor_constant_speed = true
	safe_margin = 0.02
	apply_settings()
	Settings.changed.connect(func(_k): apply_settings())


func apply_settings() -> void:
	camera.fov = float(Settings.get_value("view/fov"))


func place(t: Transform3D) -> void:
	spawn = t
	reset_to_spawn()


func reset_to_spawn() -> void:
	global_position = spawn.origin
	yaw = spawn.basis.get_euler().y
	pitch = -0.05
	velocity = Vector3.ZERO
	_apply_look()


func look(delta_px: Vector2) -> void:
	var s: float = float(Settings.get_value("controls/sensitivity")) * 0.0042
	var inv := -1.0 if bool(Settings.get_value("controls/invert_y")) else 1.0
	yaw -= delta_px.x * s
	pitch = clampf(pitch - delta_px.y * s * inv, deg_to_rad(-85), deg_to_rad(85))
	_apply_look()


func _apply_look() -> void:
	rotation = Vector3(0, yaw, 0)
	camera.rotation = Vector3(pitch, 0, camera.rotation.z)


func request_jump() -> void:
	_jump_req = true


func set_crouch(on: bool) -> void:
	if not on and crouching:
		# ayağa kalkmaya yer var mı?
		var xf := global_transform
		if test_move(xf, Vector3(0, HEIGHT - CROUCH_HEIGHT, 0)):
			return
	crouching = on
	shape.height = CROUCH_HEIGHT if on else HEIGHT
	(get_node("Shape") as CollisionShape3D).position.y = shape.height * 0.5


func _unhandled_input(event: InputEvent) -> void:
	# masaüstü testleri için klavye/fare (telefonda dokunmatik HUD kullanılır)
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_SPACE:
				request_jump()
			KEY_C:
				set_crouch(not crouching)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _keyboard_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		v.y += 1
	if Input.is_physical_key_pressed(KEY_S):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_D):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_A):
		v.x -= 1
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	if fly_mode:
		return
	var inp := move_input
	var kb := _keyboard_vector() if controls_enabled else Vector2.ZERO
	if kb != Vector2.ZERO:
		inp = kb
	if not controls_enabled:
		inp = Vector2.ZERO
	var run := running or Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := CROUCH_SPEED if crouching else (RUN_SPEED if run else WALK_SPEED)
	var basis_y := Basis(Vector3.UP, yaw)
	var dir := basis_y * Vector3(inp.x, 0, -inp.y)
	var target := dir * speed

	if is_on_floor():
		velocity.x = move_toward(velocity.x, target.x, 18.0 * delta)
		velocity.z = move_toward(velocity.z, target.z, 18.0 * delta)
		if _jump_req and not crouching:
			velocity.y = JUMP_VELOCITY
	else:
		velocity.x = move_toward(velocity.x, target.x, 4.0 * delta)
		velocity.z = move_toward(velocity.z, target.z, 4.0 * delta)
		velocity.y -= GRAVITY * delta
	_jump_req = false

	var was_floor := is_on_floor()
	var before := global_position
	move_and_slide()
	# basamak/kaldırım çıkma
	if was_floor and is_on_wall() and dir.length() > 0.1:
		_try_step(dir.normalized() * maxf(speed * delta, 0.06))

	# göz yüksekliği (eğilme yumuşak geçiş) ve kafa sallanması
	_eye = move_toward(_eye, CROUCH_EYE if crouching else EYE_HEIGHT, delta * 3.0)
	var hv := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	var roll := 0.0
	if is_on_floor() and hv > 0.2:
		_bob_t += delta * (6.0 + hv * 1.6)
		if bool(Settings.get_value("view/head_bob")):
			bob = sin(_bob_t * 2.0) * 0.022 * clampf(hv / 2.0, 0.4, 1.6)
			roll = sin(_bob_t) * 0.004 * clampf(hv / 2.0, 0.4, 1.4)
		_step_dist += (global_position - before).length()
		var stride := 0.75 if hv < 3.0 else 1.5
		if _step_dist > stride:
			_step_dist = 0.0
			footstep.emit(_surface_below())
	camera.position.y = _eye + bob
	camera.rotation.z = roll

	# takılma ve düşme kontrolü
	if global_position.y < -12.0:
		reset_to_spawn()
	if dir.length() > 0.5 and hv < 0.05 and not is_on_floor():
		_stuck_t += delta
		if _stuck_t > 4.0:
			_stuck_t = 0.0
			reset_to_spawn()
	else:
		_stuck_t = 0.0


func _try_step(motion: Vector3) -> void:
	var xf := global_transform
	var up := Vector3(0, STEP_HEIGHT, 0)
	if test_move(xf, up):
		return
	xf.origin += up
	# kapsülün yuvarlak tabanı basamak kenarını aşabilsin diye en az 12 cm ilerle
	var fwd := motion
	if fwd.length() < 0.12:
		fwd = fwd.normalized() * 0.12
	if test_move(xf, fwd):
		return
	xf.origin += fwd
	var col := KinematicCollision3D.new()
	if test_move(xf, Vector3(0, -STEP_HEIGHT - 0.05, 0), col):
		var landed := xf.origin + col.get_travel()
		# düz bir yüzeye ya da (merdivende) basamak kenarına, yukarıda kalarak oturduysa kabul et
		if col.get_normal().y < 0.7 and landed.y - global_position.y < 0.05:
			return
		xf.origin = landed
		global_transform = xf
		velocity.y = 0.0


func _surface_below() -> String:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.6, 0))
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return "stone"
	var c: Object = hit["collider"]
	if c and c.has_meta("surface"):
		return str(c.get_meta("surface"))
	return "stone"
