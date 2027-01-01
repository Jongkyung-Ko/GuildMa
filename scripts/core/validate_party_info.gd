extends SceneTree

## Town party bar: slow blink until a result is read, and the info popup of busy parties.
## Needs a display: OUT_DIR=/tmp/party-info xvfb-run -a godot4 --path . --display-driver x11 -s res://scripts/core/validate_party_info.gd

var _out := "/tmp/party-info"
var _fails := 0
var _gs: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("OUT_DIR") != "":
		_out = OS.get_environment("OUT_DIR")
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = root.get_node("/root/GameState")
	_gs.call("new_game")
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	DisplayServer.window_set_position(Vector2i.ZERO) ## The pointer cannot leave the screen.
	root.get_node("/root/UIStyle").call("_apply_display_adapt")
	var ids: Array = _gs.call("list_guild_party_ids")
	var busy := str(ids[1])
	var other := str(ids[2])
	_gs.call("set_party_duty", busy, "hunt", "beginner_forest", "elderwood")
	_gs.call("start_party_duty", busy)
	_gs.call("advance_game_minutes", 200)
	change_scene_to_file("res://scenes/town/town.tscn")
	await _wait(1.0)
	var town := current_scene
	var popup: Control = town.get("_party_info")
	_point_at(Vector2(640, 300))
	await _wait(0.2)
	_check(not popup.visible, "no popup away from the bar")
	_point_at(_cell(busy).get_global_rect().get_center())
	await _wait(0.2)
	_check(popup.visible, "popup opens on a running party")
	var party: Dictionary = _gs.call("_party_by_id", busy)
	var chance: float = _gs.call("party_duty_success_chance", party)
	_check(_has(popup, "%d%%" % roundi(chance * 100.0)), "popup shows the real chance %d%%" % roundi(chance * 100.0))
	_check(_has(popup, _gs.call("time_text_after", int(party["duty_left_min"]))), "popup shows the finish time")
	_check(Rect2(Vector2.ZERO, town.size).encloses(popup.get_rect()), "popup stays on screen")
	await _shot("popup_duty")
	var gone := 0
	for i in 40:
		await _wait(0.05)
		gone += int(not popup.visible)
	_check(gone == 0, "popup stays open while the cells are rebuilt")
	var save := load("res://scripts/ui/save_slot_panel.gd").open(town, "save") as Control
	for i in 4: ## Counted in frames, because a slow renderer draws few of them.
		await process_frame
	_check(not popup.visible, "no popup under the save window")
	save.free()
	await _wait(0.1)
	(party["member_ids"] as Array).any(func(id): _gs.call("get_member_by_id", id)["injured"] = true; return true)
	_gs.call("advance_game_minutes", 1)
	await _wait(0.2)
	await _shot("popup_injured")
	_point_at(_cell(str(ids[0])).get_global_rect().get_center())
	await _wait(0.2)
	_check(popup.visible, "popup opens on the lord's party in town")
	_point_at(_cell(other).get_global_rect().get_center())
	await _wait(0.2)
	_check(popup.visible and _has(popup, "대기 · 맡은 업무 없음"), "popup opens on a party that stands by")
	_check(popup.find_children("*", "TextureRect", true, false).size() == (_gs.call("get_guild_party", other) as Array).size(), "it shows every member")
	await _shot("popup_standby")

	var due: String = _gs.call("time_text_after", int(party["duty_left_min"]))
	_gs.set("duty_force_success", 1)
	_gs.call("advance_game_minutes", int(party["duty_left_min"]))
	_check(_gs.call("time_text") == due, "finish time was right: %s" % due)
	await _wait(0.2)
	var low := 9.0
	var high := 0.0
	for i in 60:
		await _wait(0.05)
		low = minf(low, _green(busy))
		high = maxf(high, _green(busy))
	for shot in ["blink_low", "blink_high"]:
		for i in 200:
			await process_frame
			if absf(_green(busy) - (low if shot == "blink_low" else high)) < 0.012:
				break
		await _shot(shot)
	_check(high - low > 0.15, "unread result blinks (%.2f–%.2f)" % [low, high])
	_point_at(_cell(busy).get_global_rect().get_center())
	await _wait(0.2)
	_check(popup.visible, "popup opens on a finished party")
	_gs.call("heal_all_injured")
	(_cell(busy) as Button).pressed.emit()
	await _wait(1.5)
	await _shot("result_next")
	var repeat_b := town.find_child("DutyResultRepeat", true, false) as Button
	_check(repeat_b != null and not repeat_b.disabled, "result offers to repeat the duty")
	var pick := town.find_child("DutyResultChoice", true, false) as OptionButton
	_check(pick.get_item_text(pick.selected).begins_with("던전"), "result offers another duty: %s" % pick.get_item_text(pick.selected))
	repeat_b.pressed.emit()
	await _wait(0.2)
	_check(str(party["duty_status"]) == "running" and bool(party["duty_repeat"]) and not (town.get("_duty_result") as Control).visible, "repeat starts the same duty again")
	_gs.call("set_party_duty_repeat", busy, false)
	_gs.call("advance_game_minutes", int(party["duty_left_min"]))
	await _wait(0.2)
	(_cell(busy) as Button).pressed.emit()
	await _wait(0.3)
	(town.find_child("DutyResultAssign", true, false) as Button).pressed.emit()
	await _wait(0.2)
	_check(str(party["duty"]) == "dungeon" and str(party["duty_status"]) == "running", "another duty starts from the result")
	_gs.call("advance_game_minutes", int(party["duty_left_min"]))
	await _wait(0.2)
	(_cell(busy) as Button).pressed.emit()
	await _wait(0.3)
	(town.find_child("DutyResultClose", true, false) as Button).pressed.emit()
	await _wait(0.3)
	var before: Color = (_cell(busy).get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	await _wait(0.7)
	_check((_cell(busy).get_theme_stylebox("normal") as StyleBoxFlat).bg_color == before, "blink stops after reading")
	await _shot("read")

	_gs.call("set_party_duty", other, "train", "", "elderwood")
	if _gs.call("start_party_training", other):
		await _wait(0.3)
		_point_at(_cell(other).get_global_rect().get_center())
		await _wait(0.2)
		_check(popup.visible, "popup opens on a training party")
		await _shot("popup_training")
	print("=== PARTY INFO: %s ===" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	quit(mini(_fails, 1))


func _green(pid: String) -> float:
	return (_cell(pid).get_theme_stylebox("normal") as StyleBoxFlat).bg_color.g


func _cell(pid: String) -> Control:
	return current_scene.find_child("PartyStatus_%s" % pid, true, false)


func _has(node: Node, text: String) -> bool:
	return node.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text)


## Moves the real pointer, because the popup reads its position.
func _point_at(at: Vector2) -> void:
	Input.warp_mouse(root.get_final_transform() * at)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot])


func _check(ok: bool, what: String) -> void:
	print("OK: " if ok else "FAIL: ", what)
	if not ok:
		_fails += 1
