extends RefCounted
class_name ItemRegistry

## Official item registry (design v1.2) + UI-compatible catalog projection.

const DESIGN_PATH := "res://data/design/items_registry.json"

static var _cache: Dictionary = {}


static func _design() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(DESIGN_PATH):
		return {}
	var f := FileAccess.open(DESIGN_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_cache = parsed
	return _cache


static func all_official_items() -> Array:
	return _design().get("items", [])


static func get_official(item_id: String) -> Dictionary:
	for it in all_official_items():
		if str(it.get("item_id", "")) == item_id:
			return it
	return {}


static func rarity_to_ui(code: Variant) -> String:
	if code == null:
		return "common"
	var c := str(code)
	var map: Dictionary = _design().get("rarity_codes", {})
	if map.has(c):
		return str(map[c].get("ui", "common"))
	# Already a UI rarity string.
	return c if c != "" else "common"


static func to_catalog_entry(official: Dictionary) -> Dictionary:
	## Project design fields onto the existing GameState catalog shape used by shop/UI.
	if official.is_empty():
		return {}
	var design := _design()
	var cat_map: Dictionary = design.get("category_map", {})
	var slot_map: Dictionary = design.get("slot_map", {})
	var category_code := str(official.get("category", "ETC"))
	var equip_slot = official.get("equip_slot", null)
	var ui_slot := ""
	if equip_slot != null and str(equip_slot) != "":
		ui_slot = str(slot_map.get(str(equip_slot), ""))
		# Design MAIN/OFF/HEAD/BODY(+…) map to distinct slots; never collapse into one armor key.
		if ui_slot == "":
			ui_slot = str(equip_slot).to_lower()
	var mods: Dictionary = official.get("stat_modifiers", {}) if typeof(official.get("stat_modifiers", {})) == TYPE_DICTIONARY else {}
	var use_effect: Dictionary = official.get("use_effect", {}) if typeof(official.get("use_effect", {})) == TYPE_DICTIONARY else {}
	var icon_rel := str(official.get("icon_path", ""))
	var icon_res := ("res://" + icon_rel) if icon_rel != "" and not icon_rel.begins_with("res://") else icon_rel
	var entry := {
		"id": str(official.get("item_id", "")),
		"item_id": str(official.get("item_id", "")),
		"name": str(official.get("name", "")),
		"category": str(cat_map.get(category_code, "material")),
		"category_code": category_code,
		"type": str(official.get("type", "")),
		"rarity": rarity_to_ui(official.get("rarity", "N")),
		"rarity_code": official.get("rarity", null),
		"desc": str(official.get("description", "")),
		"description": str(official.get("description", "")),
		"slot": ui_slot,
		"equip_slot": equip_slot,
		"allowed_classes": official.get("allowed_classes", null),
		"stat_modifiers": mods.duplicate(true),
		"icon": icon_res,
		"icon_path": icon_rel,
		"stack_limit": int(official.get("stack_limit", 1)),
		"sellable": bool(official.get("sellable", true)),
		"tradable": bool(official.get("tradable", true)),
		"consumable": bool(official.get("consumable", false)),
		"item_status": str(official.get("item_status", "DRAFT")),
		# Prices undecided in design — omit so shop does not invent economy values.
		"price": null,
		"sell_price": null,
	}
	# Flatten modifiers for existing UI helpers (atk/def/…).
	for k in mods.keys():
		var uk := str(k).to_lower()
		if uk == "crit":
			entry["crit"] = int(mods[k])
		elif uk == "hp":
			entry["hp"] = int(mods[k])
		elif uk == "mp":
			entry["mp"] = int(mods[k])
		else:
			entry[uk] = int(mods[k]) if typeof(mods[k]) != TYPE_FLOAT else mods[k]
	if use_effect.has("restore_hp"):
		entry["heal"] = int(use_effect.get("restore_hp", 0))
		entry["use_effect"] = use_effect.duplicate(true)
	if use_effect.has("restore_mp"):
		entry["heal_mp"] = int(use_effect.get("restore_mp", 0))
		entry["use_effect"] = use_effect.duplicate(true)
	if use_effect.has("grant_gold"):
		entry["grant_gold"] = int(use_effect.get("grant_gold", 0))
		entry["use_effect"] = use_effect.duplicate(true)
	return entry


static func catalog_entries() -> Array:
	var out: Array = []
	for it in all_official_items():
		out.append(to_catalog_entry(it))
	return out
