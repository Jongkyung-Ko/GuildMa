extends SceneTree

## Partial parties block new parties; even duty distribution skips partial and empty parties.
## godot4 --headless --path . -s res://scripts/core/validate_party_creation_limit.gd
## Optional: OUT_DIR=/path for full-screen captures when running with a display.

var _failed := 0
var _passed := 0
var gs: Node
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


func _parties() -> Array:
	return gs.get("guild_party_list")


func _party(pid: String) -> Dictionary:
	for p in _parties():
		if str(p["id"]) == pid:
			return p
	return {}


func _setup(extra: int = 0) -> void:
	gs.call("new_game")
	gs.set("gold", 999999)
	var members: Array = gs.get("members")
	var base: Dictionary = (members[1] as Dictionary).duplicate(true)
	var n := 0
	while members.size() < 47 + extra:
		n += 1
		var m := base.duplicate(true)
		m["id"] = "limit_%d" % n
		m["name"] = "신입%d" % n
		m["job"] = ["tank", "dps", "healer", "mage"][n % 4]
		members.append(m)
	while members.size() > 47 + extra:
		members.pop_back()
	var lord := ""
	var others: Array = []
	for m in members:
		m["injured"] = false
		if str(m.get("job", "")) == "lord" and lord == "":
			lord = str(m["id"])
		else:
			others.append(str(m["id"]))
	var all: Array = [lord] + others
	var parties: Array = []
	var k := 0
	for i in 10:
		var p: Dictionary = gs.call("_blank_party", "p%d" % (i + 1))
		var count := 5 if i < 9 else 2
		p["member_ids"] = all.slice(k, k + count)
		k += count
		parties.append(p)
	gs.set("guild_party_list", parties)
	gs.set("expedition_party_id", "p1")


func _select_new(panel: Node) -> void:
	var opt := panel.find_child("PartyKindOption", true, false) as OptionButton
	for i in opt.item_count:
		if str(opt.get_item_metadata(i)) == "new":
			opt.select(i)
			opt.item_selected.emit(i)
			return


func _click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	var pos: Vector2 = root.get_final_transform() * center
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
	if img != null and not img.is_empty():
		img.save_png(_out.path_join(name + ".png"))
		print("saved ", _out.path_join(name + ".png"))


