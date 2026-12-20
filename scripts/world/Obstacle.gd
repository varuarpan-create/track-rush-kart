class_name Obstacle
extends Node3D
## One pooled track hazard. Geometry is built once at construction (the pool creates it
## lazily) and then the node is only moved, never rebuilt. Recycling resets tweens,
## timers and collision flags (scored / passed_frame / rotation / scale).

var kind: int = Tuning.ObKind.LOW_BARRIER
var lane: int = 1
var active: bool = false
var scored: bool = false
var passed_frame: int = -1
var half_w: float = 1.4
var half_d: float = 0.5
var y_min: float = 0.0
var y_max: float = 1.0
var _tween: Tween = null


func build(k: int) -> void:
	kind = k
	match k:
		Tuning.ObKind.LOW_BARRIER:
			_build_low()
		Tuning.ObKind.OVERHEAD_BAR:
			_build_overhead()
		Tuning.ObKind.BLOCK:
			_build_block()
		Tuning.ObKind.TRAIN:
			_build_train()
		Tuning.ObKind.RAMP:
			_build_ramp()


func _build_low() -> void:
	# LOW JUMP GATE: low, wide, bright yellow rail -> reads as "jump over".
	half_w = 1.35
	half_d = 0.35
	y_min = 0.0
	y_max = 0.95
	var body := MeshFactory.box(Vector3(2.7, 0.5, 0.5), Tuning.COL_GATE_BODY, 0.25, 0.3, 0.5)
	body.position = Vector3(0, 0.42, 0)
	add_child(body)
	for i in 3:
		var stripe := MeshFactory.box(Vector3(0.42, 0.5, 0.52), Tuning.COL_GATE_YELLOW, 1.8)
		stripe.position = Vector3(-0.9 + i * 0.9, 0.42, 0)
		add_child(stripe)
	var top := MeshFactory.box(Vector3(2.88, 0.11, 0.64), Tuning.COL_GATE_YELLOW, 3.4)
	top.position = Vector3(0, 0.74, 0)
	add_child(top)
	for side in [-1.0, 1.0]:
		var foot := MeshFactory.box(Vector3(0.22, 0.2, 0.7), Tuning.COL_GATE_YELLOW, 1.2)
		foot.position = Vector3(side * 1.3, 0.1, 0)
		add_child(foot)


func _build_overhead() -> void:
	# OVERHEAD SLIDE GATE: hangs high, bright cyan lower lip -> reads as "slide under".
	half_w = 1.35
	half_d = 0.4
	y_min = 1.35
	y_max = 3.0
	var bar := MeshFactory.box(Vector3(2.8, 0.7, 0.6), Tuning.COL_TALL_BODY, 0.22, 0.35, 0.45)
	bar.position = Vector3(0, 2.0, 0)
	add_child(bar)
	var lip := MeshFactory.box(Vector3(2.92, 0.12, 0.68), Tuning.COL_CYAN, 3.4)
	lip.position = Vector3(0, 1.42, 0)
	add_child(lip)
	var neon := MeshFactory.box(Vector3(2.9, 0.08, 0.64), Tuning.COL_CYAN, 2.4)
	neon.position = Vector3(0, 1.95, 0)
	add_child(neon)
	var sign2 := MeshFactory.box(Vector3(1.2, 0.28, 0.1), Tuning.COL_CYAN, 2.4)
	sign2.position = Vector3(0, 2.25, -0.32)
	add_child(sign2)
	for side in [-1.0, 1.0]:
		var hang := MeshFactory.box(Vector3(0.08, 1.4, 0.08), Color("#4a5365"), 0.5, 0.7, 0.3)
		hang.position = Vector3(side * 1.3, 3.2, 0)
		add_child(hang)


func _build_block() -> void:
	# TALL BARRIER: dark slab with red rim strips on every corner and a red top cap.
	half_w = 1.35
	half_d = 0.85
	y_min = 0.0
	y_max = 2.6
	var base := MeshFactory.box(Vector3(2.6, 2.3, 1.6), Tuning.COL_TALL_BODY, 0.22, 0.35, 0.4)
	base.position = Vector3(0, 1.15, 0)
	add_child(base)
	for i in 3:
		var edge := MeshFactory.box(Vector3(2.64, 0.07, 1.64), Tuning.COL_DANGER, 2.0)
		edge.position = Vector3(0, 0.35 + i * 0.9, 0)
		add_child(edge)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var rim := MeshFactory.box(Vector3(0.09, 2.32, 0.09), Tuning.COL_DANGER, 3.2)
			rim.position = Vector3(sx * 1.31, 1.15, sz * 0.81)
			add_child(rim)
	var top := MeshFactory.box(Vector3(2.74, 0.16, 1.74), Tuning.COL_DANGER, 2.8)
	top.position = Vector3(0, 2.36, 0)
	add_child(top)


