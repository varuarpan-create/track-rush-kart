class_name ChaserDrone
extends Node3D
## The inspector drone that hunts the player from behind.
## gap = metres between the drone and the kart. Clean driving, near misses and coins push
## it back; a slow, crashy run lets it close in. gap <= CHASER_CAUGHT_GAP = caught.
##
## Telegraphing: below CHASER_WARN_GAP the eye pulses faster and redder and a rising
## beep plays at an accelerating interval. The close rate and the gap are clamped, so
## rubber-banding can never speed up or stall the chase.

signal caught

var gap: float = Tuning.CHASER_START_GAP
var model: Node3D
var _eye: GeometryInstance3D
var _bob: float = 0.0
var _beep_timer: float = 0.0
var model_node_name: String = "ChaserModel"


func setup() -> void:
	model = Appearance.build_chaser()
	add_child(model)
	_eye = model.get_node_or_null("Eye") as GeometryInstance3D


func reset() -> void:
	gap = Tuning.CHASER_START_GAP
	visible = true
	_bob = 0.0
	_beep_timer = 0.0
	_reset_telegraph_visuals()


func push(metres: float) -> void:
	gap = clampf(gap + metres, 0.0, Tuning.CHASER_MAX_GAP)


## 0 = safe, 1 = about to catch. Drives the warning visuals / beeps.
func danger_level() -> float:
	var span := maxf(0.01, Tuning.CHASER_WARN_GAP - Tuning.CHASER_CAUGHT_GAP)
	return clampf(1.0 - (gap - Tuning.CHASER_CAUGHT_GAP) / span, 0.0, 1.0)


func tick(delta: float, kart: PlayerKart, emp: bool) -> void:
	_bob += delta
	var speed_span := maxf(0.001, Tuning.SPEED_MAX - Tuning.SPEED_START)
	var speed_norm := clampf((kart.speed - Tuning.SPEED_START) / speed_span, 0.0, 1.0)
	# at high speed the drone struggles to keep up: reward for staying alive
	var close := Tuning.CHASER_DRIFT * lerpf(Tuning.CHASER_CLOSE_LOW_SPEED, Tuning.CHASER_CLOSE_HIGH_SPEED, speed_norm)
	close = clampf(close, Tuning.CHASER_CLOSE_MIN, Tuning.CHASER_CLOSE_MAX)
	gap = clampf(gap - close * delta, 0.0, Tuning.CHASER_MAX_GAP)
	if emp:
		gap = clampf(gap + Tuning.CHASER_EMP_PUSH * delta, 0.0, Tuning.CHASER_MAX_GAP)
	position = Vector3(kart.position.x * 0.6, 2.6 + sin(_bob * 2.0) * 0.18, kart.position.z + gap)
	rotation.y = sin(_bob * 0.9) * 0.12
	if model:
		model.rotation.y = _bob * 1.2
	_telegraph(delta, danger_level())
	if gap <= Tuning.CHASER_CAUGHT_GAP:
		caught.emit()


func _telegraph(delta: float, danger: float) -> void:
	if _eye:
		var blink_speed := lerpf(3.0, 16.0, danger)
		var pulse := 0.5 + 0.5 * sin(_bob * blink_speed)
		_eye.scale = Vector3(1.0, 1.0 + danger * 0.7, 1.0)
		_eye.transparency = clampf(0.45 - danger * 0.45 + (1.0 - pulse) * danger * 0.45, 0.0, 1.0)
	if danger > Tuning.CHASER_TELEGRAPH_MIN_DANGER:
		_beep_timer -= delta
		if _beep_timer <= 0.0:
			_beep_timer = lerpf(Tuning.CHASER_BEEP_SLOW, Tuning.CHASER_BEEP_FAST, danger)
			AudioSys.play("click", lerpf(0.65, 1.3, danger), lerpf(-24.0, -9.0, danger))
	else:
		_beep_timer = 0.0


func _reset_telegraph_visuals() -> void:
	if _eye:
		_eye.scale = Vector3.ONE
		_eye.transparency = 0.0
	if model:
		model.visible = true
		model.rotation = Vector3.ZERO
