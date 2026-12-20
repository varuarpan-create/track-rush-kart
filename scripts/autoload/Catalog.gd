extends Node
## Catalog — the single source of truth for every unlockable wardrobe item and power-up.
##
## WARDROBE MODEL
## --------------
## Four independent slots, each item is pure data (no scenes, no textures):
##   slot 0 OUTFIT     -> body clothing colours + mesh style for the rider
##   slot 1 CHARACTER  -> head / face / visor / hair variant
##   slot 2 KART       -> chassis style + body colours for the hover-kart
##   slot 3 TRAIL      -> thruster / trail FX type + colour
##
## Every item is combined at runtime by Appearance.gd into one 3D model, so 10 x 8 x 6 x 6
## = 2880 visual combinations cost zero extra bytes of assets.
##
## unlock types:
##   {"type": "free"}                                   owned from the start
##   {"type": "coins", "price": 1200}                   bought with collected coins
##   {"type": "achievement", "stat": "best_distance", "value": 1500, "label": "..."}
##   achievement items can never be bought: no paywalls, no store, no IAP.

enum Slot { OUTFIT = 0, CHARACTER = 1, KART = 2, TRAIL = 3 }

const SLOT_KEYS := ["outfit", "character", "kart", "trail"]
const SLOT_NAMES := ["OUTFITS", "CHARACTERS", "KARTS", "THRUSTERS"]

var items: Dictionary = {}                  # id -> item Dictionary
var slot_items: Array = [[], [], [], []]    # slot -> Array[String]


func _ready() -> void:
	_build()


# ------------------------------------------------------------------------ helpers
func _item(id: String, slot: int, name: String, style: String, main: String, second: String,
		accent: String, unlock: Dictionary) -> Dictionary:
	var it := {
		"id": id,
		"slot": slot,
		"slot_key": SLOT_KEYS[slot],
		"name": name,
		"style": style,
		"palette": {
			"main": Color(main),
			"second": Color(second),
			"accent": Color(accent),
		},
		"unlock": unlock,
		"price": int(unlock.get("price", 0)),
	}
	return it


func _coins(price: int) -> Dictionary:
	return {"type": "coins", "price": price}


func _ach(stat: String, value: float, label: String) -> Dictionary:
	return {"type": "achievement", "stat": stat, "value": value, "label": label}


# ------------------------------------------------------------------------- build
func _build() -> void:
	items.clear()
	slot_items = [[], [], [], []]

	# ---------------------------------------------------------------- outfits (10)
	_add(_item("outfit_hoodie", Slot.OUTFIT, "Street Hoodie", "hoodie", "#1d2433", "#ff7a1a", "#33e1ff", {"type": "free"}))
	_add(_item("outfit_varsity", Slot.OUTFIT, "Varsity Jacket", "jacket", "#2a1b3d", "#f2f4ff", "#ff4d6d", _coins(300)))
	_add(_item("outfit_tracksuit", Slot.OUTFIT, "Retro Tracksuit", "tracksuit", "#123a4a", "#ffd166", "#06d6a0", _coins(650)))
	_add(_item("outfit_racer", Slot.OUTFIT, "Pro Race Suit", "racer", "#141821", "#e63946", "#fffbff", _coins(900)))
	_add(_item("outfit_cyberarmor", Slot.OUTFIT, "Cyber Armor", "armor", "#101826", "#33e1ff", "#a06bff", _coins(1400)))
	_add(_item("outfit_festive", Slot.OUTFIT, "Festive Set", "festive", "#4a1020", "#ffcf5c", "#2ec4b6", _coins(1800)))
	_add(_item("outfit_techsuit", Slot.OUTFIT, "Neon Techsuit", "techsuit", "#0b1020", "#39ff14", "#ff00e6", _coins(2400)))
	_add(_item("outfit_poncho", Slot.OUTFIT, "Dust Poncho", "poncho", "#3b2a1a", "#c99a5b", "#ff8c42", _coins(3200)))
	_add(_item("outfit_holocloak", Slot.OUTFIT, "Holo Cloak", "holo", "#0a1a2a", "#7df9ff", "#ff6ec7", _coins(4800)))
	_add(_item("outfit_apex", Slot.OUTFIT, "Apex Champion", "apex", "#1a1a1a", "#ffd700", "#ff2d55", _ach("best_score", 25000.0, "Score 25,000 in one run")))

	# ------------------------------------------------------------- characters (8)
	_add(_item("char_visor", Slot.CHARACTER, "Visor Rookie", "visor", "#e8b48c", "#1a1a22", "#33e1ff", {"type": "free"}))
	_add(_item("char_punk", Slot.CHARACTER, "Punk Spikes", "hair", "#d99a6c", "#ff2da6", "#ffe066", _coins(250)))
	_add(_item("char_mohawk", Slot.CHARACTER, "Mohawk Kid", "mohawk", "#8d5524", "#39ff14", "#111111", _coins(800)))
	_add(_item("char_oni", Slot.CHARACTER, "Oni Mask", "mask", "#f0c8a0", "#c1121f", "#ffd166", _coins(1400)))
	_add(_item("char_chrome", Slot.CHARACTER, "Chrome Helmet", "helmet", "#cfd8e3", "#8a93a3", "#33e1ff", _coins(2000)))
	_add(_item("char_android", Slot.CHARACTER, "Android Unit", "android", "#9aa5b1", "#1b1f2a", "#ff7a1a", _coins(3000)))
	_add(_item("char_ghost", Slot.CHARACTER, "Ghost Rider", "ghost", "#dfe7ff", "#5b6cff", "#b8f2ff", _coins(3800)))
	_add(_item("char_legend", Slot.CHARACTER, "Track Legend", "legend", "#f2c58a", "#ffd700", "#ff2d55", _ach("total_runs", 40.0, "Finish 40 runs")))

	# ------------------------------------------------------------------- karts (6)
	_add(_item("kart_rail", Slot.KART, "Rail Sleek", "sleek", "#1b2233", "#ff7a1a", "#33e1ff", {"type": "free"}))
	_add(_item("kart_neon", Slot.KART, "Neon Frame", "neon", "#0d1220", "#33e1ff", "#ff00e6", _coins(900)))
	_add(_item("kart_heavy", Slot.KART, "Heavy Cruiser", "heavy", "#2b2b2b", "#ffb703", "#ff5400", _coins(1800)))
	_add(_item("kart_hover", Slot.KART, "Hover Pod", "hover", "#10202a", "#3ddc97", "#e0fbfc", _coins(2800)))
	_add(_item("kart_ghost", Slot.KART, "Ghost Runner", "ghost", "#141a2e", "#a06bff", "#7df9ff", _coins(4200)))
	_add(_item("kart_phoenix", Slot.KART, "Phoenix Chassis", "phoenix", "#2a0b0b", "#ff5400", "#ffd166", _ach("best_distance", 3000.0, "Travel 3,000 m in one run")))

	# ------------------------------------------------------------------ trails (6)
	_add(_item("trail_sparks", Slot.TRAIL, "Spark Trail", "sparks", "#ffb703", "#ff5400", "#fff3b0", {"type": "free"}))
	_add(_item("trail_ribbon", Slot.TRAIL, "Glass Ribbon", "ribbon", "#7df9ff", "#33e1ff", "#ffffff", _coins(400)))
	_add(_item("trail_dust", Slot.TRAIL, "Dust Storm", "dust", "#c99a5b", "#8a6a3f", "#ffe8b0", _coins(700)))
	_add(_item("trail_plasma", Slot.TRAIL, "Plasma Arc", "plasma", "#a06bff", "#ff00e6", "#ffffff", _coins(1500)))
	_add(_item("trail_rainbow", Slot.TRAIL, "Rainbow Wake", "rainbow", "#ff2d55", "#33e1ff", "#39ff14", _coins(2600)))
	_add(_item("trail_void", Slot.TRAIL, "Void Stream", "void", "#1a0033", "#7b2cbf", "#e0aaff", _ach("near_misses", 100.0, "Land 100 near misses")))


