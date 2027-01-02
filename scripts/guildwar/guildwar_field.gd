extends Node2D

## Guild war battle: two guilds of up to three parties on a grass plain.
## Owns party orders, the opponent lord's decisions, and the outcome.

const I18n = preload("res://scripts/core/i18n.gd")

signal finished(outcome: String, reason: String)
signal orders_changed

const FighterScript := preload("res://scripts/guildwar/guildwar_fighter.gd")
const LordCommandScript := preload("res://scripts/combat/lord_command.gd")
const LordSkillsScript := preload("res://scripts/core/lord_skills.gd")
const ORDERS := ["front", "support", "rear"]
const PARTY_COLORS := [Color(1.0, 0.82, 0.3), Color(0.4, 0.75, 1.0), Color(0.6, 0.95, 0.5)]

var rect := Rect2(40, 150, 1200, 380)
var fighters: Array = []
var orders := {"atk": [], "def": []}
var policies := {"atk": "rear", "def": "rear"}
var fighting := false
var outcome := ""
var outcome_reason := ""
var speed := 1.0
var elapsed := 0.0
var speech = null
var castle_id := "" ## Castle the opponent guild belongs to. Decides its lord's skills.
var lord_commands: Dictionary = {} ## side → lord_command.gd

var _rules: Dictionary = {}
var _balance: Dictionary = {}
var _ctx = null
var _think := 0.0


func setup(player_parties: Array, enemy_parties: Array, p_rect: Rect2) -> void:
	for step in setup_steps(player_parties, enemy_parties, p_rect):
		step.call()


## The same setup in small pieces, one fighter each, for a screen that must keep moving.
func setup_steps(player_parties: Array, enemy_parties: Array, p_rect: Rect2) -> Array:
	var steps: Array = [func(): _prepare(player_parties.size(), enemy_parties.size(), p_rect)]
	for side in ["atk", "def"]:
		var parties: Array = player_parties if side == "atk" else enemy_parties
		for p in range(parties.size()):
			var row: Array = parties[p].get("members", [])
			for i in range(row.size()):
				steps.append(func(): _spawn_member(side, p, i, row[i]))
	steps.append(_take_posts)
	return steps


func _prepare(mine: int, theirs: int, p_rect: Rect2) -> void:
	_rules = GuildwarSetup.rules().duplicate(true)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat/balance_combat.json"))
	_balance = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	rect = p_rect
	process_physics_priority = 64
	orders.atk = _opening_orders(mine)
	orders.def = _opening_orders(theirs)


func _take_posts() -> void:
	for f in fighters:
		f.position = post_for(f)
		f.reset_physics_interpolation()


## The lord's party opens in the rear when another party can hold the front.
func _opening_orders(count: int) -> Array:
	match count:
		1:
			return ["front"]
		2:
			return ["support", "front"]
	return ["rear", "front", "support"]


func _spawn_member(side: String, p: int, i: int, src: Dictionary) -> void:
	var f = FighterScript.new()
	f.siege_side = side
	f.party = p
	f.set_meta("level", int(src.get("level", 1)))
	f.spot = i
	f.field = self
	add_child(f)
	f.bind_manager(self)
	f.setup_from_member(src, _balance)
	if side == "atk":
		_apply_gear(f, src)
	f.commit_base_stats()
	if f.is_ranged():
		f.attack_range = maxf(f.attack_range, 230.0)
	else:
		f.attack_range = maxf(f.attack_range, 62.0)
	f.dress()
	fighters.append(f)
	_add_ring(f)


