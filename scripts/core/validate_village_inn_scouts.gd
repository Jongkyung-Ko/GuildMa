extends SceneTree

## godot4 --path . --headless -s res://scripts/core/validate_village_inn_scouts.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var expected := {
		"frostheim": 16,
		"demonfall": 14,
		"deadcrown": 14,
		"elderwood": 14,
		"moonshadow": 14,
		"gravehall": 14,
		"stoneguard": 14,
		"abyssgate": 14,
		"mistfall": 14,
	}
	var jobs_need := ["tank", "dps", "healer", "mage"]
	for vid in expected.keys():
		var list: Array = gs.inn_adventurers_for_village(str(vid))
		if list.size() != int(expected[vid]):
			push_error("FAIL %s count %d != %d" % [vid, list.size(), int(expected[vid])])
			quit(1)
			return
		var seen := {}
		for adv in list:
			seen[str(adv.get("job", ""))] = true
			if str(adv.get("name", "")) == "" or str(adv.get("grade", "")) == "":
				push_error("FAIL %s missing name/grade %s" % [vid, str(adv)])
				quit(1)
				return
		for j in jobs_need:
			if not seen.has(j):
				push_error("FAIL %s missing job %s" % [vid, j])
				quit(1)
				return
	# Current village filter should match elderwood default.
	root.set_meta("village_town_id", "elderwood")
	var cur: Array = gs.inn_adventurers_for_current_village()
	if cur.size() != 14 or str(cur[0].get("village_id", "")) != "elderwood":
		push_error("FAIL current village filter %s" % str(cur))
		quit(1)
		return
	print("PASS village inn scouts villages=%d total_pool=%d" % [expected.size(), gs.adventurer_pool.size()])
	quit(0)
