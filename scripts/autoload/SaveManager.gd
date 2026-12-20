extends Node
## SaveManager — 100% local, offline persistence.
##
## File: user://track_rush_kart_save.json   (Android: /data/data/<pkg>/files/...)
## Writes are atomic: a .tmp file is written and verified, the previous good save is
## copied to .bak, then .tmp is renamed over the real save. A kill during save can
## never leave a half-written profile. Corrupt or newer-version saves fall back to
## .bak and then to safe defaults.
## No network, no accounts, no telemetry.

const SAVE_PATH := "user://track_rush_kart_save.json"
const SAVE_TMP := "user://track_rush_kart_save.tmp"
const SAVE_BAK := "user://track_rush_kart_save.bak.json"
const SAVE_TMP_NAME := "track_rush_kart_save.tmp"
const SAVE_MAIN_NAME := "track_rush_kart_save.json"
const SAVE_VERSION := 3
const OLDEST_SUPPORTED_VERSION := 1
const SENSITIVITY_MIN := 0.6
const SENSITIVITY_MAX := 1.6
const VOLUME_MIN := -40.0
const VOLUME_MAX := 6.0

signal save_changed
signal coins_changed(coins: int)

var data: Dictionary = {}
var last_save_ok: bool = true


func _ready() -> void:
	load_save()


# ------------------------------------------------------------------ schema
func default_data() -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {
		"version": SAVE_VERSION,
		"profile": {
			"coins": 0,
			"best_score": 0,
			"best_distance": 0.0,
			"total_runs": 0,
			"total_distance": 0.0,
			"total_coins": 0,
			"best_coin_run": 0,
			"best_near_miss_run": 0,
		},
		"wardrobe": {
			"unlocked": Catalog.unlocked_at_start(),
			"equipped": Catalog.default_equipped(),
		},
		"settings": {
			"music": true,
			"sfx": true,
			"haptics": true,
			"shadows": true,
			"drift_camera": true,
			"sensitivity": 1.0,
			"music_volume": 0.0,
			"sfx_volume": 0.0,
		},
		"stats": {
			"near_misses": 0,
			"overtakes": 0,
			"items_used": 0,
			"crashes": 0,
			"powerups_used": {"magnet": 0, "shield": 0, "emp": 0, "turbo": 0},
		},
		"meta": {
			"created_at": now,
			"last_played": now,
			"playtime_sec": 0,
		},
	}


## JSON numbers come back as float; int/float are interchangeable for validation.
static func _numeric(value) -> bool:
	var t := typeof(value)
	return t == TYPE_INT or t == TYPE_FLOAT


## True when a parsed value can be coerced to the type of the template value.
static func _compatible(value, template) -> bool:
	var tt := typeof(template)
	if tt == TYPE_INT or tt == TYPE_FLOAT:
		return _numeric(value)
	if tt == TYPE_DICTIONARY:
		return typeof(value) == TYPE_DICTIONARY
	if tt == TYPE_ARRAY:
		return typeof(value) == TYPE_ARRAY
	return typeof(value) == tt


## Coerce a value to the template's type (used after JSON float -> int cleanup).
static func _coerce(value, template):
	match typeof(template):
		TYPE_INT:
			if _numeric(value):
				return int(value)
			if typeof(value) == TYPE_BOOL:
				return int(value)
			return int(template)
		TYPE_FLOAT:
			if _numeric(value):
				return float(value)
			return float(template)
		TYPE_BOOL:
			return bool(value)
		TYPE_STRING:
			return String(value) if typeof(value) == TYPE_STRING else String(template)
		TYPE_ARRAY:
			return value if typeof(value) == TYPE_ARRAY else template.duplicate(true)
		TYPE_DICTIONARY:
			return value if typeof(value) == TYPE_DICTIONARY else template.duplicate(true)
	return value


## Merge missing keys and coerce types. Returns safe defaults for newer saves.
func _migrate(raw: Dictionary) -> Dictionary:
	var def := default_data()
	var version := int(raw.get("version", OLDEST_SUPPORTED_VERSION)) if _numeric(raw.get("version", 0)) else OLDEST_SUPPORTED_VERSION
	if version > SAVE_VERSION:
		push_warning("TrackRush: save version %d is newer than %d; using safe defaults" % [version, SAVE_VERSION])
		return def
	var d: Dictionary = raw.duplicate(true)
	for section in def:
		if section == "version":
			continue
		var template = def[section]
		if typeof(template) == TYPE_DICTIONARY:
			if not d.has(section) or typeof(d[section]) != TYPE_DICTIONARY:
				d[section] = template.duplicate(true)
				continue
			for key in template:
				if not d[section].has(key) or not _compatible(d[section][key], template[key]):
					d[section][key] = template[key]
				else:
					d[section][key] = _coerce(d[section][key], template[key])
			# nested dicts (stats.powerups_used)
			for key in template:
				if typeof(template[key]) == TYPE_DICTIONARY:
					var sub_template: Dictionary = template[key]
					var sub: Dictionary = d[section][key]
					for sub_key in sub_template:
						if not sub.has(sub_key) or not _compatible(sub[sub_key], sub_template[sub_key]):
							sub[sub_key] = sub_template[sub_key]
						else:
							sub[sub_key] = _coerce(sub[sub_key], sub_template[sub_key])
		else:
			if not d.has(section) or not _compatible(d[section], template):
				d[section] = template
			else:
				d[section] = _coerce(d[section], template)
	d["version"] = SAVE_VERSION
	return _sanitize(d)


