extends RefCounted
class_name CharacterRoleResolver

## Maps character job → CP / party-bonus combat role.
## tank / dps / healer / mage keep their job.
## lord resolves to the primary combat role from live stats (not a 5th bonus role).

const COMBAT_ROLES := ["tank", "dps", "healer", "mage"]


static func resolve(member: Dictionary) -> String:
	var job := str(member.get("job", "dps")).to_lower()
	if job in COMBAT_ROLES:
		return job
	if job == "lord":
		return _resolve_lord_role(member)
	return "dps"


static func role_label(role: String) -> String:
	match role:
		"tank":
			return "탱커"
		"dps":
			return "딜러"
		"healer":
			return "힐러"
		"mage":
			return "마법사"
		_:
			return role


static func _resolve_lord_role(member: Dictionary) -> String:
	var stats: Dictionary = member.get("stats", {})
	var stre := float(stats.get("str", 5))
	var vit := float(stats.get("vit", 5))
	var agi := float(stats.get("agi", 5))
	var intel := float(stats.get("int", 5))
	var wis := float(stats.get("wis", 5))
	## Balanced starter lord leans frontline; scores prefer clear primaries.
	var scores := {
		"tank": vit * 1.35 + stre * 0.35,
		"dps": stre * 1.1 + agi * 1.0,
		"healer": wis * 1.35 + vit * 0.2,
		"mage": intel * 1.35 + wis * 0.25,
	}
	var best := "dps"
	var best_v := -1.0
	for role in COMBAT_ROLES:
		var v := float(scores.get(role, 0.0))
		if v > best_v:
			best_v = v
			best = role
	return best
