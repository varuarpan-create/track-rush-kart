class_name HeadlessTest
extends Node
## Headless smoke test. Run the project with `-- --autotest`:
##
##   godot --headless --path . --quit-after 4000 -- --autotest
##
## Covers: Catalog integrity, ObjectPool acquire/release balance + entity recycling,
## save schema versioning / corruption fallback / atomic round-trip, locker rules,
## clean Main initialization, input buffer + ramp forgiveness, and the full loop
## (menu -> countdown -> run -> crash -> summary -> retry -> drone catch).
## Quits with a non-zero code on the first failed assertion.
## Not part of the game: never triggered on device.

var _main: Node
var _checks: int = 0
var _failed: bool = false


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[test] ok  ", label)
	else:
		_failed = true
		printerr("[test] FAIL ", label)
		get_tree().quit(2)
		set_process(false)
		assert(cond, label)


func _ready() -> void:
	_main = get_parent()
	GameState.auto_pilot = true
	await get_tree().process_frame
	await _drive()


func _drive() -> void:
	# ---------------------------------------------------------- clean Main init
	_check(_main.player != null and _main.track != null and _main.rivals != null
		and _main.chaser != null and _main.cam != null and _main.swipe != null, "world nodes built")
	_check(_main.coordinator != null and _main.coordinator.player == _main.player, "run coordinator bound")
	_check(_main.menu != null and _main.hud != null and _main.summary != null and _main.locker != null
		and _main.settings != null and _main.pause_card != null and _main.countdown != null
		and _main.toasts != null and _main.speed_fx != null, "ui screens built")
	_check(_main.get_node_or_null("World") != null and _main.get_node_or_null("UI") != null
		and _main.get_node_or_null("RunCoordinator") != null and _main.get_node_or_null("Swipe") != null,
		"main node paths intact")
	_check(GameState.state == GameState.State.MENU and _main.menu.visible and not _main.hud.visible,
		"boots into menu")
	_check(InputMap.has_action("trk_left") and InputMap.has_action("trk_jump")
		and InputMap.has_action("trk_pause"), "input actions registered")
	_check(_main.swipe.swipe_threshold_px() > 0.0, "swipe threshold is positive")
	_check(AudioMix.BUS_MUSIC == "Music" and AudioServer.get_bus_index(AudioMix.BUS_MUSIC) >= 0
		and AudioServer.get_bus_index(AudioMix.BUS_SFX) >= 0, "audio buses exist")

	# ---------------------------------------------------------- catalog + pools
	_test_catalog()
	_test_pool()
	_test_player_feel()
	_test_save_schema()

	# ---------------------------------------------------------- locker + purchase
	SaveManager.reset_all()
	var first := _first_paid(0)
	var second := _first_paid(2)
	var trail := _first_goal(3)
	SaveManager.add_coins(100000)
	_check(LockerLogic.item_status(String(first["id"])) == "buyable", "locker: paid item is buyable")
	_check(LockerLogic.perform_action(String(first["id"])) == "bought", "locker: buy + equip outfit")
	_check(SaveManager.is_unlocked(String(first["id"])) and LockerLogic.is_equipped(String(first["id"])),
		"outfit unlocked + equipped")
	_check(SaveManager.buy_item(String(second["id"])) == "ok", "buy kart")
	_check(SaveManager.equip(String(second["id"])), "equip kart")
	_check(LockerLogic.item_status(String(trail["id"])) == "goal", "locker: achievement item is goal-locked")
	_check(SaveManager.buy_item(String(trail["id"])) == "goal", "achievement item rejects coins")
	_check(String(LockerLogic.preview_appearance(3, String(trail["id"]))["trail"]["id"]) == String(trail["id"]),
		"locker: preview swaps the selected item in")
	_check(SaveManager.grant_item(String(trail["id"])), "grant achievement trail")
	_check(SaveManager.buy_item(String(trail["id"])) == "owned", "granted item reports owned")
	_check(SaveManager.equip(String(trail["id"])), "equip trail")
	_check(LockerLogic.normalize_selection(0, "bogus_id") == String(Catalog.ids_for_slot(0)[0]),
		"locker: invalid selection falls back to first item")

	# ---------------------------------------------------------- run flow
	_main.start_run()
	await get_tree().create_timer(0.4).timeout
	_check(GameState.state == GameState.State.COUNTDOWN, "countdown state")
	await get_tree().create_timer(3.4).timeout
	_check(GameState.state == GameState.State.RUNNING, "run started")
	var d0 := GameState.run_distance
	await get_tree().create_timer(5.0).timeout
	_check(GameState.run_distance > d0 + 100.0, "distance accrues")
	_check(_main.track.obstacle_count() > 0, "obstacles spawned from pools")
	_check(_main.player.alive, "autopilot survived")
	# pools only ever recycle: world node count must stay bounded
	_check(_main.track.get_child_count() < 220, "bounded world node count")
	_check(_track_pools_consistent(), "live pooled objects match pool live counts")

	# pause / resume
	_main.toggle_pause()
	await get_tree().process_frame
	_check(get_tree().paused, "tree paused")
	_main.toggle_pause()
	await get_tree().process_frame
	_check(not get_tree().paused, "tree resumed")

	# forced crash -> summary -> instant retry
	_force_crash()
	await get_tree().create_timer(1.6).timeout
	_check(GameState.state == GameState.State.SUMMARY, "summary shown")
	_check(int(GameState.last_summary.get("score", 0)) > 0, "summary has score")
	_check(SaveManager.best_score() > 0, "high score persisted")

	_main.start_run()
	await get_tree().create_timer(0.4).timeout
	_check(GameState.state == GameState.State.COUNTDOWN, "instant retry")
	await get_tree().create_timer(3.6).timeout
	_check(GameState.state == GameState.State.RUNNING, "second run")
	_check(_count_player_children("Shield") == 1 and _count_player_children("KartModel") == 1,
		"player setup reuses shield + swaps kart model without leaks")

	# second crash, this time the drone must catch the slow kart
	_main.chaser.gap = 0.0
	_main.chaser.caught.emit()
	await get_tree().create_timer(1.8).timeout
	_check(GameState.state == GameState.State.SUMMARY, "drone catch -> summary")

	print("[test] ALL %d CHECKS PASSED" % _checks)
	get_tree().quit(1 if _failed else 0)


