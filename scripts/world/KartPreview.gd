class_name KartPreview
extends Node3D
## KartPreview — turntable binding for the locker SubViewport. It owns the
## Appearance model and the spin state, so LockerScreen only renders UI and asks
## this node to show an appearance dictionary.

const BASE_SPIN_VEL := 0.6
const IDLE_EASE := 1.6
const MAX_SPIN_VEL := 9.0
const DEFAULT_SCALE := 0.94

var spin: float = 0.0
var spin_vel: float = BASE_SPIN_VEL
var _model: Node3D = null


## Swap the preview model. Frees the previous Appearance model cleanly.
func bind(app: Dictionary, model_scale: float = DEFAULT_SCALE) -> void:
	if _model != null and is_instance_valid(_model):
		_model.queue_free()
		_model = null
	_model = Appearance.build_kart(app, true, true)
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)


## Advance the turntable. While dragging, the gesture sets spin_vel directly.
func spin_tick(delta: float, dragging: bool = false) -> void:
	if not dragging:
		spin_vel = lerpf(spin_vel, BASE_SPIN_VEL, clampf(delta * IDLE_EASE, 0.0, 1.0))
	spin += spin_vel * delta
	rotation.y = spin


func kick_vel(velocity: float) -> void:
	spin_vel = clampf(velocity, -MAX_SPIN_VEL, MAX_SPIN_VEL)


func nudge_spin(radians: float) -> void:
	spin += radians


func current_model() -> Node3D:
	return _model
