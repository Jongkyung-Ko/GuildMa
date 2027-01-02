extends Node

## One lord's skills in a running battle: auras, the skills the player fires, revival and the opponent AI.
## Used by hunts, dungeons, missions, guild wars and sieges. Rules: GuildMaster_Lord_Skill_Design.md.
##
## The battle ("host") answers: is_combat_active, get_combat_speed, lord_actor(side), lord_troop(side) for
## everyone alive on that side, lord_reach(side) and lord_foes(side) for the allies and foes the lord's skills
## reach (a siege: those at its gate), lord_mates(side)
## for the member data behind the average, lord_fallen(side), lord_revive(side, entry, frac),
## lord_lost(side), lord_is_boss(foe), lord_can_strike(lord, foe, from_afar)
## lord_step(lord, point), lord_heal_mult, lord_summon(side, data, index) for a royal soldier and
## lord_dismiss(who) when its time is up.

const LordSkills = preload("res://scripts/core/lord_skills.gd")
const Calc = preload("res://scripts/combat/member_stat_calculator.gd")
const LordFx = preload("res://scripts/combat/lord_fx.gd")
const SkillCatalog = preload("res://scripts/combat/skill_catalog.gd")
const RoyalRing = preload("res://scripts/combat/royal_ring.gd")

const COMMAND := "SK_LRD_001"
const GUARD := "SK_LRD_002"
const CHARGE := "SK_LRD_003"
const VETERAN := "SK_LRD_006"
const BOLT := "SK_LRD_011"
const SHOUT := "SK_LRD_012"
const SONG := "SK_LRD_013"
const RETURN := "SK_LRD_014"
const LAST := "SK_LRD_015"
const SPRING := "SK_LRD_016"
const BREATH := "SK_LRD_017"
const REST := "SK_LRD_018"
const CALL := "SK_LRD_019"
const DRILL := "SK_LRD_020"
const RESERVE := "SK_LRD_021"
const LEGION := "SK_LRD_022"
## Order of the buttons and of the number keys.
const BAR := [COMMAND, GUARD, CHARGE, BOLT, SHOUT, SONG, RETURN, LAST, CALL, LEGION]
## Cast pictures exist for the three core skills; the others borrow one.
const CAST_LOOK := {
	COMMAND: COMMAND, GUARD: GUARD, CHARGE: CHARGE, BOLT: COMMAND, SHOUT: COMMAND, SONG: GUARD, RETURN: GUARD, LAST: COMMAND,
	CALL: COMMAND, LEGION: COMMAND,
}

signal used(skill_id: String)

var host = null
var side := "atk"
var build: Dictionary = {}
var level := 1
var is_player := true
var revival_spent := false
var legion_spent := false
var command_left := 0.0 ## Seconds of "커맨드 중".
var last_left := 0.0 ## Seconds the last command may still be given.

var _cds: Dictionary = {}
var _regen: Array = [] ## [{who, left, acc}]
var _royals: Array = [] ## Soldiers on the field: [{who, left, from}]
var _flow_t := 0.0
var _aura: Dictionary = {}
var _weaken: Dictionary = {}
var _average: Dictionary = {}
var _fell := false
var _gave_up := false
var _started := false
var _scan := 0.0
var _think := 0.0
var _gap := 0.0


func setup(p_host, p_side: String, p_build: Dictionary, p_level: int, p_player: bool) -> void:
	host = p_host
	side = p_side
	build = p_build
	level = p_level
	is_player = p_player
	name = "LordCommand_%s" % side
	_aura = LordSkills.auras(build)
	if float(_aura.weaken) > 0.0:
		_weaken = {"weaken": _aura.weaken}
	_aura.erase("weaken")


## Call once everyone who fights from the start stands on the field.
func begin() -> void:
	_started = true
	_average = Calc.average_of(host.lord_mates(side))
	new_battle()
	_watch_troop()


## The next hunt room, dungeon floor or mission section is a battle of its own.
func new_battle() -> void:
	revival_spent = false
	legion_spent = false
	_dismiss("")
	command_left = 0.0
	last_left = 0.0
	_fell = false
	_gave_up = false
	_cds.clear()
	_regen.clear()


