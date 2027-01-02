extends SceneTree

## The five screens share one top menu, and the way out leads to the last town or castle.
## godot4 --headless --path . -s res://scripts/core/validate_top_menu.gd
## With CAPTURE_DIR set (real display) it also saves one PNG of each screen.

const COMMON := ["SaveButton", "SettingsButton", "TitleButton"]

var _failed := 0
var _sr: Node
var _gs: Node
var _places := {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("PASS: " if ok else "FAIL: ", what)
	if not ok:
		_failed += 1


func _run() -> void:
	_gs = root.get_node("/root/GameState")
	_sr = root.get_node("/root/SceneRouter")
	load("res://scripts/ui/tutorial_guide.gd").set_enabled(false)
	if OS.get_environment("CAPTURE_SIZE") == "deck":
		root.size = Vector2i(1280, 800)
	elif OS.has_environment("CAPTURE_DIR"):
		root.size = Vector2i(1920, 1080)
	_gs.new_game()
	_gs.debug_mode = false
	_gs.guildwar_wins["riverrun"] = true
	var other := ""
	for m in _gs.world_map_for("human").get("markers", []):
		if m.get("kind") == "village" and m.get("id") != "elderwood":
			other = str(m["id"])
			_gs.guildwar_wins[other] = true
			if _gs.is_village_open(other):
				break
	_check(_gs.is_village_open(other), "second village is open: " + other)

	_sr.go_village_town(other)
	await _screen("town", "WorldMapButton", "세계 지도")
	_press("WorldMapButton")
	await _screen("world_map", "BackToTown", "마을")
	_press("BackToTown")
	await _settle()
	_check(current_scene.name == "Town" and _gs.current_village_town_id() == other, "the map leads back to the last village")
	_sr.go_world_map()
	await _settle()
	_cancel()
	await _settle()
	_check(current_scene.name == "Town" and _gs.current_village_town_id() == other, "Esc on the map leads there too")
	_sr.go_facility("shop")
	await _screen("facility", "BackToTown", "마을")
	_sr.go_facility("guild")
	await _screen("guild_hall", "BackToTown", "마을")
	_check(current_scene.find_child("FormationMenuBtn_facility", true, false) == null, "the guild menu has no second way out")
	for mode in ["party", "duty", "stats", "lord_skills"]:
		current_scene._set_mode(mode)
		await _screen("guild_hall_" + mode, "BackToTown", "마을")

	_gs.set_castle_owner("eldria", "player")
	_sr.go_castle_town("eldria")
	await _screen("castle", "WorldMapButton", "세계 지도")
	_sr.go_facility("blacksmith")
	await _screen("castle_facility", "BackToTown", "성")
	_sr.go_castle_town("eldria")
	await _settle()
	_press("WorldMapButton")
	await _screen("world_map_from_castle", "BackToTown", "성")
	_press("BackToTown")
	await _settle()
	_check(root.get_meta("hub_kind") == "castle" and current_scene.scene_file_path == _sr.CASTLE_TOWN, "the map leads back to the castle")
	_sr.go_world_map()
	await _settle()
	_gs.set_castle_owner("eldria", "ai")
	_press("BackToTown")
	await _settle()
	_check(current_scene.name == "Town", "a lost castle falls back to the last village")

	_press("SaveButton")
	await _settle()
	_check(current_scene.has_node("SaveSlotPanel"), "save opens the slots")
	_cancel()
	await _settle()
	_press("SettingsButton")
	await _settle()
	_check(root.has_node("SettingsWindow"), "settings open over the screen")
	root.get_node("SettingsWindow").free()
	_sr.go_world_map()
	await _settle()
	_press("TitleButton")
	await _settle()
	var ask := current_scene.get_node_or_null("GuildConfirmDialog")
	_check(ask != null and _gs.is_playing, "title asks first")
	await _shot("title_confirm")
	ask.close()
	_check(_gs.is_playing and current_scene.scene_file_path == _sr.WORLD_MAP, "no keeps playing")
	_press("TitleButton")
	current_scene.get_node("GuildConfirmDialog")._confirm()
	await _settle()
	_check(not _gs.is_playing and current_scene.scene_file_path == _sr.TITLE, "yes saves and leaves")
	print("=== TOP MENU: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(1 if _failed > 0 else 0)


func _screen(tag: String, first: String, text: String) -> void:
	await _settle()
	var menu := current_scene.find_child("TopMenu", true, false)
	var names := menu.get_children().map(func(b): return str(b.name))
	_check(names == [first] + COMMON and tr(menu.get_child(0).text) == text, "%s has %s, save, settings, title" % [tag, text])
	for id in COMMON:
		var rect: Rect2 = menu.get_node(id).get_global_rect()
		if not _places.has(id):
			_places[id] = rect
		## Headless fonts report other line heights, so height counts on a real display only.
		if DisplayServer.get_name() == "headless":
			rect.size.y = _places[id].size.y
		_check(rect.is_equal_approx(_places[id]), "%s: %s stays in place %s" % [tag, id, rect])
	await _shot(tag)


func _press(id: String) -> void:
	(current_scene.find_child(id, true, false) as Button).pressed.emit()


func _cancel() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	root.push_input(event)


func _settle() -> void:
	await create_timer(0.4).timeout


func _shot(tag: String) -> void:
	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "":
		return
	await create_timer(0.6).timeout
	root.get_texture().get_image().save_png(dir.path_join(tag + ".png"))
