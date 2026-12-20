class_name LockerLogic
extends RefCounted
## LockerLogic — pure locker rules shared by LockerScreen (rendering) and the
## headless test. No UI nodes live here: only unlock / equip / buy validation and
## the appearance dictionary used for the turntable preview.


## Return a valid item id for the slot (keeps the current one when still valid).
static func normalize_selection(slot: int, selected: String) -> String:
	var ids: Array = Catalog.ids_for_slot(slot)
	if selected != "" and ids.has(selected):
		return selected
	return String(ids[0]) if not ids.is_empty() else ""


static func is_equipped(id: String) -> bool:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return false
	return String(SaveManager.equipped().get(String(item["slot_key"]), "")) == id


## One of: "invalid" | "equipped" | "owned" | "buyable" | "poor" | "goal".
static func item_status(id: String) -> String:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return "invalid"
	if is_equipped(id):
		return "equipped"
	if SaveManager.is_unlocked(id):
		return "owned"
	var u: Dictionary = item["unlock"]
	if String(u.get("type", "")) != "coins":
		return "goal"
	if SaveManager.coins() < int(u.get("price", 0)):
		return "poor"
	return "buyable"


## Detail-panel action button state. tone: "normal" | "dim" | "poor".
static func action_view(id: String) -> Dictionary:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return {"text": "EQUIP", "enabled": false, "tone": "dim"}
	match item_status(id):
		"equipped":
			return {"text": "EQUIPPED", "enabled": false, "tone": "dim"}
		"owned":
			return {"text": "EQUIP", "enabled": true, "tone": "normal"}
		"buyable":
			var price_ok := int(item["unlock"].get("price", 0))
			return {"text": "BUY  %s" % format_number(price_ok), "enabled": true, "tone": "normal"}
		"poor":
			var price_bad := int(item["unlock"].get("price", 0))
			return {"text": "BUY  %s" % format_number(price_bad), "enabled": false, "tone": "poor"}
		_:
			return {"text": "ACHIEVEMENT LOCKED", "enabled": false, "tone": "dim"}


## Card label + colours for the horizontal item row.
static func card_view(id: String) -> Dictionary:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return {"text": "", "unlocked": false, "equipped": false, "accent": Tuning.COL_CYAN, "tint": Tuning.COL_CYAN}
	var unlocked := SaveManager.is_unlocked(id)
	var equipped := is_equipped(id)
	var accent: Color = item["palette"]["main"]
	return {
		"text": "%s\n%s" % [String(item["name"]), "EQUIPPED" if equipped else Catalog.unlock_text(item)],
		"unlocked": unlocked,
		"equipped": equipped,
		"accent": accent,
		"tint": accent if accent.get_luminance() > 0.06 else Tuning.COL_CYAN,
	}


## Everything the detail panel needs for the selected item.
static func detail_view(slot: int, selected: String) -> Dictionary:
	var item: Dictionary = Catalog.get_item(selected)
	if item.is_empty():
		return {}
	var id := String(item["id"])
	var unlocked := SaveManager.is_unlocked(id)
	var prog: Dictionary = SaveManager.achievement_progress(item)
	var show_bar: bool = not unlocked and float(prog.get("target", 0.0)) > 0.0
	var action: Dictionary = action_view(id)
	var goal_text := ""
	var bar_value := 0.0
	if show_bar:
		bar_value = clampf(float(prog["current"]) / maxf(1.0, float(prog["target"])), 0.0, 1.0)
		goal_text = "%s / %s" % [
			format_number(int(float(prog["current"]))),
			format_number(int(float(prog["target"]))),
		]
	return {
		"id": id,
		"name": String(item["name"]).to_upper(),
		"accent": item["palette"]["accent"],
		"subtitle": "%s  /  %s" % [String(Catalog.SLOT_NAMES[slot]), Catalog.unlock_text(item)],
		"show_bar": show_bar,
		"bar_value": bar_value,
		"goal_text": goal_text,
		"action_text": String(action["text"]),
		"action_enabled": bool(action["enabled"]),
		"action_tone": String(action["tone"]),
	}


## Preview loadout: equipped items with the selected piece swapped in for its slot.
static func preview_appearance(slot: int, selected: String) -> Dictionary:
	var eq: Dictionary = SaveManager.equipped().duplicate()
	var id := normalize_selection(slot, selected)
	var item: Dictionary = Catalog.get_item(id)
	if not item.is_empty():
		eq[String(item["slot_key"])] = id
	return Catalog.build_appearance(eq)


## Validate then execute the action button: equip an owned item or buy + equip.
## Returns "equipped" | "bought" | "poor" | "goal" | "owned" | "invalid".
static func perform_action(id: String) -> String:
	var item: Dictionary = Catalog.get_item(id)
	if item.is_empty():
		return "invalid"
	if SaveManager.is_unlocked(id):
		return "equipped" if SaveManager.equip(id) else "invalid"
	var res := SaveManager.buy_item(id)
	if res == "ok":
		SaveManager.equip(id)
		return "bought"
	return res


static func format_number(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out
