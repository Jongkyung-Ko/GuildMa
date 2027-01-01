extends SceneTree

## Right-hand list: a skill or item says beside the name what it changed, in the colour of its kind.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_effect_notes.gd

var _failed := 0
var _combat: Node
var _ui: Node


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel"):
			break
	_combat = current_scene
	_ui = _combat._ui
	_stage()
	var healer = _ally("healer")
	var tank = _ally("tank")
	var lord = _ally("lord")
	var foe = _combat.get_enemies()[0]

	tank.hp = 1000.0
	healer.cast_skill_now("SK_HLR_001")
	var gained := int(round(tank.hp - 1000.0))
	_says(tank, "HP +%d" % gained, "a heal shows the HP it gave")
	_expect(_note(tank).self_modulate.g > 0.8 and _note(tank).self_modulate.r < 0.6, "the heal is green")
	_expect(not _note(lord).visible, "nobody else gets a note")
	_stage()
	tank.hp_max = 1000.0
	tank.hp = 990.0
	healer.cast_skill_now("SK_HLR_001")
	_says(tank, "HP +10", "only the HP really gained counts")
	_stage()
	lord.cast_skill_now("SK_LRD_002")
	_says(tank, "6초간 방어력 +15%", "a defence buff shows its time and size")
	_stage()
	lord.cast_skill_now("SK_LRD_001")
	_says(tank, "6초간 공격력 +15%", "an attack buff too")
	_stage()
	tank.hp = 1000.0
	healer.cast_skill_now("SK_HLR_003")
	_says(tank, "6초간 보호막 +%d" % int(round(tank._barrier)), "a shield shows its strength")
	_stage()
	tank.cast_skill_now("SK_TNK_001")
	_says(tank, "4초간 받는 피해 -40%", "the shield block too")
	_stage()
	tank.cast_skill_now("SK_TNK_002", foe)
	_says(foe, "5초간 도발당함", "a taunted foe says so")
	_stage()
	foe.apply_move_slow(0.6, 3.0)
	_says(foe, "3초간 이동 속도 -40%", "a slowed foe says so")
	_stage()
	_ally("dps").cast_skill_now("SK_DPS_003", foe)
	for i in 120:
		await process_frame
		if foe.hp < foe.hp_max:
			break
	_says(foe, "HP -%d" % int(round(foe.hp_max - foe.hp)), "a skill hit shows its damage")
	_stage()
	foe.take_damage(20.0, tank, {})
	_expect(foe.effect_notes.is_empty(), "a plain hit leaves no note")

	_stage()
	tank.apply_item_buff("item_invuln", 10.0, {"atk_bonus": 1.0, "invuln": true})
	_says(tank, "10초간 무적", "an item buff shows first its main effect")
	tank.effect_notes.tick(1.1)
	_says(tank, "10초간 공격력 +100%", "then the next one")
	tank.effect_notes.tick(2.6)
	_ui.refresh()
	_expect(not _note(tank).visible, "the note goes away")

	tank.note_effect("heal", 10)
	_combat.toggle_pause()
	for i in 20:
		OS.delay_msec(10)
		_ui.refresh()
	_expect(tank.effect_notes._list[0].t < 0.15, "a pause holds the note")
	_combat.toggle_pause()
	tank._die()
	_ui.refresh()
	_expect(not _note(tank).visible, "a fallen member shows none")
	print("=== EFFECT NOTES RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _ally(job: String):
	for a in _combat.get_allies():
		if a.job == job:
			return a
	return null


func _stage() -> void:
	for who in _combat.get_allies() + _combat.get_enemies():
		who.set_physics_process(false)
		who._finish_attack_cycle()
		who._skill_hits = {}
		who.hp_max = 100000.0
		who.hp = who.hp_max
		who.mp = who.mp_max
		who._barrier = 0.0
		who._taunt_t = 0.0
		who._move_slow_t = 0.0
		who.clear_skill_cooldowns()
		who.effect_notes.clear()
		who.global_position = Vector2(660, 300) if who.team == 0 else Vector2(700, 300)
	_ui.refresh()


func _note(who) -> Label:
	var mine: bool = who.team == 0
	var units: Array = _combat.get_allies() if mine else _combat.get_enemies()
	var box: Node = _ui._party_box if mine else _ui._enemy_box
	return box.get_child(units.find(who)).find_child("EffectNote", true, false)


func _says(who, text: String, what: String) -> void:
	_ui.refresh()
	var l := _note(who)
	_expect(l.visible and l.text == text, "%s (%s)" % [what, l.text])
