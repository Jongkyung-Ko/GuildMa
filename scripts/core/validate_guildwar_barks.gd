extends SceneTree

## Data check for guild war speech-bubble lines.
## godot4 --headless --path . -s res://scripts/core/validate_guildwar_barks.gd

const DATA_PATH := "res://data/combat/guildwar_barks.json"
const EXPECTED := {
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
		var seen := {}
		for path in EXPECTED:
			var group = data
			for key in str(path).split("/"):
				group = group.get(key, {}) if typeof(group) == TYPE_DICTIONARY else {}
			var count := 0
			for event in group:
				for line in group[event]:
					count += 1
					var text := str(line)
					var shown := text.format({"party": "1파티", "other": "2파티"})
					_check(text != "" and not seen.has(text), "%s.%s unique, not empty" % [path, event])
					_check(not shown.contains("{") and not shown.contains("}"), "%s.%s placeholders" % [path, event])
					seen[text] = true
			_check(count == int(EXPECTED[path]), "%s has %d lines (found %d)" % [path, EXPECTED[path], count])
		_check(seen.size() == 30, "30 lines in total")
	print("FAILED: %d" % _failed if _failed > 0 else "ALL PASS")
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", label)
