extends SceneTree

## Guild war and siege field: skill marks, sounds and notes on the member cards.
## godot4 --headless --path . -s res://scripts/core/validate_war_siege_skill_fx.gd

var _failed := 0
var _audio: Node


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	await process_frame
	_audio = root.get_node("/root/AudioManager")
	root.get_node("/root/GameState").new_game()
	await _guildwar()
	await _siege()
	print("=== WAR AND SIEGE SKILL FX RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _has(who, kind: String) -> bool:
	var fx = who.get_node_or_null("SkillTargetFx")
	return fx != null and not fx.is_queued_for_deletion() and fx.has_mark(kind)


func _calm(all: Array) -> void:
	for f in all:
		f.set_physics_process(false)
		f._finish_attack_cycle()
		f.hp_max = 100000.0
		f.hp = f.hp_max
		f.mp = f.mp_max
		f._barrier = 0.0
		f._taunt_t = 0.0
		f._move_slow_t = 0.0
		f.clear_skill_cooldowns()
		f.effect_notes.clear()
		var old = f.get_node_or_null("SkillTargetFx")
		if old != null:
			old.free()
	_audio._last_skill_target_msec.clear()
	_audio.last_skill_target_id = ""


func _guildwar() -> void:
	root.set_meta("guildwar_village_id", "moonshadow")
	var scene: Node = load("res://scenes/guildwar/guildwar.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await scene.start_battle()
	var field = scene.field
	field.set_physics_process(false)
	var mine: Array = field.living("atk")
	var foes: Array = field.living("def")
	var by_job := {}
	for f in mine:
		by_job[f.job] = f
	_calm(field.fighters)
	field.set_context(by_job.healer)
	by_job.tank.hp = 1000.0
	by_job.healer.cast_skill_now("SK_HLR_001")
	_expect(_has(by_job.tank, "heal") and _audio.last_skill_target_id == "target_heal", "guild war: a heal marks and sounds")
	_expect(by_job.tank.effect_notes.short().value == "+%d" % int(round(by_job.tank.hp - 1000.0)), "guild war: the card shows the HP really gained")
	_calm(field.fighters)
	field.set_context(by_job.lord)
	by_job.lord.cast_skill_now("SK_LRD_002")
	_expect(mine.all(func(f): return _has(f, "defense_up")), "guild war: a party buff marks the whole guild")
	var note: Dictionary = by_job.tank.effect_notes.short()
	_expect(note.label == "방어력" and note.value == "+15%" and note.sec == "6초", "guild war: %s %s %s" % [note.label, note.value, note.sec])
	var before: int = scene.hud._state_hash()
	by_job.tank.effect_notes.clear()
	_expect(scene.hud._state_hash() != before, "guild war: the card is repainted when the note goes")
	for row in [["tank", "SK_TNK_002", "taunt"], ["mage", "SK_MAG_001", "arcane"], ["mage", "SK_MAG_002", "fire"], ["mage", "SK_MAG_003", "ice"], ["dps", "SK_DPS_001", "strike"]]:
		_calm(field.fighters)
		var who = by_job[row[0]]
		foes[0].position = who.position + Vector2(30, 0)
		field.set_context(who)
		who.cast_skill_now(row[1], foes[0])
		_expect(_has(foes[0], row[2]) and _audio.last_skill_target_id == "target_" + row[2], "guild war: %s shows %s" % [row[1], row[2]])
	_calm(field.fighters)
	foes[0]._item_invulnerable = true
	by_job.mage.cast_skill_now("SK_MAG_001", foes[0])
	_expect(not _has(foes[0], "arcane"), "guild war: a blocked hit leaves no mark")
	foes[0]._item_invulnerable = false
	## The opponent's healer marks his own side.
	_calm(field.fighters)
	for f in foes:
		if f.job == "healer":
			foes[1].hp = 1000.0
			field.set_context(f)
			f._apply_heal(foes[1])
			_expect(_has(foes[1], "heal"), "guild war: the enemy's heals show too")
			break
	_calm(field.fighters)
	by_job.dps.show_skill_target("heal")
	by_job.dps._die()
	await process_frame
	await process_frame
	_expect(not _has(by_job.dps, "heal"), "a fallen member stops glowing")
	_calm([by_job.tank])
	by_job.tank.note_effect("damage", -5)
	by_job.tank.note_effect("defense", 15, 6.0)
	_expect(by_job.tank.effect_notes.short().label == "방어력", "a buff goes before damage")
	_audio.play_skill_target("fire", 350, 0.5)
	_audio.play_skill_target("ice", 350, 0.5)
	_expect(_audio.last_skill_target_id == "target_fire", "crowded battles keep sounds apart")
	scene.queue_free()
	await process_frame


func _siege() -> void:
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.3).timeout
	scene._battle.auto_deploy()
	scene._field.sync()
	scene._begin_combat()
	scene._refresh_panels()
	await process_frame
	var field = scene._field
	var panels = scene._side_panels
	var all: Array = field.fighters.values()
	_calm(all)
	var row: Dictionary = panels.members[0]
	var who = field.fighters[row.uid]
	scene.set_process(false)
	field.view_rect = Rect2(who.position - Vector2(400, 300), Vector2(800, 600))
	who.hp = 1000.0
	who.receive_heal(100.0)
	who.effect_notes.clear()
	who._note_hp(who.hp - 50.0)
	who.show_skill_target("heal")
	_expect(_has(who, "heal") and _audio.last_skill_target_id == "target_heal", "siege: a heal marks and sounds")
	panels.tick_effect_notes(0.0, field.fighters)
	var cell: Node = panels._member_grid.get_child(0)
	var label: Label = cell.find_child("EffectNote", true, false)
	_expect(label.visible and label.text == "HP +50" and not cell.find_child("NameRow", true, false).visible, "siege: the card shows %s" % label.text)
	panels.tick_effect_notes(3.0, field.fighters)
	panels.tick_effect_notes(0.0, field.fighters)
	_expect(not label.visible and cell.find_child("NameRow", true, false).visible, "siege: then the name comes back")
	var fx = who.get_node("SkillTargetFx")
	_expect(fx._front.z_index < 95, "siege: marks stay under the speech and menus")
	field.view_rect = Rect2(who.position + Vector2(5000, 0), Vector2(800, 600))
	_audio._last_skill_target_msec.clear()
	_audio.last_skill_target_id = ""
	who.show_skill_target("taunt")
	await process_frame
	_expect(_audio.last_skill_target_id == "" and not fx.visible, "siege: nothing is heard or drawn off screen")
	field.view_rect = Rect2(who.position - Vector2(400, 300), Vector2(800, 600))
	## A real cast: the enemy mage burns an attacker across the gate.
	_calm(all)
	var mage = null
	for f in all:
		if f.siege_side == "def" and f.job == "mage" and f.gate_id == who.gate_id:
			mage = f
	if mage == null:
		for f in all:
			if f.siege_side == "def" and f.job == "mage":
				mage = f
		mage.gate_id = who.gate_id
	field._peers_physics = -1
	field.set_context(mage)
	mage.attack_range = 9999.0
	mage.cast_skill_now("SK_MAG_001", who)
	_expect(_has(who, "arcane") and who.effect_notes.short().get("label", "") == "HP", "siege: a skill hit marks its target")
	field.reduced_effects = true
	who.show_skill_target("heal")
	_expect(who.get_node("SkillTargetFx")._light, "siege: performance mode uses the light glow")
	scene.queue_free()
	await process_frame
