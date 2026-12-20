class_name RunCoordinator
extends Node
## RunCoordinator — owns the run-state flow that used to live in Main.gd.
##
## Main.gd builds the world + UI and wires signals. This helper translates
## GameState transitions (showcase, countdown, running, paused, crash settle,
## summary) into gameplay side effects and drives the per-frame run tick.
##
##   MENU / LOCKER / SETTINGS  -> showcase camera orbits the kart, world is frozen
##   COUNTDOWN                 -> world reset, 3-2-1, input locked
##   RUNNING                   -> ticks kart, track, rivals, chaser, camera, HUD
##   PAUSED                    -> tree paused, pause card up
##   CRASHING                  -> slow settle, then GameState.finish_run() -> SUMMARY
##   SUMMARY                   -> crash card, instant retry

const REBASE_DISTANCE := 10000.0

var player: PlayerKart
var track: TrackManager
var rivals: RivalManager
var chaser: ChaserDrone
var cam: CameraRig
var swipe: SwipeInput
var hud: HUDScreen
var summary: SummaryScreen
var pause_card: PauseScreen
var countdown: CountdownOverlay
var speed_fx: TextureRect
var menu: MainMenuScreen
var locker: LockerScreen
var settings: SettingsScreen

var _angle: float = 0.0
var _countdown_left: float = 0.0
var _crash_left: float = 0.0
var _finished: bool = false
var _was_jumping: bool = false
var _auto_timer: float = 0.0
var _auto_target_lane: int = -1
var _rebased_at: float = 0.0
var _last_mult: float = 1.0


func setup(refs: Dictionary) -> void:
	player = refs.get("player")
	track = refs.get("track")
	rivals = refs.get("rivals")
	chaser = refs.get("chaser")
	cam = refs.get("cam")
	swipe = refs.get("swipe")
	hud = refs.get("hud")
	summary = refs.get("summary")
	pause_card = refs.get("pause_card")
	countdown = refs.get("countdown")
	speed_fx = refs.get("speed_fx")
	menu = refs.get("menu")
	locker = refs.get("locker")
	settings = refs.get("settings")


# -------------------------------------------------------------------- run flow
func start_run() -> void:
	if not GameState.can_transition(GameState.State.COUNTDOWN):
		GameState.to_menu()
	GameState.start_run()


## External pause hook (HUD button, keyboard, headless test).
func toggle_pause() -> void:
	if GameState.state == GameState.State.RUNNING:
		GameState.set_state(GameState.State.PAUSED)
	elif GameState.state == GameState.State.PAUSED:
		GameState.set_state(GameState.State.RUNNING)


func on_state_changed(_prev: int, now: int) -> void:
	match now:
		GameState.State.MENU:
			_end_run_visuals()
			_show_screen(menu)
			player.visible = true
			player.reset_for_run()
			player.setup(SaveManager.appearance())
			track.reset()
			swipe.set_enabled(false)
			menu.refresh()
			AudioSys.set_menu_mode()
			AudioSys.play_music()
		GameState.State.LOCKER:
			_show_screen(locker)
			player.visible = false
			locker.refresh()
		GameState.State.SETTINGS:
			_show_screen(settings)
			player.visible = false
			settings.refresh()
		GameState.State.COUNTDOWN:
			_show_screen(hud)
			hud.on_run_start()
			player.visible = true
			player.reset_for_run()
			player.setup(SaveManager.appearance())
			track.reset()
			rivals.reset()
			chaser.reset()
			chaser.visible = true
			cam.position = Vector3(0, Tuning.CAM_OFFSET_Y, Tuning.CAM_OFFSET_Z)
			cam.reset_follow()
			_was_jumping = false
			_finished = false
			_crash_left = 0.0
			_auto_timer = 0.0
			_auto_target_lane = -1
			_rebased_at = 0.0
			_last_mult = 1.0
			_countdown_left = Tuning.COUNTDOWN_TIME
			countdown.begin()
			swipe.set_enabled(false)
			AudioSys.play_music()
		GameState.State.RUNNING:
			countdown.finish()
			swipe.set_enabled(true)
		GameState.State.PAUSED:
			pause_card.show_pause(GameState.run_score)
			pause_card.visible = true
		GameState.State.CRASHING:
			swipe.set_enabled(false)
			countdown.finish()
			pause_card.visible = false
			hud.clear_callouts()
		GameState.State.SUMMARY:
			pause_card.visible = false
			hud.on_run_end()
			hud.visible = false
			summary.visible = true
			player.visible = true
		_:
			pass


func _show_screen(screen: Control) -> void:
	for s in [menu, locker, settings, summary, pause_card]:
		s.visible = s == screen
	hud.visible = screen == hud
	countdown.visible = false


func _end_run_visuals() -> void:
	pause_card.visible = false
	summary.visible = false
	hud.on_run_end()
	hud.visible = false
	countdown.visible = false
	speed_fx.modulate.a = 0.0


# ------------------------------------------------------------------- main loop
## Called from Main._process every frame.
func tick(delta: float) -> void:
	match GameState.state:
		GameState.State.MENU, GameState.State.LOCKER, GameState.State.SETTINGS:
			_tick_showcase(delta)
		GameState.State.COUNTDOWN:
			_tick_countdown(delta)
			cam.tick(delta, 0.0)
		GameState.State.RUNNING:
			_tick_running(delta)
		GameState.State.CRASHING:
			_tick_crash(delta)


## Slow turntable around the parked kart (the "menu showcase").
func _tick_showcase(delta: float) -> void:
	_angle += delta * 0.42
	cam.showcase_tick(delta, _angle)
	speed_fx.modulate.a = 0.0
	player.tick(delta)
	AudioSys.set_intensity(0.0)