# --- Stats ---

func _raise(who) -> void:
	if who.has_meta("lord_raised") or bool(who.is_summon):
		return
	who.set_meta("lord_raised", true)
	var add := {}
	if who.job == "lord":
		add = Calc.lord_gain(who.source_member, _average)
	else:
		var src: Dictionary = who.source_member
		var gap := level - int(src.get("level", level))
		var help := LordSkills.effect(build, VETERAN) / 100.0
		if gap <= 0 or help <= 0.0:
			return
		## Stats grow in a straight line, so a part of the gap is a part of the growth.
		var up := src.duplicate()
		up["level"] = level
		var now: Dictionary = Calc.compute_member(src)
		var then: Dictionary = Calc.compute_member(up)
		for key in ["hp", "mp", "atk", "matk", "def", "mdef"]:
			add[key] = (float(then.get(key, 0.0)) - float(now.get(key, 0.0))) * help
	if not add.is_empty():
		who.raise_stats(add)


## Newcomers get the help and the aura too. A fallen lord's aura stops.
func _watch_troop() -> void:
	var on := lord_up()
	var near: Array = host.lord_reach(side)
	for who in host.lord_troop(side):
		var covered: bool = near.has(who)
		if covered or str(who.job) == "lord":
			_raise(who)
		_share_aura(who, _aura if on and covered else {}, ["atk", "def", "guard"])
	if not _weaken.is_empty():
		var foes: Array = host.lord_foes(side)
		for foe in host.lord_troop("def" if side == "atk" else "atk"):
			_share_aura(foe, _weaken if on and foes.has(foe) else {}, ["weaken"])


## Both lords may touch the same fighter, each with its own keys.
func _share_aura(who, values: Dictionary, keys: Array) -> void:
	var next: Dictionary = who.lord_aura.duplicate()
	for key in keys:
		if values.has(key):
			next[key] = values[key]
		else:
			next.erase(key)
	who.set_lord_aura(next)


# --- State ---

func lord():
	var who = host.lord_actor(side)
	return who if who != null and is_instance_valid(who) else null


func lord_up() -> bool:
	var who = lord()
	return who != null and not bool(who.is_dead)


func in_command() -> bool:
	return command_left > 0.0


func cooldown_of(id: String) -> float:
	return LordSkills.cooldown(build, id)


func cooldown_left(id: String) -> float:
	return float(_cds.get(id, 0.0))


func mp_cost(id: String) -> float:
	var who = lord()
	if who == null:
		return 0.0
	return who._gear_mp_cost(who.mp_max * float(LordSkills.skill(id).get("mp_pct", 0)) / 100.0)


## "" when the skill can be fired now. Otherwise a text key that tells why not.
func blocked(id: String) -> String:
	if not LordSkills.knows(build, id):
		return "LORD_BAR_NOT_LEARNED"
	if not _started or not host.is_combat_active():
		return "LORD_BAR_NO_BATTLE"
	if id == RETURN or id == LAST:
		if revival_spent:
			return "LORD_BAR_REVIVAL_SPENT"
	if id == LEGION and legion_spent:
		return "LORD_BAR_LEGION_SPENT"
	if id == LAST:
		_watch_lord()
		return "" if last_left > 0.0 else "LORD_BAR_LORD_STANDS"
	if not lord_up():
		return "LORD_BAR_LORD_DOWN"
	if lord()._stun_t > 0.0:
		return "LORD_BAR_STUNNED"
	if cooldown_left(id) > 0.0:
		return "LORD_BAR_COOLDOWN"
	if lord().mp + 0.001 < mp_cost(id):
		return "LORD_BAR_NO_MP"
	if id == RETURN and host.lord_fallen(side).is_empty():
		return "LORD_BAR_NOBODY_DOWN"
	if (id == CHARGE or id == BOLT) and strikable().is_empty():
		return "LORD_BAR_NO_TARGET"
	return ""


## Foes a share of max HP works on.
func strikable() -> Array:
	var out: Array = []
	var who = lord()
	for foe in host.lord_foes(side):
		if host.lord_is_boss(foe):
			continue
		if who != null and not host.lord_can_strike(who, foe, true):
			continue
		out.append(foe)
	return out


