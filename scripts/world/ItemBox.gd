class_name ItemBox
extends Node3D
## Mario-Kart style pickup crate. Grants one of the four offline power-ups at random.
## Recycling (on_release / on_acquire) resets tweens, timers, bobbing and pickup state.

var active: bool = false
var taken: bool = false
var _t: float = 0.0
var _spin: float = 0.0
var _tween: Tween = null


func build() -> void:
	var frame := MeshFactory.box(Vector3(1.1, 1.1, 1.1), Color("#0f1522"), 0.6, 0.4, 0.3)
	add_child(frame)
	# glowing edges
	for axis in 3:
		for s in [-1.0, 1.0]:
			var size := Vector3(1.16, 0.1, 0.1)
			var pos := Vector3.ZERO
			if axis == 0:
				size = Vector3(1.16, 0.1, 0.1)
				pos = Vector3(0, s * 0.55, 0.55)
			elif axis == 1:
				size = Vector3(0.1, 1.16, 0.1)
				pos = Vector3(s * 0.55, 0, 0.55)
			else:
				size = Vector3(0.1, 0.1, 1.16)
				pos = Vector3(s * 0.55, 0.55, 0)
			var e := MeshFactory.box(size, Tuning.COL_ORANGE, 2.6)
			e.position = pos
			add_child(e)
	var q := MeshFactory.sphere(0.3, Tuning.COL_ORANGE, 3.0)
	add_child(q)
	_spin = randf() * TAU


func place(lane: int, z: float) -> void:
	position = Vector3(Tuning.lane_pos(lane), 1.1, z)
	active = true
	taken = false
	visible = true
	scale = Vector3.ONE
	rotation = Vector3.ZERO
	_t = 0.0


func on_release() -> void:
	_kill_tweens()
	active = false
	taken = false
	visible = false
	_t = 0.0
	_spin = 0.0
	_reset_visual_state()
	set_meta("pooled", true)


func on_acquire() -> void:
	_kill_tweens()
	active = true
	taken = false
	_t = 0.0
	_spin = randf() * TAU
	rotation = Vector3(0.0, _spin, 0.0)
	scale = Vector3.ONE
	visible = true
	set_meta("pooled", false)


func tick(delta: float) -> void:
	_spin += delta * 2.0
	rotation.y = _spin
	_t += delta
	position.y = 1.1 + sin(_t * 2.2) * 0.12


func _kill_tweens() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _reset_visual_state() -> void:
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	position = Vector3.ZERO
	for child in get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).material_overlay = null