# ------------------------------------------------------------------ catalog
func _test_catalog() -> void:
	_check(Catalog.items.size() == 30, "catalog has 30 items")
	var total := 0
	var valid := true
	var starters := [0, 0, 0, 0]
	for slot in Catalog.SLOT_KEYS.size():
		var ids: Array = Catalog.ids_for_slot(slot)
		_check(not ids.is_empty(), "slot %d has items" % slot)
		total += ids.size()
		for raw_id in ids:
			var id := String(raw_id)
			var item: Dictionary = Catalog.get_item(id)
			if item.is_empty() or String(item.get("id", "")) != id \
					or int(item.get("slot", -1)) != slot \
					or String(item.get("slot_key", "")) != String(Catalog.SLOT_KEYS[slot]) \
					or String(item.get("name", "")) == "" \
					or String(item.get("style", "")) == "":
				valid = false
				continue
			var pal: Dictionary = item.get("palette", {})
			if not (pal.get("main") is Color and pal.get("second") is Color and pal.get("accent") is Color):
				valid = false
			var u: Dictionary = item.get("unlock", {})
			var utype := String(u.get("type", ""))
			if utype == "free":
				starters[slot] += 1
			elif utype == "coins":
				if int(u.get("price", 0)) <= 0 or int(item.get("price", 0)) != int(u["price"]):
					valid = false
			elif utype == "achievement":
				if String(u.get("stat", "")) == "" or float(u.get("value", 0.0)) <= 0.0:
					valid = false
			else:
				valid = false
			if Catalog.unlock_text(item) == "":
				valid = false
	_check(valid, "every catalog entry is well formed")
	_check(total == Catalog.items.size(), "slot item lists match item table")
	var starters_ok := true
	for slot in starters.size():
		if starters[slot] != 1:
			starters_ok = false
	_check(starters_ok, "each slot has exactly one free starter")
	var defaults := Catalog.default_equipped()
	var starters_list: Array = Catalog.unlocked_at_start()
	var defaults_ok := true
	for key in defaults:
		var def_id := String(defaults[key])
		var d_item: Dictionary = Catalog.get_item(def_id)
		if d_item.is_empty() or String(d_item["unlock"]["type"]) != "free" or not starters_list.has(def_id):
			defaults_ok = false
	_check(defaults_ok, "default loadout is owned from the start")
	var bogus := Catalog.build_appearance({"outfit": "nope", "kart": "char_visor", "trail": 123})
	var fallback_ok := String(bogus["outfit"]["id"]) == String(defaults["outfit"]) \
		and String(bogus["kart"]["id"]) == String(defaults["kart"]) \
		and String(bogus["trail"]["id"]) == String(defaults["trail"]) \
		and String(bogus["character"]["id"]) == String(defaults["character"])
	_check(fallback_ok, "appearance falls back to defaults")