func bolt_radius() -> float:
	return LordSkills.battle_rule("bolt_radius_max" if _full(BOLT) else "bolt_radius")


func _full(id: String) -> bool:
	return LordSkills.rank(build, id) >= int(LordSkills.skill(id).max)


func _half(id: String, at: int) -> bool:
	return LordSkills.rank(build, id) >= at


# --- Firing ---

## `at` is a battlefield point for the charge and the lightning, or null to aim by itself.
## Returns "" or the text key of the reason.
func fire(id: String, at = null) -> String:
	var why := blocked(id)
	if why != "":
		return why
	var who = lord()
	match id:
		COMMAND:
			_give_command(id, {"atk_bonus": LordSkills.effect(build, id) / 100.0}, "attack_up")
		GUARD:
			_give_command(id, {"def_bonus": LordSkills.effect(build, id) / 100.0, "dr": LordSkills.effect(build, id, 1) / 100.0}, "defense_up")
		CHARGE:
			var foe = _charge_target(at)
			if foe == null:
				return "LORD_BAR_TOO_FAR"
			_charge(foe)
		BOLT:
			var spot = at if at != null else _bolt_spot()
			if _foes_near(spot).is_empty():
				return "LORD_BAR_NO_FOE_THERE"
			_bolt(spot)
		SHOUT:
			_shout()
		SONG:
			_song()
		RETURN:
			_return()
		LAST:
			_last()
		CALL:
			_call()
		LEGION:
			_legion()
	if id != LAST:
		who.mp = maxf(0.0, who.mp - mp_cost(id))
		if id != CHARGE: ## The charge sets its own: a kill can halve it.
			_cds[id] = cooldown_of(id)
		_show_cast(who, id)
	_tell(id)
	used.emit(id)
	return ""


func _show_cast(who, id: String) -> void:
	if who.is_dead:
		return
	if who._uses_hunt_feel():
		who._land_skill_hits(who.ALL_SKILL_HITS)
	if not who._begin_skill_cast(CAST_LOOK[id]):
		who._begin_skill_swing()


func _tell(id: String) -> void:
	var who = lord()
	if who == null:
		return
	if host.has_method("log_combat"):
		host.log_combat(tr("COMMON_USES") % [tr(who.display_name), tr(str(LordSkills.skill(id).name))])
	if side != "atk":
		return
	if host.has_method("get_bark_director") and id in [COMMAND, GUARD, CHARGE]:
		var director = host.get_bark_director()
		if director != null and director.has_method("notify_skill_used"):
			director.notify_skill_used(who, id)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_skill_cast"):
		audio.play_skill_cast(who.member_id, "lord", CAST_LOOK[id])


func _give_command(id: String, spec: Dictionary, mark: String) -> void:
	var sec := LordSkills.battle_rule("command_sec")
	var buff := spec.merged({"duration": sec})
	if id == COMMAND:
		buff["matk_bonus"] = spec.atk_bonus
		buff["move_bonus"] = 0.1 if _half(id, 10) else 0.0
		buff["aspd_bonus"] = 0.1 if _full(id) else 0.0
	else:
		buff["mdef_bonus"] = spec.def_bonus
		buff["slow_immune"] = _half(id, 10)
	command_left = maxf(command_left, sec)
	for ally in host.lord_reach(side):
		ally._upsert_buff(id, buff)
		if id == GUARD and _full(id):
			var shield: float = ally.hp_max * LordSkills.battle_rule("guard_shield")
			ally._barrier = maxf(ally._barrier, shield)
			ally._barrier_t = maxf(ally._barrier_t, sec)
			ally.note_effect("shield", int(round(shield)), sec)
		ally.show_skill_target(mark)


func _charge_target(at):
	var who = lord()
	var reach := LordSkills.battle_rule("charge_reach")
	var hit := LordSkills.effect(build, CHARGE) / 100.0
	var best = null
	var best_score := -INF
	for foe in strikable():
		if not host.lord_can_strike(who, foe, false):
			continue
		if who.position.distance_to(foe.position) > reach:
			continue
		var score := 0.0
		if at != null:
			var off: float = foe.position.distance_to(at)
			if off > 90.0:
				continue
			score = -off
		else:
			## A kill first, then the foe with the most HP to lose.
			score = foe.hp_max + (1000000.0 if foe.hp <= foe.hp_max * hit else 0.0)
		if score > best_score:
			best_score = score
			best = foe
	return best


