extends Node
## AudioSys — every sound in the game is synthesised at runtime. Zero audio files ship
## with the project, so the game is fully offline and tiny.
##
##  SFX   : short PCM16 buffers generated once, cached to user://audio_cache/
##  MUSIC : two seamless synth loops (chill + intense) that crossfade with speed
##
## Mixing responsibilities (Music/SFX buses, persisted bus volumes, toggle flags,
## crossfade levels) live in AudioMix so this script only generates and triggers audio.

const MIX_RATE := 22050
const MUSIC_RATE := 16000
const CACHE_DIR := "user://audio_cache"
const CACHE_VERSION := 3

var _sfx: Dictionary = {}                  # name -> AudioStreamWAV
var _sfx_players: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer            # chill loop
var _music_b: AudioStreamPlayer            # intense loop
var _music_on := false
var _mix := AudioMix.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 20261219
	_mix.ensure_buses()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	_build_sfx()
	_build_players()
	SaveManager.save_changed.connect(_on_save_changed)
	_apply_settings()


# ------------------------------------------------------------------- plumbing
func _make_wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s


func _new_buf(n: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n)
	b.fill(0.0)
	return b


func _build_players() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = AudioMix.BUS_SFX
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)

	_music_a = AudioStreamPlayer.new()
	_music_a.name = "MusicChill"
	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicIntense"
	for m in [_music_a, _music_b]:
		m.bus = AudioMix.BUS_MUSIC
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(m)


# ---------------------------------------------------------------------- sfx
func _build_sfx() -> void:
	_sfx["coin"] = _cached_stream("coin", func(): return _sfx_coin())
	_sfx["crash"] = _cached_stream("crash", func(): return _sfx_crash())
	_sfx["jump"] = _cached_stream("jump", func(): return _sfx_jump())
	_sfx["slide"] = _cached_stream("slide", func(): return _sfx_slide())
	_sfx["emp"] = _cached_stream("emp", func(): return _sfx_emp())
	_sfx["pickup"] = _cached_stream("pickup", func(): return _sfx_pickup())
	_sfx["click"] = _cached_stream("click", func(): return _sfx_click())
	_sfx["boost"] = _cached_stream("boost", func(): return _sfx_boost())
	_sfx["shield"] = _cached_stream("shield", func(): return _sfx_shield())
	_sfx["caught"] = _cached_stream("caught", func(): return _sfx_caught())
	_sfx["milestone"] = _cached_stream("milestone", func(): return _sfx_milestone())
	_sfx["drift"] = _cached_stream("drift", func(): return _sfx_drift())


func _cached_stream(key: String, maker: Callable) -> AudioStreamWAV:
	var path := "%s/%s_v%d.res" % [CACHE_DIR, key, CACHE_VERSION]
	if FileAccess.file_exists(path):
		var res = load(path)
		if res is AudioStreamWAV:
			return res
	var stream: AudioStreamWAV = maker.call()
	ResourceSaver.save(stream, path)
	return stream


func _env(t: float, attack: float, decay: float) -> float:
	if t < 0.0:
		return 0.0
	var a := minf(1.0, t / maxf(attack, 0.001))
	return a * exp(-t / maxf(decay, 0.001))


func _sfx_coin() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.18)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 1046.5 if t < 0.055 else 1568.0
		var s := sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.0 * t) * 0.15
		b[i] = s * _env(t, 0.004, 0.075) * 0.55
	return _make_wav(b, MIX_RATE, false)


func _sfx_crash() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.6)
	var b := _new_buf(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.18)
		var thump := sin(TAU * 58.0 * t) * exp(-t * 9.0)
		b[i] = (lp * 0.55 * exp(-t * 6.5) + thump * 0.75) * 0.8
	return _make_wav(b, MIX_RATE, false)


func _sfx_jump() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.22)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 300.0 + 900.0 * (t / 0.22)
		b[i] = (sin(TAU * f * t) * 0.35 + _rng.randf_range(-0.1, 0.1)) * _env(t, 0.01, 0.09)
	return _make_wav(b, MIX_RATE, false)


func _sfx_slide() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.4)
	var b := _new_buf(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.08)
		b[i] = lp * _env(t, 0.02, 0.14) * 0.5
	return _make_wav(b, MIX_RATE, false)


func _sfx_drift() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.5)
	var b := _new_buf(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.25)
		b[i] = (lp * 0.4 + sin(TAU * 190.0 * t) * 0.12) * _env(t, 0.05, 0.25) * 0.5
	return _make_wav(b, MIX_RATE, false)


func _sfx_emp() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.7)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 1500.0 * exp(-t * 5.5) + 70.0
		var s := sin(TAU * f * t) * 0.5 + _rng.randf_range(-0.12, 0.12)
		b[i] = s * _env(t, 0.005, 0.28) * 0.7
	return _make_wav(b, MIX_RATE, false)


