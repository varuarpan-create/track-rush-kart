class_name Rival
extends Node3D
## One AI rival kart. It holds a lane, weaves occasionally, and its speed wobbles around
## the player's so overtakes happen naturally. Rivals never physically block the player
## (a "ghost" rule keeps the endless run fair) but passing them scores.
##
## v1.1.0:
##  - rubber-banding comes from Tuning.rival_speed_mult() with a deadzone and hard
##    clamps (RIVAL_RUBBER_MIN/MAX) so overtakes stay fair in both directions
##  - telegraphing: before a lane change the rival blinks a gold indicator above the
##    kart, lights a ground lane cue in the target lane, and RivalManager plays a beep
##    when it happens nearby. A new weave never starts while almost alongside the player
##  - a grounded shadow + accent ring stay on the road while the kart bobs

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
var _lane_cue: MeshInstance3D
var _ground_fx: Node3D
var _warn_phase: float = 0.0
var _bob: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(index: int) -> void:
	_rng.seed = 9001 + index * 77
	var tags := ["VIPER", "NOVA", "BOLT"]
	name_tag = tags[index % tags.size()]
	var app := Appearance.rival_appearance(index)
	var accent: Color = app["kart"]["palette"]["accent"]
	_ground_fx = Appearance.build_ground_marker(accent, 1.05, 0.10)
	add_child(_ground_fx)
	model = Appearance.build_kart(app, true, true)
	model.scale = Vector3(0.95, 0.95, 0.95)
	add_child(model)
	_indicator = MeshFactory.box(Vector3(0.5, 0.1, 0.2), Tuning.COL_GOLD, 2.8)
	_indicator.name = "LaneTelegraph"
	_indicator.position = Vector3(0, 2.12, 0)
	_indicator.visible = false
	_indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_indicator)
	# ground cue in the target lane: shows where the rival will move next
	_lane_cue = MeshFactory.box(Vector3(0.55, 0.04, 1.1), Tuning.COL_GOLD, 3.0)
	_lane_cue.name = "LaneCue"
	_lane_cue.position = Vector3(0, 0.05, 0)
	_lane_cue.visible = false
	_lane_cue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lane_cue)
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
	if _ground_fx:
		_ground_fx.position = Vector3(0, 0, 0)
		_ground_fx.scale = Vector3.ONE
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

	# lane weave with a visible telegraph window (overhead blink + ground lane cue)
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
			# never start a lane cut while almost alongside the player
			if absf(gap_to_player) >= Tuning.RIVAL_NO_WEAVE_GAP:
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
	if _ground_fx:
		# cancel the hover bob so the shadow and ring stay on the road
		_ground_fx.position.y = -position.y
	if model:
		model.rotation.z = lerpf(model.rotation.z, -clampf(target_x - position.x, -1.0, 1.0) * 0.25, clampf(delta * 6.0, 0.0, 1.0))
		# EMP makes rivals visibly stutter
		model.visible = (not emp) or (int(Time.get_ticks_msec() / 90.0) % 2 == 0)


func _telegraph_alpha() -> float:
	return 0.4 + 0.6 * (0.5 + 0.5 * sin(_warn_phase))


func _update_telegraph(delta: float) -> void:
	_warn_phase += delta * Tuning.RIVAL_TELEGRAPH_BLINK * TAU
	var a := _telegraph_alpha()
	var blink := int(_warn_phase / (PI * 0.5)) % 2 == 0
	if _indicator:
		_indicator.visible = true
		_indicator.transparency = clampf(0.05 + 0.35 * (1.0 - a), 0.0, 1.0)
		_indicator.position.x = float(pending_dir) * 0.35
	if _lane_cue:
		_lane_cue.visible = blink
		_lane_cue.position.x = float(pending_dir) * Tuning.LANE_X
		_lane_cue.transparency = clampf(0.1 + 0.3 * (1.0 - a), 0.0, 1.0)


func _clear_telegraph() -> void:
	if _indicator:
		_indicator.visible = false
		_indicator.transparency = 0.0
		_indicator.position.x = 0.0
	if _lane_cue:
		_lane_cue.visible = false
		_lane_cue.transparency = 0.0
		_lane_cue.position.x = 0.0
