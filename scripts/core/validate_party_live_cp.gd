extends SceneTree

## Live party CP while editing a formation.
## godot4 --headless --path . -s res://scripts/core/validate_party_live_cp.gd

var _failed := 0
var _passed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _wait(frames: int = 5) -> void:
	for _i in frames:
		await process_frame


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var found := _find_hall(c)
		if found:
			return found
	return null


func _click(control: Control) -> void:
	var pos: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		Input.parse_input_event(event)
		await process_frame
	await _wait(3)


func _expect(panel: Node, message: String) -> void:
	var draft: Array = []
	for id in panel.get("_draft_ids"):
		if str(id) != "":
			draft.append(str(id))
	var cp := int(gs.call("compute_party_combat_power", draft).get("party_cp", 0))
	var saved := int(gs.call("compute_party_combat_power", gs.call("get_guild_party", str(panel.get("party_kind")))).get("party_cp", 0))
	var live := panel.find_child("FormationLiveCP", true, false) as Label
	var delta := panel.find_child("FormationLiveCPDelta", true, false) as Label
	var summary := panel.get("_lbl_cp") as Label
	var formatted := str(gs.call("format_combat_power", cp))
	var ok := live != null and live.is_visible_in_tree() and live.text == "파티 CP %s" % formatted
	if summary != null and is_instance_valid(summary):
		ok = ok and summary.text == formatted
	if delta == null:
		ok = false
	elif cp == saved:
		ok = ok and not delta.visible
	else:
		var expected := "(%s%s)" % ["+" if cp > saved else "-", str(gs.call("format_combat_power", absi(cp - saved)))]
		ok = ok and delta.visible and delta.text == expected
	if ok:
		var viewport := root.get_visible_rect()
		ok = viewport.encloses(live.get_global_rect())
	_check(ok, "%s (CP %d, saved %d, shown %s)" % [message, cp, saved, live.text if live else "none"])


func _run() -> void:
	gs = root.get_node("/root/GameState")
	for spec in [{"tag": "844x390", "size": Vector2i(844, 390)}, {"tag": "1366x768", "size": Vector2i(1366, 768)}]:
		var tag: String = spec["tag"]
		gs.call("new_game")
		gs.set("is_playing", false)
		root.get_window().size = spec["size"]
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await _wait()
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _wait(12)
		var hall := _find_hall(root)
		_check(hall != null, tag + " guild hall loaded")
		if hall == null:
			break
		var pid := str(gs.get("expedition_party_id"))
		hall.call("_open_formation", pid)
		await _wait(10)
		var panel: Node = hall.get("_formation")
		_expect(panel, tag + " initial CP")

		var slot := panel.find_child("PartySlot5", true, false)
		var remove := slot.find_child("RemoveMemberButton", true, false) as Button
		var removed := str((panel.get("_draft_ids") as Array)[4])
		if DisplayServer.get_name() == "headless":
			remove.pressed.emit()
		else:
			await _click(remove)
		await _wait()
		_check(not (panel.get("_draft_ids") as Array).has(removed), tag + " member removed")
		_check((gs.call("get_guild_party", pid) as Array).has(removed), tag + " removal is still an unsaved draft")
		_expect(panel, tag + " CP decreases before saving")

		var card: Control = null
		for c in panel.find_child("MemberCards", true, false).get_children():
			if str(c.get_meta("member_id", "")) == removed:
				card = c
		var card_button: Button = null
		if card:
			for child in card.get_children():
				if child is Button:
					card_button = child
		_check(card_button != null, tag + " member card exists")
		if card_button:
			card_button.pressed.emit()
		await _wait()
		_expect(panel, tag + " CP increases when member is added")

		panel.call("_on_clear_all")
		_expect(panel, tag + " empty draft shows zero")
		panel.call("_on_card_pressed", removed)
		_expect(panel, tag + " one member")
		panel.call("_on_confirm")
		await _wait()
		_expect(panel, tag + " saving clears the difference")

		var member: Dictionary = gs.call("get_member_by_id", removed)
		var before := (panel.find_child("FormationLiveCP", true, false) as Label).text
		member["level"] = int(member.get("level", 1)) + 20
		member["str"] = int(member.get("str", 5)) + 50
		member["int"] = int(member.get("int", 5)) + 50
		member["agi"] = int(member.get("agi", 5)) + 50
		member["wis"] = int(member.get("wis", 5)) + 50
		gs.emit_signal("state_changed")
		await _wait()
		_expect(panel, tag + " state change updates CP")
		_check((panel.find_child("FormationLiveCP", true, false) as Label).text != before, tag + " increased stats change displayed CP")
		for c in panel.find_child("MemberCards", true, false).get_children():
			if str(c.get_meta("member_id", "")) == removed:
				var label := c.find_child("MemberCP", true, false) as Label
				var expected_card := "CP %s" % str(gs.call("format_combat_power", int(gs.call("get_member_combat_power_value", member))))
				_check(label != null and label.text == expected_card, tag + " member card CP updates")

		for other in gs.call("list_guild_party_ids"):
			if str(other) != pid:
				panel.call("_switch_kind", str(other))
				await _wait()
				_expect(panel, tag + " switching parties updates CP")
				break

		panel.call("_switch_kind", pid)
		panel.call("_on_fill_party")
		await _wait()
		_expect(panel, tag + " automatic assignment updates CP")

	print("=== PARTY LIVE CP: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