func _charge(foe) -> void:
	var who = lord()
	var away: Vector2 = foe.position - who.position
	var stop: float = maxf(36.0, who.attack_range * 0.6)
	if away.length() > stop:
		host.lord_step(who, foe.position - away.normalized() * stop)
	who._face_toward(foe)
	foe.take_percent_damage(LordSkills.effect(build, CHARGE) / 100.0, who, false)
	_cds[CHARGE] = cooldown_of(CHARGE)
	if foe.is_dead:
		if _full(CHARGE):
			_cds[CHARGE] *= 0.5
		return
	foe.show_skill_target("strike")
	if _half(CHARGE, 10):
		foe.apply_move_slow(LordSkills.battle_rule("slow_mult"), LordSkills.battle_rule("charge_slow_sec"))


func _foes_near(spot: Vector2) -> Array:
	var r := bolt_radius()
	return strikable().filter(func(f): return f.position.distance_to(spot) <= r)


## The foe with the most others around it.
func _bolt_spot() -> Vector2:
	var best := Vector2.INF
	var most := 0
	for foe in strikable():
		var n := _foes_near(foe.position).size()
		if n > most:
			most = n
			best = foe.position
	return best


func _bolt(spot: Vector2) -> void:
	var who = lord()
	var frac := LordSkills.effect(build, BOLT, 1 if in_command() else 0) / 100.0
	var struck := _foes_near(spot)
	LordFx.strike(who.get_parent(), spot, bolt_radius(), struck.map(func(f): return f.position), who._fx_z(90))
	for foe in struck:
		foe.take_percent_damage(frac, who, true)
		if foe.is_dead:
			continue
		foe.show_skill_target("strike")
		foe.apply_move_slow(LordSkills.battle_rule("slow_mult"), LordSkills.battle_rule("bolt_slow_sec"))
		if _half(BOLT, 10):
			foe.apply_stun(LordSkills.battle_rule("shock_sec"))


func _shout() -> void:
	var gain := LordSkills.effect(build, SHOUT) / 100.0
	var sec := LordSkills.battle_rule("shout_sec")
	for ally in host.lord_reach(side):
		ally._upsert_buff(SHOUT, {"duration": sec, "atk_bonus": gain, "matk_bonus": gain})
		ally._upsert_buff("lord_invuln", {"duration": LordSkills.effect(build, SHOUT, 1), "invuln": true})
		if _half(SHOUT, 8):
			ally.clear_move_slow()
		ally.show_skill_target("attack_up")
	if _full(SHOUT):
		command_left = maxf(command_left, sec)


func _song() -> void:
	var share := LordSkills.effect(build, SONG) / 100.0
	for ally in host.lord_reach(side):
		var before: float = ally.hp
		ally.receive_heal(ally.hp_max * share, lord())
		ally._note_hp(before)
		ally.show_skill_target("heal")
		if _half(SONG, 8):
			ally.clear_move_slow()
			ally._stun_t = 0.0
			ally._aspd_slow_t = minf(ally._aspd_slow_t, 0.01)
			ally._atk_debuff_t = minf(ally._atk_debuff_t, 0.01)
			ally._socket_dot_t = 0.0
		if _full(SONG):
			_regen.append({"who": ally, "left": LordSkills.battle_rule("song_regen_sec"), "acc": 0.0})


func _return() -> void:
	revival_spent = true
	var left := int(LordSkills.effect(build, RETURN, 1))
	for entry in host.lord_fallen(side):
		if left <= 0:
			break
		var back = host.lord_revive(side, entry, LordSkills.effect(build, RETURN) / 100.0)
		if back == null:
			continue
		left -= 1
		_welcome(back, _full(RETURN))


func _last() -> void:
	revival_spent = true
	last_left = 0.0
	_fell = false
	var frac := LordSkills.effect(build, LAST) / 100.0
	var near: Array = host.lord_fallen(side, LordSkills.battle_rule("last_radius"))
	var back = host.lord_revive(side, "lord", frac)
	if back != null:
		_welcome(back, _full(LAST))
	for entry in near:
		var mate = host.lord_revive(side, entry, frac)
		if mate != null:
			_welcome(mate, false)


