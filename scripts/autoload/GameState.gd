extends Node
## GameState — the game's finite state machine + the live run ledger.
##
##  BOOT -> MENU <-> LOCKER
##              <-> SETTINGS
##              -> COUNTDOWN -> RUNNING <-> PAUSED
##                              RUNNING  -> CRASHING -> SUMMARY -> COUNTDOWN (retry)
##                                                             -> MENU
##
## Nothing in the game reads input while PAUSED, everything is one frame away from
## restarting from SUMMARY (instant retry, no level select anywhere).

enum State { BOOT, MENU, LOCKER, SETTINGS, COUNTDOWN, RUNNING, PAUSED, CRASHING, SUMMARY }

signal state_changed(prev: int, new_state: int)
signal run_started
signal run_finished(summary: Dictionary)
signal score_changed(score: int)
signal coins_changed(run_coins: int)
signal multiplier_changed(mult: float)
signal power_changed(power: int)
signal countdown_tick(value: int)
signal toast(text: String)

var state: int = State.BOOT
var previous_state: int = State.BOOT

# --- live run ledger --------------------------------------------------------
var run_score: int = 0
var run_distance: float = 0.0
var run_coins: int = 0
var run_near_misses: int = 0
var run_overtakes: int = 0
var run_time: float = 0.0
var multiplier: float = 1.0
var clean_timer: float = 0.0
var speed_current: float = Tuning.SPEED_START
var speed_target: float = Tuning.SPEED_START
var boost_timer: float = 0.0
var boost_mult: float = 1.0

# --- meta ------------------------------------------------------------------
var last_summary: Dictionary = {}
var auto_pilot: bool = false       # headless smoke test drives the kart through this
var session_started_ms: int = 0
var _run_finalized: bool = false   # guards finish_run() against a double bank


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	session_started_ms = Time.get_ticks_msec()