func _run() -> void:
	gs = root.get_node("/root/GameState")
	_out = OS.get_environment("OUT_DIR")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	for spec in [{"tag": "844x390", "size": Vector2i(844, 390)}, {"tag": "1366x768", "size": Vector2i(1366, 768)}]:
		var tag: String = spec["tag"]
		_setup()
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

		hall.call("_open_formation", "p10")
		await _wait()
		var panel: Node = hall.get("_formation")
		_select_new(panel)
		await _wait()
		_check(_parties().size() == 10, tag + " tenth party with two members blocks eleventh party")
		_check(str(panel.get("party_kind")) == "p10" and (panel.get("_draft_ids") as Array).size() == 2, tag + " blocked creation preserves current party")
		var opt := panel.find_child("PartyKindOption", true, false) as OptionButton
		_check(str(opt.get_item_metadata(opt.selected)) == "p10", tag + " dropdown restores current selection")
		await _capture("blocked_creation_" + tag)

		panel.call("_switch_kind", "p2")
		_select_new(panel)
		_check(_parties().size() == 10, tag + " adding from a full party still checks every other party")
		_check(str(gs.call("create_guild_party", false)) == "" and _parties().size() == 10, tag + " game state blocks partial-party creation")

		# An earlier partial party also blocks creation.
		var moved: String = str((_party("p3")["member_ids"] as Array).pop_back())
		(_party("p10")["member_ids"] as Array).append(moved)
		panel.call("setup", "p10")
		_select_new(panel)
		_check(_parties().size() == 10, tag + " earlier partial party blocks creation")
		(_party("p10")["member_ids"] as Array).erase(moved)
		(_party("p3")["member_ids"] as Array).append(moved)

		# Existing saves may already contain an extra empty party.
		_parties().append(gs.call("_blank_party", "p11"))
		gs.call("save_game")
		_check(bool(gs.call("load_game")), tag + " load save with partial and empty parties")
		hall.call("_open_duty_panel")
		await _wait()
		var duty: Node = hall.get("_duty_panel")
		var changes := {"count": 0}
		var listener := func(): changes["count"] = int(changes["count"]) + 1
		gs.connect("state_changed", listener)
		var button := duty.find_child("DutyEvenButton", true, false) as Button
		# Pause the clock so only the distribution itself changes state.
		var was_playing := bool(gs.get("is_playing"))
		gs.set("is_playing", false)
		var started_at := Time.get_ticks_msec()
		if DisplayServer.get_name() == "headless":
			button.pressed.emit()
		else:
			await _click(button)
		print("distribution ms ", Time.get_ticks_msec() - started_at)
		gs.disconnect("state_changed", listener)
		gs.set("is_playing", was_playing)
		await _wait()

		var running := 0
		for i in range(2, 10):
			var p := _party("p%d" % i)
			if str(p["duty_status"]) == "running" and bool(p["duty_repeat"]):
				running += 1
		_check(running == 8, tag + " even distribution starts all eight eligible parties")
		_check(str(_party("p10")["duty_status"]) == "idle" and str(_party("p11")["duty_status"]) == "idle", tag + " partial and empty parties remain idle")
		_check(int(changes["count"]) == 1, tag + " distribution refreshes state once")
		var tenth := duty.find_child("DutyCard_p2", true, false)
		_check(tenth != null and (tenth.find_child("StopButton", true, false) as Button).disabled == false, tag + " duty panel shows started duties")
		await _capture("distributed_duties_" + tag)

		button = duty.find_child("DutyEvenButton", true, false) as Button
		button.pressed.emit()
		await _wait()
		_check(is_instance_valid(duty) and duty.is_inside_tree(), tag + " repeated distribution keeps duty panel")

		var stop := duty.find_child("DutyCard_p2", true, false).find_child("StopButton", true, false) as Button
		stop.pressed.emit()
		await _wait()
		_check(str(_party("p2")["duty_status"]) == "idle", tag + " stopping a duty still works")

		# Fill every party and allow one new party.
		_setup(3)
		var waiting: Array = gs.call("list_unassigned_members")
		for m in waiting:
			(_party("p10")["member_ids"] as Array).append(str(m["id"]))
		hall.call("_open_formation", "p10")
		await _wait()
		panel = hall.get("_formation")
		panel.call("setup", "p10")
		_check(_parties().size() == 10, tag + " opening full parties without recruits adds nothing")
		_select_new(panel)
		await _wait()
		_check(_parties().size() == 11 and str(panel.get("party_kind")) == "p11", tag + " new party allowed when all parties are full")
		_select_new(panel)
		_check(_parties().size() == 11, tag + " new empty party blocks another party")

	# Both automatic assignment actions fill existing seats before creating parties.
	for method in ["assign_unassigned_members_to_parties", "assign_unassigned_to_new_parties"]:
		_setup(2)
		_check(bool(gs.call(method, false)), method + " assigns remaining members")
		_check(_parties().size() == 10 and (_party("p10")["member_ids"] as Array).size() == 4, method + " fills the tenth party")

		_setup(5)
		_check(bool(gs.call(method, false)), method + " assigns overflow members")
		_check((_party("p10")["member_ids"] as Array).size() == 5 and _parties().size() == 11 and (_party("p11")["member_ids"] as Array).size() == 2, method + " creates one party for overflow")

		_setup(2)
		_party("p10")["duty_status"] = "running"
		gs.call(method, false)
		_check(_parties().size() == 10 and int(gs.call("unassigned_member_count")) == 2, method + " busy partial party does not create another party")

	print("=== PARTY CREATION LIMIT: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
