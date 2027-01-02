extends RefCounted
class_name CombatPowerCalculator

## Character combat power from design v1.2 member stats + equipment bonuses.
## Crit / dodge use design defaults (+ equipment crit%p / lord AGI).

const CombatPowerConfigScript = preload("res://scripts/combat/combat_power_config.gd")
const CharacterRoleResolverScript = preload("res://scripts/combat/character_role_resolver.gd")
const MemberStatCalculatorScript = preload("res://scripts/combat/member_stat_calculator.gd")


static func compute(member: Dictionary, combat_balance: Dictionary = {}, equipment_bonus: Dictionary = {}, config: CombatPowerConfig = null, mates: Array = []) -> Dictionary:
	## mates: the others in the lord's party. A lord fights with their mean stats.
	if member.is_empty():
		return {}
	var cfg: CombatPowerConfig = config if config != null else CombatPowerConfigScript.get_config()
	var bal := combat_balance
	var job := str(member.get("job", "dps"))
	var role := CharacterRoleResolverScript.resolve(member)
	var weights: Dictionary = cfg.weights_for(role)

	var base_stats: Dictionary = MemberStatCalculatorScript.compute_member(member)
	if base_stats.is_empty():
		return {}
	var units: Dictionary = MemberStatCalculatorScript.to_combat_units(base_stats)

	var eq_atk: float = float(equipment_bonus.get("atk", 0))
	var eq_matk: float = float(equipment_bonus.get("matk", 0))
	var eq_def: float = float(equipment_bonus.get("def", 0))
	var eq_mdef: float = float(equipment_bonus.get("mdef", 0))
	var eq_hp: float = float(equipment_bonus.get("hp", 0))
	var eq_mp: float = float(equipment_bonus.get("mp", 0))
	var eq_crit: float = float(equipment_bonus.get("crit", 0)) ## percent points

	var hp_max: float = float(base_stats.get("hp", 100)) + eq_hp
	var mp_max: float = float(base_stats.get("mp", 50)) + eq_mp
	var hp_mp_mult: float = float(equipment_bonus.get("hp_mp_mult", 1.0))
	if hp_mp_mult > 1.0:
		hp_max *= hp_mp_mult
		mp_max *= hp_mp_mult
	var atk: float = float(base_stats.get("atk", 10)) + eq_atk
	var matk: float = float(base_stats.get("matk", 0)) + eq_matk
	var defense: float = float(base_stats.get("def", 0)) + eq_def
	var mdef: float = float(base_stats.get("mdef", 0)) + eq_mdef
	var mp_own := mp_max
	if job == "lord" and not mates.is_empty():
		## Added after gear, in the order CombatCharacter.raise_stats does it.
		var gain: Dictionary = MemberStatCalculatorScript.lord_gain(member, MemberStatCalculatorScript.average_of(mates))
		hp_max += float(gain.hp)
		mp_max = maxf(mp_max, hp_max)
		atk += float(gain.atk)
		matk += float(gain.matk)
		defense += float(gain.def)
		mdef += float(gain.mdef)
	var aspd: float = float(base_stats.get("aspd", 1.0))
	var move_speed: float = float(units.get("move_px", 120))
	var attack_interval: float = float(units.get("attack_interval", 1.0))
	var crit_chance: float = float(base_stats.get("crit", 0.05)) + eq_crit / 100.0
	crit_chance = clampf(crit_chance, 0.0, 0.75)
	var dodge_chance: float = float(base_stats.get("dodge", 0.03))
	dodge_chance = clampf(dodge_chance, 0.0, 0.4)
	var crit_mult: float = float(cfg.defaults.get("crit_mult", 1.5))

	var heal_power: float = matk if job == "healer" else atk
	heal_power *= float(bal.get("heal_atk_mult", 1.35))
	if job != "healer":
		heal_power *= float(cfg.support.get("non_healer_heal_frac", 0.15))

	var hits_per_sec: float = 1.0 / maxf(0.35, attack_interval)
	var avg_hit_mult: float = 1.0 + crit_chance * (crit_mult - 1.0)
	var offense_power: float = atk
	if job == "mage" or job == "healer":
		offense_power = maxf(atk, matk)
	var expected_dps: float = offense_power * hits_per_sec * avg_hit_mult

	var mit: float = float(bal.get("def_mitigation", 0.5))
	var incoming: float = float(cfg.baselines.get("incoming_hit", 40.0))
	var mitigated: float = maxf(float(bal.get("min_damage", 1)), incoming - defense * mit)
	var damage_reduction: float = clampf(1.0 - mitigated / maxf(1.0, incoming), 0.0, float(cfg.defaults.get("max_damage_reduction", 0.75)))
	var taken_frac: float = (1.0 - damage_reduction) * (1.0 - dodge_chance)
	taken_frac = maxf(0.05, taken_frac)
	var ehp: float = hp_max / taken_frac

	var skills: Array = member.get("skills", []) if typeof(member.get("skills", [])) == TYPE_ARRAY else []
	var support_ability: float = 0.0
	if job == "healer" or role == "healer":
		support_ability = heal_power * hits_per_sec
	else:
		support_ability = float(base_stats.get("mp", 0)) * 0.05 \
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
		"mp": int(round(mp_max)),
		"mp_own": mp_own, ## Before the party mean.
		"atk": int(round(atk)),
		"matk": int(round(matk)),
		"def": int(round(defense)),
		"mdef": int(round(mdef)),
		"spd": int(round(move_speed)),
		"aspd": snappedf(aspd, 0.01),
		"attack_interval": snappedf(attack_interval, 0.01),
		"attack_range": float(units.get("range_px", 60)),
		"crit_chance": snappedf(crit_chance, 0.001),
		"dodge_chance": snappedf(dodge_chance, 0.001),
		"heal_power": int(round(heal_power)),
		"role": role,
		"job": job,
		"grade": str(base_stats.get("grade", "C")),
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
