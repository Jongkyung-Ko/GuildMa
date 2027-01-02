extends SceneTree

## Lord skill tree: points, unlock rules, saving, reset cost and the guild menu page.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_lord_skills.gd
## Set OUT_DIR to also save a 1920×1080 capture of a Lv.100 tree and a new game. Not a visual PASS.

const L = preload("res://scripts/core/lord_skills.gd")
const SLOT := 3

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(name: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", name])
	if not ok:
		_failed += 1


func _run() -> void:
	_check_rules()
	_check_values()
	await _check_game()
	print("=== validate_lord_skills fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _up(build: Dictionary, id: String, times: int, level: int, spec: String = "") -> Dictionary:
	for _i in times:
		build = L.with_rank(build, id, 1, level, spec)
	return build


func _check_rules() -> void:
	_check("22 skills cost 300 points", L.skills().size() == 22 and L.tree_cost() == 300)
	_check("one point per level-up", L.points_total(1) == 0 and L.points_total(100) == 99)
	var open_by_100 := true
	for s in L.skills():
		open_by_100 = open_by_100 and int(s.level) <= 100 and ResourceLoader.exists(str(s.icon))
	_check("every skill opens in the human world and has an icon", open_by_100)
	var none := L.empty_build()
	_check("no points at level 1", _up(none, "SK_LRD_001", 1, 1) == none)
	_check("points run out", L.spent(_up(none, "SK_LRD_001", 9, 5)) == 4)
	_check("level gate", _up(none, "SK_LRD_011", 1, 9) == none and L.spent(_up(none, "SK_LRD_011", 1, 10)) == 1)
	var b := _up(none, "SK_LRD_004", 4, 50)
	_check("노련한 지휘 waits for 깃발 5", _up(b, "SK_LRD_006", 1, 50) == b)
	b = _up(b, "SK_LRD_004", 1, 50)
	b = _up(b, "SK_LRD_006", 1, 50)
	_check("노련한 지휘 opens at 깃발 5", L.rank(b, "SK_LRD_006") == 1)
	_check("a needed rank cannot be lowered", L.with_rank(b, "SK_LRD_004", -1, 50) == b)
	b = _up(b, "SK_LRD_008", 5, 50, "attack")
	_check("only one specialization", b.spec == "attack" and _up(b, "SK_LRD_008", 1, 50, "defense") == b)
	_check("max rank holds", L.rank(_up(none, "SK_LRD_015", 9, 300), "SK_LRD_015") == 0 and L.rank(_up(none, "SK_LRD_001", 40, 300), "SK_LRD_001") == 20)
	_check("broken saves give the points back", L.cleaned("x", 50) == none and L.cleaned({"ranks": {"SK_LRD_015": 5}}, 100) == none \
		and L.cleaned({"ranks": {"SK_LRD_001": 99}}, 300) == none)
	var full := none
	for id in ["SK_LRD_004", "SK_LRD_005", "SK_LRD_006", "SK_LRD_007", "SK_LRD_008", "SK_LRD_009", "SK_LRD_010", "SK_LRD_001", "SK_LRD_002",
			"SK_LRD_012", "SK_LRD_013", "SK_LRD_014", "SK_LRD_015", "SK_LRD_003", "SK_LRD_011",
			"SK_LRD_016", "SK_LRD_017", "SK_LRD_018", "SK_LRD_019", "SK_LRD_020", "SK_LRD_021", "SK_LRD_022"]:
		full = _up(full, id, 20, 301, "guard" if id == "SK_LRD_019" else "balanced")
	_check("the whole tree is done at level 301", L.spent(full) == 300 and L.is_valid(full, 301) and not L.is_valid(full, 300))
	var c := _up(none, "SK_LRD_001", 10, 100)
	_check("왕실 소환 opens at Lv.80 after a command of 10", _up(c, "SK_LRD_019", 1, 79, "guard") == c and _up(none, "SK_LRD_019", 1, 80, "guard") == none)
	_check("a soldier must be named", _up(c, "SK_LRD_019", 1, 100) == c and _up(c, "SK_LRD_019", 1, 100, "attack") == c)
	c = _up(c, "SK_LRD_019", 5, 100, "knight")
	_check("only one kind of soldier", c.troop == "knight" and _up(c, "SK_LRD_019", 1, 100, "guard") == c)
	_check("a build from before the new skills still loads", L.spent(L.cleaned({"ranks": {"SK_LRD_001": 20, "SK_LRD_004": 5, "SK_LRD_008": 5}, "spec": "attack"}, 100)) == 30)


func _check_values() -> void:
	## [skill, effect, rank, value] from the design document.
	for row in [["SK_LRD_004", 0, 20, 20.0], ["SK_LRD_005", 0, 20, 15.0], ["SK_LRD_001", 0, 0, 15.0], ["SK_LRD_001", 0, 20, 45.0],
			["SK_LRD_002", 1, 0, 5.0], ["SK_LRD_002", 1, 20, 35.0], ["SK_LRD_003", 0, 0, 10.0], ["SK_LRD_003", 0, 20, 20.0],
			["SK_LRD_011", 0, 1, 5.0], ["SK_LRD_011", 0, 20, 10.0], ["SK_LRD_011", 1, 20, 20.0], ["SK_LRD_012", 0, 15, 35.0],
			["SK_LRD_012", 1, 9, 2.0], ["SK_LRD_012", 1, 15, 3.0], ["SK_LRD_013", 0, 15, 40.0], ["SK_LRD_014", 0, 10, 60.0],
			["SK_LRD_014", 1, 5, 2.0], ["SK_LRD_015", 0, 5, 50.0], ["SK_LRD_016", 0, 10, 0.6], ["SK_LRD_017", 0, 10, 0.5], ["SK_LRD_018", 0, 1, 16.5],
			["SK_LRD_018", 0, 10, 30.0], ["SK_LRD_019", 0, 1, 62.0], ["SK_LRD_019", 0, 20, 100.0], ["SK_LRD_020", 0, 10, 10.0], ["SK_LRD_020", 1, 10, 20.0],
			["SK_LRD_021", 0, 1, 33.0], ["SK_LRD_021", 0, 10, 60.0], ["SK_LRD_022", 0, 1, 52.0], ["SK_LRD_022", 0, 15, 80.0]]:
		var s := L.skill(row[0])
		_check("%s rank %d = %s" % [s.name, row[2], row[3]], is_equal_approx(L.value_at(s.effects[row[1]], row[2], int(s.max)), row[3]))
	var atk: Array = L.spec_effects("attack")
	_check("공격 특화 ends at 14 / 6", is_equal_approx(L.value_at(atk[0], 10, 10), 14.0) and is_equal_approx(L.value_at(atk[1], 10, 10), 6.0))


func _check_game() -> void:
	var gs: Node = root.get_node("/root/GameState")
	## Play in the last slot and put back whatever was there.
	var path: String = gs.slot_path(SLOT)
	var before := FileAccess.get_file_as_bytes(path)
	gs.new_game(SLOT)
	var out := OS.get_environment("OUT_DIR")
	root.get_window().size = Vector2i(1920, 1080)
	change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	await _frames(16)
	var hall := current_scene
	hall._set_mode("lord_skills")
	await _frames(10)
	_check("the menu opens the page", hall._lord_panel_open() and hall._active_menu_id() == "lord_skills" and not hall._hall_wrap.visible)
	_check("a new lord cannot invest", _button(hall, "LordSkillPlus").disabled and _button(hall, "LordSkillConfirm").disabled)
	_shot(out, "lord_skill_new_game")

	gs.get_member_by_id("m_lord")["level"] = 100
	gs.state_changed.emit()
	await _frames(3)
	var panel: Control = hall._lord_panel
	for step in [["SK_LRD_004", 5], ["SK_LRD_001", 20], ["SK_LRD_003", 15], ["spec:attack", 5], ["SK_LRD_010", 10], ["SK_LRD_012", 15], ["SK_LRD_011", 15]]:
		_button(hall, "Node_%s" % step[0].replace(":", "_")).pressed.emit()
		for _i in int(step[1]) / 5:
			_button(hall, "LordSkillPlus5").pressed.emit()
		await _frames(1)
	_check("85 points drafted", L.spent(panel._draft) == 85)
	_check("the draft is not saved yet", L.spent(gs.lord_build()) == 0)
	gs.state_changed.emit()
	_check("the draft survives a clock tick", L.spent(panel._draft) == 85)
	_button(hall, "LordSkillConfirm").pressed.emit()
	await _frames(2)
	_check("confirmed", L.spent(gs.lord_build()) == 85 and _button(hall, "LordSkillMinus").disabled)
	_check("menu shows the points left: %s" % hall._menu_status_text("lord_skills"), hall._menu_status_text("lord_skills").ends_with("14"))
	await _frames(8)
	_check_layout(panel)
	_shot(out, "lord_skill_lv100")
	_check("the map is longer than its window", panel._map.size.y > panel._scroll.size.y * 1.5)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	wheel.position = panel.get_viewport().get_final_transform() * _button(hall, "Node_SK_LRD_001").get_global_rect().get_center()
	wheel.global_position = wheel.position
	Input.parse_input_event(wheel)
	await _frames(3)
	_check("the wheel scrolls it, also over a skill", panel._scroll.scroll_vertical > 0)
	panel._scroll.scroll_vertical = 99999
	_button(hall, "Node_troop_guard").pressed.emit()
	await _frames(4)
	var at: int = panel._scroll.scroll_vertical
	gs.state_changed.emit()
	panel.refresh()
	await _frames(2)
	_check("the place on the map stays", at > 0 and panel._scroll.scroll_vertical == at)
	_check("왕실 소환 can be learned", not _button(hall, "LordSkillPlus").disabled)
	_button(hall, "LordSkillPlus5").pressed.emit()
	_button(hall, "Node_SK_LRD_020").pressed.emit()
	_button(hall, "LordSkillPlus5").pressed.emit()
	_button(hall, "Node_troop_guard").pressed.emit()
	await _frames(4)
	_check("ten more points drafted with a guard", L.spent(panel._draft) == 95 and panel._draft.troop == "guard")
	_check_layout(panel)
	_shot(out, "lord_skill_bottom")
	panel._scroll.scroll_vertical = at / 2
	await _frames(3)
	_shot(out, "lord_skill_middle")
	_button(hall, "Node_troop_priest").pressed.emit()
	_check("another soldier is refused", _button(hall, "LordSkillPlus").disabled)
	_button(hall, "LordSkillUndo").pressed.emit()
	panel._scroll.scroll_vertical = 0
	await _frames(2)

	gs.load_game(SLOT)
	_check("the tree comes back from the save", L.spent(gs.lord_build()) == 85 and gs.lord_build().spec == "attack")
	_check("confirmed ranks only go down by a reset", not gs.set_lord_build(L.empty_build()) and L.spent(gs.lord_build()) == 85)
	gs.castle_owners = {"eldria": "player"}
	gs.mana_stones = 9
	_check("a castle owner needs 10 stones", gs.lord_reset_cost() == 10 and not gs.reset_lord_build())
	gs.mana_stones = 12
	_check("reset takes 10 stones", gs.reset_lord_build() and gs.mana_stones == 2 and L.spent(gs.lord_build()) == 0)
	gs.castle_owners = {}
	gs.set_lord_build(_up(L.empty_build(), "SK_LRD_001", 3, 100))
	_check("the first reset is free before a castle", gs.reset_lord_build() and gs.mana_stones == 2)

	for mode in ["party", "lord_skills", "stats", "lord_skills", "duty", "lord_skills", "members"]:
		hall._set_mode(mode)
		await _frames(4)
		_check("switch to %s" % mode, hall._active_menu_id() == mode and hall._lord_panel_open() == (mode == "lord_skills"))
	_check("the hall is back", hall._hall_wrap.visible)
	if before.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(before)


## Captions and nodes may not touch each other or leave the map.
func _check_layout(panel: Control) -> void:
	var map: Control = panel._map
	var rects: Array = []
	for c in map.get_children():
		var r: Rect2 = c.get_rect()
		if c is Label:
			var w: float = c.get_minimum_size().x
			_check("%s fits" % c.text, w <= c.size.x + 0.5 or c.has_meta("row"))
			r = Rect2(r.position + Vector2((r.size.x - w) * 0.5 if not c.has_meta("row") else 0.0, 0), Vector2(w, c.get_minimum_size().y))
		rects.append([str(c.name), r])
	for i in rects.size():
		if not Rect2(Vector2.ZERO, map.size).grow(1.0).encloses(rects[i][1]):
			_check("%s inside the map" % rects[i][0], false)
		for j in range(i + 1, rects.size()):
			if rects[i][1].grow(-1.0).intersects(rects[j][1].grow(-1.0)):
				_check("%s clear of %s" % [rects[i][0], rects[j][0]], false)


func _button(from: Node, node_name: String) -> Button:
	return from.find_child(node_name, true, false) as Button


func _shot(out: String, shot_name: String) -> void:
	if out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(out.path_join(shot_name + ".png"))


func _frames(n: int) -> void:
	for _i in n:
		await process_frame
