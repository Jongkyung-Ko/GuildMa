extends SceneTree

## Language choice: default, live switch on open screens, saving, Chinese glyphs.
## godot4 --headless --path . -s res://scripts/core/validate_i18n.gd

const I18n = preload("res://scripts/core/i18n.gd")

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	## Leave the player's own setting as it was.
	var before := FileAccess.get_file_as_bytes(I18n.CONFIG)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(I18n.CONFIG))
	I18n.apply_saved()
	_check("default is Korean", I18n.current() == "ko" and I18n.t("TITLE_NEW_GAME") == "새 게임")

	var title := await _open("res://scenes/title/title.tscn")
	await _press(title, "Lang_en")
	_check("title redraws in English", _has(title, "New Game") and not _has(title, "새 게임"))
	await _press(title, "Lang_zh_CN")
	_check("title redraws in Chinese", _has(title, "新游戏"))
	title.free()

	var cfg := ConfigFile.new()
	cfg.load(I18n.CONFIG)
	cfg.set_value("window", "fullscreen", true)
	cfg.save(I18n.CONFIG)
	var settings := await _open("res://scenes/title/settings.tscn")
	await _press(settings, "Lang_en")
	_check("settings redraw in English", _has(settings, "Display Mode"))
	cfg.load(I18n.CONFIG)
	_check("window setting survives a language change", cfg.get_value("window", "fullscreen", false) == true)
	settings.save_window_mode(false)
	TranslationServer.set_locale("ko")
	I18n.apply_saved()
	_check("saved language comes back", I18n.current() == "en")
	settings.free()

	_check("names keep the homepage spelling", I18n.t("말카브") == "Malcav" and I18n.t("어비스칼") == "Abyssal" \
		and I18n.t("등급상승물약") == "Rank-Up Potion" and I18n.t("COMMON_MANA_STONE_WORKSHOP") == "Mana Stone Workshop")
	_check("data names inside a format", "%s x%d" % I18n.a(["마석", 3]) == "Mana Stone x3")

	_check_hunt_seed()
	await _check_siege()
	await _check_open_screens()

	var font: Font = root.get_node("UIStyle").draw_font()
	var missing := ""
	for table in ["strings", "data"]:
		var zh := load("res://data/i18n/%s.zh_CN.translation" % table) as Translation
		for key in zh.get_message_list():
			for c in String(zh.get_message(key)):
				if c.unicode_at(0) > 32 and not font.has_char(c.unicode_at(0)) and not missing.contains(c):
					missing += c
	_check("Chinese glyphs all present %s" % missing, missing == "")

	if before.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(I18n.CONFIG))
	else:
		FileAccess.open(I18n.CONFIG, FileAccess.WRITE).store_buffer(before)
	print("=== I18N RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(0 if _failed == 0 else 1)


## The map seed is for testing: only debug mode shows it. The enemy level note always stays.
func _check_hunt_seed() -> void:
	var gs := root.get_node("GameState")
	var said: Array = []
	var listen := func(text: String, _is_error: bool): said.append(text)
	gs.message_emitted.connect(listen)
	for lang in ["ko", "en", "zh_CN"]:
		I18n.set_language(lang)
		for debug in [false, true]:
			for bonus in [0, 2]:
				gs.new_game(1)
				gs.hunt_progress["beginner_forest"] = {"level_bonus": bonus}
				gs.debug_mode = debug
				said.clear()
				gs.start_hunt_run("beginner_forest", true)
				var text := "" if said.is_empty() else str(said.back())
				_check("hunt start message: %s" % text, text != "" and text.contains("seed") == debug and text.contains("+2") == (bonus == 2))
	gs.debug_mode = false
	gs.message_emitted.disconnect(listen)


## A running siege is not rebuilt; its texts are swapped in place under the settings.
func _check_siege() -> void:
	I18n.choose("ko")
	root.get_node("GameState").new_game(1)
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	root.set_meta("village_town_id", "elderwood")
	var siege := await _open("res://scenes/siege/siege.tscn")
	siege._open_settings()
	await _wait()
	await _press(siege._settings_overlay, "Lang_en")
	siege.close_settings_overlay()
	await _wait()
	_check("siege texts follow the language", _has(siege, "Start Battle") and _has(siege, "Lord Support"))
	var left := _korean(siege)
	_check("no Korean left in the siege %s" % ", ".join(left), left.is_empty())
	## The next switch starts from English, and some English words are also data names.
	siege._open_settings()
	await _wait()
	await _press(siege._settings_overlay, "Lang_zh_CN")
	siege.close_settings_overlay()
	await _wait()
	_check("siege goes from English to Chinese", _has(siege, "前进攻击") and _has(siege, "后方指挥") and _has(siege, "西门") \
		and _has(siege, "南门") and _has(siege, "东门") and _has(siege, "塔"))
	left = _foreign(siege)
	_check("no Korean or English left in the siege %s" % ", ".join(left), left.is_empty())
	siege.free()


## Every screen stays open while the language changes: Korean, English, Chinese, Korean.
func _check_open_screens() -> void:
	I18n.choose("ko")
	root.get_node("GameState").new_game(1)
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("facility_id", "shop")
	root.set_meta("guildwar_village_id", "moonshadow")
	for row in [
		["town", "res://scenes/town/town.tscn", "Shop", "商店"],
		["guild hall", "res://scenes/facilities/guild_hall.tscn", "Parties", "队伍编组"],
		["guild hall duties", "res://scenes/facilities/guild_hall.tscn", "Duties", "队伍业务"],
		["guild hall members", "res://scenes/facilities/guild_hall.tscn", "Members", "公会成员"],
		["guild hall party setup", "res://scenes/facilities/guild_hall.tscn", "Parties", "队伍编组"],
		["shop", "res://scenes/facilities/facility.tscn", "Weapon", "武器"],
		["world map", "res://scenes/world_map/world_map.tscn", "Settings", "设置"],
		["guild war", "res://scenes/guildwar/guildwar.tscn", "Go Back", "返回"],
	]:
		var scene := await _open(row[1])
		var page: String = {"guild hall duties": "duty", "guild hall members": "stats", "guild hall party setup": "party"}.get(row[0], "")
		if page != "":
			scene._set_mode(page)
			await _wait()
		if row[0] == "shop":
			scene._open_panel().category = "weapon"
			scene._open_panel()._refresh()
		var before := _seen(scene)
		await _switch("en")
		var left := _korean(scene)
		_check("%s switches to English %s" % [row[0], ", ".join(left)], _has(scene, row[2]) and left.is_empty())
		await _switch("zh_CN")
		left = _foreign(scene)
		_check("%s switches to Chinese %s" % [row[0], ", ".join(left)], _has(scene, row[3]) and left.is_empty())
		if row[0] == "shop":
			_check("shop keeps the open category", scene._open_panel().category == "weapon")
		await _switch("ko")
		_check("%s comes back to Korean" % row[0], _same(before, _seen(scene)))
		scene.free()
	I18n.choose("en")


func _switch(lang: String) -> void:
	I18n.choose(lang)
	await _wait()
	await _wait()


## Order can differ after a rebuild; the texts may not. The game clock may tick.
func _same(a: PackedStringArray, b: PackedStringArray) -> bool:
	for text in b:
		if not a.has(text):
			print("  new text: ", text)
	for text in a:
		if not b.has(text):
			print("  lost text: ", text)
	a.sort()
	b.sort()
	return a == b


## What the player sees, without the clock.
func _seen(node: Node) -> PackedStringArray:
	var clock := RegEx.create_from_string("\\d+:\\d+")
	var out: PackedStringArray = []
	for text in _shown(node, true):
		out.append(clock.sub(text, "", true))
	return out


func _open(path: String) -> Node:
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	await _wait()
	return scene


func _wait() -> void:
	for i in 3:
		await process_frame


func _press(scene: Node, button: String) -> void:
	(scene.find_child(button, true, false) as Button).pressed.emit()
	await _wait()


func _shown(node: Node, only_visible := false) -> PackedStringArray:
	var out: PackedStringArray = []
	if only_visible and (node is CanvasItem or node is Window) and not node.visible:
		return out
	if (node is Label or node is Button) and not str(node.name).begins_with("Lang_"):
		out.append(node.atr(node.text))
	for child in node.get_children(true):
		out.append_array(_shown(child, only_visible))
	return out


func _has(scene: Node, text: String) -> bool:
	return _shown(scene).has(text)


func _korean(scene: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for text in _shown(scene):
		for c in text:
			if c >= "가" and c <= "힣":
				out.append(text)
				break
	return out


## Texts that should be Chinese but show Korean, or an English text that has a Chinese version.
func _foreign(scene: Node) -> PackedStringArray:
	var out := _korean(scene)
	var shown := _shown(scene, true)
	for table in ["strings", "data"]:
		var en := load("res://data/i18n/%s.en.translation" % table) as Translation
		var zh := load("res://data/i18n/%s.zh_CN.translation" % table) as Translation
		for key in en.get_message_list():
			var english := String(en.get_message(key))
			if english != String(zh.get_message(key)) and not out.has(english) and _has_letter(english) and shown.has(english):
				out.append(english)
	return out


func _has_letter(text: String) -> bool:
	return text.to_lower() != text.to_upper()


func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failed += 1