func _tick_countdown(delta: float) -> void:
	_countdown_left -= delta
	var n := int(ceil(_countdown_left))
	if n != countdown.current:
		countdown.set_value(n)
	if _countdown_left <= 0.0:
		GameState.set_state(GameState.State.RUNNING)


func _tick_running(delta: float) -> void:
	GameState.tick_run(delta)
	player.advance(delta)
	player.tick(delta)
	track.tick(delta, player)

	if _was_jumping and not player.is_jumping:
		cam.kick(Tuning.CAM_LANDING_SHAKE)
	_was_jumping = player.is_jumping

	rivals.tick(delta, player, GameState.speed_current, player.emp_timer > 0.0)
	chaser.tick(delta, player, player.emp_timer > 0.0)

	var heat := clampf((GameState.speed_current - Tuning.SPEED_START) /
		maxf(1.0, Tuning.SPEED_MAX - Tuning.SPEED_START), 0.0, 1.0)
	# multiplier climbs (near misses, overtakes, boosts) pair with camera juice
	var mult := GameState.multiplier
	if mult > _last_mult + 0.001:
		cam.multiplier_kick()
	_last_mult = mult
	cam.tick(delta, heat, mult)
	hud.tick_hud(player, chaser.gap, delta)
	AudioSys.set_intensity(heat)

	if bool(SaveManager.setting("motion_blur", true)):
		var target := 0.18 + heat * 0.34
		if GameState.boost_timer > 0.0:
			target += 0.3
		speed_fx.modulate.a = lerpf(speed_fx.modulate.a, target, clampf(delta * 4.0, 0.0, 1.0))
	else:
		speed_fx.modulate.a = 0.0

	if GameState.auto_pilot:
		_autopilot(delta)

	# rebase the world every 10 km so float precision never bites a long run
	if player.position.z < _rebased_at - REBASE_DISTANCE:
		_rebased_at -= REBASE_DISTANCE
		player.position.z += REBASE_DISTANCE
		track.rebase(REBASE_DISTANCE)


func _tick_crash(delta: float) -> void:
	_crash_left -= delta
	player.tick(delta)          # keeps the wreck animating, but nothing advances
	cam.tick(delta, 0.0)
	speed_fx.modulate.a = lerpf(speed_fx.modulate.a, 0.0, clampf(delta * 3.0, 0.0, 1.0))
	if _crash_left <= 0.0 and not _finished:
		_finished = true
		GameState.finish_run()


# ------------------------------------------------------------------- signals
func on_run_finished(_summary: Dictionary) -> void:
	summary.show_summary(GameState.last_summary)
	GameState.set_state(GameState.State.SUMMARY)


func on_crash(_cause: String) -> void:
	if GameState.state != GameState.State.RUNNING:
		return
	cam.kick(1.0)
	_crash_left = Tuning.CRASH_SETTLE_TIME
	GameState.set_state(GameState.State.CRASHING)


func on_caught() -> void:
	if GameState.state != GameState.State.RUNNING:
		return
	GameState.toast_msg("DRONE CAUGHT YOU")
	player.take_hit("drone")
	if player.alive:
		# shield swallowed it: push the drone back so the run can continue
		chaser.push(20.0)


func on_power_gained(power: int) -> void:
	hud.show_power(power, player.power_timer)


func on_power_picked(power: int) -> void:
	hud.show_power(power, player.power_timer)
	# EMP SHOCKWAVE and friends go to the HUD callout banner, never the score block
	hud.show_callout(Catalog.power_name(power))


# ------------------------------------------------------------------ autopilot
## Headless smoke test uses this: dodge hazards, grab anything, nitro when full.
## It commits to a clear target lane and steps toward it one lane at a time, but never
## cuts across a middle lane that still has a hazard close ahead.
func _autopilot(delta: float) -> void:
	if player.nitro >= 1.0:
		player.use_nitro()
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = 0.05

	# nearest blocking hazard ahead in each lane (metres of clear road)
	var nearest := [INF, INF, INF]
	for o in track.obstacles:
		if not is_instance_valid(o) or not o.active:
			continue
		if o.kind == Tuning.ObKind.RAMP:
			continue
		# distance to the danger zone in front, and whether its rear is already behind us
		var front_gap: float = player.position.z - o.position.z - o.half_d - Tuning.PLAYER_HALF_D
		var rear_gap: float = player.position.z - o.position.z + o.half_d + Tuning.PLAYER_HALF_D
		if rear_gap <= 0.0:
			continue                     # fully behind the kart
		# alongside obstacles count as 0 room: steering into that lane would clip them
		nearest[o.lane] = minf(nearest[o.lane], maxf(0.0, front_gap))

	# drop a target lane we already reached, or one that became unsafe while approaching
	if _auto_target_lane >= 0 and (_auto_target_lane == player.lane or nearest[_auto_target_lane] < 4.0):
		_auto_target_lane = -1

	if _auto_target_lane < 0:
		if nearest[player.lane] > 30.0:
			return
		var best_lane: int = player.lane
		var best_steps: int = 99
		var best_room: float = nearest[player.lane]
		for ln in Tuning.LANE_COUNT:
			if ln == player.lane:
				continue
			var steps := absi(ln - player.lane)
			var room: float = nearest[ln]
			if room <= best_room + 4.0:
				continue
			if steps == 2:
				var mid: int = Tuning.clamp_lane(player.lane + (ln - player.lane) / 2)
				if nearest[mid] < 6.0:
					continue      # cannot cross the middle lane in time
			if steps < best_steps or (steps == best_steps and room > best_room):
				best_lane = ln
				best_steps = steps
				best_room = room
		if best_lane == player.lane:
			return
		_auto_target_lane = best_lane

	if _auto_target_lane != player.lane:
		swipe.force_steer(1 if _auto_target_lane > player.lane else -1)