# ------------------------------------------------------------------ pooling
func _test_pool() -> void:
	var host := Node3D.new()
	add_child(host)
	var factory := func() -> Node:
		return Node3D.new()
	var pool := ObjectPool.new(host, factory, "Probe")
	var acquired: Array[Node] = []
	for i in 5:
		acquired.append(pool.acquire())
	_check(pool.live_count() == 5 and pool.created_count() == 5 and pool.free_count() == 0,
		"pool acquires fresh nodes")
	for n in acquired:
		pool.release(n)
	_check(pool.live_count() == 0 and pool.free_count() == 5 and pool.release_count() == 5,
		"pool release balances live count")
	pool.release(acquired[0])
	pool.release(acquired[0])
	_check(pool.free_count() == 5 and pool.release_count() == 5, "double release is ignored")
	var ids: Array = []
	for n in acquired:
		ids.append(n.get_instance_id())
	var again: Array[Node] = []
	for i in 5:
		again.append(pool.acquire())
	var reused := true
	for n in again:
		if not ids.has(n.get_instance_id()):
			reused = false
	_check(reused and pool.created_count() == 5, "pool reuses released nodes")
	for n in again:
		pool.release(n)
	_check(bool(pool.stats()["balanced"]) and pool.free_count() == 5 and pool.created_count() == 5,
		"pool acquire/release balanced")

	# real pooled entity: Coin resets collision state + timers on recycle
	var coin_factory := func() -> Node:
		var c := Coin.new()
		c.build()
		return c
	var coin_pool := ObjectPool.new(host, coin_factory, "CoinTest")
	var coin: Coin = coin_pool.acquire()
	coin.place(2, -30.0)
	coin.collected = true
	coin.magnet_pull = true
	coin_pool.release(coin)
	_check(not coin.visible and not coin.active and not coin.collected and not coin.magnet_pull,
		"coin release resets pooled state")
	var coin2: Coin = coin_pool.acquire()
	_check(coin2 == coin and coin2.active and coin2.visible and not coin2.collected
		and coin2.position == Vector3.ZERO, "coin acquire resets collision state")
	coin_pool.release(coin2)
	_check(bool(coin_pool.stats()["balanced"]), "coin pool balanced")

	# real pooled entity: Obstacle resets scored/rotation on recycle
	var ob_factory := func() -> Node:
		var o := Obstacle.new()
		o.build(Tuning.ObKind.LOW_BARRIER)
		return o
	var ob_pool := ObjectPool.new(host, ob_factory, "ObTest")
	var ob: Obstacle = ob_pool.acquire()
	ob.place(1, -20.0)
	ob.scored = true
	ob.rotation.z = 0.5
	ob_pool.release(ob)
	_check(not ob.active and not ob.scored and ob.rotation == Vector3.ZERO, "obstacle release resets collision state")
	var ob2: Obstacle = ob_pool.acquire()
	_check(ob2 == ob and ob2.active and not ob2.scored, "obstacle acquire resets collision state")
	ob_pool.release(ob2)
	_check(bool(ob_pool.stats()["balanced"]), "obstacle pool balanced")

	# mesh cache: same parameters return the same mesh + material instance
	var b1 := MeshFactory.box(Vector3(1, 1, 1), Color("#ff0000"), 1.0)
	var b2 := MeshFactory.box(Vector3(1, 1, 1), Color("#ff0000"), 1.0)
	var box1 := b1.mesh as BoxMesh
	var box2 := b2.mesh as BoxMesh
	_check(box1 == box2 and box1.material == box2.material, "mesh factory caches shared mesh + material")
	host.queue_free()


