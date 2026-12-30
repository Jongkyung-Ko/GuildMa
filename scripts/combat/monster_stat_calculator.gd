extends RefCounted
class_name MonsterStatCalculator

## Normal monster stats from region level + type coefficients (design v1.2).
## Bosses use fixed tables — callers should use compute_boss / design boss rows.

const I18n = preload("res://scripts/core/i18n.gd")
const DESIGN_PATH := "res://data/design/monster_stats.json"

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


static func compute_from_type(type_id: String, level: int, tier: String = "normal") -> Dictionary:
	var design := _design()
	var types: Dictionary = design.get("types", {})
	if not types.has(type_id):
		return {}
	var base: Dictionary = types[type_id]
	var lvl: int = maxi(1, level)
	var scaling: Dictionary = design.get("level_scaling", {})
	var hp_s: Dictionary = scaling.get("hp", {})
	var atk_s: Dictionary = scaling.get("atk", {})
	var matk_s: Dictionary = scaling.get("matk", {})
	var def_s: Dictionary = scaling.get("def", {})
	var mdef_s: Dictionary = scaling.get("mdef", {})
	var lv_m1: float = float(lvl - 1)
	var hp: float = float(base.get("hp", 100)) * (1.0 + float(hp_s.get("mult_per_level", 0.22)) * lv_m1)
	var atk: float = float(base.get("atk", 10)) * (1.0 + float(atk_s.get("mult_per_level", 0.12)) * lv_m1)
	var matk: float = float(base.get("matk", 0)) * (1.0 + float(matk_s.get("mult_per_level", 0.12)) * lv_m1)
	var defense: float = float(base.get("def", 0)) + float(def_s.get("flat_per_level", 0.8)) * lv_m1
	var mdef: float = float(base.get("mdef", 0)) + float(mdef_s.get("flat_per_level", 0.8)) * lv_m1
	var tier_key := tier
	if tier_key == "강화" or tier_key == "enhanced":
		tier_key = "enhanced"
	elif tier_key == "엘리트" or tier_key == "elite":
		tier_key = "elite"
	elif tier_key == "boss":
		# Bosses must use fixed tables.
		return {}
	else:
		tier_key = "normal"
	var tiers: Dictionary = design.get("tiers", {})
	var trow: Dictionary = tiers.get(tier_key, {"hp": 1.0, "atk": 1.0, "def": 1.0})
	hp *= float(trow.get("hp", 1.0))
	atk *= float(trow.get("atk", 1.0))
	matk *= float(trow.get("atk", 1.0))
	defense *= float(trow.get("def", 1.0))
	mdef *= float(trow.get("def", 1.0))
	var common_move := float(base.get("move", 3.0))
	var common_range := float(base.get("range", 1.3))
	var move_px: float = common_move * 40.0
	var range_px: float = common_range * 40.0
	return {
		"type": type_id,
		"tier": tier_key,
		"level": lvl,
		"hp": hp,
		"atk": atk,
		"matk": matk,
		"def": defense,
		"mdef": mdef,
		"aspd": float(base.get("aspd", 1.0)),
		"move": common_move,
		"range": common_range,
		"move_px": move_px,
		"range_px": range_px,
		"attack_range": range_px,
		"move_speed_design": common_move,
		"cc_duration_mult": float(trow.get("cc_duration_mult", 1.0)),
	}


static func build_enemy_def(monster_row: Dictionary, level: int, tier: String = "normal") -> Dictionary:
	var type_id := str(monster_row.get("type", "melee"))
	var stats := compute_from_type(type_id, level, tier)
	if stats.is_empty():
		return {}
	var out := {
		"id": str(monster_row.get("id", type_id)),
		"name": str(monster_row.get("name", type_id)),
		"sprite": str(monster_row.get("sprite", "wolf")),
		"tier": "elite" if str(stats.get("tier")) == "elite" else ("normal" if str(stats.get("tier")) == "normal" else str(stats.get("tier"))),
		"hp": float(stats.get("hp", 100)),
		"atk": float(stats.get("atk", 10)),
		"matk": float(stats.get("matk", 0)),
		"def": float(stats.get("def", 0)),
		"mdef": float(stats.get("mdef", 0)),
		"aspd": float(stats.get("aspd", 1.0)),
		"move": float(stats.get("move_px", 120)),
		"attack_range": float(stats.get("range_px", 52)),
		"aggro_range": 900.0,
		"cc_duration_mult": float(stats.get("cc_duration_mult", 1.0)),
		"behavior": "chase_melee",
		"design_type": type_id,
		"design_level": level,
	}
	if type_id in ["ranged", "magic"]:
		out["behavior"] = "chase_ranged" if type_id == "ranged" else "chase_ranged"
	return out