func proc_gear_summon(owner, summon_item_id: String, duration: float) -> void:
	## Weapon proc (Demon King blade): one timed summon per wielder. A re-proc while it
	## is alive refreshes its timer instead of adding a second one.
	if owner == null or not is_instance_valid(owner) or bool(owner.get("is_dead")) or not fighting:
		return
	var owner_id := str(owner.get("member_id"))
	var hold := duration if duration > 0.0 else 15.0
	for f in fighters:
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if f.has_meta("gear_summon_owner") and str(f.get_meta("gear_summon_owner")) == owner_id and str(f.get("summon_item_id")) == summon_item_id:
			f.summon_time_left = hold
			return
	var item: Dictionary = GameState.get_item(summon_item_id) if GameState else {}
	if item.is_empty():
		return
	var levels := 0
	var mates: Array = members_of("atk")
	for m in mates:
		levels += int(m.get_meta("level", 1))
	var factor: float = 1.0 + 0.12 * (round(float(levels) / maxf(1.0, mates.size())) - 1.0)
	var data := {
		"id": summon_item_id, "summon_item_id": summon_item_id, "summon_kind": _summon_kind(item),
		"name": "마왕" if summon_item_id == "summon_demon_king" else str(item.get("name", "")),
		"job": str(item.get("summon_job", "dps")), "sub_job": str(item.get("summon_sub_job", "")),
		"sprite_dir": str(item.get("summon_sprite_dir", "")), "sprite": str(item.get("summon_sprite", "")),
		"hp": float(item.get("summon_hp", 80)) * factor, "mp": float(item.get("summon_mp", 0)),
		"atk": float(item.get("summon_atk", 10)) * factor, "matk": float(item.get("summon_matk", 0)) * factor,
		"def": float(item.get("summon_def", 2)) * factor,
		"mdef": float(item.get("summon_mdef", item.get("summon_def", 2))) * factor,
		"move": float(item.get("summon_move", 110)), "attack_range": float(item.get("summon_range", 40)),
		"attack_interval": float(item.get("summon_interval", 1.0)), "summon_sec": hold,
	}
	var f = FighterScript.new()
	f.siege_side = str(owner.get("siege_side")) if str(owner.get("siege_side")) != "" else "atk"
	f.spot = 2
	f.field = self
	add_child(f)
	f.bind_manager(self)
	f.setup_summon(data, _balance)
	f.set_meta("gear_summon_owner", owner_id)
	f.move_speed = maxf(f.move_speed, 140.0)
	f.attack_range = maxf(f.attack_range, 230.0 if f.is_ranged() else 78.0)
	f.dress()
	_add_ring(f)
	fighters.append(f)
	f.position = clamp_point(owner.position + Vector2(-40.0 if f.siege_side == "atk" else 40.0, 20.0))
	f.reset_physics_interpolation()


func _tick_gear_summons(delta: float) -> void:
	for f in fighters:
		if f == null or not is_instance_valid(f) or not bool(f.get("is_summon")) or bool(f.is_dead):
			continue
		if not f.has_meta("gear_summon_owner"):
			continue
		var left := float(f.get("summon_time_left"))
		if left < 0.0:
			continue
		left -= delta
		f.summon_time_left = left
		if left <= 0.0 and f.has_method("_die"):
			f._die()


## An item summon joins the front line at the average level of the members who came.
func _spawn_summon(item: Dictionary) -> void:
	var levels := 0
	var mates: Array = members_of("atk")
	for f in mates:
		levels += int(f.get_meta("level", 1))
	var factor: float = 1.0 + 0.12 * (round(float(levels) / maxf(1.0, mates.size())) - 1.0)
	var data := {
		"id": item.id, "summon_item_id": item.id, "summon_kind": _summon_kind(item),
		"name": str(item.get("name", "")),
		"job": str(item.get("summon_job", "dps")), "sub_job": str(item.get("summon_sub_job", "")),
		"sprite_dir": str(item.get("summon_sprite_dir", "")), "sprite": str(item.get("summon_sprite", "")),
		"hp": float(item.get("summon_hp", 80)) * factor, "mp": float(item.get("summon_mp", 0)),
		"atk": float(item.get("summon_atk", 10)) * factor, "matk": float(item.get("summon_matk", 0)) * factor,
		"def": float(item.get("summon_def", 2)) * factor,
		"mdef": float(item.get("summon_mdef", item.get("summon_def", 2))) * factor,
		"move": float(item.get("summon_move", 110)), "attack_range": float(item.get("summon_range", 40)),
		"attack_interval": float(item.get("summon_interval", 1.0)), "summon_sec": -1.0,
	}
	_add_summon("atk", data, Vector2(front_x("atk") - 60.0, rect.get_center().y))


