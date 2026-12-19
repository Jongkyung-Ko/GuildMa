extends SceneTree

## godot4 --path . --headless -s res://scripts/core/validate_village_inn_scouts.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var expected := {
		"elderwood": 16,
		"moonshadow": 14,
		"mistfall": 14,
		"frostheim": 14,
		"stoneguard": 14,
		"gravehall": 14,
		"demonfall": 14,
		"deadcrown": 14,
		"abyssgate": 14,
	}
	var expected_req := {
		"elderwood": 89,
		"moonshadow": 109,
		"mistfall": 129,
		"frostheim": 149,
		"stoneguard": 168,
		"gravehall": 193,
		"demonfall": 222,
		"deadcrown": 255,
		"abyssgate": 294,
	}
	var jobs_need := ["tank", "dps", "healer", "mage"]
	var prev_req := 0
	var prev_level_max := 0
	for vid in ["elderwood", "moonshadow", "mistfall", "frostheim", "stoneguard", "gravehall", "demonfall", "deadcrown", "abyssgate"]:
		var list: Array = gs.inn_adventurers_for_village(str(vid))
		if list.size() != int(expected[vid]):
			push_error("FAIL %s count %d != %d" % [vid, list.size(), int(expected[vid])])
			quit(1)
			return
		var link: Dictionary = gs.get_village_boss_link(str(vid))
		var design := int(link.get("design_village", 0))
		var hunt_id := str(link.get("hunt_id", ""))
		var hunt: Dictionary = gs.get_hunt_def(hunt_id) if gs.has_method("get_hunt_def") else {}
		var rec_min := int(hunt.get("rec_level", 1))
		var rec_max := int(hunt.get("rec_level_max", 100))
		var seen := {}
		var req_seen := -1
		var level_max := 0
		for adv in list:
			seen[str(adv.get("job", ""))] = true
			if str(adv.get("name", "")) == "" or str(adv.get("grade", "")) == "":
				push_error("FAIL %s missing name/grade %s" % [vid, str(adv)])
				quit(1)
				return
			if str(adv.get("village_id", "")) != str(vid):
				push_error("FAIL %s village_id mismatch %s" % [vid, str(adv.get("id", ""))])
				quit(1)
				return
			if int(adv.get("design_village", 0)) != design:
				push_error("FAIL %s design_village %s != link %d" % [vid, str(adv.get("design_village", "")), design])
				quit(1)
				return
			var lv := int(adv.get("level", 0))
			level_max = maxi(level_max, lv)
			if hunt_id != "" and not hunt.is_empty() and (lv < rec_min or lv > rec_max):
				push_error("FAIL %s level %d outside hunt %s %d-%d" % [vid, lv, hunt_id, rec_min, rec_max])
				quit(1)
				return
			var req := int(adv.get("req_reputation", 0))
			if req <= 0:
				push_error("FAIL %s missing req_reputation %s" % [vid, str(adv.get("id", ""))])
				quit(1)
				return
			if req_seen < 0:
				req_seen = req
			elif req != req_seen:
				push_error("FAIL %s mixed req_reputation %d vs %d" % [vid, req_seen, req])
				quit(1)
				return
		if req_seen != int(expected_req[vid]):
			push_error("FAIL %s req_reputation %d != %d" % [vid, req_seen, int(expected_req[vid])])
			quit(1)
			return
		if req_seen <= prev_req:
			push_error("FAIL %s req_reputation %d did not rise above %d" % [vid, req_seen, prev_req])
			quit(1)
			return
		if prev_level_max > 0 and level_max <= prev_level_max:
			push_error("FAIL %s scout levels did not rise above previous village" % vid)
			quit(1)
			return
		prev_req = req_seen
		prev_level_max = level_max
		for j in jobs_need:
			if not seen.has(j):
				push_error("FAIL %s missing job %s" % [vid, j])
				quit(1)
				return
	# Current village filter should match elderwood default.
	root.set_meta("village_town_id", "elderwood")
	var cur: Array = gs.inn_adventurers_for_current_village()
	if cur.size() != 16 or str(cur[0].get("village_id", "")) != "elderwood":
		push_error("FAIL current village filter %s" % str(cur))
		quit(1)
		return
	# Reputation gate: starting village scouts need 89 (start 10 + 4 mission types once).
	var elder_req := int(cur[0].get("req_reputation", 0))
	if elder_req != 89:
		push_error("FAIL elderwood req_reputation %d != 89" % elder_req)
		quit(1)
		return
	gs.reputation = elder_req - 1
	if gs.can_recruit(str(cur[0].get("id", ""))):
		push_error("FAIL can_recruit true below req")
		quit(1)
		return
	gs.reputation = elder_req
	if not gs.can_recruit(str(cur[0].get("id", ""))):
		push_error("FAIL can_recruit false at req")
		quit(1)
		return
	print("PASS village inn scouts villages=%d total_pool=%d" % [expected.size(), gs.adventurer_pool.size()])
	quit(0)