func _add(it: Dictionary) -> void:
	items[it["id"]] = it
	slot_items[it["slot"]].append(it["id"])


# -------------------------------------------------------------------------- api
func get_item(id: String) -> Dictionary:
	return items.get(id, {})


func ids_for_slot(slot: int) -> Array:
	return slot_items[slot]


func default_equipped() -> Dictionary:
	return {
		"outfit": "outfit_hoodie",
		"character": "char_visor",
		"kart": "kart_rail",
		"trail": "trail_sparks",
	}


func unlocked_at_start() -> Array:
	var out: Array = []
	for id in items:
		if items[id]["unlock"]["type"] == "free":
			out.append(id)
	return out


## Human readable unlock requirement (used by the locker card + detail panel).
func unlock_text(item: Dictionary) -> String:
	var u: Dictionary = item["unlock"]
	match u["type"]:
		"free":
			return "STARTER"
		"coins":
			return "%d COINS" % int(u["price"])
		"achievement":
			return "GOAL: %s" % String(u.get("label", "achievement"))
	return "LOCKED"


## Build the appearance dictionary consumed by Appearance.gd (never null: falls back
## to the default item of that slot when an id is missing from the catalog).
func build_appearance(equipped: Dictionary) -> Dictionary:
	var slot_of := {
		"outfit": Slot.OUTFIT,
		"character": Slot.CHARACTER,
		"kart": Slot.KART,
		"trail": Slot.TRAIL,
	}
	var out := {}
	var defaults := default_equipped()
	for key in slot_of:
		var fallback: String = String(defaults[key])
		var raw = equipped.get(key, fallback)
		var id: String = String(raw) if typeof(raw) == TYPE_STRING else fallback
		if not items.has(id) or int(items[id]["slot"]) != int(slot_of[key]):
			id = fallback
		out[key] = items[id].duplicate(true)
	return out


# ------------------------------------------------------------------- power-ups
func power_color(power: int) -> Color:
	if power < 0 or power >= Tuning.POWER_COLORS.size():
		return Color(1, 1, 1)
	return Tuning.POWER_COLORS[power]


func power_name(power: int) -> String:
	if power < 0 or power >= Tuning.POWER_NAMES.size():
		return "EMPTY"
	return Tuning.POWER_NAMES[power]


func power_icon(power: int) -> String:
	match power:
		Tuning.Power.MAGNET:
			return "M"
		Tuning.Power.SHIELD:
			return "S"
		Tuning.Power.EMP:
			return "E"
		Tuning.Power.TURBO:
			return "T"
	return "-"
