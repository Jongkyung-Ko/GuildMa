extends RefCounted
class_name CombatFormula

## Stats v1.3 §9.1 — single adopted combat formula (defense-reduction form).
## Do NOT also subtract DEF×efficiency; that dual path is explicitly rejected by the design doc.

const CRIT_CHANCE_CAP := 0.60
const DODGE_CHANCE_CAP := 0.35
const DEF_REDUCTION_CAP := 0.65
const BASE_CRIT_MULT := 1.5
const MIN_DAMAGE := 1.0


static func clamp_crit(chance: float) -> float:
	return clampf(chance, 0.0, CRIT_CHANCE_CAP)


static func clamp_dodge(chance: float) -> float:
	return clampf(chance, 0.0, DODGE_CHANCE_CAP)


static func defense_reduction(defense: float, attacker_level: int) -> float:
	var d := maxf(0.0, defense)
	var denom := d + 100.0 + float(maxi(1, attacker_level)) * 8.0
	if denom <= 0.0:
		return 0.0
	return minf(DEF_REDUCTION_CAP, d / denom)


static func mitigated_damage(
	power: float,
	skill_coeff: float,
	defense: float,
	attacker_level: int,
	damage_mod: float = 0.0
) -> float:
	var red := defense_reduction(defense, attacker_level)
	var raw: float = maxf(0.0, power) * maxf(0.0, skill_coeff) * (1.0 - red) * (1.0 + damage_mod)
	return maxf(MIN_DAMAGE, raw)


## Rolls dodge/crit and returns {damage, dodged, crit}.
static func resolve_hit(
	power: float,
	skill_coeff: float,
	defense: float,
	attacker_level: int,
	crit_chance: float,
	crit_mult: float,
	dodge_chance: float,
	damage_mod: float = 0.0,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()
	var dodge := clamp_dodge(dodge_chance)
	if r.randf() < dodge:
		return {"damage": 0.0, "dodged": true, "crit": false}
	var base := mitigated_damage(power, skill_coeff, defense, attacker_level, damage_mod)
	var crit := false
	var dmg := base
	var cc := clamp_crit(crit_chance)
	if r.randf() < cc:
		crit = true
		dmg = base * maxf(1.0, crit_mult)
	return {"damage": dmg, "dodged": false, "crit": crit}


static func exp_to_next_level(current_level: int) -> int:
	## Character Integrated v1.5 §9.1: round(100 × current_level^1.65)
	var lv: int = maxi(1, current_level)
	return int(round(100.0 * pow(float(lv), 1.65)))
