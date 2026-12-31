extends SceneTree

## Battle item slots with real input: hover light, X, click, touch tap and long press.
## xvfb-run -a godot4 --path . -s res://scripts/core/validate_item_slot_input.gd

const USABLE := ["heal", "heal_mp", "buff_atk", "party_buff", "bomb_damage", "summon_role"]

var _fails := 0
var _gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("OK: " if ok else "FAIL: ", what)
	if not ok:
		_fails += 1


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	for item in JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))["items"]:
		if USABLE.any(func(k): return item.has(k) and item[k]):
			var art := "res://assets/items/slots/" + str(item.get("icon", "")).get_file()
			if not ResourceLoader.exists(art):
				_check(false, "%s has no slot picture; run tools/build_slot_icons.py" % item.id)
	for sz in [Vector2i(1366, 768), Vector2i(844, 390)]:
		print("-- ", sz)
		root.get_window().size = sz
		await _frames(4)
		await _round()
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL")
	quit(0 if _fails == 0 else 1)


func _round() -> void:
	_gs.new_game()
	_gs.add_item("elixir_str", 9)
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 60:
		await process_frame
		if current_scene != null and current_scene.has_method("get_allies") and not current_scene.get_allies().is_empty():
			break
	current_scene.toggle_pause()
	var bar: Control = current_scene.get("_ui").get("_item_slots")
	bar.assign_slot(0, "elixir_str")
	await _frames(4)
	var slot: Button = bar.find_child("ItemSlot0", true, false)
	var clear: Button = slot.get_node("Clear")
	var middle := slot.get_global_rect().get_center()
	var away := Vector2(500, 300)
	var dark: float = slot.get_theme_stylebox("normal").bg_color.a

	await _move(away)
	_check(not clear.visible, "X hidden at rest")
	await _move(middle)
	_check(clear.visible and slot.get_theme_stylebox("hover").bg_color.a > dark * 2.0, "hover lights the slot and shows the X")
	await _move(clear.get_global_rect().get_center())
	_check(clear.visible, "X stays while the mouse is on it")
	await _move(away)
	_check(not clear.visible and slot.get_theme_stylebox("normal").bg_color.a == dark, "light goes out")

	var qty := int(_gs.inventory_qty("elixir_str"))
	await _move(middle)
	await _press(middle, 0, 0.0)
	_check(int(_gs.inventory_qty("elixir_str")) == qty - 1, "click uses the item")
	await _move(clear.get_global_rect().get_center())
	await _press(clear.get_global_rect().get_center(), 0, 0.0)
	_check(bar.assigned_id(0) == "" and int(_gs.inventory_qty("elixir_str")) == qty - 1, "click on the X only clears")
	await _move(away)

	bar.assign_slot(0, "elixir_str")
	qty = int(_gs.inventory_qty("elixir_str"))
	var corner := clear.get_global_rect().get_center()
	await _press(corner, InputEvent.DEVICE_ID_EMULATION, 0.0)
	_check(bar.assigned_id(0) == "elixir_str" and int(_gs.inventory_qty("elixir_str")) == qty - 1, "tap in the corner uses, never clears")
	_check(not clear.visible, "tap shows no X")
	qty -= 1
	await _press(middle, InputEvent.DEVICE_ID_EMULATION, 0.7)
	_check(clear.visible and int(_gs.inventory_qty("elixir_str")) == qty, "long press shows the X and uses nothing")
	await _press(away, InputEvent.DEVICE_ID_EMULATION, 0.0)
	_check(not clear.visible, "tap elsewhere hides the X")
	await _press(middle, InputEvent.DEVICE_ID_EMULATION, 0.7)
	await _press(corner, InputEvent.DEVICE_ID_EMULATION, 0.0)
	_check(bar.assigned_id(0) == "" and int(_gs.inventory_qty("elixir_str")) == qty, "tap on the X clears")
	await _press(middle, InputEvent.DEVICE_ID_EMULATION, 0.0)
	_check(bar.is_picker_open(), "tap on an empty slot opens the list")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _move(at: Vector2, device: int = 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.device = device
	ev.position = root.get_screen_transform() * at
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	await _frames(3)


func _press(at: Vector2, device: int, hold: float) -> void:
	if device == InputEvent.DEVICE_ID_EMULATION:
		await _move(at, device)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.device = device
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = root.get_screen_transform() * at
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		await _frames(2)
		if down and hold > 0.0:
			await create_timer(hold).timeout
	await _frames(3)
