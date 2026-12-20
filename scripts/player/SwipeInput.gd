class_name SwipeInput
extends Node
## SwipeInput — zero-lag gesture reader with DPI-aware swipe thresholds.
##
## One Control covers the whole screen while a run is active and reports gestures in the
## same frame they are recognised (`gui_input` on touch / emulated touch). Nothing is
## buffered through the physics step, so a swipe never feels late. The registered
## actions are forwarded to PlayerKart.request_* so a jump swiped in mid-air (or a
## second swipe during the steer lock) is buffered for 100–150 ms instead of dropped.
##
##   swipe left / right  -> change lane
##   swipe up            -> jump
##   swipe down          -> slide
##   tap                 -> nitro (needs a full meter)
##   press and hold      -> drift charge, release -> drift boost
##
## Keyboard equivalents for desktop testing are polled in _process.

signal swiped(direction: Vector2i)      # (-1,0) (1,0) (0,-1) (0,1)
signal tapped
signal hold_started
signal hold_released

## Swipe distance in design pixels at the reference density (160 dpi, 720-wide canvas).
@export var swipe_min_distance_px: float = 48.0
@export var reference_dpi: float = 160.0
@export var swipe_max_time: float = 0.45
@export var tap_max_time: float = 0.35
@export var hold_threshold: float = 0.22
const MIN_THRESHOLD_SCALE := 0.6
const MAX_THRESHOLD_SCALE := 2.5

var enabled: bool = false
var _active_pointer: int = -1
var _start_pos: Vector2 = Vector2.ZERO
var _start_time: float = 0.0
var _holding: bool = false
var _moved: bool = false

var player: PlayerKart = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(true)


## Bind to the kart: gestures are translated straight into kart actions, in the same
## frame they are recognised (buffering happens inside PlayerKart).
func setup(kart: PlayerKart) -> void:
	player = kart
	if not swiped.is_connected(_on_swiped):
		swiped.connect(_on_swiped)
		tapped.connect(_on_tapped)
		hold_started.connect(_on_hold_started)
		hold_released.connect(_on_hold_released)


func set_enabled(value: bool) -> void:
	enabled = value
	if not value:
		_active_pointer = -1
		_moved = false
		_holding = false


## Used by the headless autopilot and by keyboard input on desktop.
func force_steer(direction: int) -> void:
	if player and enabled:
		player.request_steer(direction)


## DPI-aware swipe distance in viewport/design pixels.
## The gesture asks for the same physical finger travel on every screen density:
##   physical_px = design_px * (dpi / 160), then converted back to viewport units
##   through the canvas stretch factor (window pixels / viewport width).
func swipe_threshold_px() -> float:
	var sens: float = maxf(0.4, float(SaveManager.setting("sensitivity", 1.0)))
	var design := swipe_min_distance_px / sens
	if DisplayServer.get_name() == "headless":
		return design
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		return design
	var win_w := float(DisplayServer.window_get_size().x)
	var vp := get_viewport()
	var vis_w := vp.get_visible_rect().size.x if vp != null else 0.0
	if win_w <= 0.0 or vis_w <= 0.0:
		return design
	var stretch := win_w / vis_w
	var dpi_scale := clampf(dpi / reference_dpi, MIN_THRESHOLD_SCALE, MAX_THRESHOLD_SCALE)
	return design * dpi_scale / maxf(0.01, stretch)


func _on_swiped(dir: Vector2i) -> void:
	if player == null or not enabled:
		return
	if dir.x != 0:
		player.request_steer(dir.x)
	elif dir.y < 0:
		player.request_jump()
	else:
		player.request_slide()


func _on_tapped() -> void:
	if player and enabled:
		player.use_nitro()


func _on_hold_started() -> void:
	if player and enabled:
		player.start_drift()


func _on_hold_released() -> void:
	if player:
		player.release_drift()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _active_pointer != -1:
				return
			_active_pointer = t.index
			_start_pos = t.position
			_start_time = Time.get_ticks_msec() / 1000.0
			_moved = false
			_holding = false
		else:
			if t.index != _active_pointer:
				return
			_active_pointer = -1
			var dt := Time.get_ticks_msec() / 1000.0 - _start_time
			if _holding:
				_holding = false
				hold_released.emit()
			elif not _moved and dt < tap_max_time:
				tapped.emit()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _active_pointer:
			return
		var delta := d.position - _start_pos
		var threshold := swipe_threshold_px()
		var elapsed := Time.get_ticks_msec() / 1000.0 - _start_time
		if not _moved and delta.length() >= threshold and elapsed <= swipe_max_time:
			_moved = true
			var dir := Vector2i.ZERO
			if absf(delta.x) > absf(delta.y):
				dir = Vector2i(1 if delta.x > 0.0 else -1, 0)
			else:
				dir = Vector2i(0, 1 if delta.y > 0.0 else -1)
			_active_pointer = -1
			swiped.emit(dir)


func _process(_delta: float) -> void:
	if not enabled:
		return
	# hold to drift (touch)
	if _active_pointer != -1 and not _moved and not _holding:
		var dt := Time.get_ticks_msec() / 1000.0 - _start_time
		if dt >= hold_threshold:
			_holding = true
			hold_started.emit()

	# keyboard mirror for desktop / headless smoke test
	if Input.is_action_just_pressed("trk_left"):
		swiped.emit(Vector2i(-1, 0))
	if Input.is_action_just_pressed("trk_right"):
		swiped.emit(Vector2i(1, 0))
	if Input.is_action_just_pressed("trk_jump"):
		swiped.emit(Vector2i(0, -1))
	if Input.is_action_just_pressed("trk_slide"):
		swiped.emit(Vector2i(0, 1))
	if Input.is_action_just_pressed("trk_nitro"):
		tapped.emit()
	if Input.is_action_just_pressed("trk_drift"):
		hold_started.emit()
	if Input.is_action_just_released("trk_drift"):
		hold_released.emit()
