extends SceneTree

## Lord skills in every kind of battle: auras, stacking, share-of-HP damage, revival, bosses, opponent lords.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_lord_combat.gd
## Set OUT_DIR to also save 1920×1080 captures of a hunt, a guild war and a siege. Not a visual PASS.

const L = preload("res://scripts/core/lord_skills.gd")
const C = preload("res://scripts/combat/lord_command.gd")
const SLOT := 3

var _failed := 0
var gs: Node
var _out := ""


func _init() -> void:
	call_deferred("_run")


func _check(name: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failed += 1


func _near(a: float, b: float, room: float = 0.6) -> bool:
	return absf(a - b) <= room


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	root.get_window().size = Vector2i(1920, 1080)
	gs = root.get_node("/root/GameState")
	var path: String = gs.slot_path(SLOT)
	var before := FileAccess.get_file_as_bytes(path)
	_check_presets()
	await _check_hunt()
	await _check_boss()
	await _check_recovery_and_troops()
	await _check_guildwar()
	await _check_siege()
	if before.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(before)
	print("=== validate_lord_combat fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _check_presets() -> void:
	for castle in L.data().castle_presets:
		for level in [1, 15, 36, 100, 300]:
			var b := L.opponent_build(castle, level)
			var want := mini(L.points_total(level), L.tree_cost())
			_check("%s Lv.%d spends %d points" % [castle, level, want], L.is_valid(b, level) and L.spent(b) == want)
	var full := L.opponent_build("abysscal", 100)
	for id in L.data().presets.assault.ranks:
		_check("assault Lv.100 %s" % id, L.rank(full, id) == int(L.data().presets.assault.ranks[id]))


## Every skill learned. `half` keeps the auras low so a command is the higher value.
func _new_game(level: int, ranks: Dictionary, spec: String = "attack", troop: String = "") -> void:
	gs.new_game(SLOT)
	gs.get_member_by_id("m_lord")["level"] = level
	gs.lord_skills = {"ranks": ranks, "spec": spec if ranks.has(L.spec_skill()) else "", "troop": troop}
	_check("test build is legal at Lv.%d" % level, L.is_valid(gs.lord_skills, level))


func _all_ranks() -> Dictionary:
	return {"SK_LRD_001": 20, "SK_LRD_002": 20, "SK_LRD_003": 20, "SK_LRD_011": 20, "SK_LRD_012": 15, "SK_LRD_013": 15,
		"SK_LRD_014": 10, "SK_LRD_015": 5, "SK_LRD_004": 20, "SK_LRD_005": 10, "SK_LRD_006": 10, "SK_LRD_007": 10, "SK_LRD_008": 10, "SK_LRD_009": 10, "SK_LRD_010": 10}


func _open_combat(meta: Dictionary) -> Node:
	for key in ["dungeon_id", "hunt_id", "special_encounter_id", "mission_quest_id", "siege_castle_id", "siege_boss_id"]:
		root.set_meta(key, meta.get(key, ""))
	root.set_meta("dungeon_floor", 0)
	change_scene_to_file("res://scenes/combat/combat.tscn")
	await _frames(12)
	return current_scene


func _hold(actors: Array) -> void:
	## Nobody moves or swings, so only the skills change anything.
	for a in actors:
		a.set_physics_process(false)


func _ready_again(command) -> void:
	command._cds.clear()
	command.lord().mp = command.lord().mp_max


func _check_hunt() -> void:
	_new_game(216, _all_ranks())
	var m := await _open_combat({"hunt_id": "beginner_forest"})
	var cmd = m.lord_command
	_check("hunt has a lord command and a bar", cmd != null and m._ui._lord_bar != null)
	if cmd == null:
		return
	_hold(m._allies + m._enemies)
	cmd.set_physics_process(false)
	var lord = cmd.lord()
	var mate = m._allies.filter(func(a): return a.job == "dps")[0]
	var mean: Dictionary = MemberStatCalculator.average_of(m.lord_mates("atk"))
	_check("low mates never lower the lord: HP %d, mean %d" % [lord.hp_max, mean.hp], _near(lord.hp_max, 220.0) and mean.hp < 220.0)
	## Lv.1 members under a Lv.216 lord: 30% of 215 levels.
	_check("노련한 지휘 raises a low member: HP %d" % mate.hp_max, mate.hp_max > 180.0 + 11.0 * 215.0 * 0.29)
	_check("공격 오라 +34%%: %.3f" % (mate.atk / mate._base_atk), _near(mate.atk / mate._base_atk, 1.34, 0.005))
	_check("왕의 위엄 −10%", _near(m._enemies[0].atk / m._enemies[0]._base_atk, 0.9, 0.005))
	_check("command fires", cmd.fire(C.COMMAND) == "")
	_check("지휘 replaces the aura, +45%% not +79%%: %.3f" % (mate.atk / mate._base_atk), _near(mate.atk / mate._base_atk, 1.45, 0.005))
	_check("지휘 costs 6% MP and has a 12.8s cooldown", _near(lord.mp, lord.mp_max * 0.94) and _near(cmd.cooldown_left(C.COMMAND), 12.8, 0.05))
	_check("command on cooldown", cmd.fire(C.COMMAND) == "LORD_BAR_COOLDOWN")
	_check("guard fires", cmd.fire(C.GUARD) == "")
	_check("수비 replaces the defense aura, +45%", _near(mate.defense / mate._base_def, 1.45, 0.005))
	_check("수비 damage cut 35%% replaces the aura: %.3f" % mate._damage_taken_mult, _near(mate._damage_taken_mult, 0.65, 0.005))
	_check("shout fires", cmd.fire(C.SHOUT) == "")
	_check("함성 adds to 지휘: +80%", _near(mate.atk / mate._base_atk, 1.80, 0.005))
	var hp: float = mate.hp
	mate.take_damage(50.0, m._enemies[0])
	_check("함성 makes the party invincible", mate.hp == hp)
	mate._buffs.clear()
	mate._recompute_buffs()
	_check("the aura returns after the command", _near(mate.atk / mate._base_atk, 1.34, 0.005))

	_ready_again(cmd)
	var foe = m._enemies[0]
	foe.hp_max = 1000.0
	foe.hp = 1000.0
	foe.defense = 99999.0
	foe.position = lord.position + Vector2(200, 0)
	cmd.command_left = 0.0
	for other in m._enemies.slice(1):
		other.position = lord.position + Vector2(-900, 0)
	_check("charge fires", cmd.fire(C.CHARGE) == "")
	_check("돌격 takes 20%% of max HP through any defense: %d" % foe.hp, _near(foe.hp, 800.0))
	_check("lightning fires", cmd.fire(C.BOLT, foe.position) == "")
	_check("낙뢰 takes 10%%: %d" % foe.hp, _near(foe.hp, 700.0))
	_check("낙뢰 slows and stuns", foe._move_slow_t > 0.0 and foe._stun_t > 0.0)
	_ready_again(cmd)
	cmd.command_left = 3.0
	cmd.fire(C.BOLT, foe.position)
	_check("낙뢰 doubles during a command: %d" % foe.hp, _near(foe.hp, 500.0))
	_ready_again(cmd)
	_check("낙뢰 on empty ground is refused", cmd.fire(C.BOLT, foe.position + Vector2(0, 500)) == "LORD_BAR_NO_FOE_THERE" and cmd.cooldown_left(C.BOLT) == 0.0)
	foe.hp = 100.0
	cmd.fire(C.CHARGE)
	_check("a charge kill halves the cooldown", foe.is_dead and _near(cmd.cooldown_left(C.CHARGE), 7.5, 0.05))

	_ready_again(cmd)
	mate.hp = mate.hp_max * 0.2
	cmd.fire(C.SONG)
	_check("노래 heals 40%%: %.2f" % mate.hp_ratio(), _near(mate.hp_ratio(), 0.6, 0.01))
	_check("nobody down, no revival", cmd.fire(C.RETURN) == "LORD_BAR_NOBODY_DOWN")
	_drop(mate)
	await _frames(3)
	_check("귀환 brings a member back at 60%%", cmd.fire(C.RETURN) == "" and not mate.is_dead and _near(mate.hp_ratio(), 0.6, 0.01))
	_drop(lord)
	_check("one revival per battle", cmd.fire(C.LAST) == "LORD_BAR_REVIVAL_SPENT")
	cmd._watch_troop()
	_check("auras stop with the lord", _near(mate.atk / mate._base_atk, 1.0, 0.005))
	cmd.new_battle()
	_check("the last command waits for the fallen lord", cmd.blocked(C.LAST) == "")
	m._ui._lord_bar._process(0.1)
	_check("and the group opens by itself", m._ui._lord_bar._pop.visible)
	for a in m._allies:
		if not a.is_dead:
			_drop(a)
	m._check_end_conditions()
	_check("no defeat while the last command can be given", m.get_phase_name() == "fighting")
	_check("최후의 명령 works", cmd.fire(C.LAST) == "" and not lord.is_dead and _near(lord.hp_ratio(), 0.5, 0.01))
	_drop(lord)
	for a in m._allies:
		if not a.is_dead:
			_drop(a)
	m._check_end_conditions()
	_check("then the battle is lost", m.get_phase_name() == "defeat")

	## Unattended lord: basic attacks only. The capture uses a fresh fight.
	_new_game(216, _all_ranks())
	m = await _open_combat({"hunt_id": "beginner_forest"})
	lord = m.lord_command.lord()
	for e in m._enemies: ## Sturdy enough to last through the check.
		e.hp_max = 90000.0
		e.hp = e.hp_max
	var mp: float = lord.mp
	await create_timer(3.0).timeout
	_check("the lord fires nothing by itself", lord.mp == mp and m.lord_command._cds.is_empty())
	_press(m._ui._lord_bar, 1)
	_check("key 1 fires 지휘", m.lord_command.in_command())
	_press(m._ui._lord_bar, 4)
	_check("key 4 arms the lightning", m._ui._lord_bar.armed == C.BOLT)
	await _frames(2)
	_press(m._ui._lord_bar, 4)
	_check("pressing again aims by itself", m.lord_command.cooldown_left(C.BOLT) > 0.0 or m.lord_command.strikable().is_empty())
	await _frames(4)
	_shot("lord_combat_hunt")


func _press(bar, n: int) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_0 if n == 10 else KEY_1 + n - 1
	e.pressed = true
	bar._input(e)


func _drop(who) -> void:
	who._buffs.clear()
	who._recompute_buffs()
	who.hp = 0.0
	who._die()


func _check_boss() -> void:
	## Equal levels: the table in the design document.
	_new_game(36, {"SK_LRD_001": 1})
	for a in gs.members:
		a["level"] = 36
	var e := await _open_combat({"hunt_id": "beginner_forest"})
	var who = e.lord_command.lord()
	_check("Lv.36 lord: HP %d, ATK %d" % [who.hp_max, who.atk], _near(who.hp_max, MemberStatCalculator.average_of(e.lord_mates("atk")).hp, 1.0) and who.hp_max > 600.0 and who.atk > 45.0 and who.mp == who.mp_max)
	## The menus show what the lord fights with, gear included.
	for item in gs.catalog_items:
		if str(item.get("slot", "")) == "armor" and gs.get_equipment_bonuses({"equipment": {"armor": item.id}}).def > 0:
			gs.get_member_by_id("m_lord")["equipment"] = {"weapon": "", "armor": str(item.id), "accessory": ""}
			break
	gs.combat_exp_context = {}
	e = await _open_combat({"hunt_id": "beginner_forest"})
	who = e.lord_command.lord()
	var shown: Dictionary = gs.compute_combat_preview(gs.get_member_by_id("m_lord"))
	_check("the menu shows the battle stats: HP %d MP %d ATK %d DEF %d" % [shown.hp, shown.mp, shown.atk, shown.def], absf(shown.hp - who.hp_max) < 1.0 \
		and absf(shown.mp - who.mp_max) < 1.0 and absf(shown.atk - who._base_atk) < 1.0 and absf(shown.matk - who._base_matk) < 1.0 and absf(shown.def - who._base_def) < 1.0 and absf(shown.mdef - who._base_mdef) < 1.0)
	_check("skill texts show the rank in use", SkillCatalog.description("SK_LRD_003", {"ranks": {"SK_LRD_003": 20}, "spec": ""}).contains("20%") and SkillCatalog.description("SK_LRD_001").contains("15%"))
	_check("a full MP bar shows full", gs.shown_mp({"mp": 220.0}, {"mp": 644, "mp_own": 220.0}) == 644 and gs.shown_mp({"mp": 100.0}, {"mp": 644, "mp_own": 220.0}) == 100)
	_new_game(216, _all_ranks())
	var m := await _open_combat({"siege_castle_id": "eldria", "siege_boss_id": "fenrir"})
	var bosses: Array = m._enemies.filter(func(e): return m.lord_is_boss(e))
	_check("boss fight found a boss", not bosses.is_empty())
	_check("돌격 and 낙뢰 refuse a boss", m.lord_command.blocked(C.CHARGE) == "LORD_BAR_NO_TARGET" and m.lord_command.blocked(C.BOLT) == "LORD_BAR_NO_TARGET")
	_check("commands still work on a boss fight", m.lord_command.fire(C.COMMAND) == "")


## Skills of Lv.70 and above: the recovery auras and the royal soldiers.
func _late_ranks() -> Dictionary:
	return {"SK_LRD_001": 20, "SK_LRD_003": 20, "SK_LRD_011": 20, "SK_LRD_004": 20, "SK_LRD_008": 5, "SK_LRD_013": 15, "SK_LRD_012": 15, "SK_LRD_014": 10, "SK_LRD_015": 5,
		"SK_LRD_016": 10, "SK_LRD_017": 10, "SK_LRD_018": 10, "SK_LRD_019": 20, "SK_LRD_020": 10, "SK_LRD_021": 10, "SK_LRD_022": 15}


func _royals(troop: Array) -> Array:
	return troop.filter(func(a): return a.is_summon and str(a.summon_kind).begins_with("royal_"))


func _check_recovery_and_troops() -> void:
	_new_game(250, _late_ranks(), "attack", "guard")
	for a in gs.members:
		a["level"] = 100 if a.job != "lord" else 250
	var m := await _open_combat({"hunt_id": "beginner_forest"})
	var cmd = m.lord_command
	_hold(m._allies + m._enemies)
	cmd.set_physics_process(false)
	var lord = cmd.lord()
	var mate = m._allies.filter(func(a): return a.job == "dps")[0]
	mate.hp = mate.hp_max * 0.5
	mate.mp = mate.mp_max * 0.5
	for _i in 100:
		cmd._tick_flow(0.1)
	_check("마나의 샘: 0.6%% a second: %.4f" % (mate.mp / mate.mp_max), _near(mate.mp / mate.mp_max, 0.56, 0.0065))
	_check("생명의 숨결: 0.5%% a second: %.4f" % mate.hp_ratio(), _near(mate.hp_ratio(), 0.55, 0.0055))
	_check("승전의 여운: 30%", _near(cmd.rest_frac(), 0.3, 0.001))

	_check("왕실 소환 fires", cmd.fire(C.CALL) == "" and _near(cmd.cooldown_left(C.CALL), 48.0, 0.05) and _near(lord.mp, lord.mp_max * 0.9, 1.0))
	var guards := _royals(m._allies)
	_check("two guards, the second at 60%%: %s" % [guards.map(func(g): return int(g.hp_max))], guards.size() == 2 \
		and _near(guards[0].hp_max, lord.hp_max * 1.5, 1.0) and _near(guards[1].hp_max, lord.hp_max * 1.5 * 0.6, 1.0))
	_check("half the lord's attack", _near(guards[0]._base_atk, lord._base_atk * 0.5, 0.6))
	cmd._watch_troop()
	_check("the auras reach a soldier", _near(guards[0].atk / guards[0]._base_atk, mate.atk / mate._base_atk, 0.005))
	_check("soldiers do not count for the average", m.lord_mates("atk").size() == m._allies.filter(func(a): return not a.is_summon and a.job != "lord").size())
	var foe = m._enemies[0]
	foe.position = guards[0].position + Vector2(40, 0)
	_hold(guards)
	guards[0]._try_cast_ready_skill(foe)
	guards[0]._land_skill_hits(guards[0].ALL_SKILL_HITS)
	_check("근위병 taunts", foe._taunt_target == guards[0])
	cmd._tick_royals(39.0)
	_check("they stay 40 seconds", _royals(m._allies).size() == 2)
	cmd._tick_royals(1.1)
	_check("then they leave", _royals(m._allies).is_empty() and cmd._royals.is_empty())
	_check("왕의 군단 fires", cmd.fire(C.LEGION) == "")
	var legion := _royals(m._allies)
	_check("one of each kind at 80%%: %s" % [legion.map(func(g): return g.display_name)], legion.size() == 3 and _near(legion[0].hp_max, lord.hp_max * 1.5 * 0.8, 1.0) \
		and legion.map(func(g): return g.job) == ["tank", "dps", "healer"])
	_check("once per battle", cmd.fire(C.LEGION) == "LORD_BAR_LEGION_SPENT")
	for a in m._allies:
		if not a.is_summon and a != lord:
			_drop(a)
	await _frames(2)
	_drop(lord)
	_check("no mana from a fallen lord", _near(cmd.rest_frac(), 0.15, 0.001))
	cmd.revival_spent = true
	cmd.last_left = 0.0
	m._check_end_conditions()
	_check("soldiers alone do not hold the field", m.get_phase_name() == "defeat")

	_new_game(250, _late_ranks(), "attack", "knight")
	for a in gs.members:
		a["level"] = 100 if a.job != "lord" else 250
	m = await _open_combat({"hunt_id": "beginner_forest"})
	cmd = m.lord_command
	for e in m._enemies:
		e.hp_max = 900000.0
		e.hp = e.hp_max
	var bar = m._ui._lord_bar
	_check("four skills outside, six in the group", bar._slots.values().filter(func(b): return b.is_visible_in_tree()).size() == 4 and not bar._pop.visible)
	await _frames(3)
	_shot("lord_bar_closed")
	bar._more.pressed.emit()
	await _frames(3)
	_check("the group opens above the bar", bar._slots.values().all(func(b): return b.is_visible_in_tree()) and bar._pop.get_global_rect().end.y < bar.get_global_rect().position.y \
		and m._ui._root.get_global_rect().encloses(bar._pop.get_global_rect()))
	_shot("lord_bar_open")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	bar._input(esc)
	_check("Esc closes the group", not bar._pop.visible)
	bar._more.pressed.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	bar.get_viewport().warp_mouse(bar._slots[C.SONG].get_global_rect().get_center())
	await _frames(3)
	bar._input(click)
	_check("a click on the group keeps it open", bar._pop.visible)
	bar.get_viewport().warp_mouse(Vector2(500, 300))
	await _frames(3)
	bar._input(click)
	_check("a click on the field closes it", not bar._pop.visible)
	bar._more.pressed.emit()
	bar._slots[C.CALL].pressed.emit()
	_check("a used skill closes the group", not bar._pop.visible and cmd.cooldown_left(C.CALL) > 0.0)
	_press(m._ui._lord_bar, 10)
	_check("the group button and key 0 call everyone", _royals(m._allies).size() == 5)
	await create_timer(3.0).timeout
	_shot("lord_combat_royals")
	var hurt: float = m._enemies.map(func(e): return e.hp_max - e.hp).reduce(func(a, b): return a + b)
	_check("the field took damage: %d" % hurt, hurt > 0.0)
	root.get_window().size = Vector2i(1280, 800)
	TranslationServer.set_locale("en")
	await _frames(6)
	_shot("lord_combat_royals_1280_en")
	m._ui._lord_bar._more.pressed.emit()
	await _frames(4)
	_shot("lord_bar_open_1280_en")
	m._ui._lord_bar._open_group(false)
	TranslationServer.set_locale("ko")
	root.get_window().size = Vector2i(1920, 1080)
	m._prep_allies_for_next_encounter()
	_check("the next battle starts without them, ready again", _royals(m._allies).is_empty() and cmd.blocked(C.LEGION) == "" and cmd.blocked(C.CALL) == "")


func _check_guildwar() -> void:
	_new_game(216, _all_ranks())
	for m in gs.members:
		m["level"] = maxi(int(m.level), 15) if m.job != "lord" else 216
	root.set_meta("guildwar_village_id", "moonshadow")
	change_scene_to_file("res://scenes/guildwar/guildwar.tscn")
	await _frames(6)
	var screen := current_scene
	screen.picked = screen._rows.filter(func(r): return str(r.reason) == "").map(func(r): return r.id).slice(0, 3)
	await screen.start_battle()
	var f = screen.field
	_check("both lords have a command", f.lord_commands.has("atk") and f.lord_commands.has("def"))
	var mine = f.lord_commands.atk
	var theirs = f.lord_commands.def
	_check("the opponent spent its points: %d" % L.spent(theirs.build), L.spent(theirs.build) == theirs.level - 1)
	_check("the opponent lord follows its party mean: %d" % theirs.lord().hp_max, theirs.lord().hp_max > 220.0)
	_hold(f.fighters)
	mine.set_physics_process(false)
	theirs.set_physics_process(false)
	var foe = theirs.lord()
	mine.lord().position = foe.position + Vector2(-120, 0)
	var hp: float = foe.hp
	mine.fire(C.CHARGE, foe.position)
	_check("돌격 takes a third of 20%% in a guild war: %.3f" % ((hp - foe.hp) / foe.hp_max), _near((hp - foe.hp) / foe.hp_max, 0.0667, 0.002))
	foe.apply_move_slow(0.5, 0.2)
	foe._tick_move_slow(3.0)
	_check("a slow wears off", foe.move_speed == foe._base_move_speed)

	## The opponent's own decisions.
	_check("the opponent commands on contact", theirs.decide() and (theirs.in_command() or theirs.cooldown_left(C.CHARGE) > 0.0))
	theirs.build = gs.lord_skills
	for a in f.living("def"):
		a.hp = a.hp_max * 0.4
	theirs._cds.clear()
	_check("the opponent shouts when hurt", theirs.decide() and theirs.cooldown_left(C.SHOUT) > 0.0)
	var two: Array = f.living("def").filter(func(a): return not a.is_lord()).slice(0, 2)
	for a in two:
		_drop(a)
	_check("the opponent revives two", theirs.decide() and not two[0].is_dead and not two[1].is_dead and two[0].died_ring.visible)

	## Soldiers on both sides, and half the recovery.
	for pair in [[mine, "priest"], [theirs, "knight"]]:
		pair[0].build = {"ranks": _late_ranks(), "spec": "attack", "troop": pair[1]}
		pair[0]._cds.clear()
		pair[0].lord().mp = pair[0].lord().mp_max
	mine.lord().position = f.post_for(mine.lord()) ## The charge above took him to the enemy lord.
	_check("both lords call soldiers", mine.fire(C.CALL) == "" and theirs.fire(C.LEGION) == "" and _royals(f.living("atk")).size() == 2 and _royals(f.living("def")).size() == 3)
	await _frames(3)
	_shot("lord_combat_guildwar_royals")
	var mine_side := func(a): return a.position.distance_to(mine.lord().position) < a.position.distance_to(theirs.lord().position) * 0.5
	var their_side := func(a): return a.position.distance_to(theirs.lord().position) < a.position.distance_to(mine.lord().position) * 0.5
	_check("soldiers stand on their own lord's side", _royals(f.living("atk")).all(mine_side) and _royals(f.living("def")).all(their_side))
	_check("soldiers are not members", _royals(f.members_of("atk")).is_empty() and _royals(f.members_of("def")).is_empty())
	var weak = f.living("atk").filter(func(a): return not a.is_summon and not a.is_lord())[0]
	weak.hp = weak.hp_max * 0.5
	mine._flow_t = 0.0
	for _i in 10:
		mine._tick_flow(1.0)
	_check("생명의 숨결 is halved in a guild war: %.4f" % weak.hp_ratio(), _near(weak.hp_ratio(), 0.525, 0.0005))
	mine._dismiss("")
	theirs._dismiss("")
	_check("and sends them home", _royals(f.living("atk") + f.living("def")).is_empty())
	theirs.build = gs.lord_skills
	mine.build = gs.lord_skills

	_drop(mine.lord())
	f.on_fallen(mine.lord())
	_check("the war waits for the last command", f.outcome == "" and mine.holds_defeat())
	_check("the lord rises", mine.fire(C.LAST) == "" and not mine.lord().is_dead)
	for x in f.fighters:
		x.set_physics_process(true)
	mine.set_physics_process(true)
	theirs.set_physics_process(true)
	mine.new_battle()
	await create_timer(1.5).timeout
	mine.fire(C.COMMAND)
	mine.fire(C.BOLT)
	await _frames(4)
	_shot("lord_combat_guildwar")
	_drop(mine.lord())
	f.on_fallen(mine.lord())
	mine.last_left = 0.01
	await _frames(20)
	_check("unanswered, the war is lost: %s" % f.outcome, f.outcome == "defeat")


func _check_siege() -> void:
	_new_game(216, _all_ranks())
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_boss_id", "")
	root.set_meta("siege_village_id", "elderwood")
	root.set_meta("village_town_id", "elderwood")
	change_scene_to_file("res://scenes/siege/siege.tscn")
	await _frames(8)
	var s := current_scene
	s._battle.auto_deploy()
	s._begin_combat()
	await _frames(4)
	var f = s._field
	_check("both castle lords have a command", f.lord_commands.has("atk") and f.lord_commands.has("def"))
	var mine = f.lord_commands.atk
	var theirs = f.lord_commands.def
	theirs.set_physics_process(false)
	mine.set_physics_process(false)
	_check("the siege bar shows", s._lord_bar != null and s._lord_bar.is_visible_in_tree())
	_hold(f.fighters.values())
	var mates: Array = f.lord_troop("atk").filter(func(a): return a.job == "dps")
	var mate = mates[0]
	mate._apply_lane_buffs()
	mine.fire(C.COMMAND)
	var near: Array = f.lord_reach("atk")
	var far: Array = f.lord_troop("atk").filter(func(a): return not near.has(a))
	var has_command := func(a): return a._buffs.any(func(b): return b.id == C.COMMAND)
	_check("lord skills cover one gate: %d in, %d out" % [near.size(), far.size()], near.size() > 1 and not far.is_empty())
	_check("the command reaches that gate only", near.all(has_command) and not far.any(has_command))
	_check("so do the auras", near.all(func(a): return _near(float(a.lord_aura.get("atk", 0.0)), 0.34, 0.001)) and far.all(func(a): return not a.lord_aura.has("atk")))
	_check("and 노련한 지휘", near.any(func(a): return a.job != "lord" and a.hp_max > 900.0) and far.all(func(a): return a.hp_max < 400.0))
	var foes: Array = f.lord_foes("atk")
	_check("왕의 위엄 weakens the foes of that gate only", not foes.is_empty() and f.lord_troop("def").all(func(a): return a.lord_aura.has("weaken") == foes.has(a)))
	## The lord moves: the auras move too, and a running buff survives the level help.
	var old_gate: String = s._battle.lord_gate
	var next_gate := str(far[0].gate_id)
	far[0].apply_item_buff("item_atk_x2", 10.0, {"atk_bonus": 1.0})
	var was: float = far[0]._base_atk
	s._battle.lord_gate = next_gate
	mine._watch_troop()
	_check("auras follow the lord to another gate", far[0].lord_aura.has("atk") and near.all(func(a): return a == mine.lord() or not a.lord_aura.has("atk")))
	_check("a running item buff survives", far[0]._base_atk > was and far[0]._buffs.any(func(b): return b.id == "item_atk_x2"))
	s._battle.lord_gate = old_gate
	mine._watch_troop()
	_check("closed gates stop 돌격 and 낙뢰", mine.blocked(C.BOLT) == "LORD_BAR_NO_TARGET")
	await _frames(3)
	_shot("lord_combat_siege")
	for gate in s._battle.GATES:
		s._battle.gate_hp[gate] = 0.0
	await _frames(3)
	_check("open gates allow them", mine.blocked(C.BOLT) == "" and not mine.strikable().has(theirs.lord()))
	var target = mine.strikable()[0]
	var hp: float = target.hp
	mine.command_left = 0.0
	s._camera_center_on(target.position)
	mine.fire(C.BOLT, target.position)
	await _frames(2)
	_shot("lord_combat_siege_bolt")
	_check("낙뢰 takes the full 10%% in a siege: %.3f" % ((hp - target.hp) / target.hp_max), _near((hp - target.hp) / target.hp_max, 0.1, 0.002))

	## Royal soldiers stand at the lord's gate, on both sides.
	for pair in [[mine, "guard"], [theirs, "guard"]]:
		pair[0].build = {"ranks": _late_ranks(), "spec": "attack", "troop": pair[1]}
		pair[0]._cds.clear()
		pair[0].lord().mp = pair[0].lord().mp_max
	_check("both castle sides call soldiers", mine.fire(C.LEGION) == "" and theirs.fire(C.CALL) == "")
	await _frames(3)
	var ours := _royals(f.lord_troop("atk"))
	var hers := _royals(f.lord_troop("def"))
	_check("they stand at the lords' gates: %d, %d" % [ours.size(), hers.size()], ours.size() == 3 and hers.size() == 2 \
		and ours.all(func(a): return str(a.gate_id) == str(s._battle.lord_gate)) and hers.all(func(a): return str(a.gate_id) == str(s._battle.def_lord_gate)))
	_shot("lord_combat_siege_royals")
	mine._dismiss("")
	theirs._dismiss("")
	await create_timer(1.3).timeout
	_check("and leave the siege", _royals(f.lord_troop("atk") + f.lord_troop("def")).is_empty() and f._summons.is_empty())
	mine.build = gs.lord_skills
	mine._cds.clear()
	mine.lord().mp = mine.lord().mp_max

	## A member falls, leaves the field and comes back.
	var gone = near.filter(func(a): return a != mine.lord() and not a.is_summon)[0]
	var sid := str(gone.source_member.id)
	gone.hp = 0.0
	gone._die()
	await create_timer(1.3).timeout
	_check("the fallen member is out", s._battle.is_incapacitated(sid))
	s._battle.lord_gate = next_gate
	_check("귀환 does not reach another gate", mine.blocked(C.RETURN) == "LORD_BAR_NOBODY_DOWN")
	s._battle.lord_gate = old_gate
	await _frames(2)
	_shot("lord_combat_siege_return")
	_check("귀환 works in a siege", mine.fire(C.RETURN) == "")
	await _frames(2)
	var back: Array = f.fighters.values().filter(func(a): return str(a.source_member.get("id", "")) == sid and not a.is_dead)
	_check("one fighter is back at 60%%", back.size() == 1 and not s._battle.is_incapacitated(sid) and _near(back[0].hp_ratio(), 0.6, 0.01))

	var guard: Array = f.lord_reach("def").filter(func(a): return a.job != "lord").slice(0, 2)
	for g in guard:
		g.hp = 0.0
		g._die()
	await create_timer(1.3).timeout
	var count: int = f.lord_troop("def").size()
	theirs.build = gs.lord_skills
	_check("the castle lord revives defenders", theirs.fire(C.RETURN) == "" and f.lord_troop("def").size() == count + 2)
	theirs.new_battle()
	theirs.lord().hp = 0.0
	theirs.lord()._die()
	theirs.holds_defeat()
	await create_timer(1.3).timeout
	_check("the castle lord rises once", theirs.fire(C.LAST) == "" and theirs.lord_up() and s._battle.is_def_lord_alive())

	mine.new_battle()
	mine.lord().hp = 0.0
	mine.lord()._die()
	mine.holds_defeat()
	await create_timer(1.3).timeout
	_check("the siege waits for the last command", str(s._battle.outcome) == "" and mine.holds_defeat())
	_check("the player lord rises in a siege", mine.fire(C.LAST) == "" and mine.lord_up())
	await _frames(3)
	_check("and the siege goes on", str(s._battle.outcome) == "")
	mine.lord().hp = 0.0
	mine.lord()._die()
	await create_timer(1.4).timeout
	_check("the second fall loses the siege", str(s._battle.outcome) == "lose")


func _shot(shot_name: String) -> void:
	if _out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))


func _frames(n: int) -> void:
	for _i in n:
		await process_frame
