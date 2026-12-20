class_name PlayerKart
extends Node3D
## PlayerKart — movement, gestures, power-ups and crash state for the player.
##
## Movement model: the kart advances along -Z at GameState.speed_current (driven by the
## distance ramp). Lateral input only changes the target lane; the kart eases between
## lanes with a short tween-like lerp so lane changes feel instant but readable.
## Jump/slide are timed actions with their own hitbox height (see hitbox()).
##
## Feel upgrades:
##  - input buffer: a jump swiped while airborne (or a lane shift during the short
##    steer lock) is held for Tuning.INPUT_BUFFER_TIME and fires as soon as it is legal
##  - ramp-exit forgiveness: a short window after landing from a ramp launch swallows
##    one hazard hit instead of ending the run

signal crashed(cause: String)
signal power_gained(power: int)
signal drift_started
signal drift_boosted
signal impact(strength: float)

const GRAVITY := Tuning.GRAVITY

var lane: int = 1
var target_x: float = 0.0
var speed: float = 0.0
var vertical: float = 0.0
var y: float = 0.0
var is_jumping: bool = false
var is_sliding: bool = false
var slide_timer: float = 0.0
var alive: bool = true
var invuln: float = 0.0

# power-ups
var power: int = Tuning.Power.NONE
var power_timer: float = 0.0
var shield_charges: int = 0
var magnet_active: bool = false
var magnet_timer: float = 0.0
var emp_timer: float = 0.0
var nitro: float = 0.0
var nitro_active: bool = false

# drift
var drifting: bool = false
var drift_time: float = 0.0
var drift_cooldown: float = 0.0

# input buffer / forgiveness
var _buffer: Dictionary = {}          # "steer" -> int, "jump" -> bool
var _buffer_time: float = 0.0
var _steer_lock: float = 0.0
var _ramp_forgive: float = 0.0
var _ramp_launch: bool = false

# visual nodes
var model: Node3D
var shield_mesh: MeshInstance3D
var nitro_fx: Node3D
var ground_fx: Node3D          # shadow + ring that stay on the road while jumping

var _roll: float = 0.0
var _bob: float = 0.0
var _model_base_y: float = 0.0


func _ready() -> void:
	set_process(false)


func setup(app: Dictionary) -> void:
	if model != null and is_instance_valid(model):
		if model.get_parent() == self:
			remove_child(model)
		model.queue_free()
		model = null
	model = Appearance.build_kart(app, true, true)
	add_child(model)
	_model_base_y = model.position.y
	_ensure_shield_mesh()
	if shield_mesh:
		shield_mesh.visible = false
		shield_mesh.scale = Vector3.ONE
	_setup_ground_fx(app)
	reset_for_run()


## Grounded shadow + accent ring, rebuilt per appearance (the ring takes the kart accent).
func _setup_ground_fx(app: Dictionary) -> void:
	if ground_fx != null and is_instance_valid(ground_fx):
		if ground_fx.get_parent() == self:
			remove_child(ground_fx)
		ground_fx.queue_free()
		ground_fx = null
	var kp: Dictionary = app.get("kart", {})
	var pal: Dictionary = kp.get("palette", {})
	var accent: Color = pal.get("accent", Tuning.COL_CYAN)
	ground_fx = Appearance.build_ground_marker(accent, 1.15, 0.12)
	add_child(ground_fx)
	if model != null and is_instance_valid(model):
		move_child(ground_fx, model.get_index())


## One shield bubble, reused across runs (never stacks duplicates on re-setup).
func _ensure_shield_mesh() -> void:
	if shield_mesh != null and is_instance_valid(shield_mesh):
		return
	shield_mesh = MeshInstance3D.new()
	shield_mesh.name = "Shield"
	var sm := SphereMesh.new()
	sm.radius = 1.55
	sm.height = 3.1
	sm.radial_segments = 16
	sm.rings = 10
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.45, 1.0, 0.65, 0.22)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.material = smat
	shield_mesh.mesh = sm
	shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mesh.position = Vector3(0, 0.9, 0)
	shield_mesh.visible = false
	add_child(shield_mesh)


