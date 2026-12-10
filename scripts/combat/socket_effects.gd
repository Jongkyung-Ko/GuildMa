extends RefCounted
class_name SocketEffects
## Apply equipped special-stone (socket gem) triggers on hit / on struck.

const DOT_TICK := 0.5


static func member_socket_effects(member_id: String, equip_slot: String) -> Array:
	## equip_slot: "weapon" | "armor"
	if member_id == "" or GameState == null:
		return []
	var m: Dictionary = GameState.get_member_by_id(member_id)
	if m.is_empty():
		return []
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	var entry: Dictionary = GameState._normalize_equip_entry(eq.get(equip_slot, ""))
	var sockets: Array = entry.get("sockets", []) if typeof(entry.get("sockets", [])) == TYPE_ARRAY else []
	var out: Array = []
	for gid in sockets:
		var gem_id := str(gid)
		if gem_id == "":
			continue
		var gem: Dictionary = GameState.get_socket_gem(gem_id)
		if gem.is_empty():
			continue
		var key := "weapon_effect" if equip_slot == "weapon" else "armor_effect"
		var fx = gem.get(key, {})
		if typeof(fx) == TYPE_DICTIONARY and not (fx as Dictionary).is_empty():
			var packed: Dictionary = (fx as Dictionary).duplicate(true)
			packed["gem_id"] = gem_id
			out.append(packed)
	return out


static func apply_on_hit(attacker: CombatCharacter, target: CombatCharacter, damage: float) -> void:
	if attacker == null or target == null or not is_instance_valid(attacker) or not is_instance_valid(target):
		return
	if attacker.team != CombatCharacter.Team.ALLY:
		return
	var effects := member_socket_effects(str(attacker.member_id), "weapon")
	for fx in effects:
		_apply_effect(attacker, target, float(damage), fx, true)


static func apply_on_struck(defender: CombatCharacter, attacker: CombatCharacter, damage: float) -> Dictionary:
	## Returns {damage_mult} modifiers for the incoming hit (e.g. barrier_proc).
	var result := {"damage_mult": 1.0}
	if defender == null or not is_instance_valid(defender):
		return result
	if defender.team != CombatCharacter.Team.ALLY:
		return result
	var effects := member_socket_effects(str(defender.member_id), "armor")
	for fx in effects:
		var t := str(fx.get("type", ""))
		if t == "barrier_proc":
			var chance := float(fx.get("chance", 0.0))
			if randf() < chance:
				result["damage_mult"] = minf(float(result["damage_mult"]), 1.0 - float(fx.get("value", 0.0)))
		else:
			_apply_effect(defender, attacker, float(damage), fx, false)
	return result


static func _apply_effect(self_char: CombatCharacter, other: CombatCharacter, damage: float, fx: Dictionary, is_on_hit: bool) -> void:
	var chance := float(fx.get("chance", 1.0))
	if chance < 1.0 and randf() >= chance:
		return
	var t := str(fx.get("type", ""))
	match t:
		"lifesteal":
			var heal_amt := damage * float(fx.get("value", 0.0))
			if heal_amt > 0.0:
				self_char.receive_heal(heal_amt, self_char)
		"mp_restore":
			var gain := maxf(float(fx.get("flat", 0.0)), damage * float(fx.get("value", 0.0)))
			_gain_mp(self_char, gain)
		"mp_gain":
			if not _socket_cd_ready(self_char, "mp_gain", float(fx.get("cooldown", 1.0))):
				return
			_gain_mp(self_char, float(fx.get("value", 2.0)))
		"aspd_slow":
			if other == null or not is_instance_valid(other):
				return
			var slow_frac := float(fx.get("value", 0.1))
			var dur := float(fx.get("duration", 2.0))
			if other.team == CombatCharacter.Team.ENEMY and str(other.enemy_tier).begins_with("boss"):
				slow_frac *= 0.5
			if other.has_method("apply_aspd_slow"):
				other.apply_aspd_slow(1.0 - slow_frac, dur)
		"thorns":
			if other == null or not is_instance_valid(other) or other.is_dead:
				return
			var reflect := damage * float(fx.get("value", 0.0))
			if reflect > 0.0:
				other.take_damage(reflect, self_char, {"heavy": false, "socket_reflect": true})
		"burn", "burn_reflect", "poison":
			var victim: CombatCharacter = other if (t != "burn" or is_on_hit) else other
			if t == "burn_reflect":
				victim = other
			elif t == "burn" or t == "poison":
				victim = other if is_on_hit else other
			if victim == null or not is_instance_valid(victim):
				return
			var pct := float(fx.get("value", 0.05))
			var dur2 := float(fx.get("duration", 3.0))
			var tick_dmg := damage * pct
			if victim.has_method("apply_socket_dot"):
				victim.apply_socket_dot(tick_dmg, dur2, t)
		"bonus_damage":
			# Handled as post-hit bonus chunk.
			if other == null or not is_instance_valid(other) or other.is_dead:
				return
			var bonus := damage * float(fx.get("value", 0.0))
			if bonus > 0.05:
				other.take_damage(bonus, self_char, {"heavy": false, "socket_bonus": true})
		"echo":
			if other == null or not is_instance_valid(other) or other.is_dead:
				return
			other.take_damage(damage * float(fx.get("value", 1.0)), self_char, {"heavy": false, "socket_echo": true})
		"regen":
			if not _socket_cd_ready(self_char, "regen", float(fx.get("cooldown", 6.0))):
				return
			if self_char.has_method("apply_socket_regen"):
				self_char.apply_socket_regen(float(fx.get("value", 0.01)), float(fx.get("duration", 4.0)))
		"revenge":
			if other == null or not is_instance_valid(other):
				return
			var thr := float(fx.get("hp_threshold", 0.4))
			if self_char.hp_max <= 0.0 or (self_char.hp / self_char.hp_max) > thr:
				return
			if not _socket_cd_ready(self_char, "revenge", float(fx.get("cooldown", 12.0))):
				return
			if other.has_method("apply_atk_debuff"):
				other.apply_atk_debuff(float(fx.get("value", 0.1)), float(fx.get("duration", 3.0)))
		_:
			pass


static func _gain_mp(who: CombatCharacter, amount: float) -> void:
	if who == null or amount <= 0.0:
		return
	who.mp = minf(who.mp_max, who.mp + amount)


static func _socket_cd_ready(who: CombatCharacter, key: String, cd: float) -> bool:
	if who == null or not who.has_method("socket_cooldown_ready"):
		return true
	return who.socket_cooldown_ready(key, cd)