## Keyboard bindings for desktop/headless testing. Touch never needs these: swipes and
## taps are read directly by SwipeInput.gd.
func _setup_input_map() -> void:
	var binds := {
		"trk_left": [KEY_A, KEY_LEFT],
		"trk_right": [KEY_D, KEY_RIGHT],
		"trk_jump": [KEY_W, KEY_UP, KEY_SPACE],
		"trk_slide": [KEY_S, KEY_DOWN],
		"trk_nitro": [KEY_SHIFT, KEY_N],
		"trk_drift": [KEY_CTRL, KEY_C],
		"trk_pause": [KEY_ESCAPE, KEY_P],
	}
	for action in binds:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in binds[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# --------------------------------------------------------------- state machine
func can_transition(to: int) -> bool:
	match state:
		State.BOOT:
			return to == State.MENU
		State.MENU:
			return to in [State.LOCKER, State.SETTINGS, State.COUNTDOWN, State.MENU]
		State.LOCKER, State.SETTINGS:
			return to in [State.MENU, State.COUNTDOWN, State.LOCKER, State.SETTINGS]
		State.COUNTDOWN:
			return to in [State.RUNNING, State.MENU]
		State.RUNNING:
			return to in [State.PAUSED, State.CRASHING, State.SUMMARY, State.MENU]
		State.PAUSED:
			return to in [State.RUNNING, State.SUMMARY, State.MENU, State.SETTINGS, State.LOCKER]
		State.CRASHING:
			return to == State.SUMMARY
		State.SUMMARY:
			return to in [State.COUNTDOWN, State.MENU, State.LOCKER, State.MENU]
	return false


func set_state(to: int) -> bool:
	if to < State.BOOT or to > State.SUMMARY:
		push_warning("TrackRush: unknown state %d" % to)
		return false
	if to == state:
		return true
	if not can_transition(to):
		push_warning("TrackRush: illegal state transition %d -> %d" % [state, to])
		return false
	previous_state = state
	state = to
	get_tree().paused = to == State.PAUSED
	state_changed.emit(previous_state, state)
	return true


func is_running() -> bool:
	return state == State.RUNNING


# -------------------------------------------------------------------- run data
func reset_run() -> void:
	_run_finalized = false
	run_score = 0
	run_distance = 0.0
	run_coins = 0
	run_near_misses = 0
	run_overtakes = 0
	run_time = 0.0
	multiplier = 1.0
	clean_timer = 0.0
	speed_current = Tuning.SPEED_START
	speed_target = Tuning.SPEED_START
	boost_timer = 0.0
	boost_mult = 1.0


## Distance is cumulative; speed ramps smoothly with it (pure endless scaling).
func tick_run(delta: float) -> void:
	delta = clampf(delta, 0.0, 0.1)        # a hitched frame can never teleport the run
	run_time += delta
	var ramp := Tuning.SPEED_RAMP_PER_M * maxf(0.0, run_distance)
	speed_target = clampf(Tuning.SPEED_START + ramp, Tuning.SPEED_START, Tuning.SPEED_MAX)
	if boost_timer > 0.0:
		var boost_add := Tuning.NITRO_SPEED * maxf(1.0, boost_mult)
		speed_target = minf(Tuning.SPEED_MAX + boost_add, speed_target + boost_add)
	speed_current = lerpf(speed_current, speed_target, clampf(delta * Tuning.SPEED_SMOOTH, 0.0, 1.0))
	speed_current = maxf(0.0, speed_current)
	run_distance += speed_current * delta
	boost_timer = maxf(0.0, boost_timer - delta)
	if boost_timer <= 0.0:
		boost_mult = 1.0

	# clean-driving multiplier slowly decays back to 1x if nothing exciting happens
	clean_timer += delta
	if clean_timer > Tuning.MULT_DECAY_TIME and multiplier > 1.0:
		multiplier = maxf(1.0, multiplier - delta * 0.25)
		multiplier_changed.emit(multiplier)

	var gained := int(speed_current * delta * Tuning.SCORE_PER_METRE * multiplier)
	if gained > 0:
		run_score += gained
		score_changed.emit(run_score)


func add_score(amount: int, show_mult: bool = false) -> void:
	var v := int(round(amount * multiplier))
	run_score += v
	score_changed.emit(run_score)
	if show_mult:
		multiplier_changed.emit(multiplier)


func add_coin(value: int = 1) -> void:
	value = maxi(0, value)
	run_coins += value
	coins_changed.emit(run_coins)
	add_score(Tuning.COIN_SCORE)


func add_near_miss() -> void:
	run_near_misses += 1
	bump_multiplier(0.1)
	add_score(Tuning.NEAR_MISS_SCORE, true)
	clean_timer = 0.0


func add_overtake() -> void:
	run_overtakes += 1
	bump_multiplier(0.05)
	add_score(Tuning.OVERTAKE_SCORE, true)
	clean_timer = 0.0


func add_ramp_bonus() -> void:
	add_score(Tuning.RAMP_SCORE)
	clean_timer = 0.0


func bump_multiplier(by: float) -> void:
	multiplier = clampf(multiplier + by, 1.0, Tuning.MULT_MAX)
	clean_timer = 0.0
	multiplier_changed.emit(multiplier)


func reset_multiplier() -> void:
	multiplier = 1.0
	multiplier_changed.emit(multiplier)


func start_boost(seconds: float, mult: float) -> void:
	boost_timer = maxf(boost_timer, seconds)
	boost_mult = maxf(boost_mult, mult)


func start_run() -> void:
	reset_run()
	set_state(State.COUNTDOWN)
	run_started.emit()


func finish_run() -> void:
	if _run_finalized:
		push_warning("TrackRush: finish_run() called twice; ignoring")
		return
	_run_finalized = true
	var summary := SaveManager.record_run(
		maxi(0, run_score), maxf(0.0, run_distance), maxi(0, run_coins),
		maxi(0, run_near_misses), maxi(0, run_overtakes), maxf(0.0, run_time))
	last_summary = summary
	run_finished.emit(summary)


func to_menu() -> void:
	set_state(State.MENU)


# ------------------------------------------------------------------ haptics
func vibrate(ms: int) -> void:
	if bool(SaveManager.setting("haptics", true)):
		Input.vibrate_handheld(ms)


func toast_msg(text: String) -> void:
	toast.emit(text)