func reset_for_run() -> void:
	lane = 1
	target_x = 0.0
	position = Vector3(0, 0, 0)
	y = 0.0
	vertical = 0.0
	is_jumping = false
	is_sliding = false
	slide_timer = 0.0
	alive = true
	invuln = 0.0
	power = Tuning.Power.NONE
	power_timer = 0.0
	shield_charges = 0
	magnet_active = false
	magnet_timer = 0.0
	emp_timer = 0.0
	nitro = 0.0
	nitro_active = false
	drifting = false
	drift_time = 0.0
	drift_cooldown = 0.0
	_buffer.clear()
	_buffer_time = 0.0
	_steer_lock = 0.0
	_ramp_forgive = 0.0
	_ramp_launch = false
	_roll = 0.0
	visible = true
	if model:
		model.rotation = Vector3.ZERO
		model.scale = Vector3.ONE
	if shield_mesh:
		shield_mesh.visible = false
		shield_mesh.scale = Vector3.ONE
	if ground_fx:
		ground_fx.visible = true
		ground_fx.scale = Vector3.ONE


# ------------------------------------------------------------------- gestures
## Buffered lane shift: fires now, or within INPUT_BUFFER_TIME after the steer lock.
func request_steer(dir: int) -> void:
	if not alive:
		return
	if _steer_lock > 0.0:
		_buffer["steer"] = dir
		_buffer_time = Tuning.INPUT_BUFFER_TIME
		return
	_steer_now(dir)


## Buffered jump: fires now, or as soon as the kart touches down.
func request_jump() -> void:
	if not alive:
		return
	if is_jumping:
		_buffer["jump"] = true
		_buffer_time = Tuning.INPUT_BUFFER_TIME
		return
	jump()


func request_slide() -> void:
	if not alive:
		return
	_buffer.erase("slide")
	slide()


func has_buffered(action: String) -> bool:
	return _buffer.has(action) and _buffer_time > 0.0


func steer(dir: int) -> void:
	if not alive:
		return
	_steer_now(dir)


func _steer_now(dir: int) -> void:
	if dir == 0:
		return
	var new_lane := Tuning.clamp_lane(lane + dir)
	if new_lane == lane:
		# nudge feedback even at the wall
		_roll = -dir * 0.08
		return
	lane = new_lane
	target_x = Tuning.lane_pos(lane)
	_roll = -dir * 0.22
	_steer_lock = Tuning.STEER_LOCK_TIME
	AudioSys.play("slide", 1.25, -12.0)
	GameState.vibrate(8)


func jump() -> void:
	if not alive or is_jumping:
		return
	is_jumping = true
	is_sliding = false
	slide_timer = 0.0
	vertical = Tuning.JUMP_VELOCITY
	AudioSys.play("jump", 1.0, -6.0)


func slide() -> void:
	if not alive:
		return
	if is_jumping:
		# fast-fall into a slide: feels great and rescues a bad jump
		vertical = minf(vertical, -14.0)
	is_sliding = true
	slide_timer = Tuning.SLIDE_TIME
	AudioSys.play("slide", 0.9, -8.0)


func start_drift() -> void:
	if not alive or is_sliding or drift_cooldown > 0.0:
		return
	drifting = true
	drift_time = 0.0


func release_drift() -> void:
	if not drifting:
		return
	var held := drift_time
	drifting = false
	drift_time = 0.0
	if held >= Tuning.DRIFT_HOLD_TIME:
		GameState.start_boost(Tuning.DRIFT_BOOST_TIME, 1.0)
		GameState.bump_multiplier(0.2)
		AudioSys.play("boost", 1.15, -4.0)
		GameState.vibrate(25)
		drift_boosted.emit()
	else:
		drift_cooldown = 0.15


