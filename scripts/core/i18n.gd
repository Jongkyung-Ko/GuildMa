extends RefCounted

## Language choice and text lookup. Tables: data/i18n/strings.csv (UI keys) and
## data/i18n/data.csv (the Korean text of data/*.json is the key).
## Nodes use tr("KEY"). Static functions use t(). Names inside a format go through a():
##     tr("GAME_JOINED") % I18n.a([member.name, 3])

const I18n = preload("res://scripts/core/i18n.gd")

const LANGS := [["ko", "한국어"], ["en", "English"], ["zh_CN", "中文"]]
const DEFAULT_LANG := "ko"
const CONFIG := "user://display.cfg"
const FONT_REGULAR_SC := "res://assets/fonts/NotoSansSC-Regular-subset.otf"
const FONT_BOLD_SC := "res://assets/fonts/NotoSansSC-Bold-subset.otf"


static var previous := DEFAULT_LANG


static func current() -> String:
	return TranslationServer.get_locale()


static func apply_saved() -> void:
	var cfg := ConfigFile.new()
	var lang := DEFAULT_LANG
	if cfg.load(CONFIG) == OK:
		lang = str(cfg.get_value("language", "locale", DEFAULT_LANG))
	TranslationServer.set_locale(lang if _is_known(lang) else DEFAULT_LANG)


## Open screens redraw on NOTIFICATION_TRANSLATION_CHANGED.
static func choose(lang: String) -> void:
	if not _is_known(lang):
		return
	var cfg := ConfigFile.new()
	cfg.load(CONFIG) ## Keep the window setting stored in the same file.
	cfg.set_value("language", "locale", lang)
	cfg.save(CONFIG)
	set_language(lang)


static func set_language(lang: String) -> void:
	previous = current()
	TranslationServer.set_locale(lang)


static func _is_known(lang: String) -> bool:
	for row in LANGS:
		if row[0] == lang:
			return true
	return false


static func t(text: String) -> String:
	return String(TranslationServer.translate(text)) if text != "" else ""


## Format arguments with every text item translated. Numbers pass through.
static func a(args: Variant) -> Array:
	var out: Array = []
	for v in (args if args is Array else [args]):
		out.append(t(str(v)) if v is String or v is StringName else v)
	return out


static func join(sep: String, items: Variant) -> String:
	return sep.join(PackedStringArray(a(Array(items))))


## "엘드리아  (Eldria)". English shows the name once.
static func with_english(ko_name: String, sep: String = "  ") -> String:
	var shown := t(ko_name)
	var table := TranslationServer.get_translation_object("en")
	var english := String(table.get_message(ko_name)) if table != null else ""
	if english == "" or english == shown:
		return shown
	return "%s%s(%s)" % [shown, sep, english]


## For a screen that must keep running (a siege behind the settings): swap every fixed
## text under node from the previous language to the current one. Live values are redrawn by the screen.
static func retext(node: Node) -> void:
	var keys := {}
	for table in ["strings", "data"]:
		var old := load("res://data/i18n/%s.%s.translation" % [table, previous]) as Translation
		if old != null:
			for key in old.get_message_list():
				keys[String(old.get_message(key))] = String(key)
	_retext(node, keys)


static func _retext(node: Node, keys: Dictionary) -> void:
	if node is OptionButton:
		for i in node.item_count:
			if keys.has(node.get_item_text(i)):
				node.set_item_text(i, _swap(node.get_item_text(i), keys))
	elif node is Label or node is Button:
		node.text = _swap(node.text, keys)
	if node is Control and node.tooltip_text != "":
		node.tooltip_text = _swap(node.tooltip_text, keys)
	for child in node.get_children(true):
		_retext(child, keys)


## Korean data text stays as it is: it is its own key and the control translates it.
static func _swap(text: String, keys: Dictionary) -> String:
	if t(text) != text:
		return text
	var key := str(keys.get(text, ""))
	return t(key) if key != "" and key.is_valid_identifier() and key == key.to_upper() and key.to_ascii_buffer().get_string_from_ascii() == key else text
