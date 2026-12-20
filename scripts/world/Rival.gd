class_name Rival
extends Node3D
## One AI rival kart. It holds a lane, weaves occasionally, and its speed wobbles around
## the player's so overtakes happen naturally. Rivals never physically block the player
## (a "ghost" rule keeps the endless run fair) but passing them scores.
##
## Upgrades:
##  - rubber-banding: Tuning.rival_speed_mult() slows rivals that are far ahead and
##    speeds up rivals that are far behind, clamped to RIVAL_RUBBER_MIN/MAX
##  - telegraphing: before a lane change the rival blinks a gold indicator above the
##    kart for RIVAL_TELEGRAPH_TIME; RivalManager plays a beep when it happens nearby

var lane: int = 1
var target_x: float = 0.0
var rel_speed: float = 1.0        # base multiplier of player speed
var lane_timer: float = 2.0
var name_tag: String = "RIVAL"
var model: Node3D
var slowed: bool = false
var active: bool = false
var lane_telegraph_time: float = 0.0
var pending_dir: int = 0

var _indicator: MeshInstance3D
var _warn_phase: float = 0.0
var _bob: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(index: int) -> void:
	_rng.seed = 9001 + index * 77
	var tags := ["VIPER", "NOVA", "BOLT"]
	name_tag = tags[index % tags.size()]
	model = Appearance.build_kart(Appearance.rival_appearance(index), true, true)
	model.scale = Vector3(0.95, 0.95, 0.95)
	add_child(model)
	_indicator = MeshFactory.box(Vector3(0.5, 0.1, 0.2), Tuning.COL_GOLD, 2.8)
	_indicator.name = "LaneTelegraph"
	_indicator.position = Vector3(0, 2.12, 0)
	_indicator.visible = false
	add_child(_indicator)
	rel_speed = _rng.randf_range(Tuning.RIVAL_BASE_SPEED_MIN, Tuning.RIVAL_BASE_SPEED_MAX)


func spawn(z: float) -> void:
	lane = _rng.randi_range(0, 2)
	target_x = Tuning.lane_pos(lane)
	position = Vector3(target_x, 0.0, z)
	lane_timer = _rng.randf_range(1.5, 3.5)
	rel_speed = _rng.randf_range(Tuning.RIVAL_BASE_SPEED_MIN, Tuning.RIVAL_BASE_SPEED_MAX)
	lane_telegraph_time = 0.0
	pending_dir = 0
	_warn_phase = 0.0
	_bob = _rng.randf() * TAU
	active = true
	visible = true
	slowed = false
	rotation = Vector3.ZERO
	if model:
		model.visible = true
		model.rotation = Vector3.ZERO
	_clear_telegraph()


func is_telegraphing() -> bool:
	return active and lane_telegraph_time > 0.0 and pending_dir != 0


func tick(delta: float, kart: PlayerKart, player_speed: float, emp: bool) -> void:
	if not active:
		return
	slowed = emp
	var gap_to_player := position.z - kart.position.z
	var mult := Tuning.rival_speed_mult(gap_to_player, rel_speed)
	if emp:
		mult *= Tuning.EMP_RIVAL_SLOW
	position.z -= player_speed * mult * delta

	# lane weave with a visible telegraph window before the actual shift
	if lane_telegraph_time > 0.0:
		lane_telegraph_time = maxf(0.0, lane_telegraph_time - delta)
		_update_telegraph(delta)
		if lane_telegraph_time <= 0.0:
			if pending_dir != 0:
				lane = Tuning.clamp_lane(lane + pending_dir)
				target_x = Tuning.lane_pos(lane)
			pending_dir = 0
			_clear_telegraph()
	else:
		lane_timer -= delta
		if lane_timer <= 0.0:
			lane_timer = _rng.randf_range(Tuning.RIVAL_WEAVE_MIN, Tuning.RIVAL_WEAVE_MAX)
			var dir := 1 if _rng.randf() > 0.5 else -1
			if Tuning.clamp_lane(lane + dir) == lane:
				dir = -dir
			if Tuning.clamp_lane(lane + dir) != lane:
				pending_dir = dir
				lane_telegraph_time = Tuning.RIVAL_TELEGRAPH_TIME
				_warn_phase = 0.0
				_update_telegraph(0.0)

	position.x = lerpf(position.x, target_x, clampf(delta / Tuning.RIVAL_LANE_EASE, 0.0, 1.0))
	_bob += delta
	position.y = sin(_bob * 4.0 + lane) * 0.05
	if model:
		model.rotation.z = lerpf(model.rotation.z, -clampf(target_x - position.x, -1.0, 1.0) * 0.25, clampf(delta * 6.0, 0.0, 1.0))
		# EMP makes rivals visibly stutter
		model.visible = (not emp) or (int(Time.get_ticks_msec() / 90.0) % 2 == 0)


func _update_telegraph(delta: float) -> void:
	if _indicator == null:
		return
	_warn_phase += delta * Tuning.RIVAL_TELEGRAPH_BLINK * TAU
	_indicator.visible = true
	_indicator.transparency = 0.15 + 0.35 * (0.5 + 0.5 * sin(_warn_phase))
	_indicator.position.x = float(pending_dir) * 0.35


func _clear_telegraph() -> void:
	if _indicator:
		_indicator.visible = false
		_indicator.transparency = 0.0
		_indicator.position.x = 0.0