func _sfx_pickup() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.4)
	var b := _new_buf(n)
	var notes := [659.25, 880.0, 1318.5]
	for i in n:
		var t := float(i) / MIX_RATE
		var seg := int(t / 0.12)
		seg = clampi(seg, 0, notes.size() - 1)
		var lt := t - seg * 0.12
		b[i] = sin(TAU * float(notes[seg]) * t) * _env(lt, 0.004, 0.09) * 0.4
	return _make_wav(b, MIX_RATE, false)


func _sfx_click() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.06)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		b[i] = signf(sin(TAU * 1450.0 * t)) * _env(t, 0.001, 0.014) * 0.16
	return _make_wav(b, MIX_RATE, false)


func _sfx_boost() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.5)
	var b := _new_buf(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 180.0 + 1100.0 * (t / 0.5)
		phase += f / MIX_RATE
		b[i] = (fmod(phase, 1.0) * 2.0 - 1.0) * _env(t, 0.02, 0.22) * 0.28
	return _make_wav(b, MIX_RATE, false)


func _sfx_shield() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.35)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var s := sin(TAU * 880.0 * t) * 0.3 + sin(TAU * 1320.0 * t) * 0.2
		b[i] = s * _env(t, 0.003, 0.12)
	return _make_wav(b, MIX_RATE, false)


func _sfx_caught() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.9)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 420.0 * exp(-t * 1.6) + 55.0
		b[i] = sin(TAU * f * t) * _env(t, 0.01, 0.4) * 0.6
	return _make_wav(b, MIX_RATE, false)


func _sfx_milestone() -> AudioStreamWAV:
	var n := int(MIX_RATE * 0.6)
	var b := _new_buf(n)
	for i in n:
		var t := float(i) / MIX_RATE
		var s := sin(TAU * 1046.5 * t) * 0.25 + sin(TAU * 1568.0 * t) * 0.18 + sin(TAU * 2093.0 * t) * 0.1
		b[i] = s * _env(t, 0.002, 0.18)
	return _make_wav(b, MIX_RATE, false)


# -------------------------------------------------------------------- music
func _build_music() -> void:
	var path_a := "%s/music_chill_v%d.res" % [CACHE_DIR, CACHE_VERSION]
	var path_b := "%s/music_intense_v%d.res" % [CACHE_DIR, CACHE_VERSION]
	var a = load(path_a) if FileAccess.file_exists(path_a) else null
	if a == null:
		a = _make_wav(_render_music(104.0, 4, false), MUSIC_RATE, true)
		ResourceSaver.save(a, path_a)
	var b = load(path_b) if FileAccess.file_exists(path_b) else null
	if b == null:
		b = _make_wav(_render_music(150.0, 4, true), MUSIC_RATE, true)
		ResourceSaver.save(b, path_b)
	_music_a.stream = a
	_music_b.stream = b


## Tiny 4-bar synth sequencer: kick, hats, saw bass, pluck arp over Am-F-C-G.
func _render_music(bpm: float, bars: int, intense: bool) -> PackedFloat32Array:
	var beat := 60.0 / bpm
	var total := int(MUSIC_RATE * beat * 4.0 * bars)
	var buf := _new_buf(total)
	var roots := [220.0, 174.61, 261.63, 196.0]
	var chords := [
		[440.0, 523.25, 659.25],
		[349.23, 440.0, 523.25],
		[523.25, 659.25, 783.99],
		[392.0, 493.88, 587.33],
	]
	for bar in bars:
		var bar_start := bar * 4.0 * beat
		var root: float = roots[bar % 4]
		var chord: Array = chords[bar % 4]

		for b in 4:
			_add_kick(buf, total, bar_start + b * beat, 0.9 if b == 0 else 0.7)
		if intense:
			for b in [1, 3]:
				_add_snare(buf, total, bar_start + b * beat)
		var hat_steps := 8 if intense else 4
		for h in hat_steps:
			_add_hat(buf, total, bar_start + h * (4.0 / hat_steps) * beat, 0.10 if intense else 0.07)
		for s in 8:
			_add_saw(buf, total, bar_start + s * (4.0 / 8.0) * beat, root * 0.5, beat * 0.45, 0.16)
		var steps := 16 if intense else 8
		var step_dur := (4.0 * beat) / steps
		for s in steps:
			var note: float = float(chord[s % chord.size()])
			if s % 4 == 3:
				note *= 2.0
			_add_pluck(buf, total, bar_start + s * step_dur, note, step_dur * 0.85, 0.11 if intense else 0.075)
	return buf


