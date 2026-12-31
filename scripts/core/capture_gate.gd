extends SceneTree

## Gate screen: two columns, both entry buttons, captures in three languages.
## OUT_DIR=/tmp/gate DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_gate.gd

const SIZES := [Vector2i(1366, 768), Vector2i(844, 390)]

var _out := "/tmp/gate"
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("OUT_DIR") != "":
		_out = OS.get_environment("OUT_DIR")
	DirAccess.make_dir_recursive_absolute(_out)
	var gs := root.get_node("/root/GameState")
	gs.call("new_game")
	for sz: Vector2i in SIZES:
		root.size = sz
		DisplayServer.window_set_size(sz)
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		for lang in ["ko", "en", "zh_CN"]:
			TranslationServer.set_locale(lang)
			await _open()
			_check("%s %dx%d" % [lang, sz.x, sz.y])
			await _shot("gate_%s_%dx%d" % [lang, sz.x, sz.y])
		TranslationServer.set_locale("ko")
		var link: Dictionary = gs.call("village_content_summary", gs.call("current_village_town_id"))
		var kept: Dictionary = gs.hunt_progress.duplicate(true)
		gs.hunt_progress[link.hunt_id] = {"clear_count": 2, "level_bonus": 2}
		var dungeon: Dictionary = gs.call("ensure_dungeon_progress", link.dungeon_id)
		dungeon.merge({"clear_count": 1, "level_bonus": 1}, true)
		await _open()
		await _shot("gate_cleared_%dx%d" % [sz.x, sz.y])
		for lang in ["ko", "en", "zh_CN"]: ## Every town, for the longest names.
			TranslationServer.set_locale(lang)
			for village in gs.call("list_village_boss_links"):
				root.set_meta("village_town_id", village.village_id)
				await _open()
				_check("%s %s %dx%d" % [lang, village.village_id, sz.x, sz.y])
				if village.village_id in ["abyssgate", "demonfall", "moonshadow"]:
					await _shot("gate_%s_%s_%dx%d" % [village.village_id, lang, sz.x, sz.y])
		TranslationServer.set_locale("ko")
		root.set_meta("village_town_id", "elderwood")
		gs.hunt_progress = kept
		dungeon.merge({"clear_count": 0, "level_bonus": 0}, true)
	for column in ["HuntColumn", "DungeonColumn"]:
		await _open()
		var before := current_scene
		(_find(column).find_child("Enter", true, false) as Button).pressed.emit()
		for i in 60:
			await process_frame
		_expect(current_scene != before and current_scene != null, "%s enters" % column)
		print("  %s -> %s" % [column, current_scene.scene_file_path if current_scene else "none"])
	print("GATE: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _open() -> void:
	root.set_meta("facility_id", "gate")
	change_scene_to_file("res://scenes/facilities/facility.tscn")
	for i in 20:
		await process_frame


func _find(node_name: String) -> Control:
	return current_scene.find_child(node_name, true, false) as Control


func _check(tag: String) -> void:
	var hunt := _find("HuntColumn").get_global_rect()
	var dungeon := _find("DungeonColumn").get_global_rect()
	_expect(absf(hunt.size.x - dungeon.size.x) < 2.0, "%s equal widths" % tag)
	_expect(hunt.end.x <= dungeon.position.x, "%s side by side" % tag)
	var area := (current_scene.get("_main_host") as Control).get_global_rect().grow(0.5)
	for card in [_find("HuntColumn"), _find("DungeonColumn")]:
		_expect(area.encloses(card.get_global_rect()), "%s %s inside panel" % [tag, card.name])
		for n in card.find_children("*", "Label", true, false):
			if not card.get_global_rect().encloses((n as Control).get_global_rect()):
				_expect(false, "%s label cut: %s" % [tag, (n as Label).text])


func _shot(shot_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s %s" % ["ok  " if ok else "FAIL", what])
