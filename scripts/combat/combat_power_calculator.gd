extends RefCounted
class_name CombatPowerCalculator

## Character combat power from live stats + combat balance + equipment bonuses.
## Reuses CombatCharacter / GameState preview formulas; does not invent combat systems.
## Crit / dodge use config defaults (+ equipment crit%) until combat implements them.

const CombatPowerConfigScript = preload("res://scripts/combat/combat_power_config.gd")
const CharacterRoleResolverScript = preload("res://scripts/combat/character_role_resolver.gd")


static func compute(member: Dictionary, combat_balance: Dictionary = {}, equipment_bonus: Dictionary = {}, config: CombatPowerConfig = null) -> Dictionary:
	if member.is_empty():
		return {}
	var cfg: CombatPowerConfig = config if config != null else CombatPowerConfigScript.get_config()
	var bal := combat_balance
	var level: int = int(member.get("level", 1))
	var stats: Dictionary = member.get("stats", {})
	var vit: float = float(stats.get("vit", 5))
	var stre: float = float(stats.get("str", 5))
	var agi: float = float(stats.get("agi", 5))
	var intel: float = float(stats.get("int", 5))
	var wis: float = float(stats.get("wis", 5))
	var job := str(member.get("job", "dps"))
	var role := CharacterRoleResolverScript.resolve(member)
	var weights: Dictionary = cfg.weights_for(role)

	## --- Same core formulas as CombatCharacter.setup_from_member / GameState.compute_combat_preview ---
	var hp_max: float = float(bal.get("hp_base", 80)) + vit * float(bal.get("hp_vit", 12)) + level * float(bal.get("hp_level", 8))
	if job == "lord":
		hp_max += float(bal.get("hp_lord_bonus", 20))
	var atk_base: float = float(bal.get("atk_base", 5)) + stre * float(bal.get("atk_str", 2)) + level * float(bal.get("atk_level", 1))
	var defense: float = float(bal.get("def_base", 2)) + vit * float(bal.get("def_vit", 1)) + level / float(bal.get("def_level_div", 2))
	var move_speed: float = minf(float(bal.get("move_cap", 220)), float(bal.get("move_base", 115)) + agi * float(bal.get("move_agi", 2.5)))
	var aspd: float = minf(float(bal.get("aspd_cap", 2.0)), float(bal.get("aspd_base", 1.0)) + agi * float(bal.get("aspd_agi", 0.02)))
	var attack_interval: float = _job_interval(job, bal)

	## Equipment bonuses (CP / preview layer). Live combat may still ignore gear.
	var eq_atk: float = float(equipment_bonus.get("atk", 0))
	var eq_matk: float = float(equipment_bonus.get("matk", 0))
	var eq_def: float = float(equipment_bonus.get("def", 0))
	var eq_crit: float = float(equipment_bonus.get("crit", 0)) ## item stores percent points
	var eq_acc: float = float(equipment_bonus.get("acc", 0))
	defense += eq_def
	## Mage / INT jobs: matk contributes to expected DPS without double-counting phys atk.
	var matk: float = intel * 1.5 + float(level) * 0.8 + eq_matk

	## Combat sets heal_power from pre-offset atk, then applies job atk mult in role offsets.
	var heal_power: float = (atk_base + eq_atk) * float(bal.get("heal_atk_mult", 1.35))
	if job != "healer":
		heal_power *= float(cfg.support.get("non_healer_heal_frac", 0.15))

	var job_mult: float = float(cfg.job_atk_mult.get(job, 1.0))
	var atk: float = (atk_base + eq_atk) * job_mult
	if job == "mage":
		## Combat currently scales mage from atk; fold matk as additional magic contribution.
		atk += eq_matk * 0.85

	var crit_chance: float = float(cfg.defaults.get("crit_chance", 0.05)) + eq_crit / 100.0
	crit_chance = clampf(crit_chance, 0.0, 0.75)
	var crit_mult: float = float(cfg.defaults.get("crit_mult", 1.5))
	var dodge_chance: float = float(cfg.defaults.get("dodge_chance", 0.0))
	## Acc lightly reduces effective miss; no dodge system in combat yet — keep default 0.
	dodge_chance = clampf(dodge_chance + maxf(0.0, (agi - 5.0) * 0.002) - eq_acc * 0.0, 0.0, 0.4)

	## Expected DPS: attacks per second × average hit factor (crit only; DR applied on target side).
	var hits_per_sec: float = 1.0 / maxf(0.35, attack_interval)
	var avg_hit_mult: float = 1.0 + crit_chance * (crit_mult - 1.0)
	var offense_power: float = atk
	if job == "mage":
		offense_power = maxf(atk, matk * job_mult)
	var expected_dps: float = offense_power * hits_per_sec * avg_hit_mult

	## Damage reduction from flat DEF mitigation (same mit factor as combat).
	var mit: float = float(bal.get("def_mitigation", 0.5))
	var incoming: float = float(cfg.baselines.get("incoming_hit", 40.0))
	var mitigated: float = maxf(float(bal.get("min_damage", 1)), incoming - defense * mit)
	var damage_reduction: float = clampf(1.0 - mitigated / maxf(1.0, incoming), 0.0, float(cfg.defaults.get("max_damage_reduction", 0.75)))
	## Dodge reduces average taken damage → higher EHP.
	var taken_frac: float = (1.0 - damage_reduction) * (1.0 - dodge_chance)
	taken_frac = maxf(0.05, taken_frac)
	var ehp: float = hp_max / taken_frac

	## Support ability: healers use HPS; others use WIS + skills (+ residual heal).
	var skills: Array = member.get("skills", []) if typeof(member.get("skills", [])) == TYPE_ARRAY else []
	var support_ability: float = 0.0
	if job == "healer" or role == "healer":
		support_ability = heal_power * hits_per_sec
	else:
		support_ability = wis * float(cfg.support.get("wis_factor", 1.4)) \
			+ float(skills.size()) * float(cfg.support.get("skill_factor", 2.5)) \
			+ heal_power * hits_per_sec * 0.35

	var base_dps: float = float(cfg.baselines.get("expected_dps", 28.0))
	var base_ehp: float = float(cfg.baselines.get("ehp", 220.0))
	var base_support: float = float(cfg.baselines.get("support", 22.0))
	var offense_score: float = 100.0 * expected_dps / maxf(0.01, base_dps)
	var survival_score: float = 100.0 * ehp / maxf(0.01, base_ehp)
	var utility_score: float = 100.0 * support_ability / maxf(0.01, base_support)

	var cp_f: float = offense_score * float(weights.offense) \
		+ survival_score * float(weights.survival) \
		+ utility_score * float(weights.utility)
	var cp: int = int(round(cp_f))

	return {
		"cp": cp,
		"offense_score": int(round(offense_score)),
		"survival_score": int(round(survival_score)),
		"utility_score": int(round(utility_score)),
		"offense_score_f": offense_score,
		"survival_score_f": survival_score,
		"utility_score_f": utility_score,
		"expected_dps": expected_dps,
		"ehp": ehp,
		"support_ability": support_ability,
		"damage_reduction": damage_reduction,
		"hp": int(round(hp_max)),
		"atk": int(round(atk)),
		"matk": int(round(matk)),
		"def": int(round(defense)),
		"spd": int(round(move_speed)),
		"aspd": snappedf(aspd, 0.01),
		"attack_interval": snappedf(attack_interval, 0.01),
		"crit_chance": snappedf(crit_chance, 0.001),
		"dodge_chance": snappedf(dodge_chance, 0.001),
		"heal_power": int(round(heal_power)),
		"role": role,
		"job": job,
		"weights": weights,
		"equipment_bonus": equipment_bonus.duplicate(true) if typeof(equipment_bonus) == TYPE_DICTIONARY else {},
	}


static func format_cp(cp: int) -> String:
	## 1250 → "1,250"
	var negative := cp < 0
	var n := absi(cp)
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if negative else "") + out


static func _job_interval(job: String, balance: Dictionary) -> float:
	var table: Dictionary = balance.get("job_attack_interval", {})
	if table.has(job):
		return float(table[job])
	match job:
		"tank":
			return 1.15
		"lord":
			return 0.95
		"dps":
			return 0.65
		"mage":
			return 1.30
		"healer":
			return 1.50
		_:
			return 1.0
