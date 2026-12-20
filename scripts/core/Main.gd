extends Node
## Main.gd — the only scene in Track Rush Kart.
##
## Main builds the entire 3D world and every UI screen from code (no imported scenes,
## no assets), wires node signals together, and delegates the run flow (countdown,
## active run, pause, crash settle, summary) to RunCoordinator.
##
## Offline: nothing here opens a socket, a file dialog or an HTTP request.

var world: Node3D
var player: PlayerKart
var track: TrackManager
var rivals: RivalManager
var chaser: ChaserDrone
var cam: CameraRig
var swipe: SwipeInput

var ui: Control
var menu: MainMenuScreen
var locker: LockerScreen
var settings: SettingsScreen
var hud: HUDScreen
var summary: SummaryScreen
var pause_card: PauseScreen
var countdown: CountdownOverlay
var toasts: ToastLayer
var fade: ColorRect
var speed_fx: TextureRect

var coordinator: RunCoordinator


func _ready() -> void:
	# Main keeps ticking while the tree is paused so the pause card stays usable.
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(20261219)
	_ensure_actions()
	_build_world()
	_build_ui()
	_build_coordinator()
	_wire()
	GameState.set_state(GameState.State.MENU)
	_apply_settings()
	var _ads := get_node_or_null("/root/UnityAds") as UnityAdsManager
	if _ads:
		_ads.banner_inset_changed.connect(_on_banner_inset_changed)
		_on_banner_inset_changed(_ads.banner_inset)
	GameState.state_changed.connect(_on_game_state_changed)
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/tools/HeadlessTest.gd").new())


## Keyboard mirror so the game is playable on desktop while iterating. On device the
## real input is the touch gesture reader in SwipeInput.gd.
func _ensure_actions() -> void:
	var map := {
		"trk_left": [KEY_LEFT, KEY_A],
		"trk_right": [KEY_RIGHT, KEY_D],
		"trk_jump": [KEY_UP, KEY_W],
		"trk_slide": [KEY_DOWN, KEY_S],
		"trk_nitro": [KEY_SPACE],
		"trk_drift": [KEY_SHIFT],
		"trk_pause": [KEY_ESCAPE],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ world build
func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_build_environment()

	track = TrackManager.new()
	track.name = "Track"
	world.add_child(track)

	player = PlayerKart.new()
	player.name = "Player"
	world.add_child(player)

	track.setup(player)
	player.setup(SaveManager.appearance())
	player.visible = true

	rivals = RivalManager.new()
	rivals.name = "Rivals"
	world.add_child(rivals)
	rivals.setup(player)

	chaser = ChaserDrone.new()
	chaser.name = "Chaser"
	world.add_child(chaser)
	chaser.setup()

	cam = CameraRig.new()
	cam.name = "Camera"
	world.add_child(cam)
	cam.setup(player)
	cam.current = true

	swipe = SwipeInput.new()
	swipe.name = "Swipe"
	add_child(swipe)
	swipe.setup(player)


## Night tunnel mood: obsidian background, cool ambient, orange rim light + fog.
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "Env"
	var env := Environment.new()
	# Background, ambient and exponential fog all come from Tuning so the far track
	# fades into dark slate / amber atmosphere instead of a black void.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Tuning.ENV_BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Tuning.AMBIENT_COLOR
	env.ambient_light_energy = Tuning.AMBIENT_ENERGY
	env.fog_enabled = true
	env.fog_light_color = Tuning.FOG_LIGHT_COLOR
	env.fog_light_energy = Tuning.FOG_LIGHT_ENERGY
	env.fog_density = Tuning.FOG_DENSITY
	env.fog_sun_scatter = Tuning.FOG_SUN_SCATTER
	env.fog_aerial_perspective = Tuning.FOG_AERIAL_PERSPECTIVE
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	world.add_child(we)

	var rim := OmniLight3D.new()
	rim.name = "RimLight"
	rim.light_color = Color(1.0, 0.46, 0.12)
	rim.light_energy = 3.2
	rim.omni_range = 26.0
	rim.position = Vector3(0, 7.0, -6.0)
	world.add_child(rim)


# --------------------------------------------------------------------- ui build
func _build_ui() -> void:
	ui = Control.new()
	ui.name = "UI"
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)

	menu = MainMenuScreen.new()
	ui.add_child(menu)

	hud = HUDScreen.new()
	hud.visible = false
	ui.add_child(hud)

	summary = SummaryScreen.new()
	summary.visible = false
	ui.add_child(summary)

	locker = LockerScreen.new()
	locker.visible = false
	ui.add_child(locker)

	settings = SettingsScreen.new()
	settings.visible = false
	ui.add_child(settings)

	pause_card = PauseScreen.new()
	pause_card.visible = false
	ui.add_child(pause_card)

	countdown = CountdownOverlay.new()
	countdown.visible = false
	ui.add_child(countdown)

	toasts = ToastLayer.new()
	ui.add_child(toasts)

	# speed vignette: the "motion blur" toggle drives this instead of a post-process pass
	speed_fx = _make_vignette()
	ui.add_child(speed_fx)
	ui.move_child(speed_fx, toasts.get_index())   # under the overlays, above the HUD

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)
	ui.move_child(fade, 0)


