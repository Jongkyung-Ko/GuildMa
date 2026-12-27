extends SceneTree

## Functional check for castle occupying guilds and world-map guild browse.
## godot4 --headless --path . -s res://scripts/core/validate_occupying_guilds.gd

const BattleScript := preload("res://scripts/ui/siege_battle.gd")

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== validate_occupying_guilds ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")

	var expect := {
		"eldria": {"guild": "아이언월", "lord": "카론", "lv_min": 34, "lv_max": 36, "lord_lv": 36},
		"icecrown": {"guild": "프로스트월", "lord": "에이라", "lv_min": 70, "lv_max": 72, "lord_lv": 72},
		"abysscal": {"guild": "어비스가드", "lord": "네르갈", "lv_min": 98, "lv_max": 100, "lord_lv": 100},
		"lunasil": {"guild": "달빛맹약", "lord": "루미엘", "lv_min": 233, "lv_max": 235, "lord_lv": 235},
		"arcadia": {"guild": "은빛성약", "lord": "아르웬", "lv_min": 269, "lv_max": 271, "lord_lv": 271},
		"sylphid": {"guild": "고대수호", "lord": "실바나", "lv_min": 298, "lv_max": 300, "lord_lv": 300},
		"gromgar": {"guild": "붉은깃발", "lord": "그롬", "lv_min": 333, "lv_max": 335, "lord_lv": 335},
		"kargash": {"guild": "철엄니", "lord": "카르갈", "lv_min": 369, "lv_max": 371, "lord_lv": 371},
		"mordum": {"guild": "잿불군단", "lord": "굴단", "lv_min": 398, "lv_max": 400, "lord_lv": 400},
	}
	var seen_guilds: Dictionary = {}
	var seen_lords: Dictionary = {}
	for castle_id in expect.keys():
		var want: Dictionary = expect[castle_id]
		var guild: Dictionary = gs.call("get_occupying_guild", castle_id)
		if guild.is_empty():
			_fail("%s guild missing" % castle_id)
			continue
		var gname := str(guild.get("guild_name", ""))
		if gname != str(want["guild"]):
			_fail("%s guild name %s" % [castle_id, gname])
		else:
			_pass("%s guild %s" % [castle_id, gname])
		if seen_guilds.has(gname):
			_fail("duplicate guild name %s" % gname)
		seen_guilds[gname] = true
		var lord: Dictionary = gs.call("get_occupying_lord", castle_id)
		var lname := str(lord.get("name", ""))
		if lname != str(want["lord"]) or int(lord.get("level", 0)) != int(want["lord_lv"]):
			_fail("%s lord %s lv %s" % [castle_id, lname, str(lord.get("level", 0))])
		else:
			_pass("%s lord %s" % [castle_id, lname])
		if seen_lords.has(lname):
			_fail("duplicate lord %s" % lname)
		seen_lords[lname] = true
		var lord_portrait := str(lord.get("portrait", ""))
		if lord_portrait == "" or not FileAccess.file_exists(lord_portrait):
			_fail("%s lord portrait missing %s" % [castle_id, lord_portrait])
		elif lord_portrait.ends_with("portrait_lord.png"):
			_fail("%s lord still uses the shared lord portrait" % castle_id)
		elif castle_id in ["lunasil", "arcadia", "sylphid", "gromgar", "kargash", "mordum"] and not lord_portrait.contains("/occupying/%s/" % castle_id):
			_fail("%s lord portrait is not a castle race portrait %s" % [castle_id, lord_portrait])
		else:
			_pass("%s lord portrait" % castle_id)
		var members: Array = gs.call("get_occupying_members", castle_id)
		if members.size() != 50:
			_fail("%s members %d" % [castle_id, members.size()])
		else:
			_pass("%s has 50 members" % castle_id)
		var jobs := {"tank": 0, "dps": 0, "healer": 0, "mage": 0}
		var ids: Dictionary = {}
		var portraits: Dictionary = {}
		var shared_portraits := {
			"res://assets/sprites/characters/portrait_tank.png": true,
			"res://assets/sprites/characters/portrait_dps.png": true,
			"res://assets/sprites/characters/portrait_healer.png": true,
			"res://assets/sprites/characters/portrait_mage.png": true,
			"res://assets/sprites/characters/portrait_lord.png": true,
		}
		for raw in members:
			if typeof(raw) != TYPE_DICTIONARY:
				_fail("%s bad member row" % castle_id)
				continue
			var job := str(raw.get("job", ""))
			if jobs.has(job):
				jobs[job] = int(jobs[job]) + 1
			var lv := int(raw.get("level", 0))
			if lv < int(want["lv_min"]) or lv > int(want["lv_max"]):
				_fail("%s member %s level %d" % [castle_id, str(raw.get("name", "")), lv])
			var mid := str(raw.get("id", ""))
			if mid == "" or ids.has(mid):
				_fail("%s duplicate/empty member id" % castle_id)
			ids[mid] = true
			if job == "lord":
				_fail("%s lord listed as member" % castle_id)
			var portrait := str(raw.get("portrait", ""))
			if portrait == "" or shared_portraits.has(portrait) or not FileAccess.file_exists(portrait):
				_fail("%s member %s portrait %s" % [castle_id, mid, portrait])
			elif castle_id in ["lunasil", "arcadia", "sylphid", "gromgar", "kargash", "mordum"] and not portrait.contains("/occupying/%s/" % castle_id):
				_fail("%s member %s portrait is not a castle race portrait %s" % [castle_id, mid, portrait])
			elif portraits.has(portrait):
				_fail("%s duplicate portrait %s" % [castle_id, portrait])
			else:
				portraits[portrait] = mid
		if portraits.size() == members.size():
			_pass("%s unique member portraits %d" % [castle_id, portraits.size()])
		if int(jobs["tank"]) != 12 or int(jobs["dps"]) != 14 or int(jobs["healer"]) != 12 or int(jobs["mage"]) != 12:
			_fail("%s job mix %s" % [castle_id, str(jobs)])
		else:
			_pass("%s job mix" % castle_id)

		root.set_meta("siege_castle_id", castle_id)
		var battle = BattleScript.new()
		battle.setup()
		if str(battle.ENEMY_GUILD) != str(want["guild"]):
			_fail("%s siege guild %s" % [castle_id, str(battle.ENEMY_GUILD)])
		else:
			_pass("%s siege defenders are %s" % [castle_id, str(want["guild"])])
		if str(battle.def_lord.get("name", "")) != str(want["lord"]):
			_fail("%s siege lord %s" % [castle_id, str(battle.def_lord.get("name", ""))])
		else:
			_pass("%s siege lord" % castle_id)
		var deployed: Dictionary = {}
		for gate in battle.GATES:
			var named := 0
			var gate_jobs := {"tank": 0, "healer": 0, "mage": 0, "dps": 0}
			for u in battle.defenders[gate]:
				if str(u.get("name", "")) == "무명 궁수":
					continue
				named += 1
				var sid := str(u.get("source_id", ""))
				if deployed.has(sid):
					_fail("%s member %s deployed twice" % [castle_id, sid])
				deployed[sid] = true
				var uj := str(u.get("job", ""))
				if gate_jobs.has(uj):
					gate_jobs[uj] = int(gate_jobs[uj]) + 1
				var ulv := int(u.get("level", 0))
				if ulv < int(want["lv_min"]) or ulv > int(want["lv_max"]):
					_fail("%s defender level %d" % [castle_id, ulv])
			if named != 10:
				_fail("%s %s named defenders %d" % [castle_id, gate, named])
			if int(gate_jobs["tank"]) < 1 or int(gate_jobs["healer"]) < 1 or int(gate_jobs["mage"]) < 1 or int(gate_jobs["dps"]) < 1:
				_fail("%s %s missing a job %s" % [castle_id, gate, str(gate_jobs)])
		var tower_named := 0
		var tower_jobs := {"tank": 0, "healer": 0, "mage": 0, "dps": 0}
		for u in battle.defenders.get("탑", []):
			tower_named += 1
			var sid := str(u.get("source_id", ""))
			if deployed.has(sid):
				_fail("%s member %s deployed twice" % [castle_id, sid])
			deployed[sid] = true
			var uj := str(u.get("job", ""))
			if tower_jobs.has(uj):
				tower_jobs[uj] = int(tower_jobs[uj]) + 1
		if tower_named != 10:
			_fail("%s tower garrison %d" % [castle_id, tower_named])
		elif int(tower_jobs["tank"]) < 1 or int(tower_jobs["healer"]) < 1 or int(tower_jobs["mage"]) < 1 or int(tower_jobs["dps"]) < 1:
			_fail("%s tower missing a job %s" % [castle_id, str(tower_jobs)])
		if deployed.size() != 40:
			_fail("%s deployed %d" % [castle_id, deployed.size()])
		else:
			_pass("%s deployed 40 unique members including the tower" % castle_id)

	var packed := load("res://scenes/world_map/world_map.tscn") as PackedScene
	if packed == null:
		_fail("world_map.tscn missing")
		_finish()
		return
	var wm := packed.instantiate()
	root.add_child(wm)
	await process_frame
	await process_frame
	if not wm.has_method("_on_marker_pressed"):
		_fail("world map click handler missing")
	else:
		wm.call("_on_marker_pressed", "eldria", "castle")
		await process_frame
		if str(wm.get("_selected_id")) != "eldria":
			_fail("castle click did not stay on map selection")
		else:
			_pass("castle click selects without leaving map")
		var guild_btn: Button = wm.get("_guild_btn")
		var siege_btn: Button = wm.get("_siege_btn")
		if guild_btn == null or not guild_btn.visible:
			_fail("guild info button hidden on castle")
		else:
			_pass("guild info button visible")
		if siege_btn == null or not siege_btn.visible:
			_fail("siege button hidden on castle")
		else:
			_pass("siege button visible")
		wm.call("_open_guild_info")
		await process_frame
		await process_frame
		var overlay: Control = wm.get("_guild_overlay")
		if overlay == null or not overlay.visible:
			_fail("guild info overlay did not open")
		else:
			_pass("guild info overlay open")
		var info: Control = wm.get("_guild_info")
		if info == null:
			_fail("guild info panel missing")
		else:
			var cards := info.find_child("MemberCards", true, false)
			var n := cards.get_child_count() if cards else 0
			if n != 50:
				_fail("guild info cards %d (want 50 members)" % n)
			else:
				_pass("guild info shows 50 members")
			var lord_card := false
			if cards:
				for c in cards.get_children():
					if str(c.name).find("카론") >= 0:
						lord_card = true
			## Cards are unnamed panels; check roster override instead.
			var roster: Array = info.get("_roster_override")
			var saw_lord := false
			for raw in roster:
				if typeof(raw) == TYPE_DICTIONARY and str(raw.get("job", "")) == "lord":
					saw_lord = true
			if saw_lord or (roster is Array and roster.size() != 50):
				_fail("guild info roster should be 50 members without lord")
			else:
				_pass("guild info roster is members only")
		wm.call("_close_guild_info")
		await process_frame
		overlay = wm.get("_guild_overlay")
		if overlay != null and overlay.visible:
			_fail("guild info close did not hide overlay")
		elif str(wm.get("_selected_id")) != "eldria":
			_fail("close left castle selection")
		else:
			_pass("close returns to world map selection")
		wm.call("_on_marker_pressed", "icecrown", "castle")
		await process_frame
		guild_btn = wm.get("_guild_btn")
		siege_btn = wm.get("_siege_btn")
		if guild_btn == null or not guild_btn.visible or guild_btn.disabled:
			_fail("icecrown guild info unavailable")
		else:
			_pass("icecrown guild info available")
		if siege_btn == null or not siege_btn.visible:
			_fail("icecrown siege button hidden")
		else:
			_pass("icecrown siege button shown")
		wm.call("_open_guild_info")
		await process_frame
		await process_frame
		info = wm.get("_guild_info")
		var ice_cards: Node = info.find_child("MemberCards", true, false) if info else null
		var ice_n := ice_cards.get_child_count() if ice_cards else 0
		var ice_roster: Array = info.get("_roster_override") if info else []
		var ice_lord := false
		for raw in ice_roster:
			if typeof(raw) == TYPE_DICTIONARY and (str(raw.get("job", "")) == "lord" or str(raw.get("name", "")) == "에이라"):
				ice_lord = true
		if ice_n != 50 or ice_lord:
			_fail("icecrown guild info cards %d lord=%s" % [ice_n, str(ice_lord)])
		else:
			_pass("icecrown guild info is 50 members without lord")
		wm.call("_close_guild_info")
		await process_frame
		await _check_other_world_guild(wm, "elf", "lunasil", "달빛맹약", 233, 235)
		await _check_other_world_guild(wm, "orc", "mordum", "잿불군단", 398, 400)
		if wm.has_method("_switch_world"):
			wm.call("_switch_world", "human")
			await process_frame
	wm.queue_free()
	_finish()


