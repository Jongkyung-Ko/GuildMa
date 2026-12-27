extends SceneTree

## godot --headless --path . -s res://scripts/core/validate_shop_party_refresh.gd

var _failed := 0
var _passed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", message)

func _wait(n: int = 2) -> void:
	for i in n:
		await process_frame

func _find_shop(n: Node) -> Node:
	if n.get_script() != null and n.get("buy_qty") != null:
		return n
	for c in n.get_children():
		var found := _find_shop(c)
		if found != null:
			return found
	return null

func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var found := _find_hall(c)
		if found:
			return found
	return null

func _button(parent: Node, text: String, prefix: bool = false) -> Button:
	for n in parent.find_children("*", "Button", true, false):
		if n.text == text or (prefix and n.text.begins_with(text)):
			return n
	return null

func _click(control: Control, during_press: Callable = Callable()) -> void:
	if control == null or not is_instance_valid(control):
		_check(false, "click target exists")
		return
	var p := control.get_parent()
	while p != null:
		if p is ScrollContainer:
			p.ensure_control_visible(control)
		p = p.get_parent()
	await _wait(3)
	if not is_instance_valid(control):
		_check(false, "click target remains available")
		return
	var pos: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	await _wait(2)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		Input.parse_input_event(event)
		await _wait(2)
		if pressed and during_press.is_valid():
			during_press.call()
			await _wait(1)
	await _wait(2)

func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	gs.set_process(false)
	gs.set("gold", 100000000)
	root.set_meta("facility_id", "shop")
	change_scene_to_file("res://scenes/facilities/facility.tscn")
	await _wait(15)
	var shop := _find_shop(root)
	if shop == null:
		printerr("FAIL: shop not found")
		quit(1)
		return

	var tick := func():
		gs.call("_advance_game_minute")
		gs.emit_signal("state_changed")

	var count := 0
	for cat in ["weapon", "armor", "accessory", "consumable", "material", "siege"]:
		shop.set("category", cat)
		var items: Array = gs.call("shop_items_by_category", cat)
		_check(not items.is_empty(), cat + " has shop items")
		for index in items.size():
			var id := str(items[index].get("id", ""))
			shop.set("selected_id", id)
			shop.set("buy_qty", 8)
			shop.call("_refresh")
			await _wait(3)
			var detail: Node = shop.get("_detail")
			if index == 0:
				for expected in [9, 10, 11, 12]:
					await _click(_button(detail, "+"), tick)
					_check(int(shop.get("buy_qty")) == expected, "%s quantity becomes %d (got %d)" % [id, expected, int(shop.get("buy_qty"))])
				await _click(_button(detail, "-"))
				_check(int(shop.get("buy_qty")) == 11, id + " minus decreases quantity")
				await _click(_button(detail, "+"))
			else:
				for expected in [9, 10, 11, 12]:
					_button(detail, "+").pressed.emit()
				_check(int(shop.get("buy_qty")) == 12, id + " quantity exceeds nine")

			var before: int = gs.call("inventory_qty", id)
			var gold_before: int = int(gs.get("gold"))
			if index == 0:
				await _click(_button(detail, "구매", true))
				var confirm: AcceptDialog = shop.get("_confirm")
				_check(confirm.visible, id + " purchase confirmation opens")
				confirm.confirmed.emit()
				confirm.hide()
			else:
				shop.call("_do_buy")
			await _wait(2)
			_check(int(gs.call("inventory_qty", id)) == before + 12, id + " purchases 12 items")
			_check(int(gs.get("gold")) == gold_before - int(items[index].get("price", 0)) * 12, id + " deducts purchase price")
			count += 1

	# Actual changes to gold must still refresh purchase availability.
	var selected := str(shop.get("selected_id"))
	shop.set("buy_qty", 99)
	shop.call("_refresh")
	_button(shop.get("_detail"), "+").pressed.emit()
	_check(int(shop.get("buy_qty")) == 99, "purchase quantity remains capped at 99")
	gs.set("gold", 0)
	gs.emit_signal("state_changed")
	await _wait(2)
	_check(_button(shop.get("_detail"), "구매", true).disabled, "insufficient gold disables purchase")

	shop.set("mode", "sell")
	shop.set("selected_id", selected)
	shop.call("_refresh")
	await _wait(4)
	var sold_before: int = gs.call("inventory_qty", selected)
	await _click(_button(shop.get("_detail"), "판매", true))
	_check(int(gs.call("inventory_qty", selected)) == sold_before - 1, "selling updates inventory")

	gs.call("new_game")
	gs.set_process(false)
	change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	await _wait(15)
	var hall := _find_hall(root)
	if hall == null:
		printerr("FAIL: guild hall not found")
		quit(1)
		return
	var members: Array = gs.get("members")
	var parties: Array = []
	for i in range(9):
		var party: Dictionary = gs.call("_blank_party", "p%d" % (i + 1))
		party["member_ids"] = [str(members[i]["id"])]
		parties.append(party)
	gs.set("guild_party_list", parties)
	gs.set("expedition_party_id", "p1")
	hall.call("_open_formation", "p2")
	await _wait(10)
	var panel: Node = hall.get("_formation")
	for i in range(9, 13):
		var opt: OptionButton = panel.find_child("PartyKindOption", true, false)
		var new_index := -1
		for j in opt.item_count:
			if str(opt.get_item_metadata(j)) == "new":
				new_index = j
		_check(new_index >= 0, "new party option exists")
		opt.select(new_index)
		opt.item_selected.emit(new_index)
		await _wait(4)
		var pid := str(panel.get("party_kind"))
		_check((gs.get("guild_party_list") as Array).size() == i + 1, "created party %d" % (i + 1))
		_check(panel.get_child_count() == 1, "formation has one active layout")

		var member_id := str(members[i]["id"])
		var member_button: Button = null
		var grid: Node = panel.get("_member_grid")
		for card in grid.get_children():
			if str(card.get_meta("member_id", "")) == member_id:
				for child in card.get_children():
					if child is Button:
						member_button = child
		_check(member_button != null, "member card exists")
		if member_button != null:
			member_button.pressed.emit()
		await _wait(2)
		panel.call("_on_confirm")
		await _wait(3)
		_check(gs.call("get_guild_party", pid) == [member_id], "saved member in party %d" % (i + 1))

	var loaded: bool = gs.call("load_game")
	_check(loaded and (gs.get("guild_party_list") as Array).size() == 13, "13 parties survive reload")
	print("RESULT: %d shop items, %d passed, %d failed" % [count, _passed, _failed])
	quit(1 if _failed > 0 else 0)