func _add_summon(side: String, data: Dictionary, at: Vector2):
	var f = FighterScript.new()
	f.siege_side = side
	f.spot = 2
	f.field = self
	add_child(f)
	f.bind_manager(self)
	f.setup_summon(data, _balance)
	f.move_speed = maxf(f.move_speed, 140.0)
	f.attack_range = maxf(f.attack_range, 230.0 if f.is_ranged() else 78.0)
	f.dress()
	_add_ring(f)
	fighters.append(f)
	f.position = clamp_point(at)
	f.reset_physics_interpolation()
	return f


static func _summon_kind(item: Dictionary) -> String:
	var kind := str(item.get("summon_kind", ""))
	return kind if kind != "" else str(item.get("id", ""))


## Uses one bag item for the player's guild. `target` is a chosen member or null for the neediest.
func use_item(item_id: String, target = null) -> Dictionary:
	if not fighting or outcome != "":
		return {"ok": false, "reason": tr("GUILDWAR_ONLY_USABLE_DURING_BATTLE")}
	var gs := get_node("/root/GameState")
	var item: Dictionary = gs.get_item(item_id)
	var usable := false
	for row in GuildwarSetup.usable_items(gs):
		usable = usable or str(row.id) == item_id
	if not usable:
		return {"ok": false, "reason": tr("GUILDWAR_THIS_ITEM_CANT_BE_USED_IN")}
	var title := str(item.get("name", item_id))
	var heal := float(item.get("heal", 0))
	var heal_mp := float(item.get("heal_mp", 0))
	var allies: Array = living("atk")
	if str(item.get("summon_role", "")) != "":
		for f in allies:
			if f.is_summon and f.summon_kind == _summon_kind(item):
				return {"ok": false, "reason": tr("GUILDWAR_ALREADY_SUMMONED")}
		gs.remove_item(item_id, 1)
		_spawn_summon(item)
		var job := str(item.get("summon_job", "dps"))
		if str(item.get("summon_role", "")) == "monster":
			_lord_says("summon_monster")
		else:
			_lord_says("summon_healer" if job == "healer" else "summon_dealer")
		return {"ok": true, "message": tr("GUILDWAR_WAS_CALLED_IN") % I18n.a(title)}
	if heal > 0.0 or heal_mp > 0.0:
		var picked: Array = []
		if bool(item.get("heal_party", false)):
			for f in allies:
				if _can_take(f, heal, heal_mp):
					picked.append(f)
		elif target != null:
			if not is_instance_valid(target) or target.is_dead or not _can_take(target, heal, heal_mp):
				return {"ok": false, "reason": tr("GUILDWAR_ALREADY_FULL")}
			picked = [target]
		else:
			for f in allies:
				if _can_take(f, heal, heal_mp) and (picked.is_empty() or _need(f, heal) < _need(picked[0], heal)):
					picked = [f]
		if picked.is_empty():
			return {"ok": false, "reason": tr("GUILDWAR_NO_MEMBER_NEEDS_HEALING")}
		gs.remove_item(item_id, 1)
		for f in picked:
			if heal > 0.0:
				var before: float = f.hp
				f.drink(heal)
				f._note_hp(before)
			if heal_mp > 0.0:
				var before_mp: float = f.mp
				f.receive_mp(heal_mp)
				f.note_effect("mana", int(round(f.mp - before_mp)))
		if heal > 0.0:
			_lord_says("heal_potion", {"party": party_name(maxi(0, picked[0].party))})
		var who := tr("COMMON_MEMBERS") % picked.size() if picked.size() > 1 else str(picked[0].display_name)
		return {"ok": true, "message": "%s — %s" % I18n.a([title, who])}
	var flat := float(item.get("buff_atk", 0))
	var kind := str(item.get("party_buff", ""))
	var spec := {}
	match kind:
		"invuln":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0, "invuln": true}
		"atk_x2":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0}
		"def_x2":
			spec = {"def_bonus": 1.0, "mdef_bonus": 1.0}
	if spec.is_empty() and flat <= 0.0:
		return {"ok": false, "reason": tr("GUILDWAR_THIS_ITEM_CANT_BE_USED_IN")}
	gs.remove_item(item_id, 1)
	for f in allies:
		if spec.is_empty():
			f._base_atk += flat
			f._recompute_buffs()
			f.note_effect("attack_flat", int(flat))
		else:
			f.apply_item_buff("item_%s" % kind, float(item.get("buff_sec", 10)), spec)
	if kind == "invuln" or kind == "def_x2":
		_lord_says("defense_scroll")
	return {"ok": true, "message": tr("GUILDWAR_ALLIES") % I18n.a([title, allies.size()])}


