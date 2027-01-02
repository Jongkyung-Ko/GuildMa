extends SceneTree

## PC guild menu: same frame on every page, 마을로 at the bottom, live status,
## and the short 844×390 menu keeps its own layout. Not a visual PASS.
## Set OUT_DIR to also save screenshots.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_guild_menu_pc.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(name: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failed += 1


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var out := OS.get_environment("OUT_DIR")
	for sz in [Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(1920, 945), Vector2i(1794, 876), Vector2i(844, 390)]:
		root.get_window().size = sz
		await _frames(3)
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _frames(16)
		var hall := current_scene
		var dense: bool = not hall.call("_use_pc_menu")
		_check("%s compact menu only on the short window" % sz, dense == (sz.y == 390))
		var frame := Rect2()
		for mode in ["members", "party", "duty", "stats", "lord_skills"]:
			hall.call("_set_mode", mode)
			await _frames(14)
			if out != "" and DisplayServer.get_name() != "headless":
				root.get_texture().get_image().save_png(out.path_join("%s_%d.png" % [mode, sz.x]))
			var menu := hall.get("_formation_menu") as Control
			var rect := menu.get_global_rect()
			var buttons: Dictionary = hall.get("_formation_menu_buttons")
			var town: Rect2 = buttons["facility"].get_global_rect()
			var last: Rect2 = buttons["lord_skills"].get_global_rect()
			_check("%s %s menu inside window" % [sz, mode], root.get_visible_rect().encloses(rect) and rect.encloses(town))
			if dense:
				_check("%s %s town follows the tabs, no status" % [sz, mode], town.position.y - last.end.y < 12.0 and not _status(buttons, "members").visible)
				continue
			if mode == "members":
				frame = rect
			_check("%s %s same menu frame" % [sz, mode], rect.is_equal_approx(frame))
			_check("%s %s town at the bottom" % [sz, mode], rect.end.y - town.end.y < 14.0 and town.position.y - last.end.y > 60.0)
			for mid in buttons:
				var row := buttons[mid].get_node("Row") as Control
				var need: float = row.offset_left + row.get_combined_minimum_size().x
				_check("%s %s/%s text fits" % [sz, mode, mid], need <= buttons[mid].size.x)
		if dense:
			continue
		hall.call("_set_mode", "members")
		var btns: Dictionary = hall.get("_formation_menu_buttons")
		var parties: Array = gs.get("guild_party_list")
		_check("%s status starts idle: %s" % [sz, _status(btns, "duty").text], _status(btns, "duty").text == "진행 0 / %d" % (parties.size() - 1))
		var other: Dictionary = {}
		for p in parties:
			if str(p.get("id", "")) != str(gs.get("expedition_party_id")) and not p.get("member_ids", []).is_empty():
				other = p
				break
		## The clock keeps ticking, so leave time on the duty or it resolves at once.
		other["duty_left_min"] = 9999
		other["duty_status"] = "running"
		gs.emit_signal("state_changed")
		await _frames(3)
		_check("%s status follows a running duty: %s" % [sz, _status(btns, "duty").text], _status(btns, "duty").text.begins_with("진행 1 / "))
		other["duty_status"] = "idle"
		gs.emit_signal("state_changed")
	print("=== validate_guild_menu_pc fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _status(buttons: Dictionary, mid: String) -> Label:
	return buttons[mid].get_node("Row/Texts/Status") as Label


func _frames(n: int) -> void:
	for _i in n:
		await process_frame