## Tap = nitro. Requires a full meter (filled by coins and near misses).
func use_nitro() -> bool:
	if not alive or nitro < 1.0 or nitro_active:
		return false
	nitro = 0.0
	nitro_active = true
	GameState.start_boost(Tuning.NITRO_TIME, Tuning.NITRO_MULT)
	GameState.bump_multiplier(0.5)
	power = Tuning.Power.TURBO
	power_timer = Tuning.NITRO_TIME
	AudioSys.play("boost", 0.85, -2.0)
	GameState.vibrate(40)
	return true


# ------------------------------------------------------------------- powerups
func grant_power(p: int) -> void:
	power = p
	match p:
		Tuning.Power.MAGNET:
			magnet_active = true
			magnet_timer = Tuning.MAGNET_TIME
			power_timer = Tuning.MAGNET_TIME
			SaveManager.bump_powerup("magnet")
		Tuning.Power.SHIELD:
			shield_charges = 1
			power_timer = Tuning.SHIELD_TIME
			if shield_mesh:
				shield_mesh.visible = true
			SaveManager.bump_powerup("shield")
		Tuning.Power.EMP:
			emp_timer = Tuning.EMP_TIME
			power_timer = Tuning.EMP_TIME
			SaveManager.bump_powerup("emp")
		Tuning.Power.TURBO:
			GameState.start_boost(Tuning.TURBO_TIME, 1.0)
			power_timer = Tuning.TURBO_TIME
			SaveManager.bump_powerup("turbo")
	SaveManager.bump_stat("items_used")
	AudioSys.play("pickup", 1.0, -3.0)
	GameState.vibrate(30)
	power_gained.emit(p)


func clear_power() -> void:
	power = Tuning.Power.NONE
	power_timer = 0.0


# --------------------------------------------------------------------- motion
## World advance. The kart is the moving reference: everything else in the track is
## placed relative to it, so the camera, chaser and rivals all just follow.
func advance(delta: float) -> void:
	if not alive:
		return
	position.z -= GameState.speed_current * delta


# ---------------------------------------------------------------------- tick
func tick(delta: float) -> void:
	if not alive:
		_animate(delta)
		return

	speed = GameState.speed_current

	# input buffer + steer lock
	if _buffer_time > 0.0:
		_buffer_time = maxf(0.0, _buffer_time - delta)
		if _buffer_time <= 0.0:
			_buffer.clear()
	if _ramp_forgive > 0.0:
		_ramp_forgive = maxf(0.0, _ramp_forgive - delta)
	_steer_lock = maxf(0.0, _steer_lock - delta)
	if _buffer.has("steer") and _steer_lock <= 0.0:
		var buffered_dir: int = int(_buffer["steer"])
		_buffer.erase("steer")
		_steer_now(buffered_dir)
	if _buffer.has("jump") and not is_jumping:
		_buffer.erase("jump")
		if _buffer.is_empty():
			_buffer_time = 0.0
		jump()

	# lateral easing
	var target := Tuning.lane_pos(lane)
	position.x = lerpf(position.x, target, clampf(delta / Tuning.LANE_SWITCH_TIME, 0.0, 1.0))
	if absf(position.x - target) < 0.01:
		position.x = target

	# vertical: jump arc
	if is_jumping:
		vertical -= GRAVITY * (1.0 if vertical > 0.0 else Tuning.JUMP_CUT) * delta
		y += vertical * delta
		if y <= 0.0:
			y = 0.0
			vertical = 0.0
			is_jumping = false
			AudioSys.play("slide", 1.4, -16.0)
			if _ramp_launch:
				_ramp_launch = false
				_ramp_forgive = Tuning.RAMP_EXIT_FORGIVE_TIME
	position.y = y

	# slide timer
	if is_sliding:
		slide_timer -= delta
		if slide_timer <= 0.0:
			is_sliding = false

	# drift
	if drifting:
		drift_time += delta
		if drift_time > 0.9:
			drift_time = 0.9
		if int(drift_time * 12.0) != int((drift_time - delta) * 12.0):
			AudioSys.play("drift", 1.0 + drift_time * 0.4, -18.0)
	drift_cooldown = maxf(0.0, drift_cooldown - delta)

	# timers
	invuln = maxf(0.0, invuln - delta)
	if magnet_active:
		magnet_timer -= delta
		if magnet_timer <= 0.0:
			magnet_active = false
	if shield_charges > 0:
		power_timer -= delta
		if power_timer <= 0.0:
			shield_charges = 0
			if shield_mesh:
				shield_mesh.visible = false
	if emp_timer > 0.0:
		emp_timer -= delta
	if nitro_active:
		power_timer -= delta
		if power_timer <= 0.0 or GameState.boost_timer <= 0.0:
			nitro_active = false
	if power_timer <= 0.0 and power != Tuning.Power.NONE and not nitro_active:
		clear_power()

	if shield_mesh:
		shield_mesh.visible = shield_charges > 0
		if shield_charges > 0:
			var p := 0.9 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
			shield_mesh.scale = Vector3.ONE * p

	_animate(delta)


