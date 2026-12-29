extends SceneTree

## Data check for guild war speech-bubble lines.
## godot4 --headless --path . -s res://scripts/core/validate_guildwar_barks.gd

const DATA_PATH := "res://data/combat/guildwar_barks.json"
const MIN_LINES := 3
## Group path → number of situation keys in it.
const EXPECTED := {
	"lord_policy": 2,
	"lord_policy_reply/to_front": 3,
	"lord_policy_reply/to_rear": 3,
	"lord_order": 10,
	"lord_item": 5,
	"member_report/tank": 4,
	"member_report/healer": 4,
	"member_report/dealer": 4,
	"party_report": 3,
}

var _failed := 0


func _init() -> void:
	print("=== validate_guildwar_barks ===")
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		_check(false, "bark data loaded")
	else:
		_check_data(data)
	print("FAILED: %d" % _failed if _failed > 0 else "ALL PASS")
	quit(1 if _failed > 0 else 0)


func _check_data(data: Dictionary) -> void:
	var seen := {}
	for path in EXPECTED:
		var group = data
		for key in str(path).split("/"):
			group = group.get(key, {}) if typeof(group) == TYPE_DICTIONARY else {}
		if typeof(group) != TYPE_DICTIONARY:
			_check(false, "%s is a group" % path)
			continue
		_check(group.size() == int(EXPECTED[path]), "%s has %d keys (found %d)" % [path, EXPECTED[path], group.size()])
		for event in group:
			var label := "%s/%s" % [path, event]
			var lines = group[event]
			if typeof(lines) != TYPE_ARRAY:
				_check(false, "%s is a list" % label)
				continue
			_check(lines.size() >= MIN_LINES, "%s has at least %d lines (found %d)" % [label, MIN_LINES, lines.size()])
			for line in lines:
				var text := str(line)
				_check(text != "" and not seen.has(text), "%s unique, not empty: %s" % [label, text])
				seen[text] = true
				var shown := text.format({"party": "1파티", "other": "2파티"})
				_check(not shown.contains("{") and not shown.contains("}"), "%s placeholders: %s" % [label, text])
				## Variants are interchangeable, so all must use the same placeholders.
				for token in ["{party}", "{other}"]:
					_check(text.contains(token) == str(lines[0]).contains(token), "%s same placeholders: %s" % [label, text])
	print("lines: %d" % seen.size())


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", label)