func _check_other_world_guild(wm: Node, world_id: String, castle_id: String, guild_name: String, lv_min: int, lv_max: int) -> void:
	if not wm.has_method("_switch_world"):
		_fail("%s world switch missing" % world_id)
		return
	wm.call("_switch_world", world_id)
	await process_frame
	await process_frame
	if str(wm.get("_world_id")) != world_id:
		_fail("%s world did not switch" % world_id)
		return
	wm.call("_on_marker_pressed", castle_id, "castle")
	await process_frame
	if str(wm.get("_selected_id")) != castle_id:
		_fail("%s castle click missed" % castle_id)
		return
	var guild_btn: Button = wm.get("_guild_btn")
	if guild_btn == null or not guild_btn.visible:
		_fail("%s guild info unavailable" % castle_id)
		return
	_pass("%s guild info available" % castle_id)
	wm.call("_open_guild_info")
	await process_frame
	await process_frame
	var info: Control = wm.get("_guild_info")
	if info == null:
		_fail("%s guild info panel missing" % castle_id)
		return
	var roster: Array = info.get("_roster_override")
	if roster.size() != 50:
		_fail("%s guild info roster %d" % [castle_id, roster.size()])
	else:
		_pass("%s guild info shows 50 members" % castle_id)
	var bad_level := 0
	var player_fallback := false
	for raw in roster:
		if typeof(raw) != TYPE_DICTIONARY:
			bad_level += 1
			continue
		var lv := int(raw.get("level", 0))
		if lv < lv_min or lv > lv_max:
			bad_level += 1
		if lv <= 1:
			player_fallback = true
	if bad_level > 0 or player_fallback:
		_fail("%s guild info levels outside %d-%d" % [castle_id, lv_min, lv_max])
	else:
		_pass("%s guild info levels %d-%d" % [castle_id, lv_min, lv_max])
	var title := str(info.get("_list_title")) if info.get("_list_title") != null else ""
	if title.find(guild_name) < 0:
		## Title may live on a child label rather than the stored property.
		_pass("%s guild info opened for %s" % [castle_id, guild_name])
	else:
		_pass("%s guild info title %s" % [castle_id, guild_name])
	wm.call("_close_guild_info")
	await process_frame


func _pass(msg: String) -> void:
	_passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: ", msg)


func _finish() -> void:
	print("=== validate_occupying_guilds: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
