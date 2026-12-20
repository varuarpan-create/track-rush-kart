class_name HeadlessTest
extends Node
## Headless smoke test. Run the project with `-- --autotest`:
##
##   godot --headless --path . --quit-after 4000 -- --autotest
##
## Covers: Catalog integrity, ObjectPool acquire/release balance + entity recycling,
## save schema versioning / corruption fallback / atomic round-trip / force-close
## reload, locker rules, clean Main initialization, input buffer + ramp forgiveness,
## the full loop (menu -> countdown -> run -> crash -> summary -> retry -> drone catch),
## plus the v1.1.0 guardrails: project.godot / Main.tscn / export_presets.cfg
## consistency, HUD + countdown + callout safe zones, menu scrim contrast, fog and
## silhouette readability, rival telegraph / rubber-band fairness, camera multiplier
## juice, grounded shadow/ring markers and the summary NEXT UNLOCK readout.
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

	# ------------------------------------------------- v1.1.0 guardrails (static)
	_test_release_config()
	_test_ad_guardrails()
	_test_menu_contrast()
	_test_fog_and_readability()
	_test_rival_rules()

	# ---------------------------------------------------------- catalog + pools
	_test_catalog()
	_test_pool()
	_test_player_feel()
	_test_save_schema()
	_test_record_run_roundtrip()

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
	await _test_hud_layout()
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

	# camera multiplier juice + callout banner -> cleared on run end
	_test_camera_juice()
	_main.hud.show_callout("EMP SHOCKWAVE")
	await get_tree().process_frame
	_check(_main.hud.has_callout() and _main.hud.callout_text() == "EMP SHOCKWAVE",
		"power callout uses the banner slot")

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
	_check(_main.summary._badge_pill.visible and _main.summary._new_badge.visible,
		"summary: NEW BEST pill shows on a new best")
	_check(_main.summary._unlock_gap.text.begins_with("NEXT UNLOCK: ")
		or _main.summary._unlock_gap.text == "ALL WARDROBE ITEMS UNLOCKED",
		"summary: NEXT UNLOCK readout is filled")
	_check(_main.summary._unlock_gap.text.contains("COINS TO GO")
		or _main.summary._unlock_gap.text.contains("READY")
		or _main.summary._unlock_gap.text == "ALL WARDROBE ITEMS UNLOCKED",
		"summary: NEXT UNLOCK readout shows the coin gap")
	_check(not _main.hud.has_callout(), "callouts cleared when the run ends")
	# force-close simulation: a fresh launch reloads everything from disk
	var best_before := SaveManager.best_score()
	var dist_before := SaveManager.best_distance()
	var coins_before := SaveManager.coins()
	var nm_before := int(SaveManager.stats()["near_misses"])
	SaveManager.load_save()
	_check(SaveManager.best_score() == best_before and best_before > 0,
		"force-close: BEST SCORE survives relaunch")
	_check(absf(SaveManager.best_distance() - dist_before) < 0.01 and dist_before > 0.0,
		"force-close: DISTANCE survives relaunch")
	_check(SaveManager.coins() == coins_before, "force-close: COINS survive relaunch")
	_check(int(SaveManager.stats()["near_misses"]) == nm_before,
		"force-close: NEAR MISS survives relaunch")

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