static func _can_take(f, heal: float, heal_mp: float) -> bool:
	return (heal > 0.0 and f.hp < f.hp_max) or (heal_mp > 0.0 and f.mp_max > 0.0 and f.mp < f.mp_max)


static func _need(f, heal: float) -> float:
	return f.hp_ratio() if heal > 0.0 else f.mp / maxf(1.0, f.mp_max)


func _lord_says(key: String, args: Dictionary = {}) -> void:
	if speech != null:
		speech.say_lord("lord_item", key, args)


func _apply_gear(f, src: Dictionary) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var member: Dictionary = gs.get_member_by_id(str(src.get("id", "")))
	if member.is_empty():
		return
	var bonus: Dictionary = gs.workshop_equipment_bonuses(member)
	f.hp_max += float(bonus.get("hp", 0))
	f.mp_max += float(bonus.get("mp", 0))
	f.atk += float(bonus.get("atk", 0))
	f.matk += float(bonus.get("matk", 0))
	f.defense += float(bonus.get("def", 0))
	f.mdef += float(bonus.get("mdef", 0))
	f.crit_chance += float(bonus.get("crit", 0)) / 100.0
	f.apply_gear_effects(gs.equipment_effects(member))
	f.hp = f.hp_max
	f.mp = f.mp_max


func begin() -> void:
	_start_lord_commands()
	fighting = true
	if speech != null:
		speech.say_common("encounter_start")


# --- Lord skills (lord_command.gd) ---

func _start_lord_commands() -> void:
	for side in ["atk", "def"]:
		var who = lord_of(side)
		if who == null or lord_commands.has(side):
			continue
		var level := int(who.get_meta("level", 1))
		var build: Dictionary = GameState.lord_build() if side == "atk" else LordSkillsScript.opponent_build(castle_id, level)
		var command = LordCommandScript.new()
		command.setup(self, side, build, level, side == "atk")
		add_child(command)
		lord_commands[side] = command
	for command in lord_commands.values():
		command.begin()


func lord_actor(side: String):
	return lord_of(side)


func lord_troop(side: String) -> Array:
	return living(side)


func lord_reach(side: String) -> Array:
	return living(side)


## Foes the lord's skills reach.
func lord_foes(side: String) -> Array:
	return lord_troop("def" if side == "atk" else "atk")


## The average counts the lord's own party.
func lord_mates(side: String) -> Array:
	var who = lord_of(side)
	return members_of(side, who.party).filter(func(f): return f != who).map(func(f): return f.source_member)


func lord_fallen(side: String, radius: float = INF) -> Array:
	var who = lord_of(side)
	var out := members_of(side).filter(func(f): return f.is_dead and f != who and f.position.distance_to(who.position) <= radius)
	out.sort_custom(func(a, b): return int(a.get_meta("fell_at", 0)) < int(b.get_meta("fell_at", 0)))
	return out


func lord_revive(side: String, entry, frac: float):
	var who = lord_of(side) if entry is String else entry
	if who != null:
		who.revive(frac)
	return who


func lord_lost(side: String) -> void:
	if side == "atk":
		_finish("defeat", tr("GUILDWAR_YOUR_LORD_WAS_KNOCKED_OUT"))
	else:
		_finish("victory", tr("GUILDWAR_YOU_TOOK_DOWN_THE_ENEMY_LORD"))


func lord_is_boss(_foe) -> bool:
	return false


func lord_can_strike(_lord, _foe, _from_afar: bool) -> bool:
	return true


