extends RefCounted
class_name PartyPowerCalculator

## Party CP = sum(member CP) × (1 + composition bonus), bonus capped at 10%.
## Role presence is unique (duplicate jobs count once). Lord uses resolved combat role.

const CombatPowerConfigScript = preload("res://scripts/combat/combat_power_config.gd")
const CharacterRoleResolverScript = preload("res://scripts/combat/character_role_resolver.gd")
const CombatPowerCalculatorScript = preload("res://scripts/combat/combat_power_calculator.gd")


static func compute(members: Array, combat_balance: Dictionary = {}, config: CombatPowerConfig = null, equipment_bonuses: Array = []) -> Dictionary:
	## members: Array of member Dictionaries (empty slots skipped).
	## equipment_bonuses: optional parallel array of bonus dicts (same size as members).
	var cfg: CombatPowerConfig = config if config != null else CombatPowerConfigScript.get_config()
	var member_cps: Array = []
	var sum_cp := 0
	var roles_present := {}
	for i in members.size():
		var m = members[i]
		if typeof(m) != TYPE_DICTIONARY or m.is_empty():
			continue
		var bonus: Dictionary = {}
		if i < equipment_bonuses.size() and typeof(equipment_bonuses[i]) == TYPE_DICTIONARY:
			bonus = equipment_bonuses[i]
		var detail: Dictionary = CombatPowerCalculatorScript.compute(m, combat_balance, bonus, cfg, members.filter(func(o): return typeof(o) == TYPE_DICTIONARY and not o.is_empty() and str(o.get("job", "")) != "lord"))
		var cp: int = int(detail.get("cp", 0))
		sum_cp += cp
		var role := str(detail.get("role", CharacterRoleResolverScript.resolve(m)))
		roles_present[role] = true
		member_cps.append({
			"id": str(m.get("id", "")),
			"name": str(m.get("name", "")),
			"job": str(m.get("job", "")),
			"role": role,
			"cp": cp,
			"detail": detail,
		})

	var per_role: float = float(cfg.party_bonus.get("per_role", 0.02))
	var balanced: float = float(cfg.party_bonus.get("balanced", 0.02))
	var max_bonus: float = float(cfg.party_bonus.get("max", 0.10))
	var bonus_frac := 0.0
	var bonus_parts: Array = []
	for role in CharacterRoleResolverScript.COMBAT_ROLES:
		if roles_present.has(role):
			bonus_frac += per_role
			bonus_parts.append({"role": role, "bonus": per_role})
	var is_balanced := true
	for role2 in CharacterRoleResolverScript.COMBAT_ROLES:
		if not roles_present.has(role2):
			is_balanced = false
			break
	if is_balanced:
		bonus_frac += balanced
		bonus_parts.append({"role": "balanced", "bonus": balanced})
	bonus_frac = minf(bonus_frac, max_bonus)
	var party_cp: int = int(round(float(sum_cp) * (1.0 + bonus_frac)))
	return {
		"sum_cp": sum_cp,
		"bonus_frac": bonus_frac,
		"bonus_percent": snappedf(bonus_frac * 100.0, 0.1),
		"bonus_parts": bonus_parts,
		"roles_present": roles_present.keys(),
		"balanced": is_balanced,
		"party_cp": party_cp,
		"members": member_cps,
	}


static func format_bonus_percent(bonus_frac: float) -> String:
	var pct := snappedf(bonus_frac * 100.0, 0.1)
	if is_equal_approx(pct, roundf(pct)):
		return "+%d%%" % int(round(pct))
	return "+%.1f%%" % pct
