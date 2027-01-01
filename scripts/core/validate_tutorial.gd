extends SceneTree

## Plays the first tutorial with real clicks: new game → guild home → auto setup → even duties → town.
## Set TUTORIAL_OUT=<dir> to also write captures (needs a display).
## godot4 --headless --path . -s res://scripts/core/validate_tutorial.gd

const GUIDE := "res://scripts/ui/tutorial_guide.gd" ## loaded at run time: it needs the autoloads
const CONFIG := "user://display.cfg"

var _ok := true
var _gs: Node
var _guide_script: GDScript


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print("PASS: " if ok else "FAIL: ", msg)
	_ok = _ok and ok


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _guide() -> Node:
	var node := root.get_node_or_null("TutorialGuide")
	return node if node != null and not node.is_queued_for_deletion() else null


func _step() -> String:
	var guide := _guide()
	return "" if guide == null else str(guide.STEPS[guide._index]["id"])


func _wait_step(id: String) -> void:
	for _i in 300:
		if _step() == id and (id == "" or _guide()._target != null):
			break
		await process_frame
	await _wait(0.4)
	_check(_step() == id, "now at step '%s' (got '%s')" % [id, _step()])


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = at
		m.global_position = at
		m.pressed = pressed
		root.push_input(m, true)
		await process_frame


func _click_lit() -> void:
	await _click(_guide()._hole().get_center())


func _click_button(node_name: String) -> void:
	await _click((_guide().find_child(node_name, true, false) as Control).get_global_rect().get_center())


func _shot(tag: String) -> void:
	var guide := _guide()
	if guide != null:
		var box: Rect2 = guide._bubble.get_global_rect()
		_check(root.get_visible_rect().encloses(box), "%s bubble inside the screen" % tag)
	var dir := OS.get_environment("TUTORIAL_OUT")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, tag])


func _town() -> void:
	root.get_node("/root/SceneRouter").go_town()
	await _wait(0.5)


func _run() -> void:
	_gs = root.get_node("/root/GameState")
	_guide_script = load(GUIDE)
	var had := FileAccess.file_exists(CONFIG)
	var before := FileAccess.get_file_as_bytes(CONFIG) if had else PackedByteArray()
	if had:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	root.size = Vector2i(1920, 1080)

	_check(not _guide_script.is_enabled(), "off until the title screen has decided")
	_guide_script.init_choice(true)
	_check(not _guide_script.is_enabled(), "off for a player who already has a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	_guide_script.init_choice(false)
	_check(_guide_script.is_enabled(), "on for a new player")
	_guide_script.init_choice(true)
	_check(_guide_script.is_enabled(), "the first decision is kept")

	_gs.new_game(1)
	await _town()
	await _wait_step("enter")
	_check(_guide().find_child("TutorialSkip", true, false) == null, "no skip button to press by mistake")
	_guide()._blink = _guide().BLINK_SEC * 0.5
	_guide()._place()
	_check(_guide()._flash.modulate.a > 0.4, "the lit control blinks when a step starts")
	_guide().set_process(false)
	await _shot("1_enter_blink")
	_guide()._blink = 100.0
	_guide()._place()
	_guide().set_process(true)
	_check(_guide()._flash.modulate.a == 0.0, "the blinking stops")
	await _shot("1_enter")
	await _click(Vector2(1110, 385)) ## Another building
	await _wait(0.4)
	_check(_step() == "enter" and current_scene.scene_file_path == _guide_script.TOWN, "other buildings do not open")
	await _click_lit()
	await _wait_step("party")
	await _shot("2_party")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	await _wait(0.3)
	_check(_step() == "party" and current_scene.scene_file_path == _guide_script.HALL, "Esc does not leave")
	await _click_lit()
	await _wait_step("fill")
	_guide()._blink = _guide().BLINK_SEC * 0.5
	_guide()._place()
	_guide().set_process(false)
	await _shot("3_fill_blink")
	_guide()._blink = 100.0
	_guide().set_process(true)
	await _wait(0.1)
	await _shot("3_fill")
	_check(_gs.list_unassigned_members().size() == 2, "a new game leaves two members without a party")
	await _click_lit()
	await _wait_step("filled")
	await _shot("4_filled")
	_check(_gs.list_unassigned_members().is_empty(), "auto setup placed everyone")
	await _click_lit()
	_check(_step() == "filled", "an explaining step ignores the lit control")
	await _click_button("TutorialNext")
	await _wait_step("duty")
	await _shot("5_duty")
	await _click_lit()
	await _wait_step("even")
	await _shot("6_even")
	await _click_lit()
	await _wait_step("shared")
	_guide()._blink = _guide().BLINK_SEC * 0.5
	_guide()._place()
	_check(_guide()._flash.modulate.a == 0.0, "a page-sized area blinks with its frame only")
	_guide().set_process(false)
	await _shot("7_shared_blink")
	_guide()._blink = 100.0
	_guide().set_process(true)
	await _wait(0.1)
	await _shot("7_shared")
	var running := 0
	for party in _gs.guild_party_list:
		running += int(str(party.get("duty_status", "")) == "running")
	_check(running == 2, "two parties are on duty (%d)" % running)
	await _click_button("TutorialNext")
	await _wait_step("town")
	await _shot("8_town")
	await _click_lit()
	await _wait_step("status")
	_guide()._blink = _guide().BLINK_SEC * 0.5
	_guide()._place()
	_check(root.get_visible_rect().encloses(_guide()._frame.get_global_rect()), "the blinking frame stays on the screen")
	_guide().set_process(false)
	await _shot("9_status_blink")
	_guide()._blink = 100.0
	_guide().set_process(true)
	await _wait(0.1)
	await _shot("9_status")
	if OS.get_environment("TUTORIAL_OUT") != "": ## The pointer on a party also shows its popup.
		var cell := current_scene.find_child("PartyStatus_p2", true, false) as Control
		current_scene.set_process(false) ## The town would ask the real pointer.
		current_scene._party_info.follow(cell)
		await _wait(0.6)
		await _shot("9_status_popup")
		var popup: Rect2 = current_scene._party_info.get_global_rect()
		_check(not popup.intersects(_guide()._bubble.get_global_rect()), "the party popup is not covered %s" % popup)
	_check(_guide_script.is_enabled(), "still on until the last step is read")
	await _click_button("TutorialNext")
	await _wait_step("")
	_check(not _guide_script.is_enabled(), "finishing turns it off")
	await _town()
	_check(_guide() == null, "it does not come back")

	## Turned on again with everyone placed and on duty: those steps only explain.
	var parties := JSON.stringify(_gs.guild_party_list.map(func(p): return [p["id"], p["member_ids"], p["duty"]]))
	_guide_script.set_enabled(true)
	await _town()
	await _wait_step("enter")
	await _click_lit()
	await _wait_step("party")
	await _click_lit()
	await _wait_step("fill")
	await _click_button("TutorialNext")
	await _wait_step("filled")
	await _click_button("TutorialNext")
	await _wait_step("duty")
	await _click_lit()
	await _wait_step("even")
	await _click_button("TutorialNext")
	await _wait_step("shared")
	_check(parties == JSON.stringify(_gs.guild_party_list.map(func(p): return [p["id"], p["member_ids"], p["duty"]])), "a second run leaves the parties as they were")
	await _click_button("TutorialNext")
	await _wait_step("town")
	await _click_lit()
	await _wait_step("status")
	await _click_button("TutorialNext")
	await _wait_step("")
	_check(not _guide_script.is_enabled(), "finishing the second run turns it off")

	if had:
		FileAccess.open(CONFIG, FileAccess.WRITE).store_buffer(before)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