func lord_heal_mult() -> float:
	return heal_mult()


## Royal soldiers step out beside the lord, toward the front.
func lord_summon(side: String, data: Dictionary, index: int):
	var who = lord_of(side)
	if who == null:
		return null
	var at: Vector2 = who.position + Vector2((60.0 + 12.0 * float(index % 2)) * who.side_dir(), (float(index % 3) - 1.0) * 52.0)
	return _add_summon(side, data, at)


func lord_dismiss(who) -> void:
	who._die()
	who.visible = false ## Sent home, not fallen.


func lord_step(lord, point: Vector2) -> void:
	lord.position = clamp_point(point)


# --- Manager interface used by CombatCharacter ---

func set_context(f) -> void:
	_ctx = f


func is_combat_active() -> bool:
	return fighting


func get_combat_speed() -> float:
	return speed


func get_def_mitigation() -> float:
	return float(_balance.get("def_mitigation", 0.5))


func get_party_stance() -> String:
	return "aggressive"


func get_allies() -> Array:
	return living(_ctx.siege_side) if _ctx != null and is_instance_valid(_ctx) else []


func get_enemies() -> Array:
	return living(other_side(_ctx.siege_side)) if _ctx != null and is_instance_valid(_ctx) else []


func get_opponents(_team) -> Array:
	return get_enemies()


## Thirty fighters share the field, so the sounds are quieter and further apart than in a hunt.
func skill_target_rules() -> Dictionary:
	return {"z": 90, "sound_gap": 350, "volume": 0.5, "crowded": true} ## Under the HUD and the bubbles.


func get_bark_director():
	return speech


# --- Queries ---

static func other_side(side: String) -> String:
	return "def" if side == "atk" else "atk"


func living(side: String, party: int = -1) -> Array:
	var out: Array = []
	for f in fighters:
		if f.siege_side == side and not f.is_dead and (party < 0 or f.party == party):
			out.append(f)
	return out


## Guild members only, fallen ones included. Summons are not members.
func members_of(side: String, party: int = -1) -> Array:
	var out: Array = []
	for f in fighters:
		if f.siege_side == side and not f.is_summon and (party < 0 or f.party == party):
			out.append(f)
	return out


func lord_of(side: String):
	for f in fighters:
		if f.siege_side == side and f.is_lord():
			return f
	return null


func order_of(side: String, party: int) -> String:
	var row: Array = orders[side]
	return str(row[party]) if party >= 0 and party < row.size() else "front"


func lord_policy(side: String) -> String:
	return str(policies[side])


func damage_mult() -> float:
	return float(_rules.get("damage_mult", 1.0))


func heal_mult() -> float:
	return float(_rules.get("heal_mult", 0.5))


func support_leash() -> float:
	return float(_rules.get("support_leash", 260.0))


## Living members' HP over their full HP. 0 when the party is gone.
func party_hp(side: String, party: int) -> float:
	var now := 0.0
	var full := 0.0
	for f in living(side, party):
		now += f.hp
		full += f.hp_max
	return now / full if full > 0.0 else 0.0


func clamp_point(p: Vector2) -> Vector2:
	return p.clamp(rect.position, rect.end)


## X of the front line for one guild. Falls back to its opening line.
func front_x(side: String) -> float:
	var dir := 1.0 if side == "atk" else -1.0
	var sum := 0.0
	var n := 0
	for f in living(side):
		if order_of(side, f.party) == "front" and not f.is_ranged() and not f.is_lord():
			sum += f.position.x
			n += 1
	if n == 0 or not fighting:
		return rect.get_center().x - dir * 170.0
	return sum / float(n)


## Standing place for the current order.
func post_for(f) -> Vector2:
	var side: String = f.siege_side
	var dir: float = f.side_dir()
	var order := order_of(side, f.party)
	if f.is_lord():
		order = "front" if lord_policy(side) == "attack" else "rear"
	var back := 0.0
	if order == "support":
		back = float(_rules.get("support_gap", 120.0))
	elif order == "rear":
		back = float(_rules.get("rear_gap", 230.0))
	if f.is_ranged() and order != "rear":
		back += 70.0
	elif f.is_ranged():
		## Rear archers and mages stay just close enough to keep shooting.
		back -= 60.0
	if f.is_lord() and order == "rear":
		back += 60.0
	var rows := 5.0
	var y := rect.position.y + rect.size.y * (float(f.spot) + 0.5) / rows
	y += (float(f.party) - 1.0) * 18.0
	return clamp_point(Vector2(front_x(side) - dir * back, y))


