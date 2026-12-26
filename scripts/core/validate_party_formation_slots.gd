extends SceneTree

## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_party_formation_slots.gd

var _failed := 0
var _passed := 0
var _closed := 0
var _out := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _wait(frames: int = 6) -> void:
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


func _slot(panel: Node, index: int) -> Node:
	return panel.find_child("PartySlot%d" % (index + 1), true, false)


func _click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	var transform := root.get_final_transform()
	var pos := transform * center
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


func _capture(name: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and not img.is_empty(), "capture " + name)
	if img != null:
		img.save_png(_out.path_join(name + ".png"))
		print("saved ", _out.path_join(name + ".png"), " ", img.get_size())


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	var gs: Node = root.get_node("/root/GameState")
	for spec in [{"tag": "844x390", "size": Vector2i(844, 390)}, {"tag": "1366x768", "size": Vector2i(1366, 768)}]:
		gs.call("new_game")
		root.get_window().size = spec["size"]
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await _wait()
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _wait(12)
		var hall := _find_hall(root)
		_check(hall != null, "guild hall loaded")
		if hall == null:
			break

		var ids: Array = []
		for m in gs.get("members"):
			ids.append(str(m["id"]))
		var original := ids.slice(0, 5)
		gs.set("guild_party_list", [gs.call("_blank_party", "p1")])
		gs.set("expedition_party_id", "p1")
		gs.call("save_guild_party_formation", "p1", original)
		hall.call("_open_formation", "p1")
		await _wait(12)
		var panel: Control = hall.get("_formation")
		panel.connect("closed", func(): _closed += 1)
		# Opening the editor may pre-create one empty party; start this scenario without it.
		var parties_before: Array = gs.get("guild_party_list")
		gs.set("guild_party_list", [parties_before[0]])
		panel.call("_rebuild")
		await _wait()
		var tag: String = spec["tag"]

		_check(panel.get("_draft_ids") == original, tag + " initial formation")
		_check(gs.call("list_guild_party_ids").size() == 1, tag + " saving full party creates no extra party")
		await _capture("main_" + tag)

		var portrait: Control = _slot(panel, 0).find_child("PortraitFrame", true, false)
		await _click(portrait)
		_check(int(panel.get("_selected_slot")) == 0, tag + " first click selects member")
		_check((_slot(panel, 0).get_node("SelectionGlow") as Control).visible, tag + " selected portrait glows")
		_check(panel.get("_draft_ids") == original, tag + " selection keeps members")
		await _capture("selected_" + tag)

		await _click(_slot(panel, 0).find_child("PortraitFrame", true, false))
		_check(int(panel.get("_selected_slot")) == -1, tag + " clicking selected member cancels selection")

		await _click(_slot(panel, 0).find_child("PortraitFrame", true, false))
		await _click(_slot(panel, 4).find_child("PortraitFrame", true, false))
		var swapped: Array = original.duplicate()
		swapped[0] = original[4]
		swapped[4] = original[0]
		_check(panel.get("_draft_ids") == swapped, tag + " second click swaps members")
		_check(int(panel.get("_selected_slot")) == -1, tag + " swap clears selection")
		var policy := _slot(panel, 0).get_node("CombatPolicyOption") as OptionButton
		_check(str(policy.get_meta("member_id", "")) == str(swapped[0]), tag + " combat policy follows swapped member")

		var remove := _slot(panel, 1).get_node("RemoveMemberButton") as Button
		var frame := _slot(panel, 1).find_child("PortraitFrame", true, false) as Control
		_check(remove.visible and remove.get_global_rect().position.distance_to(frame.get_global_rect().position) < 2.0, tag + " X is at upper left of portrait")
		# Capture removal from the original arrangement for a direct visual comparison.
		panel.set("_draft_ids", original.duplicate())
		panel.call("_refresh_all")
		await _click(remove)
		var original_removed: Array = original.duplicate()
		original_removed[1] = ""
		_check(panel.get("_draft_ids") == original_removed, tag + " removal preserves original positions")
		await _capture("removed_" + tag)
		panel.set("_draft_ids", swapped.duplicate())
		panel.call("_refresh_all")
		await _wait()

		await _click(remove)
		var removed: Array = swapped.duplicate()
		removed[1] = ""
		_check(panel.get("_draft_ids") == removed, tag + " X clears only its slot")
		_check(not remove.visible, tag + " empty slot hides X")
		_check(not (gs.call("get_member_by_id", str(swapped[1])) as Dictionary).is_empty(), tag + " removed member remains in guild")
		_check(absf(remove.size.x - remove.size.y) < 1.0, tag + " X button is square (%s)" % str(remove.size))

		var before_close := _closed
		var done: Button = null
		for b in panel.find_children("*", "Button", true, false):
			if (b as Button).text == "편성 완료":
				done = b
		_check(done != null, tag + " save button exists")
		if done:
			await _click(done)
		_check(gs.call("get_guild_party_slots", "p1") == removed, tag + " save stores slot positions")
		_check((gs.call("get_guild_party", "p1") as Array).size() == 4, tag + " gameplay roster counts actual members")
		_check(gs.call("list_guild_party_ids").size() == 1, tag + " save creates no party")
		_check(panel.visible and _closed == before_close, tag + " save keeps formation screen open")

		_check(bool(gs.call("load_game")), tag + " load saved game")
		_check(gs.call("get_guild_party_slots", "p1") == removed, tag + " gaps survive reload")
		panel.call("setup", "p1")
		await _wait()
		gs.set("guild_party_list", [(gs.get("guild_party_list") as Array)[0]])
		panel.call("_rebuild")
		await _wait()
		_check(panel.get("_draft_ids") == removed, tag + " reopened formation shows gaps")

		panel.call("_on_slot_pressed", 0)
		panel.call("_on_slot_pressed", 1)
		var moved: Array = removed.duplicate()
		moved[1] = moved[0]
		moved[0] = ""
		_check(panel.get("_draft_ids") == moved, tag + " selected member can move into empty slot")
		panel.call("_toggle_draft", str(swapped[1]))
		_check(str(panel.get("_draft_ids")[0]) == str(swapped[1]), tag + " added member fills first empty slot")
		panel.call("_on_confirm")

		panel.call("_on_new_party")
		await _wait()
		var parties: Array = gs.call("list_guild_party_ids")
		_check(parties.size() == 2, tag + " new party created when none is empty")
		var empty_id := str(panel.get("party_kind"))
		panel.call("_on_new_party")
		panel.call("_on_new_party")
		await _wait()
		_check(gs.call("list_guild_party_ids").size() == 2, tag + " repeated creation blocked by empty party")
		var opt := panel.find_child("PartyKindOption", true, false) as OptionButton
		_check(str(opt.get_item_metadata(opt.selected)) == empty_id, tag + " dropdown still shows current party")

		panel.call("_switch_kind", "p1")
		panel.call("_on_slot_pressed", 0)
		panel.call("_on_slot_pressed", 1)
		var unsaved: Array = (panel.get("_draft_ids") as Array).duplicate()
		panel.call("_on_new_party")
		_check(gs.call("list_guild_party_ids").size() == 2, tag + " empty party elsewhere blocks creation")
		_check(panel.get("_draft_ids") == unsaved and str(panel.get("party_kind")) == "p1", tag + " blocked creation preserves current draft")

		panel.call("_switch_kind", empty_id)
		var unassigned: Array = gs.call("list_unassigned_members")
		if not unassigned.is_empty():
			panel.call("_toggle_draft", str(unassigned[0]["id"]))
			panel.call("_on_confirm")
			panel.call("_on_new_party")
			_check(gs.call("list_guild_party_ids").size() == 3, tag + " creation allowed after empty party is filled")

		# Transferring a member leaves a gap in the source party.
		var source: Array = gs.call("get_guild_party_slots", "p1")
		var target := str(gs.call("list_guild_party_ids").back())
		gs.call("save_guild_party_formation", target, [source[0]])
		var after: Array = gs.call("get_guild_party_slots", "p1")
		var expected := source.duplicate()
		expected[0] = ""
		_check(after == expected, tag + " transfer preserves other members' slots")

		# Legacy saves without formation_slots remain readable.
		var legacy: Array = [{"id": "p1", "member_ids": original}]
		gs.call("_load_guild_parties", {"guild_party_list": legacy})
		_check(gs.call("get_guild_party_slots", "p1") == original, tag + " legacy save loads")

	print("=== PARTY FORMATION SLOTS: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
