extends RefCounted
class_name CombatPowerConfig

## Loads CP baselines / role weights from data/combat/combat_power.json.

const CONFIG_PATH := "res://data/combat/combat_power.json"

var baselines: Dictionary = {
	"expected_dps": 28.0,
	"ehp": 220.0,
	"support": 22.0,
	"incoming_hit": 40.0,
}
var role_weights: Dictionary = {
	"tank": {"offense": 0.25, "survival": 0.65, "utility": 0.10},
	"dps": {"offense": 0.65, "survival": 0.25, "utility": 0.10},
	"healer": {"offense": 0.25, "survival": 0.30, "utility": 0.45},
	"mage": {"offense": 0.60, "survival": 0.25, "utility": 0.15},
}
var party_bonus: Dictionary = {
	"per_role": 0.02,
	"balanced": 0.02,
	"max": 0.10,
}
var defaults: Dictionary = {
	"crit_chance": 0.05,
	"crit_mult": 1.5,
	"dodge_chance": 0.0,
	"max_damage_reduction": 0.75,
}
var job_atk_mult: Dictionary = {
	"tank": 1.0,
	"lord": 1.0,
	"dps": 1.08,
	"healer": 0.55,
	"mage": 1.12,
}
var support: Dictionary = {
	"wis_factor": 1.4,
	"skill_factor": 2.5,
	"non_healer_heal_frac": 0.15,
}

static var _cached: CombatPowerConfig = null


static func get_config() -> CombatPowerConfig:
	if _cached != null:
		return _cached
	_cached = CombatPowerConfig.new()
	_cached.load_from_file(CONFIG_PATH)
	return _cached


static func reload() -> CombatPowerConfig:
	_cached = null
	return get_config()


func load_from_file(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("CombatPowerConfig: missing %s — using defaults" % path)
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("CombatPowerConfig: invalid JSON %s" % path)
		return
	_merge_dict(baselines, data.get("baselines", {}))
	_merge_dict(defaults, data.get("defaults", {}))
	_merge_dict(party_bonus, data.get("party_bonus", {}))
	_merge_dict(job_atk_mult, data.get("job_atk_mult", {}))
	_merge_dict(support, data.get("support", {}))
	var rw = data.get("role_weights", {})
	if typeof(rw) == TYPE_DICTIONARY:
		for role in rw.keys():
			var entry = rw[role]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			if not role_weights.has(role):
				role_weights[role] = {}
			_merge_dict(role_weights[role], entry)


func weights_for(role: String) -> Dictionary:
	var key := role if role_weights.has(role) else "dps"
	var w: Dictionary = role_weights.get(key, role_weights["dps"])
	return {
		"offense": float(w.get("offense", 0.65)),
		"survival": float(w.get("survival", 0.25)),
		"utility": float(w.get("utility", 0.10)),
	}


func _merge_dict(dst: Dictionary, src) -> void:
	if typeof(src) != TYPE_DICTIONARY:
		return
	for k in src.keys():
		dst[k] = src[k]
