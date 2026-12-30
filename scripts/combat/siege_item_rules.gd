extends RefCounted

## Shared item restrictions for the siege battlefield and siege boss battles.

const BLOCKED_MESSAGE := "SIEGE_BOMBS_CANT_BE_USED_IN_A"


static func is_blocked(item: Dictionary) -> bool:
	if str(item.get("category", "")) == "siege":
		return false
	return float(item.get("bomb_damage", 0)) > 0.0


static func usable_on_siege_field(item: Dictionary) -> bool:
	if item.is_empty() or is_blocked(item):
		return false
	if str(item.get("category", "")) == "siege":
		return float(item.get("atk", 0)) > 0.0 or float(item.get("ally_damage_taken_mult", 1.0)) < 0.999
	return float(item.get("heal", 0)) > 0.0 \
		or float(item.get("heal_mp", 0)) > 0.0 \
		or float(item.get("buff_atk", 0)) > 0.0 \
		or str(item.get("party_buff", "")) != "" \
		or str(item.get("summon_role", "")) != ""
