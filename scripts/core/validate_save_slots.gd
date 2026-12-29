extends SceneTree

## Save slots: moving the old single save, overwrite confirmation, loading, summaries.
## godot4 --headless --path . -s res://scripts/core/validate_save_slots.gd
## Saves already on this computer are put back at the end.

var _failed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _paths() -> Array:
	var out := [gs.LEGACY_SAVE_PATH, gs.OLD_SAVE_PATH, gs.SAVE_INDEX_PATH]
	for slot in range(1, gs.SAVE_SLOT_COUNT + 1):
		out.append(gs.slot_path(slot))
	return out


func _wipe() -> void:
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Same steps as GameState._ready.
func _restart() -> void:
	gs.save_was_reset = false
	gs._set_aside_old_save()
	gs._init_save_slots()


func _panel(host: Control, mode: String) -> Control:
	return load("res://scripts/ui/save_slot_panel.gd").open(host, mode)


func _press(panel: Control, slot: int) -> void:
	panel.find_child("Slot%d" % slot, true, false).pressed.emit()


func _run() -> void:
	gs = root.get_node("/root/GameState")
	var backup := {}
	for path in _paths():
		if FileAccess.file_exists(path):
			backup[path] = FileAccess.get_file_as_bytes(path)
	DirAccess.make_dir_recursive_absolute(gs.SAVE_DIR)
	_wipe()

	## Old single save → slot 1, once.
	gs.new_game(1)
	gs.gold = 4321
	gs.day = 7
	gs.save_game()
	var text := FileAccess.get_file_as_string(gs.slot_path(1))
	_wipe()
	_write(gs.LEGACY_SAVE_PATH, text)
	_restart()
	_check(FileAccess.get_file_as_string(gs.slot_path(1)) == text and not FileAccess.file_exists(gs.LEGACY_SAVE_PATH), "the old save moves to slot 1 unchanged")
	_check(gs.has_save and gs.first_empty_slot() == 2 and gs.slot_summary(1).time_text == "봄 7일 08:00", "slot 1 has a summary")
	gs.gold = 0
	_check(gs.load_game(1) and gs.gold == 4321 and gs.day == 7, "the moved save loads")
	_write(gs.LEGACY_SAVE_PATH, '{"save_version": 2, "gold": 1}')
	_restart()
	_check(FileAccess.get_file_as_string(gs.slot_path(1)) == text, "a used slot 1 is never replaced by the move")
	_wipe()
	_write(gs.LEGACY_SAVE_PATH, '{"gold": 77}')
	_restart()
	_check(gs.save_was_reset and FileAccess.file_exists(gs.OLD_SAVE_PATH) and not gs.has_save, "a save from before village locks is still set aside")

	## Saving by hand.
	var host := Control.new()
	root.add_child(host)
	gs.new_game(gs.first_empty_slot())
	gs.gold = 111
	var panel := _panel(host, "save")
	_press(panel, 3)
	await process_frame
	_check(gs.slot_exists(3) and gs.current_slot == 1 and not is_instance_valid(panel), "an empty slot saves at once")
	gs.gold = 222
	gs.day = 12
	gs.save_game()
	var before := FileAccess.get_file_as_string(gs.slot_path(3))
	_check(int(JSON.parse_string(before).gold) == 111, "automatic saves leave the copy in slot 3 alone")
	panel = _panel(host, "save")
	_press(panel, 3)
	var dialog := panel.get_node("GuildConfirmDialog")
	_check(dialog.find_child("ConfirmMessage", true, false).text == "덮어쓰게 됩니다. 저장할까요?" and dialog.find_child("ConfirmAction", true, false).text == "예" \
		and dialog.find_child("ConfirmCancel", true, false).text == "아니요", "a used slot asks first")
	dialog.find_child("ConfirmCancel", true, false).pressed.emit()
	_check(FileAccess.get_file_as_string(gs.slot_path(3)) == before, "no leaves it unchanged")
	_press(panel, 3)
	panel.get_node("GuildConfirmDialog").find_child("ConfirmAction", true, false).pressed.emit()
	await process_frame
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(gs.slot_path(3))).gold) == 222, "yes overwrites it")
	var info: Dictionary = gs.slot_summary(3)
	_check(info.time_text == gs.time_text() and int(info.member_count) == gs.members.size() and int(info.guild_level) == gs.guild_level \
		and absf(Time.get_unix_time_from_system() - float(info.saved_at)) < 10.0, "the summary matches the game")

	## Continue.
	panel = _panel(host, "load")
	_check(not panel.find_child("Slot1", true, false).disabled and not panel.find_child("Slot3", true, false).disabled \
		and panel.find_child("Slot2", true, false).disabled and panel.find_child("Slot10", true, false).disabled, "only used slots can be continued")
	var picked := []
	panel.slot_chosen.connect(func(s): picked.append(s))
	_press(panel, 3)
	_check(picked == [3] and gs.load_game(3) and gs.current_slot == 3 and gs.gold == 222, "the picked slot loads and becomes the one played")
	await process_frame

	## Index lost or out of date.
	DirAccess.remove_absolute(gs.SAVE_INDEX_PATH)
	DirAccess.remove_absolute(gs.slot_path(1))
	_write(gs.slot_path(5), "broken")
	_restart()
	_check(gs.slot_exists(3) and gs.slot_summary(3).time_text == info.time_text and not gs.slot_exists(1), "a lost index is rebuilt")
	_check(gs.slot_exists(5) and gs.slot_summary(5).has("damaged") and not gs.load_game(5) and gs.current_slot == 3, "a damaged save is not shown as empty")

	## New game with every slot used.
	for slot in range(1, 11):
		gs.save_to_slot(slot)
	panel = _panel(host, "new")
	picked.clear()
	panel.slot_chosen.connect(func(s): picked.append(s))
	_press(panel, 10)
	_check(gs.first_empty_slot() == 0 and picked.is_empty() and panel.has_node("GuildConfirmDialog"), "a new game asks before replacing a slot")
	panel.get_node("GuildConfirmDialog").find_child("ConfirmAction", true, false).pressed.emit()
	_check(picked == [10], "yes picks it")

	_wipe()
	for path in backup:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(backup[path])
		f.close()
	print("=== SAVE SLOTS: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(1 if _failed > 0 else 0)
