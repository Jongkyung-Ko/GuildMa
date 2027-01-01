extends SceneTree

## Party duty page: a card per party with its leader and strength, every control
## still working, the estimate matching what is charged. Not a visual PASS.
## Set OUT_DIR to save screenshots.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_party_duty_cards.gd

const SIZES := [Vector2i(1366, 768), Vector2i(1920, 945), Vector2i(844, 390)]

var _failed := 0
var _out := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", msg])
	if not ok:
		_failed += 1


func _wait(n: int = 6) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	if _out != "" and DisplayServer.get_name() != "headless":
		await _wait(4)
		root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _node(panel: Node, pid: String, name: String) -> Node:
	return panel.find_child("DutyCard_" + pid, true, false).find_child(name, true, false)


func _pick(panel: Node, pid: String, duty: String) -> void:
	var opt := _node(panel, pid, "DutyOption") as OptionButton
	for i in opt.item_count:
		if str(opt.get_item_metadata(i)) == duty:
			opt.select(i)
			opt.item_selected.emit(i)


func _run() -> void:
	_out = OS.get_environment("OUT_DIR")
	var gs: Node = root.get_node("/root/GameState")
	for sz in SIZES:
		gs.call("new_game")
		root.get_window().size = sz
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		await _wait(3)
		var tag := "%dx%d" % [sz.x, sz.y]
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _wait(16)
		var hall := current_scene
		gs.call("set_guild_party", "p4", ["m_theo", "m_nia"])
		hall.call("_set_mode", "duty")
		await _wait(12)
		var panel: Control = hall.get("_duty_panel")
		var list := panel.find_child("DutyPartyList", true, false) as GridContainer
		_check(list != null and list.columns == 2 and list.get_child_count() == 4, tag + " two columns, one card per party")
		for pid in ["p1", "p2", "p3", "p4"]:
			var ids: Array = gs.call("get_guild_party", pid)
			var lead: Dictionary = gs.call("get_member_by_id", ids[0])
			_check((_node(panel, pid, "LeaderName") as Label).text.begins_with(str(lead["name"])), "%s %s shows its first member as leader" % [tag, pid])
			var cp := int(gs.call("compute_party_combat_power", ids)["party_cp"])
			_check((_node(panel, pid, "PartyCpLabel") as Label).text == "CP %d" % cp, "%s %s shows its CP" % [tag, pid])
		_check(_node(panel, "p1", "DutyControls") == null, tag + " lord party has no duty controls")
		var note := _node(panel, "p1", "LiveStatus") as Label
		_check(note.get_visible_line_count() > 0 and note.size.y > 10.0 and note.text.contains("위임"), tag + " lord party note is visible")
		var edge := (_node(panel, "p2", "DutyOption") as Control).get_theme_stylebox("normal") as StyleBoxFlat
		_check(edge != null and edge.border_width_left == 2, tag + " selectors keep their gold frame")
		var even := panel.find_child("DutyEvenButton", true, false) as Button
		var blue := (even.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
		_check(blue.b > blue.r + 0.2 and blue.b > blue.g + 0.2, tag + " share evenly is blue")

		## Choose, read the estimate, assign.
		_pick(panel, "p2", "train")
		var est := (_node(panel, "p2", "LiveStatus") as Label).text
		var gold := int(gs.get("gold"))
		_check(est.contains("8시간") and est.contains("1500"), "%s estimate before assigning: %s" % [tag, est])
		await _shot("duty_estimate_" + tag)
		(_node(panel, "p2", "AssignButton") as Button).pressed.emit()
		await _wait()
		await _shot("duty_running_" + tag)
		_check(gold - int(gs.get("gold")) == 1500, tag + " training costs what the card said")
		_check((_node(panel, "p2", "AssignButton") as Button).disabled and (_node(panel, "p2", "DutyOption") as OptionButton).disabled, tag + " running party is locked")
		(_node(panel, "p2", "StopButton") as Button).pressed.emit()
		await _wait()
		_check((_node(panel, "p2", "StopButton") as Button).disabled, tag + " stop works")

		_pick(panel, "p2", "hunt")
		(_node(panel, "p2", "AssignButton") as Button).pressed.emit()
		await _wait()
		(_node(panel, "p2", "RepeatButton") as Button).button_pressed = true
		await _wait()
		_pick(panel, "p3", "dungeon")
		(_node(panel, "p3", "AssignButton") as Button).pressed.emit()
		await _wait()
		var p2: Dictionary = {}
		var p3: Dictionary = {}
		for p in gs.get("guild_party_list"):
			if p["id"] == "p2":
				p2 = p
			elif p["id"] == "p3":
				p3 = p
		_check(bool(p2["duty_repeat"]) and (_node(panel, "p2", "DutyTitle") as Label).text.contains("반복"), tag + " repeat works and shows")
		p2["duty_left_min"] = 220
		panel.call("refresh")
		_check(absf((_node(panel, "p2", "DutyProgress") as ProgressBar).value - 140.0 / 360.0) < 0.01, tag + " progress bar follows the clock")
		_check((_node(panel, "p2", "LiveStatus") as Label).text.contains("3시간 40분"), tag + " remaining time shows")

		gs.set("duty_force_success", 1)
		p3["duty_left_min"] = 1
		gs.call("_tick_party_duties")
		gs.emit_signal("state_changed")
		await _wait()
		_pick(panel, "p4", "train")
		_check((_node(panel, "p4", "LiveStatus") as Label).text.contains("4"), "%s small party is told why: %s" % [tag, (_node(panel, "p4", "LiveStatus") as Label).text])
		var result := _node(panel, "p3", "ResultButton") as Button
		_check(result != null, tag + " finished party offers its result")
		await _shot("duty_states_" + tag)
		result.pressed.emit()
		await _wait()
		var popup: Control = hall.get("_duty_result")
		_check(popup != null and popup.visible, tag + " result opens")
		await _shot("duty_result_" + tag)
		popup.visible = false

		_check_fit(panel, tag)
		even = panel.find_child("DutyEvenButton", true, false) as Button
		even.pressed.emit()
		await _wait()
		_check(str(p3["duty_status"]) == "running", tag + " share evenly starts idle parties")

		## Many parties scroll inside the page.
		var parties: Array = gs.get("guild_party_list")
		while parties.size() < 8:
			parties.append(gs.call("_blank_party", "p%d" % (parties.size() + 1)))
		gs.emit_signal("state_changed")
		await _wait()
		var scroll := panel.find_child("DutyScroll", true, false) as ScrollContainer
		_check((panel.find_child("DutyPartyList", true, false) as Control).size.y > scroll.size.y, tag + " eight parties scroll")
		scroll.scroll_vertical = 200
		await _wait()
		p2["duty_repeat"] = not bool(p2["duty_repeat"])
		gs.emit_signal("state_changed")
		await _wait()
		scroll = panel.find_child("DutyScroll", true, false) as ScrollContainer
		_check(scroll.scroll_vertical == 200, "%s scroll position is kept (%d)" % [tag, scroll.scroll_vertical])
		await _shot("duty_many_" + tag)
	print("=== validate_party_duty_cards fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _check_fit(panel: Control, tag: String) -> void:
	var list := panel.find_child("DutyPartyList", true, false) as Control
	_check(list.get_combined_minimum_size().x <= panel.size.x, "%s cards fit the width (%d / %d)" % [tag, list.get_combined_minimum_size().x, panel.size.x])
	var page := panel.find_child("DutyScroll", true, false) as ScrollContainer
	if not page.get_v_scroll_bar().visible:
		_check(absf(list.get_global_rect().end.x - page.get_global_rect().end.x) < 1.0, tag + " cards reach the right edge")
	var heights := {}
	for c in list.get_children():
		heights[int((c as Control).size.y)] = true
		for l in c.find_children("*", "Label", true, false):
			var lab := l as Label
			var need: float = lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lab.get_theme_font_size("font_size")).x
			if lab.autowrap_mode == TextServer.AUTOWRAP_OFF and need > lab.size.x + 1.0:
				_check(false, "%s text is cut: %s" % [tag, lab.text])
	_check(heights.size() == 1, "%s cards share one height %s" % [tag, heights.keys()])
