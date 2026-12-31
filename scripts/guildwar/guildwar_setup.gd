class_name GuildwarSetup
extends RefCounted

## Who fights in a guild war: opponent level and line-up, and which player parties may join.

const I18n = preload("res://scripts/core/i18n.gd")
const RULES_PATH := "res://data/combat/guildwar_rules.json"


static var _rules: Dictionary = {}


## Read once. Callers must not change the returned table.
static func rules() -> Dictionary:
	if _rules.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
		_rules = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	return _rules


## Castles in design order, taken from the villages that belong to them.
static func castle_order(gs: Node) -> Array:
	var links: Array = gs.list_village_boss_links().duplicate()
	links.sort_custom(func(a, b): return int(a.get("design_village", 0)) < int(b.get("design_village", 0)))
	var out: Array = []
	for link in links:
		var cid := str(link.get("castle_id", ""))
		if cid != "" and not out.has(cid):
			out.append(cid)
	return out


static func castle_of(gs: Node, village_id: String) -> String:
	for link in gs.list_village_boss_links():
		if str(link.get("village_id", "")) == village_id:
			return str(link.get("castle_id", ""))
	return ""


## 0 means the village has no guild war (starting village, or unknown).
static func opponent_level(gs: Node, village_id: String) -> int:
	var design := 0
	var castle := ""
	for link in gs.list_village_boss_links():
		if str(link.get("village_id", "")) == village_id:
			design = int(link.get("design_village", 0))
			castle = str(link.get("castle_id", ""))
	if design <= 1 or castle == "":
		return 0
	var fixed: Dictionary = rules().get("opponent_level_override", {})
	if fixed.has(village_id):
		return int(fixed[village_id])
	var order := castle_order(gs)
	var at := order.find(castle)
	var here := int(gs.get_occupying_guild(castle).get("level_max", 0))
	var before := 0
	if at > 0:
		before = int(gs.get_occupying_guild(str(order[at - 1])).get("level_max", 0))
	var step := (design - 1) % 3 + 1
	return int(floor(float(before) + float(here - before) * float(step) / 4.0 + 0.5))


## [{"members": [..]}, ..]. The enemy lord always leads the first party.
static func opponent_parties(gs: Node, village_id: String) -> Array:
	var level := opponent_level(gs, village_id)
	var castle := castle_of(gs, village_id)
	if level <= 0:
		return []
	var pools := {}
	for m in gs.get_occupying_members(castle):
		var job := str(m.get("job", "dps"))
		if not pools.has(job):
			pools[job] = []
		pools[job].append(m)
	var out: Array = []
	var r := rules()
	for i in range(int(r.get("enemy_parties", 3))):
		var row: Array = []
		if i == 0:
			row.append(_at_level(gs.get_occupying_lord(castle), level))
		for job in r.get("enemy_party_jobs", [])[i]:
			var pool: Array = pools.get(str(job), [])
			if not pool.is_empty():
				row.append(_at_level(pool.pop_front(), level))
		out.append({"members": row})
	return out


static func _at_level(src: Dictionary, level: int) -> Dictionary:
	var out := src.duplicate(true)
	out["level"] = level
	return out


## Bag items that work in a guild war. Siege weapons and bombs are left out.
static func usable_items(gs: Node) -> Array:
	var rules_script := load("res://scripts/combat/siege_item_rules.gd")
	var out: Array = []
	var seen := {}
	for entry in gs.inventory:
		var id := str(entry.get("id", ""))
		if seen.has(id) or int(gs.inventory_qty(id)) <= 0:
			continue
		seen[id] = true
		var item: Dictionary = gs.get_item(id)
		if str(item.get("category", "")) == "consumable" and rules_script.usable_on_siege_field(item):
			out.append(item)
	return out


## Single potions go to one chosen member. Everything else picks its own targets.
static func needs_target(item: Dictionary) -> bool:
	return not bool(item.get("heal_party", false)) \
		and (float(item.get("heal", 0)) > 0.0 or float(item.get("heal_mp", 0)) > 0.0)


static func lord_party_id(gs: Node) -> String:
	for pid in gs.list_guild_party_ids():
		for mid in gs.get_guild_party(str(pid)):
			if str(gs.get_member_by_id(str(mid)).get("job", "")) == "lord":
				return str(pid)
	return ""


## Every formed party with the reason it cannot join, if any.
static func player_party_rows(gs: Node) -> Array:
	var lord_pid := lord_party_id(gs)
	var rows: Array = []
	for raw in gs.list_guild_party_ids():
		var pid := str(raw)
		var fit: Array = []
		var hurt := 0
		var has_lord := pid == lord_pid
		var lord_hurt := false
		for mid in gs.get_guild_party(pid):
			var m: Dictionary = gs.get_member_by_id(str(mid))
			if m.is_empty():
				continue
			if bool(m.get("injured", false)):
				hurt += 1
				lord_hurt = lord_hurt or str(m.get("job", "")) == "lord"
			else:
				fit.append(m)
		if fit.is_empty() and hurt == 0:
			continue
		var reason := ""
		if gs.is_party_training(pid):
			reason = I18n.t("COMMON_TRAINING_2")
		elif gs.is_mine_party(pid):
			reason = I18n.t("GUILDWAR_AT_THE_MINE")
		elif str(gs._party_by_id(pid).get("duty_status", "")) == "running":
			reason = I18n.t("COMMON_ON_DUTY")
		elif lord_hurt:
			reason = I18n.t("GUILDWAR_LORD_INJURED")
		elif fit.is_empty():
			reason = I18n.t("GUILDWAR_ALL_INJURED")
		rows.append({
			"id": pid, "label": gs.guild_party_label(pid), "members": fit,
			"injured": hurt, "has_lord": has_lord, "reason": reason,
		})
	rows.sort_custom(func(a, b): return bool(a.has_lord) and not bool(b.has_lord))
	return rows


## Empty string when the selection may start.
static func start_block_reason(rows: Array, picked: Array) -> String:
	if picked.is_empty():
		return I18n.t("GUILDWAR_PICK_AT_LEAST_1_PARTY")
	if picked.size() > int(rules().get("max_parties", 3)):
		return I18n.t("GUILDWAR_YOU_CAN_PICK_UP_TO_3")
	var lord := false
	for row in rows:
		if not picked.has(row.id):
			continue
		if str(row.reason) != "":
			return "%s: %s" % I18n.a([row.label, row.reason])
		lord = lord or bool(row.has_lord)
	return "" if lord else I18n.t("GUILDWAR_YOU_MUST_PICK_THE_PARTY_WITH")
