extends SceneTree

## Hunt battle result card: gold, EXP, items, level-up, then 계속 reveals travel.
## godot4 --headless --path . -s res://scripts/core/validate_hunt_battle_result.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: ", msg)


func _run() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("/root/GameState")
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if gs == null or sr == null:
		print("FAIL: missing autoloads")
		quit(1)
		return

	gs.call("new_game")
	for m in gs.members:
		if str(m.get("id", "")) == "m_lord":
			m["exp"] = 99
	var catalog: Dictionary = gs.hunt_catalog
	for h in catalog.get("hunts", []):
		if typeof(h) == TYPE_DICTIONARY and str(h.get("id", "")) == "beginner_forest":
			var table: Dictionary = h.get("reward_table", {})
			table["material_chance"] = 1.0
			h["reward_table"] = table

	sr.call("go_hunt", "beginner_forest", true)
	var combat: Node = null
	for _i in 40:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("get_battle_result") and combat.has_method("get_enemies"):
			break
	if combat == null or not combat.has_method("is_hunt_combat") or not bool(combat.is_hunt_combat()):
		_fail("hunt combat did not start")
		quit(1)
		return
	_pass("hunt combat started")

	var guard := 0
	while str(combat.get_phase_name()) == "fighting" and guard < 40:
		guard += 1
		var living := 0
		for e in combat.get_enemies():
			if e != null and is_instance_valid(e) and not bool(e.is_dead):
				living += 1
				e.take_damage(999999.0, null, {"heavy": true})
		if living == 0:
			for _f in 8:
				await process_frame
		else:
			await process_frame
	if str(combat.get_phase_name()) != "victory":
		_fail("fight did not reach victory (phase=%s)" % str(combat.get_phase_name()))
		quit(1)
		return
	_pass("room cleared")

	var result: Dictionary = combat.get_battle_result()
	if str(result.get("outcome", "")) != "victory":
		_fail("result outcome %s" % str(result.get("outcome", "")))
	elif int(result.get("gold", 0)) <= 0 or int(result.get("exp", 0)) <= 0:
		_fail("expected gold and exp, got %s" % str(result))
	else:
		_pass("gold +%d exp +%d" % [int(result.get("gold", 0)), int(result.get("exp", 0))])

	var items = result.get("items", {})
	if typeof(items) != TYPE_DICTIONARY or items.is_empty():
		_fail("expected a material drop")
	else:
		_pass("items %s" % str(items))

	var lord_up := false
	for entry in result.get("members", []):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == "m_lord" and bool(entry.get("leveled_up", false)):
			lord_up = true
			_pass("lord %s Lv.%d → Lv.%d" % [entry.get("name"), entry.get("level_before"), entry.get("level_after")])
	if not lord_up:
		_fail("lord did not level up: %s" % str(result.get("members", [])))

	if not bool(combat.is_battle_result_open()):
		_fail("result card flag closed")
	## The card opens once the last foe has fallen.
	while combat.is_last_blow_playing():
		await process_frame
	await process_frame
	var ui := combat.get_node_or_null("UILayer")
	var card := ui.get_node_or_null("HuntBattleResult") if ui != null else null
	if card == null or not card.visible:
		_fail("result card not visible")
	else:
		_pass("result card visible")
		var title_ok := _tree_has_text(card, "전투 결과")
		var up_ok := _tree_has_text(card, "레벨 업")
		if not title_ok or not up_ok:
			_fail("card text missing title=%s levelup=%s" % [title_ok, up_ok])
		else:
			_pass("card shows title and level-up")
		if _tree_has_text(card, "hide_wolf") or _tree_has_text(card, "wood_oak"):
			_fail("card shows a raw item id")
		else:
			_pass("item names are readable")

	var pad := ui.get_node_or_null("HuntDirectionPad") if ui != null else null
	# Pad node name may differ. Search by script method.
	if pad == null and ui != null:
		pad = _find_dir_pad(ui)
	if pad != null and pad.visible:
		_fail("direction pad visible under the result card")
	else:
		_pass("direction pad hidden while the result is open")

	var cont := _find_button(card, "계속") if card != null else null
	if cont == null:
		_fail("continue button missing")
	else:
		cont.pressed.emit()
		await process_frame
		await process_frame
		if bool(combat.is_battle_result_open()):
			_fail("result stayed open after 계속")
		elif card.visible:
			_fail("card stayed visible after 계속")
		else:
			_pass("계속 closes the result")
		if pad != null and pad.has_method("refresh") and not pad.visible:
			_fail("direction pad still hidden after 계속")
		elif pad != null:
			_pass("direction pad shown after 계속")

	print("=== hunt battle result: %s ===" % ("FAIL" if _failed else "PASS"))
	quit(_failed)


func _tree_has_text(n: Node, text: String) -> bool:
	if n is Label and str((n as Label).text).find(text) >= 0:
		return true
	for c in n.get_children():
		if _tree_has_text(c, text):
			return true
	return false


func _find_button(n: Node, text: String) -> Button:
	if n is Button and str((n as Button).text) == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null


func _find_dir_pad(n: Node) -> Node:
	if n.has_method("travel_dir") or (n.get_script() != null and str(n.get_script().resource_path).ends_with("hunt_direction_pad.gd")):
		return n
	for c in n.get_children():
		var found := _find_dir_pad(c)
		if found != null:
			return found
	return null