## Clamp ranges and repair references (wardrobe ids, equipped slots, stats).
func _sanitize(d: Dictionary) -> Dictionary:
	var p: Dictionary = d["profile"]
	p["coins"] = maxi(0, int(p["coins"]))
	p["best_score"] = maxi(0, int(p["best_score"]))
	p["best_distance"] = maxf(0.0, float(p["best_distance"]))
	p["total_runs"] = maxi(0, int(p["total_runs"]))
	p["total_distance"] = maxf(0.0, float(p["total_distance"]))
	p["total_coins"] = maxi(0, int(p["total_coins"]))
	p["best_coin_run"] = maxi(0, int(p["best_coin_run"]))
	p["best_near_miss_run"] = maxi(0, int(p["best_near_miss_run"]))

	var s: Dictionary = d["settings"]
	for key in ["music", "sfx", "haptics", "shadows", "drift_camera"]:
		s[key] = bool(s[key])
	s["sensitivity"] = clampf(float(s["sensitivity"]), SENSITIVITY_MIN, SENSITIVITY_MAX)
	s["music_volume"] = clampf(float(s["music_volume"]), VOLUME_MIN, VOLUME_MAX)
	s["sfx_volume"] = clampf(float(s["sfx_volume"]), VOLUME_MIN, VOLUME_MAX)

	var w: Dictionary = d["wardrobe"]
	var unlocked: Array = []
	for id in w["unlocked"]:
		if typeof(id) != TYPE_STRING:
			continue
		var sid := String(id)
		if Catalog.items.has(sid) and not unlocked.has(sid):
			unlocked.append(sid)
	for id in Catalog.unlocked_at_start():
		if not unlocked.has(id):
			unlocked.append(String(id))
	w["unlocked"] = unlocked

	var defaults: Dictionary = Catalog.default_equipped()
	var equipped: Dictionary = w["equipped"]
	for slot_key in Catalog.SLOT_KEYS:
		var eq_id := String(equipped.get(slot_key, defaults[slot_key]))
		var item: Dictionary = Catalog.get_item(eq_id)
		var valid: bool = not item.is_empty() and String(item["slot_key"]) == slot_key and unlocked.has(eq_id)
		equipped[slot_key] = eq_id if valid else String(defaults[slot_key])

	var st: Dictionary = d["stats"]
	for key in ["near_misses", "overtakes", "items_used", "crashes"]:
		st[key] = maxi(0, int(st[key]))
	var pu: Dictionary = st["powerups_used"]
	for key in pu:
		pu[key] = maxi(0, int(pu[key]))

	var meta: Dictionary = d["meta"]
	meta["created_at"] = maxi(0, int(meta["created_at"]))
	meta["last_played"] = maxi(0, int(meta["last_played"]))
	meta["playtime_sec"] = maxf(0.0, float(meta["playtime_sec"]))
	return d


# --------------------------------------------------------------- load / save
func load_save() -> void:
	data = default_data()
	var loaded := _try_load_file(SAVE_PATH)
	if not loaded:
		# main save missing or corrupt: fall back to the backup, then to defaults
		data = default_data()
		if FileAccess.file_exists(SAVE_BAK):
			loaded = _try_load_file(SAVE_BAK)
		if not loaded:
			data = default_data()
	save_changed.emit()


func _try_load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("TrackRush: cannot read save at %s (%s)" % [path, FileAccess.get_open_error()])
		return false
	var txt := f.get_as_text()
	f.close()
	if txt.strip_edges().is_empty():
		push_warning("TrackRush: save at %s is empty" % path)
		return false
	var json := JSON.new()
	var err := json.parse(txt)
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("TrackRush: save at %s is corrupt (%s); trying fallback" % [path, error_string(err)])
		return false
	data = _migrate(json.data as Dictionary)
	return true


