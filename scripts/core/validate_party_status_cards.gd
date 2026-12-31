extends SceneTree

## Party status cards on the hunting HUD: portrait, level, HP / MP, and picking a member by click.
## xvfb-run -a godot4 --path . -s res://scripts/core/validate_party_status_cards.gd

var _fails := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("OK: " if ok else "FAIL: ", what)
	if not ok:
		_fails += 1


func _run() -> void:
	await process_frame
	root.get_window().size = Vector2i(1280, 720)
	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.has_method("get_allies") and not current_scene.get_allies().is_empty():
			break
	var combat: Node = current_scene
	combat.toggle_pause()
	var ui: Node = combat.get("_ui")
	var box: Control = ui.get("_party_box")
	var allies: Array = combat.get_allies()
	ui.refresh()
	await process_frame
	await process_frame
	_check(box.get_child_count() == allies.size(), "one card per member")
	for i in allies.size():
		var card: Control = box.get_child(i)
		var u: Node = allies[i]
		var level := int(gs.get_member_by_id(str(u.member_id)).get("level", 0))
		_check((card.find_child("Portrait", true, false) as TextureRect).texture.atlas != null, "portrait %s" % u.member_id)
		_check(card.find_child("LevelLabel", true, false).text == "Lv.%d" % level, "level %s" % u.member_id)

	var second: Node = allies[1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_screen_transform() * (box.get_child(1) as Control).get_global_rect().get_center()
	click.global_position = click.position
	for down in [true, false]:
		var ev := click.duplicate() as InputEventMouseButton
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
		await process_frame
	_check(combat.get_selected_ally() == second, "clicking a card picks the member")

	second.hp = 7.0
	second.mp = 3.0
	ui.refresh()
	var card: Control = box.get_child(1)
	_check(card.find_child("HpLabel", true, false).text == "7" and card.find_child("HpBar", true, false).value == 7.0, "HP follows")
	_check(card.find_child("MpLabel", true, false).text == "3" and card.find_child("MpBar", true, false).value == 3.0, "MP follows")
	gs.get_member_by_id(str(second.member_id))["level"] = 12
	ui.refresh()
	_check(box.get_child(1).find_child("LevelLabel", true, false).text == "Lv.12", "level follows")
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL")
	quit(0 if _fails == 0 else 1)
