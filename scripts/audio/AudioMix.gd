class_name AudioMix
extends RefCounted
## AudioMix — bus setup, volume persistence and music crossfade levels.
## AudioSys owns the synth/SFX side and delegates all mix decisions here.

const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

const MUSIC_A_LOUD_DB := -6.0        # chill loop at low intensity
const MUSIC_A_QUIET_DB := -26.0      # chill loop at high intensity
const MUSIC_B_QUIET_DB := -32.0      # intense loop at low intensity
const MUSIC_B_LOUD_DB := -5.0        # intense loop at high intensity
const MUSIC_SILENT_DB := -60.0
const FADE_SPEED := 2.0
const MIN_BUS_DB := -60.0
const MAX_BUS_DB := 6.0
const VOLUME_SETTING_MIN := -40.0
const VOLUME_SETTING_MAX := 6.0

var music_enabled: bool = true
var sfx_enabled: bool = true
var intensity: float = 0.0


# ------------------------------------------------------------------------ buses
## Create the Music / SFX buses once (they route to Master) and apply saved volumes.
func ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	apply_volumes()


## Read the persisted toggles and bus volumes from SaveManager.
func apply_settings() -> void:
	music_enabled = bool(SaveManager.setting("music", true))
	sfx_enabled = bool(SaveManager.setting("sfx", true))
	apply_volumes()


## Push the persisted bus volumes (dB, 0 = unity) to the audio server.
func apply_volumes() -> void:
	set_bus_volume(BUS_MUSIC, float(SaveManager.setting("music_volume", 0.0)))
	set_bus_volume(BUS_SFX, float(SaveManager.setting("sfx_volume", 0.0)))


func set_bus_volume(bus_name: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, clampf(db, MIN_BUS_DB, MAX_BUS_DB))


## Persist a bus volume (dB) and apply it immediately.
func set_volume_setting(key: String, db: float) -> void:
	var clamped := clampf(db, VOLUME_SETTING_MIN, VOLUME_SETTING_MAX)
	SaveManager.set_setting(key, clamped)
	apply_volumes()


# ------------------------------------------------------------------------ music
func set_intensity(t: float) -> void:
	intensity = clampf(t, 0.0, 1.0)


func set_menu_mode() -> void:
	intensity = 0.0


## Volumes used the moment both loops start playing.
func music_start_volumes(player_a: AudioStreamPlayer, player_b: AudioStreamPlayer) -> void:
	if player_a == null or player_b == null:
		return
	player_a.volume_db = MUSIC_A_LOUD_DB
	player_b.volume_db = MUSIC_SILENT_DB


## Crossfade the two loops by intensity. Called every frame while music is on.
func mix(delta: float, player_a: AudioStreamPlayer, player_b: AudioStreamPlayer) -> void:
	if player_a == null or player_b == null:
		return
	var target_b := lerpf(MUSIC_B_QUIET_DB, MUSIC_B_LOUD_DB, intensity)
	var target_a := lerpf(MUSIC_A_LOUD_DB, MUSIC_A_QUIET_DB, intensity)
	var w := clampf(delta * FADE_SPEED, 0.0, 1.0)
	player_b.volume_db = lerpf(player_b.volume_db, target_b, w)
	player_a.volume_db = lerpf(player_a.volume_db, target_a, w)