func pick_foe(f):
	if f._taunt_target != null and is_instance_valid(f._taunt_target) and not f._taunt_target.is_dead:
		return f._taunt_target
	var best = null
	var best_d := INF
	for foe in living(other_side(f.siege_side)):
		var d: float = f.position.distance_to(foe.position)
		if d < best_d:
			best_d = d
			best = foe
	return best


func most_hurt_friend(f):
	var best = null
	var worst := float(_rules.get("heal_below", 0.85))
	for a in living(f.siege_side):
		var r: float = a.hp_ratio()
		if r < worst:
			worst = r
			best = a
	return best


# --- Orders ---

## "" when done, "retreat" when the order would pull every living party back.
func give_order(side: String, party: int, order: String, force: bool = false) -> String:
	if not ORDERS.has(order) or party < 0 or party >= orders[side].size() or outcome != "":
		return "invalid"
	if order_of(side, party) == order or living(side, party).is_empty():
		return ""
	var was := order_of(side, party)
	if order == "rear" and _others_in_rear(side, party):
		if not force:
			return "retreat"
		orders[side][party] = order
		orders_changed.emit()
		rout(side)
		return ""
	orders[side][party] = order
	orders_changed.emit()
	if side == "atk" and speech != null:
		var line := "to_%s" % order
		if order == "front" and was == "support":
			line = "support_to_front"
		speech.say_lord("lord_order", line, {"party": party_name(party), "other": party_name(_front_party(side, party))})
	elif side == "def" and order == "rear" and speech != null:
		speech.report_enemy_party_back(party)
	return ""


func order_all_front(side: String) -> void:
	for p in range(orders[side].size()):
		orders[side][p] = "front"
	orders_changed.emit()
	if side == "atk" and speech != null:
		speech.say_lord("lord_order", "all_front", {})


func set_lord_policy(side: String, policy: String) -> void:
	if not ["attack", "rear"].has(policy) or policies[side] == policy or outcome != "":
		return
	policies[side] = policy
	orders_changed.emit()
	if side == "atk" and speech != null:
		speech.say_policy("to_front" if policy == "attack" else "to_rear")


func _others_in_rear(side: String, party: int) -> bool:
	for p in range(orders[side].size()):
		if p != party and not living(side, p).is_empty() and order_of(side, p) != "rear":
			return false
	return true


func _front_party(side: String, skip: int) -> int:
	for p in range(orders[side].size()):
		if p != skip and order_of(side, p) == "front":
			return p
	return 1 if skip == 0 else 0


static func party_name(party: int) -> String:
	return I18n.t("COMMON_PARTY_2") % (party + 1)


func rout(side: String) -> void:
	if side == "atk":
		_finish("retreat", tr("GUILDWAR_ALL_OF_YOUR_PARTIES_RETREATED"))
	else:
		_finish("victory", tr("GUILDWAR_THE_ENEMY_GUILD_RETREATED"))


# --- Events ---

func on_hurt(f) -> void:
	if speech != null and f.siege_side == "atk":
		speech.on_member_hurt(f)


func on_fallen(f) -> void:
	if outcome != "":
		return
	if f.is_summon:
		return
	## While the last command can still be given, the war is not lost.
	var command = lord_commands.get(f.siege_side)
	if command != null and command.holds_defeat():
		return
	if f.is_lord():
		lord_lost(f.siege_side)
		return
	if living(f.siege_side).is_empty():
		if f.siege_side == "atk":
			_finish("defeat", tr("GUILDWAR_ALL_OF_YOUR_MEMBERS_ARE_DOWN"))
		else:
			_finish("victory", tr("GUILDWAR_YOU_WIPED_OUT_THE_ENEMY_GUILD"))
		return
	if speech != null:
		speech.on_member_fallen(f)