func _animate(delta: float) -> void:
	# keep the shadow and ring on the road: cancel the jump height and shrink a little
	if ground_fx:
		ground_fx.position.y = -y
		var shrink := lerpf(1.0, 0.72, clampf(y / 2.6, 0.0, 1.0))
		ground_fx.scale = Vector3(shrink, 1.0, shrink)
	if model == null:
		return
	_bob += delta
	var hover := sin(_bob * 6.0) * 0.035
	model.position.y = _model_base_y + hover
	model.rotation.z = lerpf(model.rotation.z, _roll, clampf(delta * 12.0, 0.0, 1.0))
	model.rotation.x = lerpf(model.rotation.x, 0.10 if is_sliding else (0.06 if GameState.boost_timer > 0.0 else 0.0), clampf(delta * 10.0, 0.0, 1.0))
	var squash := 1.0
	if is_sliding:
		squash = 0.55
	elif is_jumping:
		squash = 1.08
	model.scale = model.scale.lerp(Vector3(1.0, squash, 1.0), clampf(delta * 12.0, 0.0, 1.0))
	# snap roll back to centre when idle
	_roll = lerpf(_roll, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if drift_time > 0.0 and drifting:
		model.rotation.y = sin(Time.get_ticks_msec() * 0.02) * 0.08
	else:
		model.rotation.y = lerpf(model.rotation.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))


# ------------------------------------------------------------------ collision
func hitbox() -> Dictionary:
	var h := Tuning.SLIDE_HEIGHT if is_sliding else Tuning.PLAYER_HEIGHT
	return {
		"x": position.x,
		"half_w": Tuning.PLAYER_HALF_W,
		"half_d": Tuning.PLAYER_HALF_D,
		"z": position.z,
		"y_min": y,
		"y_max": y + h,
	}


## Returns true when the hit actually lands (shield / i-frames / ramp grace swallow it).
func take_hit(cause: String = "obstacle") -> bool:
	if not alive or invuln > 0.0:
		return false
	if _ramp_forgive > 0.0 and cause == "obstacle":
		# ramp-exit forgiveness: one clipped hazard right after a ramp landing is free
		_ramp_forgive = 0.0
		invuln = Tuning.RAMP_EXIT_INVULN
		impact.emit(0.2)
		return false
	if shield_charges > 0:
		shield_charges = 0
		power = Tuning.Power.NONE
		power_timer = 0.0
		if shield_mesh:
			shield_mesh.visible = false
		invuln = 1.2
		AudioSys.play("shield", 0.9, -2.0)
		GameState.vibrate(35)
		GameState.toast_msg("SHIELD ABSORBED")
		impact.emit(0.35)
		return false
	alive = false
	AudioSys.play("crash", 1.0, 0.0)
	AudioSys.play("caught", 1.0, -6.0)
	GameState.vibrate(120)
	crashed.emit(cause)
	return true


func apply_ramp_launch() -> void:
	if is_jumping:
		return
	vertical = Tuning.JUMP_VELOCITY * Tuning.RAMP_LAUNCH_MULT
	is_jumping = true
	is_sliding = false
	_ramp_launch = true
	AudioSys.play("jump", 0.8, -3.0)
	GameState.add_ramp_bonus()