# ------------------------------------------------------------------ game feel
func _test_player_feel() -> void:
	var kart: PlayerKart = _main.player
	# input buffer: jump swiped just before touchdown is queued and fires on landing
	kart.reset_for_run()
	kart.jump()
	for i in 200:
		kart.tick(0.02)
		if kart.is_jumping and kart.vertical < 0.0 and kart.y < 0.6:
			break
	kart.request_jump()
	_check(kart.has_buffered("jump"), "airborne jump near touchdown is queued in the input buffer")
	var rejumped := false
	for i in 40:
		kart.tick(0.02)
		if kart.is_jumping and kart.vertical > 0.0 and kart.y > 0.0 and not kart.has_buffered("jump"):
			rejumped = true
			break
	_check(rejumped, "buffered jump fires after landing")

	# ramp-exit forgiveness: one hazard right after a ramp landing is swallowed
	kart.reset_for_run()
	kart.apply_ramp_launch()
	for i in 180:
		kart.tick(0.02)
		if not kart.is_jumping:
			break
	_check(not kart.is_jumping, "ramp landing completes")
	var forgiven := not kart.take_hit("obstacle")
	_check(forgiven and kart.alive, "ramp-exit forgiveness swallows one hazard hit")
	_check(kart.take_hit("obstacle") == false and kart.alive, "forgiveness grants brief i-frames")
	kart.reset_for_run()