func _make_vignette() -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 0.55, 0.1, 0.0), Color(1, 0.5, 0.15, 0.05), Color(1, 0.35, 0.05, 0.42)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.55)
	tex.fill_to = Vector2(1.05, 0.55)
	tex.width = 256
	tex.height = 256
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate.a = 0.0
	return tr


# ------------------------------------------------------------------ coordinator
func _build_coordinator() -> void:
	coordinator = RunCoordinator.new()
	coordinator.name = "RunCoordinator"
	add_child(coordinator)
	coordinator.setup({
		"player": player,
		"track": track,
		"rivals": rivals,
		"chaser": chaser,
		"cam": cam,
		"swipe": swipe,
		"hud": hud,
		"summary": summary,
		"pause_card": pause_card,
		"countdown": countdown,
		"speed_fx": speed_fx,
		"menu": menu,
		"locker": locker,
		"settings": settings,
	})


func _wire() -> void:
	GameState.state_changed.connect(coordinator.on_state_changed)
	GameState.run_finished.connect(coordinator.on_run_finished)

	player.crashed.connect(coordinator.on_crash)
	player.impact.connect(cam.kick)
	player.power_gained.connect(coordinator.on_power_gained)
	track.power_picked.connect(coordinator.on_power_picked)
	track.near_miss_passed.connect(cam.near_miss_kick)
	chaser.caught.connect(coordinator.on_caught)

	menu.play_pressed.connect(coordinator.start_run)
	menu.locker_pressed.connect(func() -> void: GameState.set_state(GameState.State.LOCKER))
	menu.settings_pressed.connect(func() -> void: GameState.set_state(GameState.State.SETTINGS))

	locker.back_pressed.connect(func() -> void: GameState.set_state(GameState.State.MENU))
	settings.back_pressed.connect(func() -> void: GameState.set_state(GameState.State.MENU))
	settings.changed.connect(_apply_settings)

	hud.pause_pressed.connect(func() -> void: GameState.set_state(GameState.State.PAUSED))
	pause_card.resume_pressed.connect(func() -> void: GameState.set_state(GameState.State.RUNNING))
	pause_card.quit_pressed.connect(func() -> void: GameState.set_state(GameState.State.MENU))
	pause_card.locker_pressed.connect(func() -> void: GameState.set_state(GameState.State.LOCKER))

	summary.retry_pressed.connect(coordinator.start_run)
	summary.locker_pressed.connect(func() -> void: GameState.set_state(GameState.State.LOCKER))
	summary.menu_pressed.connect(func() -> void: GameState.set_state(GameState.State.MENU))


func _apply_settings() -> void:
	AudioSys.apply_settings()
	track.set_shadows(bool(SaveManager.setting("shadows", true)))


## Keep the whole UI above the native bottom banner so nothing overlaps it.
func _on_banner_inset_changed(inset: float) -> void:
	if ui != null:
		ui.offset_bottom = -roundf(inset)

func _on_game_state_changed(_prev: int, now: int) -> void:
	var _ads := get_node_or_null("/root/UnityAds") as UnityAdsManager
	if not _ads:
		return
	if now in [GameState.State.MENU, GameState.State.SUMMARY, GameState.State.LOCKER, GameState.State.SETTINGS]:
		_ads.show_banner()
	else:
		_ads.hide_banner()


# ------------------------------------------------------------------- main loop
func _process(delta: float) -> void:
	coordinator.tick(delta)


## External run hooks (menu button, headless test, pause key). The flow lives in
## RunCoordinator; these delegates keep existing callers working.
func start_run() -> void:
	coordinator.start_run()


func toggle_pause() -> void:
	coordinator.toggle_pause()


func _exit_tree() -> void:
	# release the shared mesh/material caches cleanly when the game quits
	MeshFactory.clear_caches()