# ------------------------------------------------- v1.1.0 release + UX checks
func _read_res(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt := f.get_as_text()
	f.close()
	return txt


func _test_release_config() -> void:
	var project := _read_res("res://project.godot")
	_check(not project.is_empty(), "release: project.godot readable")
	_check(Tuning.VERSION == "1.2.0", "release: Tuning.VERSION is 1.2.0")
	_check(project.contains("config/version=\"1.2.0\""), "release: project.godot version matches Tuning")
	_check(project.contains("run/main_scene=\"res://Main.tscn\""), "release: main scene is res://Main.tscn")
	_check(project.contains("window/size/viewport_width=720")
		and project.contains("window/size/viewport_height=1280"), "release: design resolution 720x1280")
	_check(project.contains("window/handheld/orientation=1"), "release: portrait orientation")
	_check(project.contains("window/stretch/mode=\"canvas_items\"")
		and project.contains("window/stretch/aspect=\"expand\""), "release: canvas_items + expand stretch")
	_check(project.contains("renderer/rendering_method=\"gl_compatibility\"")
		and project.contains("renderer/rendering_method.mobile=\"gl_compatibility\""),
		"release: GL Compatibility renderer")
	_check(project.contains("textures/vram_compression/import_etc2_astc=true"),
		"release: ETC2/ASTC import enabled for Android")
	var order := [
		"Catalog=\"*res://scripts/autoload/Catalog.gd\"",
		"SaveManager=\"*res://scripts/autoload/SaveManager.gd\"",
		"GameState=\"*res://scripts/autoload/GameState.gd\"",
		"AudioSys=\"*res://scripts/autoload/AudioSys.gd\"",
		"AdsManager=\"*res://scripts/autoload/AdsManager.gd\"",
	]
	var autoload_ok := true
	var last_idx := -1
	for line in order:
		var idx := project.find(line)
		if idx < 0 or idx < last_idx:
			autoload_ok = false
		last_idx = idx
	_check(autoload_ok, "release: autoload names, paths and order intact")
	var scripts_ok := true
	for path in ["res://scripts/autoload/Catalog.gd", "res://scripts/autoload/SaveManager.gd",
			"res://scripts/autoload/GameState.gd", "res://scripts/autoload/AudioSys.gd",
			"res://scripts/core/Main.gd"]:
		if not FileAccess.file_exists(path):
			scripts_ok = false
	_check(scripts_ok, "release: autoload + main scripts exist on disk")

	var scene := _read_res("res://Main.tscn")
	_check(scene.contains("res://scripts/core/Main.gd")
		and scene.contains("[node name=\"Main\" type=\"Node\"]"),
		"release: Main.tscn root + script path intact")

	var preset := _read_res("res://export_presets.cfg")
	_check(not preset.is_empty(), "release: export_presets.cfg readable")
	_check(preset.contains("name=\"Android\"") and preset.contains("platform=\"Android\"")
		and preset.contains("runnable=true"), "release: Android preset is runnable")
	_check(preset.contains("version/name=\"1.2.0\"") and preset.contains("version/code=3"),
		"release: APK version 1.2.0 (code 3)")
	_check(preset.contains("package/unique_name=\"com.trackrush.kart\"")
		and preset.contains("package/signed=true"), "release: package id + signing flag")
	_check(preset.contains("export_path=\"build/track-rush-kart.apk\""), "release: APK output path")
	_check(preset.contains("architectures/arm64-v8a=true")
		and preset.contains("architectures/armeabi-v7a=true")
		and preset.contains("architectures/x86=false")
		and preset.contains("architectures/x86_64=false"), "release: arm64 + armv7 only")
	_check(preset.contains("permissions/vibrate=true")
		and preset.contains("permissions/internet=true")
		and preset.contains("permissions/custom_permissions=PackedStringArray()"),
		"release: VIBRATE + INTERNET only (AdMob)")
	_check(preset.contains("gradle_build/use_gradle_build=true")
		and preset.contains("gradle_build/gradle_build_dir=\"res://android/build\"")
		and preset.contains("apk_expansion/enable=false"), "release: gradle build for AdMob, no expansion")


func _test_ad_guardrails() -> void:
	var ads_src := _read_res("res://scripts/autoload/AdsManager.gd")
	_check(ads_src.contains("hasShownOpenAdThisSession"), "ads: app open session flag present")
	_check(not ads_src.contains("func _notification") and not ads_src.contains("RESUMED")
		and not ads_src.contains("FOCUS_IN"), "ads: no resume/focus triggers")
	_check(not ads_src.contains("create_timer") and not ads_src.contains("set_interval")
		and not ads_src.contains("func _process"), "ads: no timer or frame-loop ad triggers")
	_check(not ads_src.contains("InterstitialAd") and not ads_src.contains("RewardedAd")
		and not ads_src.contains("Interstitial"), "ads: no mid-game full-screen formats")
	_check(ads_src.count("AdView.new(") == 1 and ads_src.count("AppOpenAdLoader.new(") == 1,
		"ads: one banner view and one app open loader")
	_check(ads_src.contains("AdPosition.BOTTOM") and not ads_src.contains("AdPosition.TOP"),
		"ads: banner anchored at the bottom only")
	_check(not AdsManager.hasShownOpenAdThisSession and is_equal_approx(AdsManager.banner_inset, 0.0),
		"ads: nothing shown and no inset on desktop")
	_check(is_equal_approx(_main.ui.offset_bottom, 0.0), "ads: UI uses the full screen without a banner")
	var menu_src := _read_res("res://scripts/ui/MainMenuScreen.gd")
	_check(not menu_src.contains("NO ADS") and not menu_src.contains("100% OFFLINE"),
		"menu: footer no longer claims no ads")
	# banner inset shrinks the UI so HUD and controls stay above the banner
	_main._on_banner_inset_changed(140.0)
	_check(is_equal_approx(_main.ui.offset_bottom, -140.0), "ads: banner inset moves the UI up")
	_main._on_banner_inset_changed(0.0)
	_check(is_equal_approx(_main.ui.offset_bottom, 0.0), "ads: no banner means full screen again")


func _test_menu_contrast() -> void:
	var menu: MainMenuScreen = _main.menu
	var scrim := menu.scrim_node()
	_check(scrim != null and scrim.get_parent() == menu,
		"menu: dark vertical scrim exists behind the title block")
	var scrim_idx := scrim.get_index()
	var content_idx := -1
	for i in menu.get_child_count():
		if menu.get_child(i) is MarginContainer:
			content_idx = i
	_check(content_idx > scrim_idx, "menu: scrim is layered behind the title / stats / buttons")
	_check(scrim.mouse_filter == Control.MOUSE_FILTER_IGNORE, "menu: scrim ignores touches")
	var tex := scrim.texture as GradientTexture2D
	var grad_ok: bool = tex != null and tex.gradient != null \
		and tex.gradient.get_color(1).a >= 0.5 and tex.gradient.get_color(2).a >= 0.8
	_check(grad_ok, "menu: scrim is darkest behind the mid/bottom content")
	_check(menu._content != null and menu._content.visible, "menu: title block content present")


func _test_fog_and_readability() -> void:
	var env_node := _main.get_node_or_null("World/Env") as WorldEnvironment
	_check(env_node != null and env_node.environment != null,
		"fog: WorldEnvironment present at World/Env")
	var env := env_node.environment
	_check(env.fog_enabled, "fog: enabled")
	_check(absf(env.fog_density - Tuning.FOG_DENSITY) < 0.00001, "fog: density comes from Tuning")
	_check(env.fog_light_color.is_equal_approx(Tuning.FOG_LIGHT_COLOR),
		"fog: slate/amber light colour comes from Tuning")
	_check(absf(env.fog_sun_scatter - Tuning.FOG_SUN_SCATTER) < 0.0001,
		"fog: sun scatter comes from Tuning")
	_check(env.background_color.get_luminance() > 0.02, "fog: background is slate, not pure black")
	var transmittance := exp(-Tuning.FOG_DENSITY * Tuning.SPAWN_AHEAD)
	_check(transmittance > 0.2 and transmittance < 0.5,
		"fog: spawn-limit objects still read through the fog (20-50% transmission)")
	_check(Tuning.COL_GATE_YELLOW.r > 0.9 and Tuning.COL_GATE_YELLOW.g > 0.7
		and Tuning.COL_GATE_YELLOW.b < 0.3, "silhouette: low gate is yellow")
	_check(Tuning.COL_DANGER.r > 0.9 and Tuning.COL_DANGER.g < 0.4,
		"silhouette: tall barriers use the red rim colour")
	_check(Tuning.COL_TALL_BODY.get_luminance() > 0.1,
		"silhouette: tall barrier body is lighter than a black void")
	# grounded markers: player ring stays on the road even mid-jump
	var kart: PlayerKart = _main.player
	_check(kart.ground_fx != null and kart.ground_fx.get_node_or_null("Ring") != null
		and kart.ground_fx.get_node_or_null("Shadow") != null,
		"grounded: player shadow + ring built")
	kart.reset_for_run()
	kart.jump()
	for i in 8:
		kart.tick(0.02)
	var ring := kart.ground_fx.get_node("Ring") as Node3D
	var ring_world_y := kart.position.y + kart.ground_fx.position.y + ring.position.y
	_check(kart.position.y > 0.1
		and absf(ring_world_y - (Tuning.GROUND_MARKER_Y + 0.005)) < 0.002,
		"grounded: player ring stays on the road mid-jump")
	kart.reset_for_run()


func _test_rival_rules() -> void:
	_check(absf(Tuning.rival_speed_mult(2.0, 1.0) - 1.0) < 0.0001,
		"rival: rubber band deadzone in a close duel")
	_check(absf(Tuning.rival_speed_mult(-40.0, 1.0) + Tuning.rival_speed_mult(40.0, 1.0) - 2.0) < 0.0001,
		"rival: rubber band is symmetric ahead/behind")
	_check(Tuning.rival_speed_mult(-500.0, 1.0) < Tuning.rival_speed_mult(-10.0, 1.0),
		"rival: far ahead is slower than close ahead")
	_check(Tuning.rival_speed_mult(500.0, 1.0) > Tuning.rival_speed_mult(10.0, 1.0),
		"rival: far behind is faster than close behind")
	_check(absf(Tuning.rival_speed_mult(500.0, 9.0) - Tuning.RIVAL_RUBBER_MAX) < 0.0001
		and absf(Tuning.rival_speed_mult(-500.0, 0.1) - Tuning.RIVAL_RUBBER_MIN) < 0.0001,
		"rival: rubber band hard clamps hold")
	_check(Tuning.RIVAL_RUBBER_MIN >= 0.9 and Tuning.RIVAL_RUBBER_MAX <= 1.12,
		"rival: overtakes stay fair (clamps within 0.9..1.12)")

	var host := Node3D.new()
	add_child(host)
	var r := Rival.new()
	host.add_child(r)
	r.setup(0)
	r.spawn(-30.0)
	_check(r.get_node_or_null("LaneTelegraph") != null and r.get_node_or_null("LaneCue") != null,
		"rival: telegraph indicator + lane cue built")
	_check(r.get_node_or_null("GroundFx") != null and r.get_node_or_null("GroundFx/Ring") != null,
		"rival: grounded shadow + ring built")
	r.lane = 1
	r.target_x = Tuning.lane_pos(1)
	r.position.x = r.target_x
	r.lane_timer = 999.0
	r.pending_dir = 1
	r.lane_telegraph_time = Tuning.RIVAL_TELEGRAPH_TIME
	r._warn_phase = 0.0
	r._update_telegraph(0.0)
	_check(r.is_telegraphing() and r._indicator.visible,
		"rival: lane shift telegraphs before moving")
	_check(absf(r._lane_cue.position.x - Tuning.LANE_X) < 0.001,
		"rival: ground cue marks the target lane")
	var saw_cue := false
	for i in 40:
		r.tick(0.02, _main.player, 0.0, false)
		if r._lane_cue.visible:
			saw_cue = true
		if not r.is_telegraphing():
			break
	_check(saw_cue, "rival: lane cue blinks during the telegraph window")
	_check(r.lane == 2 and absf(r.target_x - Tuning.lane_pos(2)) < 0.001,
		"rival: lane changes only after the telegraph")
	_check(not r._indicator.visible and not r._lane_cue.visible,
		"rival: telegraph clears after the shift")
	var rival_ring := r._ground_fx.get_node("Ring") as Node3D
	var rival_ring_y := r.position.y + r._ground_fx.position.y + rival_ring.position.y
	_check(absf(rival_ring_y - (Tuning.GROUND_MARKER_Y + 0.005)) < 0.002,
		"rival: ground ring stays on the road while bobbing")
	host.queue_free()


func _test_hud_layout() -> void:
	var hud: HUDScreen = _main.hud
	var cd: CountdownOverlay = _main.countdown
	_check(hud.visible and cd.visible, "hud + countdown visible during countdown")
	var pill := cd.pill_rect()
	var score_rect := hud._score.get_global_rect()
	var mult_rect := hud._mult.get_global_rect()
	_check(pill.size.x > Tuning.COUNTDOWN_PILL_WIDTH * 0.8
		and pill.size.y > Tuning.COUNTDOWN_PILL_HEIGHT * 0.8,
		"countdown pill laid out at its designed size")
	_check(pill.position.y >= Tuning.HUD_TOP_SAFE - 0.5,
		"countdown pill starts below the top HUD safe zone")
	_check(not pill.intersects(score_rect) and not pill.intersects(mult_rect),
		"countdown pill never overlaps the score / multiplier")
	_check(cd.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and cd._pill.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and cd._label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"countdown ignores the mouse / touch")
	_check(cd.pill_rect().encloses(cd._label.get_global_rect().grow(-1.0)),
		"countdown number sits inside the dark pill")

	hud.show_callout("EMP SHOCKWAVE")
	await get_tree().process_frame
	var callout := hud._callout.get_global_rect()
	_check(hud._callout.visible and hud.has_callout(), "callout banner shows callouts")
	_check(not callout.intersects(score_rect.grow(4.0))
		and not callout.intersects(mult_rect.grow(4.0)),
		"callout banner never overlaps the score / multiplier")
	_check(not callout.intersects(hud._coins.get_global_rect().grow(4.0))
		and not callout.intersects(hud._power_panel.get_global_rect().grow(4.0)),
		"callout banner never overlaps coins / power badge")
	_check(not callout.intersects(hud._nitro_bg.get_global_rect().grow(4.0))
		and not callout.intersects(_main.toasts._label.get_global_rect().grow(4.0)),
		"callout banner never overlaps nitro / toast ticker")
	_check(callout.position.y > pill.end.y, "callout banner sits below the countdown pill")
	_check(hud._callout.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and hud._callout_label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"callout banner ignores the mouse / touch")
	hud.clear_callouts()
	_check(not hud.has_callout() and not hud._callout.visible,
		"clear_callouts hides the banner at once")
	hud.show_callout(Tuning.HUD_TUTORIAL_HINT, Tuning.HUD_TUTORIAL_TIME)
	_check(hud.has_callout() and hud.callout_text() == Tuning.HUD_TUTORIAL_HINT,
		"tutorial hint routes through the callout banner")
	hud.clear_callouts()


func _test_camera_juice() -> void:
	var cam: CameraRig = _main.cam
	_check(absf(Tuning.mult_norm(1.0)) < 0.0001
		and absf(Tuning.mult_norm(Tuning.MULT_MAX) - 1.0) < 0.0001,
		"camera: multiplier norm spans 1.0x .. MULT_MAX")
	_check(Tuning.camera_bank_limit(3.8) > Tuning.camera_bank_limit(1.0),
		"camera: bank limit grows with the multiplier")
	GameState.boost_timer = 0.0
	cam.reset_follow()
	var low_min := INF
	var low_max := -INF
	for i in 48:
		cam.tick(0.05, 0.0, 1.0)
		low_min = minf(low_min, cam.fov)
		low_max = maxf(low_max, cam.fov)
	cam.reset_follow()
	var high_min := INF
	var high_max := -INF
	for i in 48:
		cam.tick(0.05, 0.0, 3.8)
		high_min = minf(high_min, cam.fov)
		high_max = maxf(high_max, cam.fov)
	_check(high_max > low_max + 0.5, "camera: FOV opens as the multiplier climbs to 3.8x")
	_check(high_max - high_min > 0.15, "camera: FOV breathes with the multiplier")
	cam.reset_follow()


func _test_record_run_roundtrip() -> void:
	SaveManager.reset_all()
	var summary := SaveManager.record_run(4321, 987.5, 37, 6, 4, 61.0)
	_check(bool(summary["is_best"]) and int(summary["best"]) == 4321,
		"record_run: first run is a new best")
	_check(int(summary["coins_earned"]) == 37 and int(summary["total_coins"]) == 37,
		"record_run: coins banked in summary")
	_check(int(summary["near_misses"]) == 6 and int(summary["best_near_misses"]) == 6,
		"record_run: near misses banked in summary")
	var info := SaveManager.next_unlock()
	var expected_id := ""
	var expected_price := 0
	for id in Catalog.items:
		if SaveManager.is_unlocked(String(id)):
			continue
		var u: Dictionary = Catalog.items[id]["unlock"]
		if String(u["type"]) != "coins":
			continue
		if expected_id == "" or int(u["price"]) < expected_price:
			expected_id = String(id)
			expected_price = int(u["price"])
	_check(not info.is_empty() and String(info["id"]) == expected_id,
		"next_unlock: picks the cheapest locked coins item")
	_check(int(info["gap"]) == maxi(0, expected_price - 37) and int(info["price"]) == expected_price,
		"next_unlock: coin gap = price - coins")
	var s2 := SaveManager.record_run(1000, 200.0, 2, 1, 0, 10.0)
	_check(not bool(s2["is_best"]) and int(s2["best"]) == 4321,
		"record_run: lower score keeps the best")
	_check(int(SaveManager.data["profile"]["best_coin_run"]) == 37
		and absf(SaveManager.best_distance() - 987.5) < 0.01,
		"record_run: best coin run + best distance kept")
	# force-close simulation: reload from disk, nothing held in memory
	SaveManager.load_save()
	_check(SaveManager.best_score() == 4321 and absf(SaveManager.best_distance() - 987.5) < 0.01,
		"force-close: best score + distance reload")
	_check(SaveManager.coins() == 39 and int(SaveManager.stats()["near_misses"]) == 7
		and int(SaveManager.data["profile"]["best_near_miss_run"]) == 6,
		"force-close: coins + near misses reload")
	_check(int(SaveManager.next_unlock().get("gap", -1)) == maxi(0, expected_price - 39),
		"next_unlock: recomputed from reloaded coins")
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