func _build_train() -> void:
	# LONG TRAIN: tall red-rimmed wall; cyan windows say "solid, not a gap".
	half_w = 1.45
	half_d = 5.5
	y_min = 0.0
	y_max = 3.2
	var body := MeshFactory.box(Vector3(2.8, 2.4, 11.0), Tuning.COL_TALL_BODY, 0.18, 0.4, 0.4)
	body.position = Vector3(0, 1.7, 0)
	add_child(body)
	var roof := MeshFactory.box(Vector3(2.9, 0.2, 11.05), Tuning.COL_DANGER, 0.6, 0.5, 0.4)
	roof.position = Vector3(0, 2.98, 0)
	add_child(roof)
	for side in [-1.0, 1.0]:
		var skirt := MeshFactory.box(Vector3(0.10, 0.22, 11.02), Tuning.COL_DANGER, 2.8)
		skirt.position = Vector3(side * 1.42, 0.62, 0)
		add_child(skirt)
		var top_rim := MeshFactory.box(Vector3(0.10, 0.14, 11.02), Tuning.COL_DANGER, 2.8)
		top_rim.position = Vector3(side * 1.42, 2.82, 0)
		add_child(top_rim)
	for i in 5:
		var w := MeshFactory.box(Vector3(2.84, 0.5, 1.1), Tuning.COL_CYAN, 1.6, 0.2, 0.2)
		w.position = Vector3(0, 2.0, -4.0 + i * 2.0)
		add_child(w)
	# front warning light so a train reads as a wall from far away
	var warn := MeshFactory.box(Vector3(2.6, 0.2, 0.12), Tuning.COL_DANGER, 3.4)
	warn.position = Vector3(0, 2.7, -5.52)
	add_child(warn)


func _build_ramp() -> void:
	half_w = 1.3
	half_d = 2.0
	y_min = -1.0
	y_max = -1.0          # negative range => never a collision, it's a launch pad
	var wedge := MeshFactory.prism(2.6, 1.05, 4.0, Color("#232a3a"), 0.2)
	add_child(wedge)
	var strip := MeshFactory.box(Vector3(2.2, 0.05, 3.6), Tuning.COL_ORANGE, 2.6)
	strip.position = Vector3(0, 1.06, 0.1)
	strip.rotation_degrees.x = -14.0
	add_child(strip)
	for side in [-1.0, 1.0]:
		var rail := MeshFactory.box(Vector3(0.12, 0.5, 3.9), Tuning.COL_CYAN, 1.8)
		rail.position = Vector3(side * 1.25, 0.55, 0)
		rail.rotation_degrees.x = -14.0
		add_child(rail)


func place(l: int, z: float) -> void:
	lane = l
	position = Vector3(Tuning.lane_pos(l), 0.0, z)
	active = true
	scored = false
	passed_frame = -1
	visible = true
	scale = Vector3.ONE
	rotation = Vector3.ZERO


func on_release() -> void:
	_kill_tweens()
	active = false
	scored = false
	passed_frame = -1
	visible = false
	_reset_visual_state()
	set_meta("pooled", true)


func on_acquire() -> void:
	_kill_tweens()
	active = true
	scored = false
	passed_frame = -1
	scale = Vector3.ONE
	rotation = Vector3.ZERO
	visible = true
	set_meta("pooled", false)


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


## Axis-aligned overlap test against the player hitbox dictionary.
func blocks(box: Dictionary) -> bool:
	if y_max <= y_min:
		return false
	if absf(position.z - float(box["z"])) > half_d + float(box["half_d"]):
		return false
	if absf(position.x - float(box["x"])) > half_w + float(box["half_w"]):
		return false
	return float(box["y_max"]) > y_min and float(box["y_min"]) < y_max


func near_miss_ok(box: Dictionary) -> bool:
	# adjacent lane, same z window -> near miss
	if absf(position.z - float(box["z"])) > half_d + Tuning.NEAR_MISS_Z_WINDOW:
		return false
	var gap := absf(position.x - float(box["x"]))
	return gap > (half_w + float(box["half_w"])) - Tuning.NEAR_MISS_INNER_MARGIN \
		and gap < Tuning.LANE_X + Tuning.NEAR_MISS_OUTER_LANE
