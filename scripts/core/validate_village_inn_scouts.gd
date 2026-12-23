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
		"silvaren": 16,
		"dewmere": 14,
		"fireflyhollow": 14,
		"frostleaf": 14,
		"starmoss": 14,
		"mistwell": 14,
		"mossgate": 14,
		"vinebridge": 14,
		"duskleaf": 14,
		"bloodbanner": 16,
		"bonegate": 14,
		"drumhollow": 14,
		"ashdust": 14,
		"chaincamp": 14,
		"wolffang": 14,
		"lavawood": 14,
		"skullridge": 14,
		"blackmaw": 14,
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
		"silvaren": 89,
		"dewmere": 109,
		"fireflyhollow": 129,
		"frostleaf": 149,
		"starmoss": 168,
		"mistwell": 193,
		"mossgate": 222,
		"vinebridge": 255,
		"duskleaf": 294,
		"bloodbanner": 89,
		"bonegate": 109,
		"drumhollow": 129,
		"ashdust": 149,
		"chaincamp": 168,
		"wolffang": 193,
		"lavawood": 222,
		"skullridge": 255,
		"blackmaw": 294,
	}
	var jobs_need := ["tank", "dps", "healer", "mage"]
	var prev_req := 0
	var prev_level_max := 0
	var village_order := [
		"elderwood", "moonshadow", "mistfall", "frostheim", "stoneguard", "gravehall", "demonfall", "deadcrown", "abyssgate",
		"silvaren", "dewmere", "fireflyhollow", "frostleaf", "starmoss", "mistwell", "mossgate", "vinebridge", "duskleaf",
		"bloodbanner", "bonegate", "drumhollow", "ashdust", "chaincamp", "wolffang", "lavawood", "skullridge", "blackmaw",
	]
	for vid in village_order:
		if str(vid) in ["silvaren", "bloodbanner"]:
			prev_req = 0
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
	# JSON ceiling stays the village fame gate. Runtime need scales down with CP.
	var start_rep := int(gs.get("balance").get("starting_reputation", 10))
	for vid in expected_req.keys():
		var list: Array = gs.inn_adventurers_for_village(str(vid))
		var ceiling := int(expected_req[vid])
		var low_adv: Dictionary = {}
		var high_adv: Dictionary = {}
		var low_cp := 0
		var high_cp := 0
		for adv in list:
			if int(adv.get("req_reputation", 0)) != ceiling:
				push_error("FAIL %s ceiling req_reputation changed %s" % [vid, str(adv.get("id", ""))])
				quit(1)
				return
			var cp := int(gs.get_member_combat_power_value(adv))
			var need := int(gs.adventurer_req_reputation(adv))
			if need < start_rep or need > ceiling:
				push_error("FAIL %s effective req %d outside %d..%d for %s" % [vid, need, start_rep, ceiling, str(adv.get("id", ""))])
				quit(1)
				return
			if low_adv.is_empty() or cp < low_cp:
				low_adv = adv
				low_cp = cp
			if high_adv.is_empty() or cp > high_cp:
				high_adv = adv
				high_cp = cp
		var low_need := int(gs.adventurer_req_reputation(low_adv))
		var high_need := int(gs.adventurer_req_reputation(high_adv))
		var floor_need := start_rep
		for other_vid in expected_req.keys():
			var other_ceiling := int(expected_req[other_vid])
			if other_ceiling < ceiling and other_ceiling > floor_need:
				floor_need = other_ceiling
		if low_need != floor_need:
			push_error("FAIL %s lowest CP req %d != floor %d" % [vid, low_need, floor_need])
			quit(1)
			return
		if high_need != ceiling:
			push_error("FAIL %s highest CP req %d != ceiling %d" % [vid, high_need, ceiling])
			quit(1)
			return
		if low_need >= high_need:
			push_error("FAIL %s low CP req %d did not drop below high CP req %d" % [vid, low_need, high_need])
			quit(1)
			return
		for a in list:
			for b in list:
				var cpa := int(gs.get_member_combat_power_value(a))
				var cpb := int(gs.get_member_combat_power_value(b))
				if cpa < cpb and int(gs.adventurer_req_reputation(a)) > int(gs.adventurer_req_reputation(b)):
					push_error("FAIL %s lower CP %s needs more fame than %s" % [vid, str(a.get("id", "")), str(b.get("id", ""))])
					quit(1)
					return
	var elder_high: Dictionary = {}
	var elder_high_cp := -1
	for adv in cur:
		var cp := int(gs.get_member_combat_power_value(adv))
		if cp > elder_high_cp:
			elder_high = adv
			elder_high_cp = cp
	var elder_req := int(gs.adventurer_req_reputation(elder_high))
	if elder_req != 89:
		push_error("FAIL elderwood highest CP req %d != 89" % elder_req)
		quit(1)
		return
	gs.reputation = elder_req - 1
	if gs.can_recruit(str(elder_high.get("id", ""))):
		push_error("FAIL can_recruit true below req")
		quit(1)
		return
	gs.reputation = elder_req
	if not gs.can_recruit(str(elder_high.get("id", ""))):
		push_error("FAIL can_recruit false at req")
		quit(1)
		return
	var names := {}
	var links := {
		"silvaren": "lunasil", "dewmere": "lunasil", "fireflyhollow": "lunasil",
		"frostleaf": "arcadia", "starmoss": "arcadia", "mistwell": "arcadia",
		"mossgate": "sylphid", "vinebridge": "sylphid", "duskleaf": "sylphid",
		"bloodbanner": "gromgar", "bonegate": "gromgar", "drumhollow": "gromgar",
		"ashdust": "kargash", "chaincamp": "kargash", "wolffang": "kargash",
		"lavawood": "mordum", "skullridge": "mordum", "blackmaw": "mordum",
	}
	for adv in gs.adventurer_pool:
		if typeof(adv) != TYPE_DICTIONARY:
			continue
		var scout_name := str(adv.get("name", ""))
		if names.has(scout_name):
			push_error("FAIL duplicate scout name %s" % scout_name)
			quit(1)
			return
		names[scout_name] = true
		var vid := str(adv.get("village_id", ""))
		if not links.has(vid):
			continue
		var portrait := str(adv.get("portrait", ""))
		var castle := str(links[vid])
		if portrait == "" or not portrait.contains("/occupying/%s/" % castle) or not FileAccess.file_exists(portrait):
			push_error("FAIL %s portrait %s" % [vid, portrait])
			quit(1)
			return
	print("PASS village inn scouts villages=%d total_pool=%d" % [expected.size(), gs.adventurer_pool.size()])
	quit(0)
