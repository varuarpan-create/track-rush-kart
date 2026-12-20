class_name Coin
extends Node3D
## Pooled coin. Spins, bobs, and is pulled toward the kart while the Magnet Shell is live.
## Recycling (on_release / on_acquire) resets tweens, timers, spin and collision flags.

var active: bool = false
var collected: bool = false
var base_y: float = 1.05
var spin: float = 0.0
var magnet_pull: bool = false
var _tween: Tween = null


func build() -> void:
	var ring := MeshFactory.torus(0.22, 0.36, Tuning.COL_GOLD, 2.2)
	ring.rotation_degrees.x = 90.0
	add_child(ring)
	var core := MeshFactory.cyl(0.2, 0.05, Color("#ffe9a3"), 2.8, 0.6, 0.2, 12)
	core.rotation_degrees.x = 90.0
	add_child(core)
	spin = randf() * TAU


func place(lane: int, z: float, height: float = 1.05) -> void:
	position = Vector3(Tuning.lane_pos(lane), height, z)
	base_y = height
	active = true
	collected = false
	magnet_pull = false
	visible = true
	scale = Vector3.ONE
	rotation = Vector3.ZERO


func on_release() -> void:
	_kill_tweens()
	active = false
	collected = false
	magnet_pull = false
	visible = false
	spin = 0.0
	_reset_visual_state()
	set_meta("pooled", true)


func on_acquire() -> void:
	_kill_tweens()
	active = true
	collected = false
	magnet_pull = false
	spin = randf() * TAU
	rotation = Vector3(0.0, spin, 0.0)
	scale = Vector3.ONE
	visible = true
	set_meta("pooled", false)


func tick(delta: float, kart: PlayerKart) -> void:
	spin += delta * 3.2
	rotation.y = spin
	if magnet_pull:
		var target := kart.position + Vector3(0, 1.0, 0)
		position = position.lerp(target, clampf(delta * 7.0, 0.0, 1.0))
	else:
		position.y = base_y + sin(spin * 0.8) * 0.08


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
