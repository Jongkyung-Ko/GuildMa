extends SceneTree

## Minimap opens the map; rooms can be picked and entered only by the rules; bar buttons have outlines.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_hunt_map.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	for lang in ["ko", "en", "zh_CN"]:
		root.get_node("/root/UIStyle").set_language(lang)
		await _check(lang)
	print("=== HUNT MAP RESULT: %s ===" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _check(lang: String) -> void:
	var gs := root.get_node("/root/GameState")
	gs.new_game()
	root.get_node("/root/SceneRouter").go_village_hunt("elderwood", true)
	await _wait(40)
	var combat := current_scene
	var ui = combat._ui
	combat.set_focus_enemy(combat.get_enemies()[0])
	await _wait(3)
	var bar: Array = ui._stance_buttons.values() + [ui._auto_move_btn, ui._clear_focus_btn, ui._speed_btn, ui._pause_btn, ui._town_btn]
	for b: Button in bar:
		var box := b.get_theme_stylebox("normal") as StyleBoxFlat
		_expect(b.visible and box != null and box.border_width_left > 0 and box.border_color.a > 0.3, "%s '%s' has an outline" % [lang, b.text])
		_expect(root.get_visible_rect().encloses(b.get_global_rect()), "%s '%s' is on screen" % [lang, b.text])
	_expect_status_fits(ui, lang)
	var retreat_x: float = ui._stance_buttons["retreat"].position.x
	ui._stance_buttons["defensive"].pressed.emit()
	_expect(combat.get_party_stance() == "defensive", "%s stance button works" % lang)
	await _wait(3)
	_expect(is_equal_approx(ui._stance_buttons["retreat"].position.x, retreat_x), "%s choosing a stance does not move the bar" % lang)

	ui._hunt_mini._btn.pressed.emit()
	await _wait(4)
	var modal = ui._modal
	_expect(modal != null and modal._move_btn.disabled, "%s map opens; no moving in a fight" % lang)
	var window: Control = modal._root.get_node("Window")
	_expect(root.get_visible_rect().encloses(window.get_global_rect()), "%s map window fits %s" % [lang, window.size])

	var map: Dictionary = gs.get_active_hunt_map()
	var from := str(map.current_room_id)
	gs.mark_hunt_room_cleared()
	combat.phase = 2
	combat.clear_focus_enemy()
	await _wait(6)
	_expect_status_fits(ui, lang)
	var target := ""
	for id in modal._node_rects:
		if gs.hunt_can_move_to(id):
			target = id
	_expect(target != "", "%s a next room is on the map" % lang)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = modal._node_rects[target].get_center()
	modal._on_map_input(click)
	_expect(modal._selected == target and not modal._move_btn.disabled, "%s picking it allows moving" % lang)
	modal._move_btn.pressed.emit()
	await _wait(40)
	_expect(str(gs.get_active_hunt_map().current_room_id) == target and target != from, "%s the party moves there" % lang)


func _expect_status_fits(ui, lang: String) -> void:
	var font_size: int = ui._status.get_theme_font_size("font_size")
	var need: float = ui._text_width(ui._status, font_size)
	_expect(need <= ui._status.size.x and font_size >= 13, "%s '%s' fits at size %d" % [lang, ui._status.text, font_size])


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