# --- Royal soldiers ---

func _call() -> void:
	_dismiss(CALL)
	var share := LordSkills.effect(build, CALL) / 100.0
	var sec := LordSkills.battle_rule("call_sec") + LordSkills.effect(build, DRILL)
	var pick := str(build.get("troop", ""))
	_summon(pick, share, sec, CALL)
	if LordSkills.rank(build, RESERVE) > 0:
		_summon(pick, share * LordSkills.effect(build, RESERVE) / 100.0, sec, CALL)


func _legion() -> void:
	legion_spent = true
	var share := LordSkills.effect(build, LEGION) / 100.0
	for row in LordSkills.choice_of(CALL).rows:
		_summon(str(row.id), share, LordSkills.battle_rule("legion_sec"), LEGION)


## A soldier is a share of the lord before buffs. The auras reach it like everyone else.
func _summon(pick: String, share: float, sec: float, from: String) -> void:
	var row := LordSkills.choice_row(CALL, pick)
	var who = lord()
	if row.is_empty() or who == null:
		return
	var id := "royal_%s" % pick
	var data := {
		"id": id, "summon_item_id": id, "summon_kind": id, "name": str(row.name),
		"job": str(row.job), "sub_job": "", "sprite_dir": str(row.sprite_dir),
		"hp": maxf(1.0, who.hp_max * share * float(row.hp)), "mp": who.mp_max,
		"atk": who._base_atk * share * float(row.atk), "matk": who._base_matk * share * float(row.matk),
		"def": who._base_def * share * float(row.def), "mdef": who._base_mdef * share * float(row.def),
		"move": float(row.move), "attack_range": float(row.range), "summon_sec": -1.0, ## This node keeps the time.
	}
	var mate = host.lord_summon(side, data, _royals.size())
	if mate == null:
		return
	mate._skill_ids = row.skills.duplicate()
	_mark_royal(mate)
	_royals.append({"who": mate, "left": sec, "from": from})
	mate.show_skill_target("defense_up")


## Soldiers borrow member art, so a ring tells them apart. Only a siege also shows names.
func _mark_royal(mate) -> void:
	var ring := RoyalRing.new()
	if side != "atk":
		ring.color = Color(1.0, 0.38, 0.32)
	mate.add_child(ring)
	mate.died.connect(func(_who): ring.hide())
	if mate.get("died_ring") != null: ## The party ring of a guild war.
		mate.died_ring.visible = false
	elif side == "atk" and "siege_side" in mate and mate._name_label != null:
		mate._name_label.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)


## Sends the soldiers of one skill home, or all of them with "".
func _dismiss(from: String) -> void:
	var kept: Array = []
	for row in _royals:
		if from != "" and str(row.from) != from:
			kept.append(row)
		elif is_instance_valid(row.who) and not row.who.is_dead:
			host.lord_dismiss(row.who)
	_royals = kept


func _tick_royals(dt: float) -> void:
	var kept: Array = []
	for row in _royals:
		if not is_instance_valid(row.who) or row.who.is_dead:
			continue
		row.left -= dt
		if row.left > 0.0:
			kept.append(row)
		else:
			host.lord_dismiss(row.who)
	_royals = kept


# --- Recovery auras ---

## Once a second, for the members the lord's auras reach.
func _tick_flow(dt: float) -> void:
	_flow_t += dt
	if _flow_t < 1.0:
		return
	_flow_t -= 1.0
	var hp_share: float = LordSkills.effect(build, BREATH) / 100.0 * host.lord_heal_mult()
	var mp_share := LordSkills.effect(build, SPRING) / 100.0
	if (hp_share <= 0.0 and mp_share <= 0.0) or not lord_up():
		return
	for ally in host.lord_reach(side):
		if ally.is_summon:
			continue
		if hp_share > 0.0:
			ally.recover_quietly(ally.hp_max * hp_share)
		if mp_share > 0.0:
			ally.receive_mp(ally.mp_max * mp_share)