## Write text to a path and verify the payload reads back as a JSON dictionary.
func _write_text_verified(path: String, txt: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("TrackRush: cannot open %s (%s)" % [path, FileAccess.get_open_error()])
		return false
	f.store_string(txt)
	f.flush()
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		push_warning("TrackRush: write to %s failed (%s)" % [path, error_string(write_err)])
		return false
	var check := FileAccess.open(path, FileAccess.READ)
	if check == null:
		return false
	var back := check.get_as_text()
	check.close()
	return typeof(JSON.parse_string(back)) == TYPE_DICTIONARY


## Atomic save: tmp -> verify -> backup previous -> rename over real file.
func save() -> bool:
	if data.is_empty() or typeof(data) != TYPE_DICTIONARY:
		data = default_data()
	data["version"] = SAVE_VERSION
	if typeof(data.get("meta")) != TYPE_DICTIONARY:
		data["meta"] = default_data()["meta"]
	data["meta"]["last_played"] = int(Time.get_unix_time_from_system())
	var txt := JSON.stringify(data, "\t")

	if not _write_text_verified(SAVE_TMP, txt):
		last_save_ok = false
		return false

	# Keep the last good save as the backup before replacing the main file.
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(SAVE_BAK):
			DirAccess.remove_absolute(SAVE_BAK)
		var copy_err := DirAccess.copy_absolute(SAVE_PATH, SAVE_BAK)
		if copy_err != OK:
			push_warning("TrackRush: backup copy failed (%s)" % error_string(copy_err))

	var err := DirAccess.rename_absolute(SAVE_TMP, SAVE_PATH)
	if err != OK:
		push_warning("TrackRush: atomic rename failed (%s); trying direct write" % error_string(err))
		if not _write_text_verified(SAVE_PATH, txt):
			last_save_ok = false
			return false
	last_save_ok = true
	save_changed.emit()
	return true


# ------------------------------------------------------------------ profile
func coins() -> int:
	return int(data["profile"]["coins"])


func add_coins(n: int) -> void:
	data["profile"]["coins"] = maxi(0, coins() + n)
	coins_changed.emit(coins())
	save()


func best_score() -> int:
	return int(data["profile"]["best_score"])


func best_distance() -> float:
	return float(data["profile"]["best_distance"])


func setting(key: String, fallback = true):
	return data["settings"].get(key, fallback)


func set_setting(key: String, value) -> void:
	data["settings"][key] = value
	save()


func stats() -> Dictionary:
	return data["stats"]


func bump_stat(key: String, amount: int = 1) -> void:
	data["stats"][key] = int(data["stats"].get(key, 0)) + amount


func bump_powerup(power_key: String) -> void:
	var p: Dictionary = data["stats"]["powerups_used"]
	p[power_key] = int(p.get(power_key, 0)) + 1


# ----------------------------------------------------------------- wardrobe
func is_unlocked(id: String) -> bool:
	return data["wardrobe"]["unlocked"].has(id)


## Coins purchase. Returns "ok", "owned", "poor", "goal" or "invalid".
func buy_item(id: String) -> String:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return "invalid"
	if is_unlocked(id):
		return "owned"
	var u: Dictionary = item["unlock"]
	if u["type"] != "coins":
		return "goal"
	if coins() < int(u["price"]):
		return "poor"
	data["profile"]["coins"] = coins() - int(u["price"])
	data["wardrobe"]["unlocked"].append(id)
	coins_changed.emit(coins())
	save()
	return "ok"


func grant_item(id: String) -> bool:
	if is_unlocked(id) or not Catalog.items.has(id):
		return false
	data["wardrobe"]["unlocked"].append(id)
	save()
	return true


func equip(id: String) -> bool:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty() or not is_unlocked(id):
		return false
	var slot_key := String(item["slot_key"])
	if not data["wardrobe"]["equipped"].has(slot_key):
		return false
	data["wardrobe"]["equipped"][slot_key] = id
	save()
	return true


func equipped() -> Dictionary:
	return data["wardrobe"]["equipped"]


func appearance() -> Dictionary:
	return Catalog.build_appearance(equipped())


func unlocked_list() -> Array:
	return data["wardrobe"]["unlocked"]


## Compact "what can I get next" readout for the summary screen, computed from the
## Catalog + the saved profile: the locked coins item closest to being affordable
## (gap = price - coins), or the nearest achievement goal when every coin item is owned.
## Returns {} when the whole wardrobe is unlocked.
func next_unlock() -> Dictionary:
	var have := coins()
	var best_coins: Dictionary = {}
	var best_gap := 0x7fffffff
	for id in Catalog.items:
		if is_unlocked(String(id)):
			continue
		var item: Dictionary = Catalog.items[id]
		var u: Dictionary = item["unlock"]
		if String(u.get("type", "")) != "coins":
			continue
		var price := int(u.get("price", 0))
		var gap := maxi(0, price - have)
		if gap < best_gap:
			best_gap = gap
			best_coins = {
				"kind": "coins",
				"id": String(id),
				"name": String(item["name"]),
				"price": price,
				"gap": gap,
			}
	if not best_coins.is_empty():
		return best_coins
	var best_ach: Dictionary = {}
	var best_remain := INF
	for id in Catalog.items:
		if is_unlocked(String(id)):
			continue
		var item: Dictionary = Catalog.items[id]
		var u: Dictionary = item["unlock"]
		if String(u.get("type", "")) != "achievement":
			continue
		var prog: Dictionary = achievement_progress(item)
		var remain := maxf(0.0, float(prog["target"]) - float(prog["current"]))
		if remain < best_remain:
			best_remain = remain
			best_ach = {
				"kind": "achievement",
				"id": String(id),
				"name": String(item["name"]),
				"gap": 0,
				"current": float(prog["current"]),
				"target": float(prog["target"]),
				"label": String(u.get("label", "ACHIEVEMENT")),
			}
	return best_ach


## Achievement progress: returns {current, target, done} for an item's unlock goal.
func achievement_progress(item: Dictionary) -> Dictionary:
	var u: Dictionary = item.get("unlock", {})
	if String(u.get("type", "")) != "achievement":
		return {"current": 0.0, "target": 0.0, "done": false}
	var stat: String = u.get("stat", "")
	var cur := 0.0
	match stat:
		"best_score":
			cur = float(best_score())
		"best_distance":
			cur = best_distance()
		"total_runs":
			cur = float(int(data["profile"]["total_runs"]))
		"near_misses":
			cur = float(int(data["stats"]["near_misses"]))
		"overtakes":
			cur = float(int(data["stats"]["overtakes"]))
		"total_coins":
			cur = float(int(data["profile"]["total_coins"]))
	var target := float(u.get("value", 0.0))
	return {"current": cur, "target": target, "done": target > 0.0 and cur >= target}


## Award any achievement-locked item whose goal is met. Returns array of new ids.
func check_achievement_unlocks() -> Array:
	var got: Array = []
	for id in Catalog.items:
		if is_unlocked(id):
			continue
		var item: Dictionary = Catalog.items[id]
		if item["unlock"]["type"] != "achievement":
			continue
		if achievement_progress(item)["done"]:
			data["wardrobe"]["unlocked"].append(id)
			got.append(id)
	if not got.is_empty():
		save()
	return got


# ----------------------------------------------------------------------- run
## Called once per finished run. Returns a summary used by the crash screen.
func record_run(score: int, distance: float, coins_earned: int, near_misses: int,
		overtakes: int, time_sec: float) -> Dictionary:
	score = maxi(0, score)
	distance = maxf(0.0, distance)
	coins_earned = maxi(0, coins_earned)
	near_misses = maxi(0, near_misses)
	overtakes = maxi(0, overtakes)
	time_sec = maxf(0.0, time_sec)
	var p: Dictionary = data["profile"]
	var prev_best := int(p["best_score"])
	var is_best := score > prev_best
	p["best_score"] = maxi(prev_best, score)
	if distance > float(p["best_distance"]):
		p["best_distance"] = distance
	p["coins"] = int(p["coins"]) + coins_earned
	p["total_coins"] = int(p["total_coins"]) + coins_earned
	p["total_runs"] = int(p["total_runs"]) + 1
	p["total_distance"] = float(p["total_distance"]) + distance
	p["best_coin_run"] = maxi(int(p["best_coin_run"]), coins_earned)
	p["best_near_miss_run"] = maxi(int(p["best_near_miss_run"]), near_misses)
	data["meta"]["playtime_sec"] = float(data["meta"]["playtime_sec"]) + time_sec
	data["stats"]["near_misses"] = int(data["stats"]["near_misses"]) + near_misses
	data["stats"]["overtakes"] = int(data["stats"]["overtakes"]) + overtakes
	data["stats"]["crashes"] = int(data["stats"]["crashes"]) + 1

	var new_items := check_achievement_unlocks()
	save()
	coins_changed.emit(coins())

	return {
		"score": score,
		"best": int(p["best_score"]),
		"previous_best": prev_best,
		"is_best": is_best,
		"distance": distance,
		"best_distance": float(p["best_distance"]),
		"coins_earned": coins_earned,
		"total_coins": int(p["coins"]),
		"near_misses": near_misses,
		"best_near_misses": int(p["best_near_miss_run"]),
		"new_unlocks": new_items,
	}


func reset_all() -> void:
	data = default_data()
	save()
	save_changed.emit()
	coins_changed.emit(coins())


func wipe_and_reseed_coins(coins_amount: int) -> void:
	# Debug helper used by the headless smoke test only.
	data = default_data()
	data["profile"]["coins"] = maxi(0, coins_amount)
	save()