func _add_kick(buf: PackedFloat32Array, total: int, at_beat: float, amp: float) -> void:
	var start := int(at_beat * MUSIC_RATE)
	var dur := int(MUSIC_RATE * 0.22)
	for i in dur:
		var t := float(i) / MUSIC_RATE
		var f := 140.0 * exp(-t * 26.0) + 42.0
		var v := sin(TAU * f * t) * exp(-t * 12.0) * amp * 0.55
		var idx := (start + i) % total
		buf[idx] = clampf(buf[idx] + v, -1.0, 1.0)


func _add_snare(buf: PackedFloat32Array, total: int, at_beat: float) -> void:
	var start := int(at_beat * MUSIC_RATE)
	var dur := int(MUSIC_RATE * 0.12)
	for i in dur:
		var t := float(i) / MUSIC_RATE
		var v := _rng.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.16
		var idx := (start + i) % total
		buf[idx] = clampf(buf[idx] + v, -1.0, 1.0)


func _add_hat(buf: PackedFloat32Array, total: int, at_beat: float, amp: float) -> void:
	var start := int(at_beat * MUSIC_RATE)
	var dur := int(MUSIC_RATE * 0.06)
	var prev := 0.0
	for i in dur:
		var t := float(i) / MUSIC_RATE
		var n := _rng.randf_range(-1.0, 1.0)
		var hp := n - prev          # cheap high pass -> hat hiss
		prev = n
		var v := hp * exp(-t * 90.0) * amp
		var idx := (start + i) % total
		buf[idx] = clampf(buf[idx] + v, -1.0, 1.0)


func _add_saw(buf: PackedFloat32Array, total: int, at_beat: float, freq: float,
		dur_sec: float, amp: float) -> void:
	var start := int(at_beat * MUSIC_RATE)
	var dur := int(MUSIC_RATE * dur_sec)
	var phase := 0.0
	for i in dur:
		var t := float(i) / MUSIC_RATE
		phase += freq / MUSIC_RATE
		var sawval := fmod(phase, 1.0) * 2.0 - 1.0
		var env := minf(1.0, t / 0.008) * exp(-t * 4.0)
		var idx := (start + i) % total
		buf[idx] = clampf(buf[idx] + sawval * env * amp, -1.0, 1.0)


func _add_pluck(buf: PackedFloat32Array, total: int, at_beat: float, freq: float,
		dur_sec: float, amp: float) -> void:
	var start := int(at_beat * MUSIC_RATE)
	var dur := int(MUSIC_RATE * dur_sec)
	for i in dur:
		var t := float(i) / MUSIC_RATE
		var tri := absf(fmod(freq * t, 1.0) * 4.0 - 2.0) - 1.0
		var v := (sin(TAU * freq * t) * 0.7 + tri * 0.3) * exp(-t * 9.0) * amp
		var idx := (start + i) % total
		buf[idx] = clampf(buf[idx] + v, -1.0, 1.0)


# ----------------------------------------------------------------- settings
## Public hook: the settings screen calls this the moment a toggle flips.
func apply_settings() -> void:
	_apply_settings()


## SaveManager emitted save_changed: re-read toggles + bus volumes and follow them.
func _on_save_changed() -> void:
	_apply_settings()


func _apply_settings() -> void:
	_mix.apply_settings()
	if _mix.music_enabled and not _music_on:
		_start_music()
	elif not _mix.music_enabled and _music_on:
		_stop_music()


func _start_music() -> void:
	if _music_a.stream == null:
		_build_music()
	_mix.music_start_volumes(_music_a, _music_b)
	_music_a.play()
	_music_b.play()
	_music_on = true


func _stop_music() -> void:
	_music_a.stop()
	_music_b.stop()
	_music_on = false


func play_music() -> void:
	if not _mix.music_enabled:
		return
	if _music_a.stream == null:
		_build_music()
	if not _music_on:
		_start_music()
	elif not _music_a.playing:
		_music_a.play()
		_music_b.play()


func stop_music() -> void:
	_music_a.stop()
	_music_b.stop()
	_music_on = false


func set_menu_mode() -> void:
	_mix.set_menu_mode()


## 0..1 heat, driven by current speed each frame. Crossfading lives in AudioMix.
func set_intensity(t: float) -> void:
	_mix.set_intensity(t)


func _process(delta: float) -> void:
	if not _music_on:
		return
	_mix.mix(delta, _music_a, _music_b)


# ---------------------------------------------------------------------- sfx api
func play(name: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if not _mix.sfx_enabled:
		return
	var stream = _sfx.get(name, null)
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.volume_db = vol_db
			p.play()
			return
	# all busy: steal the first
	var p0 := _sfx_players[0]
	p0.stream = stream
	p0.pitch_scale = pitch
	p0.volume_db = vol_db
	p0.play()


func play_coin() -> void:
	play("coin", 1.0 + _rng.randf_range(-0.05, 0.1), -6.0)


func ui_click() -> void:
	play("click", 1.0, -4.0)
