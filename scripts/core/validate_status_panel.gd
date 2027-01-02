extends SceneTree

## Hunt: the folding list of buffs and debuffs under the minimap.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_status_panel.gd

var _failed := 0
var _combat: Node
var _panel


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel") and current_scene.get_enemies().size() > 0:
			break
	_combat = current_scene
	_panel = _combat._ui._status_panel
	_expect(_panel != null and not _panel.open and _panel.size.y < 24.0, "it starts folded")
	var tank = _ally("tank")
	var dps = _ally("dps")
	_calm()
	_expect(_panel.counts() == Vector2i.ZERO and _panel.lines().is_empty(), "nothing at first")

	_ally("lord").cast_skill_now("SK_LRD_002")
	tank.cast_skill_now("SK_TNK_001")
	dps.apply_move_slow(0.6, 3.0)
	_look()
	_expect(_panel.counts() == Vector2i(2, 1), "folded, it counts buffs and debuffs %s" % _panel.counts())
	_panel._btn.pressed.emit()
	_look()
	var t := _text()
	_expect(_panel.open and t.contains("파티 전체|▲ 방어력 +15% 6초"), "a party buff is listed once: " + t)
	_expect(t.contains("가렌|▲ 받는 피해 -40% 4초"), "a member's own buff is under the name")
	_expect(t.contains("▼ 이동 속도 -40% 3초"), "a debuff is marked")
	_expect(not t.contains("세이라"), "a member with only party effects has no heading")
	tank._tick_skill_state(1.5)
	_look()
	_expect(_text().contains("▲ 받는 피해 -40% 3초"), "the time counts down")
	tank._tick_skill_state(9.0)
	dps.clear_move_slow()
	_look()
	_expect(not _text().contains("받는 피해") and not _text().contains("▼"), "ended effects leave")

	_calm()
	dps.apply_aspd_slow(0.8, 2.0)
	dps.apply_atk_debuff(0.1, 3.0)
	dps.apply_socket_dot(3.0, 4.0)
	dps.apply_stun(1.0)
	dps.apply_socket_regen(0.01, 4.0)
	dps.apply_item_buff("item_invuln", 10.0, {"atk_bonus": 1.0, "invuln": true})
	dps._barrier = 66.0
	dps._barrier_t = 5.0
	_look()
	t = _text()
	for want in ["▼ 기절 1초", "▼ 공격 속도 -20% 2초", "▼ 공격력 -10% 3초", "▼ 지속 피해 4초", "▲ 지속 회복 4초", "▲ 보호막 66 5초", "▲ 무적 10초", "▲ 공격력 +100% 10초"]:
		_expect(t.contains(want), want)

	_calm()
	for a in _combat.get_allies():
		a.set_lord_aura({"atk": 0.2, "def": 0.06})
	_look()
	_expect(_text().contains("▲ 공격력 +20% 상시") and _text().contains("▲ 방어력 +6% 상시"), "the lord's aura lasts: " + _text())
	_ally("lord").cast_skill_now("SK_LRD_002")
	_look()
	t = _text()
	_expect(t.contains("방어력 +15% 6초") and not t.contains("방어력 +6%"), "the weaker of aura and command is left out: " + t)
	_ally("lord")._die()
	for a in _combat.get_allies():
		a.set_lord_aura({})
	_look()
	_expect(not _text().contains("상시") and not _text().contains("아렌"), "the aura goes with the fallen lord")

	_panel.floor_y = _panel.position.y + 90.0
	dps.apply_move_slow(0.6, 3.0)
	_panel._lay_out()
	_expect(_panel.lines().size() <= 5, "a short screen trims the list")
	_expect(_panel.get_global_rect().end.y <= _combat._ui._bottom_row.position.y, "it stays above the log")

	## Siege boss battles go without.
	current_scene.queue_free()
	await process_frame
	for key in ["hunt_id", "dungeon_id", "special_encounter_id", "mission_quest_id"]:
		root.set_meta(key, "")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("castle_id", "eldria")
	root.set_meta("siege_boss_id", "gorgon")
	var siege: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(siege)
	await process_frame
	await process_frame
	_expect(siege.is_siege_combat() and siege._ui._status_panel == null, "no panel in a siege")
	print("=== STATUS PANEL RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _ally(job: String):
	for a in _combat.get_allies():
		if a.job == job:
			return a
	return null


func _calm() -> void:
	_combat.set_process(false)
	if _combat.lord_command != null:
		_combat.lord_command.set_process(false)
		_combat.lord_command.set_physics_process(false)
	for who in _combat.get_allies() + _combat.get_enemies():
		who.set_physics_process(false)
		who._finish_attack_cycle()
		who._buffs.clear()
		who.set_lord_aura({})
		who._barrier = 0.0
		who._stun_t = 0.0
		who._aspd_slow_t = 0.0
		who._atk_debuff_t = 0.0
		who._socket_dot_t = 0.0
		who._socket_regen_t = 0.0
		who.clear_move_slow()
		who.clear_skill_cooldowns()
		who.mp = who.mp_max
	_look()


func _look() -> void:
	_panel.refresh(_combat.get_allies(), _combat.lord_command)


func _text() -> String:
	var out: Array = []
	for l in _panel.lines():
		out.append(l.head if l.has("head") else (l.none if l.has("none") else "%s %s" % [l.text, l.time]))
	return "|".join(out)
