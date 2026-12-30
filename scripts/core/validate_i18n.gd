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

	await _check_siege()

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
	siege.free()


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


func _shown(node: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	if (node is Label or node is Button) and not str(node.name).begins_with("Lang_"):
		out.append(node.atr(node.text))
	for child in node.get_children(true):
		out.append_array(_shown(child))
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


func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failed += 1
