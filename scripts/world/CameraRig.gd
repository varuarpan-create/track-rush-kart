class_name CameraRig
extends Camera3D
## CameraRig — chase cam with:
##  - speed FOV ramp
##  - boost FOV kick (extra punch while a nitro / drift / turbo boost is live)
##  - multiplier juice (v1.1.0): as the multiplier climbs 1.0x -> MULT_MAX the view
##    breathes (slow FOV + roll oscillation), the FOV opens a little, the bank limit
##    grows and every climb gives a tiny micro-shake
##  - banking tilt into lane changes (roll around the view axis)
##  - subtle micro-shake for near misses (plus a short FOV pulse) and absorbed hits
##  - strong shake on a crash
## `drift_camera` setting disables the lateral follow if the player wants a calmer view.

var _shake: float = 0.0
var _target: Node3D
var _fov: float = Tuning.CAM_FOV_BASE
var _bank: float = 0.0
var _boost_kick: float = 0.0
var _last_x: float = 0.0
var _vx: float = 0.0
var _breath: float = 0.0
var _pulse: float = 0.0


func setup(target: Node3D) -> void:
	_target = target
	_fov = Tuning.CAM_FOV_BASE
	fov = _fov
	position = Vector3(0, Tuning.CAM_OFFSET_Y, Tuning.CAM_OFFSET_Z)
	rotation = Vector3.ZERO
	reset_follow()


## Clear per-run follow state (called when a run resets).
func reset_follow() -> void:
	_last_x = 0.0
	_vx = 0.0
	_bank = 0.0
	_boost_kick = 0.0
	_shake = 0.0
	_breath = 0.0
	_pulse = 0.0
	h_offset = 0.0
	v_offset = 0.0
	rotation = Vector3.ZERO


func kick(strength: float) -> void:
	_shake = minf(1.0, _shake + strength)


## Subtle micro-shake for near misses, plus a short FOV pulse that decays in tick().
func near_miss_kick() -> void:
	kick(Tuning.CAM_NEAR_MISS_SHAKE)
	_pulse = 1.0


## Small kick when the score multiplier climbs (called from RunCoordinator).
func multiplier_kick() -> void:
	kick(Tuning.CAM_MULT_TICK_SHAKE)


## Menu / locker turntable camera.
func showcase_tick(delta: float, angle: float) -> void:
	var radius := 7.4
	position = Vector3(sin(angle) * radius, 3.0 + sin(angle * 0.7) * 0.55, cos(angle) * radius)
	look_at(Vector3(0, 1.05, 0), Vector3.UP)
	_fov = lerpf(_fov, Tuning.CAM_FOV_SHOWCASE, clampf(delta * 2.5, 0.0, 1.0))
	fov = _fov
	_bank = 0.0
	_boost_kick = 0.0
	_vx = 0.0
	_breath = 0.0
	_pulse = 0.0
	h_offset = 0.0
	v_offset = 0.0


## Chase tick. `mult` is GameState.multiplier (1.0 default keeps older callers working).
func tick(delta: float, speed_norm: float, mult: float = 1.0) -> void:
	var heat := clampf(speed_norm, 0.0, 1.0)
	var m := Tuning.mult_norm(mult)

	# multiplier breathing: slow FOV + roll oscillation whose rate and depth grow with mult
	_breath += delta * lerpf(Tuning.CAM_BREATH_RATE_LOW, Tuning.CAM_BREATH_RATE_HIGH, m)
	_pulse = maxf(0.0, _pulse - delta * Tuning.CAM_NEAR_MISS_PULSE_DECAY)

	# FOV: speed ramp + boost kick + multiplier gain + breathing + near-miss pulse
	var boosting := GameState.boost_timer > 0.0
	var boost_target := Tuning.CAM_BOOST_FOV_KICK if boosting else 0.0
	_boost_kick = lerpf(_boost_kick, boost_target, clampf(delta * (6.0 if boosting else 3.0), 0.0, 1.0))
	var desired := lerpf(Tuning.CAM_FOV_BASE, Tuning.CAM_FOV_SPEED, heat) + _boost_kick
	desired += Tuning.CAM_MULT_FOV_GAIN * m
	desired += sin(_breath) * Tuning.CAM_MULT_FOV_BREATH * m
	desired += Tuning.CAM_NEAR_MISS_FOV_PULSE * _pulse
	_fov = lerpf(_fov, desired, clampf(delta * 4.0, 0.0, 1.0))
	fov = _fov

	if _target == null:
		return
	var kart := _target

	# banking: lean into the lateral velocity of the kart; limit grows with the multiplier
	var safe_delta := maxf(delta, 0.0001)
	var inst_vx := kart.position.x - _last_x
	_last_x = kart.position.x
	_vx = lerpf(_vx, inst_vx / safe_delta, clampf(delta * 10.0, 0.0, 1.0))
	var bank_limit := Tuning.camera_bank_limit(mult)
	var bank_target := clampf(-_vx * Tuning.CAM_BANK_PER_MPS, -bank_limit, bank_limit)
	_bank = lerpf(_bank, bank_target, clampf(delta * 7.0, 0.0, 1.0))

	var follow_x := kart.position.x * 0.55 if bool(SaveManager.setting("drift_camera", true)) else 0.0
	position.x = lerpf(position.x, follow_x, clampf(delta * 6.0, 0.0, 1.0))
	position.y = lerpf(position.y, Tuning.CAM_OFFSET_Y + kart.position.y * 0.22, clampf(delta * 6.0, 0.0, 1.0))
	position.z = kart.position.z + Tuning.CAM_OFFSET_Z

	look_at(Vector3(position.x * 0.6, 1.1 + kart.position.y * 0.4, kart.position.z - 14.0), Vector3.UP)
	# roll around the view axis after look_at so the horizon stays readable
	var breath_roll := sin(_breath * 0.5) * Tuning.CAM_MULT_ROLL_BREATH * m
	rotate_object_local(Vector3(0, 0, 1), _bank + breath_roll)

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.6)
		var s := _shake * _shake
		h_offset = randf_range(-1.0, 1.0) * s * 0.35
		v_offset = randf_range(-1.0, 1.0) * s * 0.25
	else:
		h_offset = 0.0
		v_offset = 0.0