# ------------------------------------------------------------------ save schema
func _test_save_schema() -> void:
	SaveManager.reset_all()
	SaveManager.add_coins(5000)
	var paid := _first_paid(0)
	_check(SaveManager.buy_item(String(paid["id"])) == "ok", "save: buy before round-trip")
	_check(SaveManager.equip(String(paid["id"])), "save: equip before round-trip")
	_check(SaveManager.save(), "save: write succeeds")
	_check(not FileAccess.file_exists(SaveManager.SAVE_TMP), "save: tmp file renamed away")
	_check(FileAccess.file_exists(SaveManager.SAVE_PATH) and FileAccess.file_exists(SaveManager.SAVE_BAK),
		"save: main + backup exist")

	# round-trip through JSON (reload from disk, as a fresh launch does)
	var coins_before := SaveManager.coins()
	SaveManager.load_save()
	_check(SaveManager.coins() == coins_before, "save: coins round-trip")
	_check(SaveManager.is_unlocked(String(paid["id"])) and LockerLogic.is_equipped(String(paid["id"])),
		"save: wardrobe round-trip")
	_check(int(SaveManager.data["version"]) == SaveManager.SAVE_VERSION, "save: version stamped")

	# corrupt main -> backup fallback
	_write_raw(SaveManager.SAVE_PATH, "{ this is not json")
	SaveManager.load_save()
	_check(SaveManager.is_unlocked(String(paid["id"])) and SaveManager.coins() == coins_before,
		"save: corrupt main falls back to backup")

	# corrupt main + backup -> safe defaults
	_write_raw(SaveManager.SAVE_PATH, "")
	_write_raw(SaveManager.SAVE_BAK, "not json either")
	SaveManager.load_save()
	_check(SaveManager.coins() == 0
		and String(SaveManager.equipped()["outfit"]) == String(Catalog.default_equipped()["outfit"])
		and int(SaveManager.data["version"]) == SaveManager.SAVE_VERSION,
		"save: corrupt main + backup -> defaults")
	_check(SaveManager.is_unlocked("outfit_hoodie") and float(SaveManager.setting("music_volume", 99.0)) == 0.0,
		"save: defaults include starters + volume settings")

	# legacy v1 migration: missing keys, wrong types, negative coins, bad equipped
	var legacy := {
		"version": 1,
		"profile": {"coins": -50, "best_score": "oops", "best_distance": 123.5},
		"wardrobe": {"unlocked": ["outfit_hoodie", "ghost_item", "kart_neon"],
			"equipped": {"outfit": "kart_neon", "kart": "kart_neon"}},
		"settings": {"sensitivity": 9.0},
		"stats": {"near_misses": -3, "overtakes": 7.0, "powerups_used": {"magnet": 2}},
	}
	_write_raw(SaveManager.SAVE_PATH, JSON.stringify(legacy))
	SaveManager.load_save()
	_check(int(SaveManager.data["version"]) == SaveManager.SAVE_VERSION, "save: v1 migrates to current version")
	_check(SaveManager.coins() == 0 and SaveManager.best_score() == 0
		and absf(SaveManager.best_distance() - 123.5) < 0.01, "save: legacy profile sanitised")
	_check(float(SaveManager.setting("music_volume", 99.0)) != 99.0
		and float(SaveManager.setting("sensitivity", 0.0)) <= SaveManager.SENSITIVITY_MAX,
		"save: legacy settings get defaults + clamps")
	_check(String(SaveManager.equipped()["outfit"]) == String(Catalog.default_equipped()["outfit"])
		and String(SaveManager.equipped()["kart"]) == "kart_neon", "save: invalid equipped falls back, valid kept")
	_check(SaveManager.is_unlocked("outfit_hoodie") and SaveManager.is_unlocked("char_visor")
		and not SaveManager.is_unlocked("ghost_item"), "save: unlock list repaired against catalog")

	# save written by a newer build -> safe defaults, never a crash
	_write_raw(SaveManager.SAVE_PATH, JSON.stringify({"version": 999, "profile": {"coins": 99999}}))
	SaveManager.load_save()
	_check(int(SaveManager.data["version"]) == SaveManager.SAVE_VERSION and SaveManager.coins() == 0,
		"save: newer schema version falls back to defaults")
	SaveManager.reset_all()


# ------------------------------------------------------------------ helpers
func _write_raw(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(txt)
		f.close()


func _track_pools_consistent() -> bool:
	var track: TrackManager = _main.track
	for kind in track._pools:
		var p: ObjectPool = track._pools[kind]
		var count := 0
		for o in track.obstacles:
			if is_instance_valid(o) and o.kind == kind:
				count += 1
		if p.live_count() != count:
			return false
	if track._coin_pool.live_count() != track.coins.size():
		return false
	if track._box_pool.live_count() != track.boxes.size():
		return false
	return true


func _count_player_children(node_name: String) -> int:
	var n := 0
	for child in _main.player.get_children():
		if String(child.name) == node_name:
			n += 1
	return n


## First coins-only item in a slot (the very first item of each slot is free).
func _first_paid(slot: int) -> Dictionary:
	for id in Catalog.ids_for_slot(slot):
		var it: Dictionary = Catalog.get_item(String(id))
		if String(it["unlock"]["type"]) == "coins":
			return it
	return Catalog.get_item(String(Catalog.ids_for_slot(slot)[0]))


## First achievement-only item in a slot.
func _first_goal(slot: int) -> Dictionary:
	for id in Catalog.ids_for_slot(slot):
		var it: Dictionary = Catalog.get_item(String(id))
		if String(it["unlock"]["type"]) == "achievement":
			return it
	return Catalog.get_item(String(Catalog.ids_for_slot(slot)[0]))


func _force_crash() -> void:
	var p: PlayerKart = _main.player
	p.shield_charges = 0
	p.invuln = 0.0
	p.take_hit("smoke-test")
