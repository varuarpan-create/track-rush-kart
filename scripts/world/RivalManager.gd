class_name RivalManager
extends Node3D
## Three AI rival karts. Respawned just off-screen so the chase never dies, and used for
## overtake bonuses. They are physical only as a threat of presence: no hard-collision
## rules, so the run is decided by obstacles + the drone.
##
## Telegraphing: when a rival near the player starts a lane weave, a pitched beep plays
## (distance-attenuated, cooldown-limited) on top of Rival's visual indicator.

signal overtaken(rival: Rival)

var rivals: Array[Rival] = []

var _player: PlayerKart
var _rng := RandomNumberGenerator.new()
var _beep_cooldown: float = 0.0


func setup(player: PlayerKart) -> void:
	_player = player
	_rng.seed = 424242
	for i in Tuning.RIVAL_COUNT:
		var r := Rival.new()
		r.name = "Rival%d" % i
		add_child(r)
		r.setup(i)
		r.spawn(-30.0 - i * 25.0)
		rivals.append(r)


func reset() -> void:
	for i in rivals.size():
		rivals[i].spawn(-35.0 - i * 30.0)
	_beep_cooldown = 0.0


func tick(delta: float, kart: PlayerKart, player_speed: float, emp: bool) -> void:
	_beep_cooldown = maxf(0.0, _beep_cooldown - delta)
	for r in rivals:
		if not r.active:
			continue
		var was_telegraphing := r.is_telegraphing()
		r.tick(delta, kart, player_speed, emp)
		if r.is_telegraphing() and not was_telegraphing and not emp:
			_telegraph_beep(r, kart)

		var before := signf(r.position.z - kart.position.z)
		var after := signf(r.position.z - kart.position.z)
		# player overtook the rival: rival was ahead (r.z < kart.z => before = -1) and is now behind
		if before < 0.0 and after >= 0.0:
			if absf(r.position.x - kart.position.x) < Tuning.LANE_X + 1.2:
				GameState.add_overtake()
				GameState.toast_msg("OVERTAKE +")
				overtaken.emit(r)
			# recycle the rival ahead so it can be raced again
			_respawn_ahead(r, kart)
		elif r.position.z > kart.position.z + Tuning.RIVAL_RECYCLE_BEHIND:
			_respawn_ahead(r, kart)
		elif r.position.z < kart.position.z - Tuning.RIVAL_RECYCLE_AHEAD:
			_respawn_ahead(r, kart)


func _respawn_ahead(r: Rival, kart: PlayerKart) -> void:
	var ahead := _rng.randf_range(Tuning.RIVAL_SPAWN_AHEAD_MIN, Tuning.RIVAL_SPAWN_AHEAD_MAX)
	r.spawn(kart.position.z - ahead)


func _telegraph_beep(r: Rival, kart: PlayerKart) -> void:
	if _beep_cooldown > 0.0:
		return
	var distance := absf(r.position.z - kart.position.z)
	if distance > Tuning.RIVAL_TELEGRAPH_AUDIO_RANGE:
		return
	_beep_cooldown = Tuning.RIVAL_TELEGRAPH_BEEP_COOLDOWN
	var closeness := 1.0 - clampf(distance / Tuning.RIVAL_TELEGRAPH_AUDIO_RANGE, 0.0, 1.0)
	AudioSys.play("click", 1.0 + closeness * 0.35, lerpf(-24.0, -9.0, closeness))
