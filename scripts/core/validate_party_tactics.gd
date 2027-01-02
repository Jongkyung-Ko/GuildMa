extends SceneTree

## Party tactics: who can use them, what members do under them, saving, and when they end.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_party_tactics.gd
## CAPTURE_DIR with a real display also saves the menu, the battle and the formation screen.

var _failed := 0
var _gs: Node
var _combat: Node


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	_gs = root.get_node("/root/GameState")
	load("res://scripts/ui/tutorial_guide.gd").set_enabled(false)
	if OS.has_environment("CAPTURE_DIR"):
		root.size = Vector2i(1280, 800) if OS.get_environment("CAPTURE_SIZE") == "deck" else Vector2i(1920, 1080)
	_rules()
	_gs.new_game()
	_saving()
	_party(["tank", "rogue", "mage", "healer"])
	await _tank_push()
	await _focus_low()
	await _ends_and_returns()
	_party(["archer", "mage", "mage", "healer"])
	await _fire_run()
	await _formation()
	await _other_battles()
	print("=== PARTY TACTICS: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _rules() -> void:
	var need := func(id, kinds): return PartyTactics.block_reason(id, kinds)
	_expect(need.call("tank_push", ["lord", "dps"]) == "TACTIC_NEEDS_TANK" and need.call("tank_push", ["tank"]) == "", "tank push needs a tank")
	_expect(need.call("fire_run", ["mage", "dps", "healer"]) != "" and need.call("fire_run", ["mage", "archer"]) == "", "fire and run needs two mages or archers")
	_expect(need.call("focus_low", ["dps", "lord"]) != "" and need.call("focus_low", ["dps", "mage"]) == "", "focus down needs two DPS or mages")
	_expect(need.call("balanced", []) == "" and PartyTactics.valid("gone") == "balanced", "balanced is always open")


func _saving() -> void:
	_expect(_gs.party_tactic("p1") == "balanced", "a new party starts balanced")
	_gs.set_party_tactic("p1", "focus_low")
	_gs.guild_party_list[0]["tactic"] = "balanced"
	_gs.load_game(1)
	_expect(_gs.party_tactic("p1") == "focus_low", "the tactic is saved with the party")
	_gs.guild_party_list[0].erase("tactic")
	_gs.save_game()
	_gs.load_game(1)
	_expect(_gs.party_tactic("p1") == "balanced", "an older save starts balanced")


func _party(kinds: Array) -> void:
	_gs.new_game()
	var ids: Array = _gs.members.filter(func(m): return m["job"] == "lord").map(func(m): return m["id"])
	for k in kinds:
		var job: String = "dps" if k in ["archer", "rogue"] else k
		var m: Dictionary = _gs.members.filter(func(x): return x["job"] == job and not ids.has(x["id"]))[0]
		if job == "dps":
			m["sub_job"] = k
		ids.append(m["id"])
	_gs.set_guild_party("p1", ids)


func _fight(tactic: String) -> void:
	_gs.set_party_tactic("p1", tactic)
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	await process_frame
	await process_frame
	_combat = current_scene
	for e in _combat.get_enemies():
		e.hp_max = 100000.0
		e.hp = e.hp_max


func _ally(job: String):
	return _combat.get_allies().filter(func(a): return a.job == job)[0]


func _tank_push() -> void:
	await _fight("tank_push")
	_expect(_combat.get_party_tactic() == "tank_push", "the battle starts with the saved tactic")
	var tank = _ally("tank")
	var passed := 0
	for i in 600:
		await process_frame
		if _combat.tank_met_enemy:
			break
		for a in _combat.get_allies():
			var foe = _combat.nearest_foe(a.global_position)
			if a != tank and a.global_position.distance_to(foe.global_position) > a.attack_range \
					and a.global_position.x > tank.global_position.x + 10.0:
				passed += 1
	_expect(_combat.tank_met_enemy and passed == 0, "nobody passes the tank before he meets the enemy (%d frames)" % passed)
	_expect(str(tank._skill_ids_for_stance()[0]) == "SK_TNK_002", "the tank leads with taunt")
	await _shot("battle_tank_push", 90)
	var front = _combat.nearest_foe(tank.global_position)
	_expect(_ally("mage")._find_target() == front and _ally("healer")._find_target() == front, "the rear hits the enemy the tank faces")
	_combat.set_focus_enemy(_combat.get_enemies()[-1])
	_expect(_ally("dps")._find_target() == _combat.get_focus_enemy(), "the player's own focus target comes first")


func _focus_low() -> void:
	await _fight("focus_low")
	var foes: Array = _combat.get_enemies()
	for i in foes.size():
		foes[i].global_position = Vector2(600 + i * 30, 300)
		foes[i].hp = 50000.0 if i == 1 else 90000.0
	_combat._tactic_mark = null
	var targets: Array = _combat.get_allies().map(func(a): return a._find_target())
	_expect(targets.all(func(t): return t == foes[1]), "all hit the one with the least HP")
	foes[2].hp = 10.0
	_expect(_ally("dps")._find_target() == foes[1], "they stay on it until it falls")
	foes[1].take_damage(1000000.0)
	_expect(_ally("dps")._find_target() == foes[2], "then the next weakest")
	for i in 300:
		await process_frame
	var hits: Array = _combat.get_allies().map(func(a): return a.attacks_started)
	_expect(hits.min() > 0, "every member reaches the enemy %s" % [hits])
	await _shot("battle_focus_low", 1)


func _ends_and_returns() -> void:
	await _fight("tank_push")
	_ally("tank").take_damage(1000000.0)
	_expect(_combat.get_party_tactic() == "balanced" and _combat.get_log_text().contains("작전 중단"), "the tactic ends with the tank and says so")
	_combat.set_party_tactic("tank_push")
	_expect(_combat.get_party_tactic() == "balanced", "it cannot be picked without a tank")
	_combat._prep_allies_for_next_encounter()
	_expect(_combat.get_party_tactic() == "balanced", "the next battle goes without it while the tank is down")
	_combat.lord_revive("atk", _combat.get_allies().filter(func(a): return a.job == "tank")[0], 0.5)
	_expect(_combat.get_party_tactic() == "tank_push", "it returns when the tank gets back up")
	_combat.set_ally_stance(_ally("healer"), "heal_focus")
	_combat.set_party_tactic("focus_low")
	_expect(_combat.get_stance_for(_ally("healer")) == "heal_focus" and _gs.party_tactic("p1") == "tank_push", "picking one in battle keeps stances and the saved tactic")
	_combat.set_party_stance("retreat")
	var x: float = _ally("dps").global_position.x
	for i in 30:
		await process_frame
	_expect(_ally("dps").global_position.x < x, "retreat overrides the tactic")


## The same chase with and without the tactic: shots fired by mages and archers.
func _fire_run() -> void:
	var shots := {}
	for tactic in ["balanced", "fire_run"]:
		seed(7)
		await _fight(tactic)
		var run := 0
		var ranged: Array = _combat.get_allies().filter(func(a): return a.is_ranged_member() and a.job != "healer")
		for a in _combat.get_allies():
			a.hp_max = 100000.0
			a.hp = a.hp_max
		var cornered := 0
		for i in 900:
			await process_frame
			for a in ranged:
				run += int(a.velocity.length() > 20.0)
				var foe = _combat.nearest_foe(a.global_position)
				cornered += int(a.global_position.distance_to(foe.global_position) < 60.0)
			if i == 240:
				await _shot("battle_" + tactic, 1)
		shots[tactic] = ranged.reduce(func(sum, a): return sum + a.attacks_started, 0)
		print("%s: %d shots, on the move %d, enemy within 60px %d" % [tactic, shots[tactic], run, cornered])
		if tactic == "fire_run":
			_expect(run > 300 and shots[tactic] >= ranged.size() * 6, "ranged members shoot and keep moving")
	_expect(shots["fire_run"] >= shots["balanced"] * 0.85, "moving costs few shots")


func _formation() -> void:
	_gs.set_party_tactic("p1", "tank_push")
	root.get_node("/root/SceneRouter").go_facility("guild")
	await create_timer(0.5).timeout
	current_scene._set_mode("party")
	await create_timer(0.5).timeout
	var option := current_scene.find_child("PartyTacticOption", true, false) as OptionButton
	_expect(option != null and option.text == "작전: 탱커 푸쉬" and current_scene._formation._formation_hint.text.contains("탱커 필요"), "the formation screen shows a tactic the party cannot use")
	_expect(option.get_popup().is_item_disabled(1) and not option.get_popup().is_item_disabled(2), "its menu greys it out")
	await _shot("formation_blocked", 1)
	option.item_selected.emit(2)
	_expect(_gs.party_tactic("p1") == "fire_run" and option.text == "작전: 파이어 앤 런", "picking one there saves it")
	await _shot("formation", 1)
	option.show_popup()
	await _shot("formation_menu", 1)
	option.get_popup().hide()


func _other_battles() -> void:
	await _fight("fire_run")
	var button: Button = _combat._ui._tactic_btn
	_expect(button != null and button.text == "작전: 파이어 앤 런 ▼", "the bar shows the tactic")
	_combat._ui._open_tactic_menu()
	_expect(_combat._ui._tactic_menu.item_count == 4 and _combat._ui._tactic_menu.is_item_disabled(1), "its menu lists four, without the blocked one")
	await _shot("battle_menu", 1)
	_combat._ui._tactic_menu.id_pressed.emit(3)
	_expect(_combat.get_party_tactic() == "focus_low", "the menu changes the tactic")
	_combat._ui._tactic_menu.hide()
	_combat.siege_boss_id = "x"
	_combat.hunt_id = ""
	_combat._start_party_tactic()
	_expect(_combat.get_party_tactic() == "balanced", "a castle siege has no party tactics")


func _shot(tag: String, frames: int) -> void:
	for i in frames:
		await process_frame
	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "":
		return
	await create_timer(0.3).timeout
	await process_frame
	root.get_texture().get_image().save_png(dir.path_join(tag + ".png"))