static func village_monsters(village: int) -> Dictionary:
	var design := _design()
	for row in design.get("villages", []):
		if int(row.get("village", -1)) == village:
			return row
	return {}


static func get_boss_design(boss_id: String) -> Dictionary:
	var design := _design()
	for row in design.get("bosses", []):
		if str(row.get("id", "")) == boss_id:
			return row
	return {}


static func phase_thresholds() -> Array:
	var design := _design()
	return design.get("boss_phase_thresholds", [0.7, 0.4])


static func apply_boss_design_to_def(boss_runtime: Dictionary) -> Dictionary:
	## Overlay design fixed stats / skill IDs onto existing boss runtime def (keeps spawn/sprite).
	var boss_id := str(boss_runtime.get("id", ""))
	var design_row := get_boss_design(boss_id)
	if design_row.is_empty():
		return boss_runtime
	var out := boss_runtime.duplicate(true)
	out["name"] = str(design_row.get("name", out.get("name", boss_id)))
	out["level"] = int(design_row.get("level", out.get("level", 1)))
	out["hp"] = float(design_row.get("hp", out.get("hp", 100)))
	out["atk"] = float(design_row.get("atk", out.get("atk", 10)))
	out["matk"] = float(design_row.get("matk", 0))
	out["def"] = float(design_row.get("def", out.get("def", 0)))
	out["mdef"] = float(design_row.get("mdef", 0))
	out["aspd"] = float(design_row.get("aspd", out.get("aspd", 1.0)))
	out["move"] = float(design_row.get("move", 3.0)) * 40.0
	out["attack_range"] = maxf(40.0, float(design_row.get("range", 1.6)) * 40.0)
	# Rebuild skills keyed by skill_id; keep 3 design skills.
	var skills_out := {}
	var phase1: Array = []
	var phase2: Array = []
	var phase3: Array = []
	var skills: Array = design_row.get("skills", [])
	for i in range(skills.size()):
		var sk: Dictionary = skills[i]
		var sid := str(sk.get("skill_id", "skill_%d" % (i + 1)))
		var entry := {
			"name": str(sk.get("name", sid)),
			"skill_id": sid,
			"cooldown": float(sk.get("cooldown", 10.0)),
			"damage_mult": float(sk.get("damage_mult", 1.0)),
			"kind": str(sk.get("kind", "melee")),
			"telegraph": float(sk.get("telegraph", 0.45)),
			"stat": str(sk.get("stat", "atk")),
		}
		for opt in ["radius", "slow_mult", "slow_duration", "lifesteal", "duration", "self_buff_aspd", "matk_mult", "aspd_debuff", "damage_taken_mult", "shield_frac", "heal", "heal_mult"]:
			if sk.has(opt):
				entry[opt] = sk[opt]
		skills_out[sid] = entry
		if i == 0:
			phase1.append(sid)
			phase2.append(sid)
			phase3.append(sid)
		elif i == 1:
			phase1.append(sid)
			phase2.append(sid)
			phase3.append(sid)
		else:
			phase2.append(sid)
			phase3.append(sid)
	out["skills"] = skills_out
	var design_phases: Array = design_row.get("phases", [])
	if design_phases.size() >= 3:
		out["phases"] = design_phases.duplicate(true)
	else:
		out["phases"] = [
			{"id": "p1", "hp_ratio_min": 0.7, "label": I18n.t("COMBAT_PHASE_1"), "skills": phase1},
			{"id": "p2", "hp_ratio_min": 0.4, "label": I18n.t("COMBAT_PHASE_2"), "skills": phase2},
			{"id": "p3", "hp_ratio_min": 0.0, "label": I18n.t("COMBAT_PHASE_3"), "skills": phase3},
		]
	out["design_village"] = int(design_row.get("village", 0))
	return out