func fallen_ids(side: String) -> Array:
	var out: Array = []
	for f in fighters:
		if f.siege_side == side and f.is_dead and not f.is_summon:
			out.append(f.member_id)
	return out


func _finish(kind: String, reason: String) -> void:
	if outcome != "":
		return
	outcome = kind
	outcome_reason = reason
	fighting = false
	if speech != null:
		if kind == "victory":
			speech.say_common("victory")
		elif kind == "retreat":
			speech.say_lord("lord_order", "retreat_all", {})
	finished.emit(kind, reason)


func _physics_process(delta: float) -> void:
	if fighting:
		var dt := delta * speed
		elapsed += dt
		_tick_gear_summons(dt)
		_think += dt
		_separate()
		if _think >= float(_rules.get("ai", {}).get("think_sec", 2.0)):
			_think = 0.0
			_enemy_lord_think()


## The opponent rotates parties like the player: tired front out, fresh party in.
func _enemy_lord_think() -> void:
	var ai: Dictionary = _rules.get("ai", {})
	var alive: Array = []
	for p in range(orders.def.size()):
		if not living("def", p).is_empty():
			alive.append(p)
	var best := -1
	var spent := true
	for p in alive:
		if party_hp("def", p) >= float(ai.get("rout_hp", 0.2)):
			spent = false
		if best < 0 or party_hp("def", p) > party_hp("def", best):
			best = p
	if alive.is_empty():
		return
	if spent:
		rout("def")
		return
	## Someone always holds the front, and the fittest party takes it over first.
	var holds := false
	for p in alive:
		holds = holds or order_of("def", p) == "front"
	if not holds:
		give_order("def", best, "front")
	for p in alive:
		var hp := party_hp("def", p)
		match order_of("def", p):
			"front":
				if p != best and hp < float(ai.get("pull_back_hp", 0.45)):
					give_order("def", best, "front")
					give_order("def", p, "rear")
			"rear":
				if p != 0 and hp >= float(ai.get("return_hp", 0.75)):
					give_order("def", p, "support")
			"support":
				if hp < float(ai.get("pull_back_hp", 0.45)):
					give_order("def", p, "rear")


func _separate() -> void:
	var gap := float(_rules.get("body_gap", 40.0))
	var all := living("atk") + living("def")
	for i in range(all.size()):
		for j in range(i + 1, all.size()):
			var a = all[i]
			var b = all[j]
			var d: Vector2 = b.position - a.position
			var dist := d.length()
			if dist >= gap:
				continue
			var push := (d / dist if dist > 0.5 else Vector2(0, 1 if (i + j) % 2 == 0 else -1)) * minf((gap - dist) * 0.5, 2.5)
			a.position = clamp_point(a.position - push)
			b.position = clamp_point(b.position + push)


# --- Party rings under the feet ---

static var _ring_tex: Texture2D = null


## One shared picture for every ring. It moves with the fighter, so nothing is redrawn.
func _add_ring(f) -> void:
	if _ring_tex == null:
		var img := Image.create(96, 42, false, Image.FORMAT_RGBA8)
		for y in range(42):
			for x in range(96):
				var d := Vector2((x - 47.5) / 47.0, (y - 20.5) / 20.0).length()
				var edge := clampf((1.0 - d) * 24.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, edge * (1.0 if d > 0.86 else 0.32)))
		_ring_tex = ImageTexture.create_from_image(img)
	var ring := Sprite2D.new()
	ring.name = "PartyRing"
	ring.texture = _ring_tex
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ring.scale = Vector2(0.48, 0.48)
	ring.position = Vector2(0, 2)
	ring.z_as_relative = false
	ring.z_index = 5 ## Below every fighter.
	if f.is_summon:
		ring.modulate = Color(0.72, 0.55, 1.0)
	elif f.siege_side == "atk":
		ring.modulate = PARTY_COLORS[f.party % 3]
	else:
		ring.modulate = Color(0.95, 0.3, 0.25)
	f.add_child(ring)
	f.died_ring = ring
