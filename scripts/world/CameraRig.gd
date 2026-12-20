class_name CameraRig
extends Camera3D
## CameraRig — chase cam with:
##  - speed FOV kick
##  - boost FOV kick (extra punch while a nitro / drift / turbo boost is live)
##  - banking tilt into lane changes (roll around the view axis)
##  - subtle micro-shake for near misses and absorbed hits, strong shake on a crash
## `drift_camera` setting disables the lateral follow if the player wants a calmer view.

var _shake: float = 0.0
var _target: Node3D
var _fov: float = Tuning.CAM_FOV_BASE
var _bank: float = 0.0
var _boost_kick: float = 0.0
var _last_x: float = 0.0
var _vx: float = 0.0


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
	h_offset = 0.0
	v_offset = 0.0
	rotation = Vector3.ZERO


func kick(strength: float) -> void:
	_shake = minf(1.0, _shake + strength)


## Subtle micro-shake for near misses.
func near_miss_kick() -> void:
	kick(Tuning.CAM_NEAR_MISS_SHAKE)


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
	h_offset = 0.0
	v_offset = 0.0


func tick(delta: float, speed_norm: float) -> void:
	var heat := clampf(speed_norm, 0.0, 1.0)

	# FOV: speed ramp + boost kick
	var boosting := GameState.boost_timer > 0.0
	var boost_target := Tuning.CAM_BOOST_FOV_KICK if boosting else 0.0
	_boost_kick = lerpf(_boost_kick, boost_target, clampf(delta * (6.0 if boosting else 3.0), 0.0, 1.0))
	var desired := lerpf(Tuning.CAM_FOV_BASE, Tuning.CAM_FOV_SPEED, heat) + _boost_kick
	_fov = lerpf(_fov, desired, clampf(delta * 4.0, 0.0, 1.0))
	fov = _fov

	if _target == null:
		return
	var kart := _target

	# banking: lean into the lateral velocity of the kart
	var safe_delta := maxf(delta, 0.0001)
	var inst_vx := kart.position.x - _last_x
	_last_x = kart.position.x
	_vx = lerpf(_vx, inst_vx / safe_delta, clampf(delta * 10.0, 0.0, 1.0))
	var bank_target := clampf(-_vx * Tuning.CAM_BANK_PER_MPS, -Tuning.CAM_BANK_MAX, Tuning.CAM_BANK_MAX)
	_bank = lerpf(_bank, bank_target, clampf(delta * 7.0, 0.0, 1.0))

	var follow_x := kart.position.x * 0.55 if bool(SaveManager.setting("drift_camera", true)) else 0.0
	position.x = lerpf(position.x, follow_x, clampf(delta * 6.0, 0.0, 1.0))
	position.y = lerpf(position.y, Tuning.CAM_OFFSET_Y + kart.position.y * 0.22, clampf(delta * 6.0, 0.0, 1.0))
	position.z = kart.position.z + Tuning.CAM_OFFSET_Z

	look_at(Vector3(position.x * 0.6, 1.1 + kart.position.y * 0.4, kart.position.z - 14.0), Vector3.UP)
	# roll around the view axis after look_at so the horizon stays readable
	rotate_object_local(Vector3(0, 0, 1), _bank)

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.6)
		var s := _shake * _shake
		h_offset = randf_range(-1.0, 1.0) * s * 0.35
		v_offset = randf_range(-1.0, 1.0) * s * 0.25
	else:
		h_offset = 0.0
		v_offset = 0.0
