extends SceneTree

## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_guild_home_parties.gd

var _failed := 0
var _passed := 0
var _out := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", msg)
	else:
		_failed += 1
		printerr("FAIL: ", msg)


func _wait(n: int = 8) -> void:
	for _i in n:
		await process_frame


func _capture(name: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("saved ", _out.path_join(name + ".png"))


func _click(control: Control, relative: Vector2 = Vector2(0.5, 0.5)) -> void:
	var rect := control.get_global_rect()
	var pos := root.get_final_transform() * (rect.position + rect.size * relative)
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
	await _wait()


func _actors(hall: Node) -> Array:
	var out: Array = []
	var layer: Node = hall.get("_hall_layer")
	for c in layer.get_children():
		if c.has_meta("member_id"):
			out.append(str(c.get_meta("member_id")))
	out.sort()
	return out


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	var gs: Node = root.get_node("/root/GameState")
	for spec in [["844x390", Vector2i(844, 390)], ["1366x768", Vector2i(1366, 768)]]:
		var tag: String = spec[0]
		gs.call("new_game")
		root.get_window().size = spec[1]
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		await _wait(2)
		var hall: Node = load("res://scenes/facilities/guild_hall.tscn").instantiate()
		root.add_child(hall)
		await _wait(16)

		var members: Array = gs.get("members")
		var parties: Array = []
		for i in 6:
			var p: Dictionary = gs.call("_blank_party", "p%d" % (i + 1))
			var ids: Array = []
			if i < 5:
				for j in range(i * 3, mini(i * 3 + 3, members.size())):
					ids.append(str(members[j]["id"]))
			p["member_ids"] = ids
			parties.append(p)
		gs.set("guild_party_list", parties)
		gs.set("expedition_party_id", "p1")
		gs.call("_sync_hunt_in_party_flags")
		hall.call("_refresh_all")
		await _wait(12)

		var host: Container = hall.get("_party_host")
		var scroll: ScrollContainer = hall.get("_party_scroll")
		_check(host.get_child_count() == 6, tag + " all parties are listed")
		_check(str(host.get_child(0).get_meta("party_id")) == "p1", tag + " lord party is first")
		_check(gs.call("guild_party_label", "p1") == "군주파티", tag + " lord party name")
		var first := host.get_child(0) as Control
		var expected_w := (scroll.size.x - 24.0) / 4.0
		_check(absf(first.size.x - expected_w) <= 2.0, tag + " card keeps four-column width (%.1f / %.1f)" % [first.size.x, expected_w])
		var bar := scroll.get_h_scroll_bar()
		_check(bar.visible and bar.max_value > bar.page, tag + " horizontal scrollbar available")
		var expected: Array = gs.call("get_guild_party", "p1")
		expected.sort()
		_check(_actors(hall) == expected, tag + " initial hall shows lord party")
		await _capture("lord_" + tag)

		await _click(host.get_child(1) as Control, Vector2(0.5, 0.15))
		_check(str(hall.get("_hall_party_id")) == "p2", tag + " clicking card selects party")
		expected = gs.call("get_guild_party", "p2")
		expected.sort()
		_check(_actors(hall) == expected, tag + " selected party members appear in hall")
		var info := hall.find_child("SelectedPartyInfo", true, false)
		_check(info != null, tag + " selected party information appears")
		for actor in (hall.get("_hall_layer") as Node).get_children():
			if actor.has_meta("member_id"):
				var plate := actor.get_node("HallNameplate") as Control
				var sprite: AnimatedSprite2D = null
				for ch in actor.get_children():
					if ch is AnimatedSprite2D:
						sprite = ch
				_check(sprite != null and plate.position.y >= sprite.position.y, tag + " name is below character")
		await _capture("selected_" + tag)

		var third := host.get_child(2) as Control
		var third_rect := third.get_global_rect()
		var third_pos := root.get_final_transform() * (third_rect.position + third_rect.size * Vector2(0.5, 0.15))
		var move := InputEventMouseMotion.new()
		move.position = third_pos
		move.global_position = third_pos
		Input.parse_input_event(move)
		await process_frame
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = third_pos
			ev.global_position = third_pos
			Input.parse_input_event(ev)
			await process_frame
			if pressed:
				hall.call("_refresh_party_cards")
				await _wait(3)
		await _wait()
		_check(str(hall.get("_hall_party_id")) == "p3", tag + " click survives card refresh")

		var original: Array = (parties[0]["member_ids"] as Array).duplicate()
		var full: Array = original.duplicate()
		full.append(parties[2]["member_ids"][0])
		full.append(parties[2]["member_ids"][1])
		var removed: Array = parties[2]["member_ids"].slice(0, 2)
		parties[2]["member_ids"] = parties[2]["member_ids"].slice(2)
		parties[0]["member_ids"] = full
		hall.call("_select_hall_party", "p1")
		hall.call("_refresh_all")
		await _wait()
		_check(_actors(hall).size() == 5, tag + " full party shows five members")
		await _capture("full_" + tag)
		parties[0]["member_ids"] = original
		parties[2]["member_ids"] = removed + parties[2]["member_ids"]
		hall.call("_refresh_all")
		await _wait()

		scroll.scroll_horizontal = int(bar.max_value)
		await _wait()
		var last := host.get_child(5) as Control
		var last_rect := last.get_global_rect()
		var scroll_rect := scroll.get_global_rect()
		_check(last_rect.end.x <= scroll_rect.end.x + 2.0 and last_rect.position.x >= scroll_rect.position.x - 2.0, tag + " last party reachable by scrolling")
		await _click(last, Vector2(0.5, 0.15))
		_check(str(hall.get("_hall_party_id")) == "p6" and _actors(hall).is_empty(), tag + " empty party selection clears hall")
		await _capture("empty_" + tag)
		var saved_scroll := scroll.scroll_horizontal
		hall.call("_refresh_all")
		await _wait()
		_check(absi(scroll.scroll_horizontal - saved_scroll) <= 1, tag + " refresh preserves scroll position")

		scroll.scroll_horizontal = int(bar.max_value)
		await _wait()
		await _click(host.get_child(4) as Control, Vector2(0.5, 0.5))
		_check(str(hall.get("_hall_party_id")) == "p5", tag + " clicking portrait selects party")
		await _capture("scrolled_" + tag)

		hall.call("_open_formation", "p1")
		await _wait(12)
		var panel: Node = hall.get("_formation")
		var filter := panel.find_child("OutsidePartyButton", true, false) as Button
		_check(filter.text == "미배정 인원", tag + " unassigned filter label")
		await _click(filter)
		var shown: Array = []
		for card in panel.find_child("MemberCards", true, false).get_children():
			shown.append(str(card.get_meta("member_id")))
		var unassigned: Array = []
		for m in gs.call("list_unassigned_members"):
			unassigned.append(str(m["id"]))
		shown.sort()
		unassigned.sort()
		_check(not shown.is_empty() and shown == unassigned, tag + " filter shows exactly unassigned members")

		panel.call("_switch_kind", "p2")
		await _wait()
		var duty := panel.find_child("DutyOption", true, false) as OptionButton
		var has_defend := false
		for i in duty.item_count:
			if str(duty.get_item_metadata(i)) == "defend":
				has_defend = true
		_check(not has_defend and duty.item_count == 5, tag + " formation duty list excludes defense")
		_check(not bool(gs.call("set_party_duty", "p2", "defend", "guild")), tag + " defense duty cannot be assigned")
		await _capture("formation_" + tag)

		var saved: Dictionary = (gs.get("guild_party_list") as Array)[1]
		saved["duty"] = "defend"
		saved["duty_status"] = "running"
		saved["duty_repeat"] = true
		gs.call("save_game")
		gs.call("load_game")
		var loaded: Dictionary = (gs.get("guild_party_list") as Array)[1]
		_check(str(loaded["duty"]) == "" and str(loaded["duty_status"]) == "idle" and (loaded["member_ids"] as Array).size() == 3, tag + " saved defense duty returns party to standby")

		hall.queue_free()
		await _wait(3)
	print("=== GUILD HOME PARTIES: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