## Share of max MP the party gets back when a battle ends.
func rest_frac() -> float:
	if LordSkills.rank(build, REST) > 0 and lord_up():
		return LordSkills.effect(build, REST) / 100.0
	return SkillCatalog.mp_restore_frac()


func _welcome(who, safe: bool) -> void:
	_watch_troop()
	who.show_skill_target("heal")
	if safe:
		who._upsert_buff("lord_invuln", {"duration": LordSkills.battle_rule("revive_invuln_sec"), "invuln": true})


# --- The lord's fall ---

## True while the last command can still turn a lost battle.
func holds_defeat() -> bool:
	_watch_lord()
	return last_left > 0.0


## A revival potion got the lord up without a lord skill.
func lord_is_back() -> void:
	last_left = 0.0
	_fell = false
	_gave_up = false


func _watch_lord() -> void:
	if not _started or _fell or _gave_up or lord_up():
		return
	_fell = true
	if not revival_spent and LordSkills.rank(build, LAST) > 0:
		last_left = LordSkills.battle_rule("last_window_sec")
	else:
		_gave_up = true


func _physics_process(delta: float) -> void:
	if not _started or not host.is_combat_active():
		return
	_watch_lord()
	if last_left > 0.0: ## Real seconds, so 4x speed leaves the same time to react.
		last_left -= delta / maxf(Engine.time_scale, 0.01)
		if last_left <= 0.0:
			last_left = 0.0
			_gave_up = true
			host.lord_lost(side)
			return
	var dt: float = delta * host.get_combat_speed()
	command_left = maxf(0.0, command_left - dt)
	for id in _cds:
		_cds[id] = maxf(0.0, float(_cds[id]) - dt)
	_tick_regen(dt)
	_tick_royals(dt)
	_tick_flow(dt)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.2
		_watch_troop()
	if not is_player:
		_gap = maxf(0.0, _gap - dt)
		_think -= dt
		if _think <= 0.0:
			_think = LordSkills.ai_rule("think_sec")
			if _gap <= 0.0 and decide():
				_gap = LordSkills.ai_rule("gap_sec")


func _tick_regen(dt: float) -> void:
	var kept: Array = []
	for row in _regen:
		if not is_instance_valid(row.who) or row.who.is_dead:
			continue
		row.left -= dt
		row.acc += dt
		if row.acc >= 1.0:
			row.acc -= 1.0
			row.who.receive_heal(row.who.hp_max * LordSkills.battle_rule("song_regen"), lord())
		if row.left > 0.0:
			kept.append(row)
	_regen = kept


# --- Opponent lord ---

## Fires at most one skill. Conditions: design document 7.1.
func decide() -> bool:
	if last_left > 0.0:
		return fire(LAST) == ""
	if not lord_up():
		return false
	var reach: Array = host.lord_reach(side)
	var now := 0.0
	var full := 0.0
	for ally in reach:
		now += ally.hp
		full += ally.hp_max
	var health := now / full if full > 0.0 else 1.0
	if host.lord_fallen(side).size() >= int(LordSkills.ai_rule("return_fallen")) and fire(RETURN) == "":
		return true
	if health <= LordSkills.ai_rule("legion_hp") and fire(LEGION) == "":
		return true
	if health <= LordSkills.ai_rule("shout_hp") and fire(SHOUT) == "":
		return true
	if health <= LordSkills.ai_rule("song_hp") and fire(SONG) == "":
		return true
	if health <= LordSkills.ai_rule("guard_hp") and fire(GUARD) == "":
		return true
	if in_command() and blocked(BOLT) == "":
		var spot := _bolt_spot()
		if _foes_near(spot).size() >= int(LordSkills.ai_rule("bolt_foes")) and fire(BOLT, spot) == "":
			return true
	if _in_contact(reach):
		if fire(CALL) == "":
			return true
		if fire(COMMAND) == "":
			return true
		return fire(CHARGE) == ""
	return false


func _in_contact(reach: Array) -> bool:
	var far := LordSkills.ai_rule("contact_range")
	for foe in host.lord_foes(side):
		for ally in reach:
			if ally.position.distance_to(foe.position) <= far:
				return true
	return false
