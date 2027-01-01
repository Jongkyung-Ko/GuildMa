extends SceneTree

## Hunt: every skill aimed at someone else leaves a mark and a sound on its target.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_skill_target_fx.gd
## Sounds are checked by id only. This does not listen.

var _failed := 0
var _combat: Node
var _audio: Node


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	_audio = root.get_node("/root/AudioManager")
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel"):
			break
	_combat = current_scene
	_data()
	await _heal()
	await _shield()
	await _buffs()
	await _taunt()
	await _hits()
	await _pause()
	await _boss()
	await _other_modes()
	print("=== SKILL TARGET FX RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _data() -> void:
	var catalog = load("res://scripts/combat/skill_catalog.gd")
	var fx = load("res://scripts/combat/skill_target_fx.gd")
	var ok := true
	for id in catalog.all_ids():
		var skill: Dictionary = catalog.get_skill(id)
		var kind := str(skill.get("target_fx", ""))
		if str(skill.kind) == "guard": ## Self only.
			ok = ok and kind == ""
		else:
			ok = ok and fx.BURST_SEC.has(kind)
	_expect(ok, "every skill aimed at others names a mark")
	ok = true
	for kind in fx.BURST_SEC:
		ok = ok and ResourceLoader.exists(str(_audio.SKILL_SFX_PATHS.get("target_%s" % kind, "")))
	_expect(ok, "every mark has a sound")


func _ally(job: String):
	for a in _combat.get_allies():
		if a.job == job:
			return a
	return null


func _stage(job: String):
	## Everyone stands still and unmarked; the first foe is beside the caster.
	for who in _combat.get_allies() + _combat.get_enemies():
		who.set_physics_process(false)
		who._finish_attack_cycle()
		who._skill_hits = {}
		who.hp_max = 100000.0
		who.hp = who.hp_max
		who._barrier = 0.0
		who._taunt_t = 0.0
		who._taunt_target = null
		who._move_slow_t = 0.0
		who._buffs.clear()
		var old = _fx(who)
		if old != null:
			old.free()
	var foes: Array = _combat.get_enemies()
	for i in foes.size():
		foes[i].global_position = Vector2(700, 300) if i == 0 else Vector2(200, 300 + i * 60)
	var caster = _ally(job)
	caster.global_position = Vector2(660, 300)
	caster.mp = caster.mp_max
	caster.clear_skill_cooldowns()
	_audio.last_skill_target_id = ""
	_audio._last_skill_target_msec.clear()
	return caster


func _fx(who):
	return who.get_node_or_null("SkillTargetFx")


func _has(who, kind: String) -> bool:
	return _fx(who) != null and not _fx(who).is_queued_for_deletion() and _fx(who).has_mark(kind)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _heal() -> void:
	var healer = _stage("healer")
	var tank = _ally("tank")
	tank.hp = 1000.0
	healer.cast_skill_now("SK_HLR_001")
	_expect(_has(tank, "heal") and not _has(_ally("lord"), "heal"), "the healed ally glows, the others do not")
	_expect(_audio.last_skill_target_id == "target_heal", "the heal is heard")
	tank._feel.slid(Vector2(-60, 0))
	await _wait(2)
	_expect(_fx(tank).position.x > 5.0 and _fx(tank).position.is_equal_approx(tank._feel.carried()), "the glow slides with the body")
	await _wait(90)
	_expect(_fx(tank) == null, "the glow goes away")
	healer = _stage("healer")
	tank.hp = 1000.0
	healer._apply_heal(tank)
	_expect(_has(tank, "heal"), "the healer's basic heal glows too")
	healer = _stage("healer")
	for a in _combat.get_allies():
		a.hp = 1000.0
	healer.cast_skill_now("SK_HLR_002")
	_expect(_combat.get_allies().all(func(a): return _has(a, "heal")), "the blessing marks the whole party")
	await _wait(2)


func _shield() -> void:
	var healer = _stage("healer")
	var tank = _ally("tank")
	tank.hp = 1000.0
	healer.cast_skill_now("SK_HLR_003")
	_expect(_has(tank, "shield") and _audio.last_skill_target_id == "target_shield", "the shielded ally gets a bubble and a sound")
	await _wait(120)
	_expect(_has(tank, "shield"), "the bubble stays with the shield")
	tank._barrier = 0.0
	await _wait(3)
	_expect(_fx(tank) == null, "the bubble leaves when the shield breaks")


func _buffs() -> void:
	for row in [["SK_LRD_001", "attack_up"], ["SK_LRD_002", "defense_up"]]:
		var lord = _stage("lord")
		lord.cast_skill_now(row[0])
		_expect(_combat.get_allies().all(func(a): return _has(a, row[1])) and _audio.last_skill_target_id == "target_" + row[1], "%s marks the whole party" % row[0])
		await _wait(2)


func _taunt() -> void:
	var tank = _stage("tank")
	var foes: Array = _combat.get_enemies()
	foes[1].global_position = tank.global_position + Vector2(0, 60)
	tank.cast_skill_now("SK_TNK_002", foes[0])
	_expect(_has(foes[0], "taunt") and _has(foes[1], "taunt"), "every taunted foe sees stars")
	_expect(not _has(foes[2], "taunt"), "a foe out of reach does not")
	_expect(_audio.last_skill_target_id == "target_taunt", "the taunt is heard")
	await _wait(90)
	_expect(_has(foes[0], "taunt") and _audio.last_skill_target_id == "target_strike", "the stars stay through the slam")
	foes[0]._tick_skill_state(10.0)
	await _wait(3)
	_expect(_fx(foes[0]) == null, "the stars leave when the taunt ends")
	foes[1]._die()
	await _wait(3)
	_expect(_fx(foes[1]) == null, "a fallen foe loses its stars")
	foes[1].reset_for_next_encounter()


func _hits() -> void:
	for row in [["mage", "SK_MAG_001", "arcane"], ["mage", "SK_MAG_002", "fire"], ["mage", "SK_MAG_003", "ice"],
			["dps", "SK_DPS_001", "strike"], ["dps", "SK_DPS_002", "strike"], ["dps", "SK_DPS_003", "strike"], ["lord", "SK_LRD_003", "strike"]]:
		var who = _stage(row[0])
		var foe = _combat.get_enemies()[0]
		who.cast_skill_now(row[1], foe)
		var early := _has(foe, row[2])
		var on_hit := false
		for i in 120:
			await process_frame
			if foe.hp < foe.hp_max:
				on_hit = _has(foe, row[2])
				break
		_expect(not early and on_hit and _audio.last_skill_target_id == "target_" + row[2], "%s marks its target on the hit (%s)" % [row[1], row[2]])
		if row[2] == "ice":
			await _wait(60)
			_expect(_has(foe, "slow"), "the frost stays while the foe is slowed")
			foe._move_slow_t = 0.0
			await _wait(3)
			_expect(_fx(foe) == null, "the frost leaves with the slow")


func _pause() -> void:
	var healer = _stage("healer")
	var tank = _ally("tank")
	tank.hp = 1000.0
	healer.cast_skill_now("SK_HLR_001")
	_combat.toggle_pause()
	await _wait(120)
	_expect(_has(tank, "heal"), "a pause holds the mark")
	_combat.toggle_pause()
	await _wait(90)
	_expect(_fx(tank) == null, "it finishes after the pause")


func _boss() -> void:
	_stage("lord")
	var boss = load("res://scripts/combat/boss_actor.gd").new()
	_expect(boss._target_fx({"kind": "ranged", "slow_mult": 0.5, "slow_duration": 2.0}) == "curse", "a boss slow is a curse")
	_expect(boss._target_fx({"kind": "melee", "target_fx": "ice", "slow_mult": 0.5, "slow_duration": 2.0}) == "ice", "a boss skill can name its mark")
	_expect(boss._target_fx({"kind": "ranged"}) == "arcane" and boss._target_fx({"kind": "dash"}) == "strike", "other boss skills show magic or a blow")
	var tank = _ally("tank")
	boss._manager = _combat
	boss._apply_boss_hit(tank, 10.0, {"kind": "ranged", "slow_mult": 0.5, "slow_duration": 2.0})
	_expect(_has(tank, "curse") and _has(tank, "slow"), "the slowed ally carries the curse")
	boss.free()
	await _wait(1)


func _other_modes() -> void:
	## Sieges and guild wars keep their own look: their managers have no hunt feel.
	var tank = _ally("tank")
	_stage("tank")
	var manager = tank._manager
	tank._manager = Node.new()
	tank.show_skill_target("heal")
	_expect(_fx(tank) == null, "no mark outside the hunt")
	tank._manager.free()
	tank._manager = manager
	await _wait(1)
