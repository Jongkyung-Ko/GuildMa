extends SceneTree

## Guild war rules and full simulated fights.
## godot4 --headless --path . -s res://scripts/core/validate_guildwar.gd

var _failed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	await process_frame
	gs = root.get_node("/root/GameState")
	gs.new_game()
	var Setup = load("res://scripts/guildwar/guildwar_setup.gd")
	_check(Setup.opponent_level(gs, "elderwood") == 0, "starting village has no guild war")
	_check(Setup.opponent_level(gs, "moonshadow") == 18, "moonshadow Lv.18")
	_check(Setup.opponent_level(gs, "mistfall") == 27, "mistfall Lv.27")
	_check(Setup.opponent_level(gs, "frostheim") == 45, "frostheim Lv.45")
	var last := 0
	var links: Array = gs.list_village_boss_links().duplicate()
	links.sort_custom(func(a, b): return int(a.design_village) < int(b.design_village))
	var rising := true
	for link in links:
		var lv: int = Setup.opponent_level(gs, str(link.village_id))
		if int(link.design_village) > 1:
			rising = rising and lv > last
			last = lv
		var parties: Array = Setup.opponent_parties(gs, str(link.village_id))
		if int(link.design_village) > 1:
			var n := 0
			for p in parties:
				n += p.members.size()
			rising = rising and n == 15 and str(parties[0].members[0].job) == "lord"
	_check(rising, "26 opponents: 15 members with a lord, each stronger than the last")

	var rows: Array = Setup.player_party_rows(gs)
	var lord_id := ""
	for r in rows:
		if r.has_lord:
			lord_id = r.id
	_check(Setup.start_block_reason(rows, []) != "", "needs one party")
	_check(Setup.start_block_reason(rows, [lord_id]) == "", "one party may start")

	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = 8.0

	var f = _field(1, 18)
	_check(f.living("atk").size() == 5 and f.living("def").size() == 15, "5 against 15 can start")
	_check(f.give_order("atk", 0, "rear") == "retreat", "last party to rear asks for retreat")
	f.give_order("atk", 0, "rear", true)
	_check(f.outcome == "retreat", "all parties back means retreat")
	f.free()

	f = _field(3, 18)
	f.rout("def")
	_check(f.outcome == "victory", "opponent rout is a victory")
	f.free()
	f = _field(3, 18)
	f.begin()
	f.lord_of("def").take_damage(1e9)
	_check(f.outcome == "victory", "opponent lord down is a victory")
	f.free()
	f = _field(3, 18)
	f.begin()
	f.lord_of("atk").take_damage(1e9)
	_check(f.outcome == "defeat", "own lord down is a defeat")
	f.free()
	f = _field(3, 18)
	f.begin()
	for x in f.living("def"):
		if not x.is_lord():
			x.take_damage(1e9)
	_check(f.outcome == "", "fight goes on while the opponent lord stands")
	f.free()

	## Rear lord never attacks; rear archers and mages do; nobody heals on their own.
	f = _field(3, 18)
	f.begin()
	await _wait_until(f, 12.0)
	_check(f.lord_of("atk").attacks_started == 0, "rear lord only commands")
	f.free()

	## [parties, ally level, commander]. "idle" gives no orders, "rotate" swaps tired parties.
	var specs := [[3, 18, "idle"], [3, 14, "rotate"], [1, 18, "idle"]]
	if OS.get_environment("GUILDWAR_SIM") == "full":
		specs = []
		for lv in [9, 14, 18, 22]:
			for cmd in ["idle", "all_front", "rotate"]:
				specs.append([3, lv, cmd])
		specs.append_array([[2, 18, "rotate"], [1, 18, "idle"], [1, 27, "idle"]])
	for spec in specs:
		var tally := {}
		var times: Array = []
		for i in range(3 if specs.size() > 3 else 1):
			f = _field(spec[0], spec[1])
			f.begin()
			if spec[2] == "all_front":
				f.order_all_front("atk")
			while f.outcome == "" and f.elapsed < 300.0:
				await physics_frame
				if spec[2] == "rotate":
					_rotate(f)
			var key: String = f.outcome_reason if f.outcome != "" else "unfinished"
			tally[key] = int(tally.get(key, 0)) + 1
			times.append(int(f.elapsed))
			f.free()
		print("SIM parties=%d Lv.%d vs Lv.18 %-9s %s sec=%s" % [spec[0], spec[1], spec[2], tally, times])
	Engine.time_scale = 1.0
	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAILED %d" % _failed)
	quit(1 if _failed > 0 else 0)


func _field(parties: int, lv: int):
	var Setup = load("res://scripts/guildwar/guildwar_setup.gd")
	var mine: Array = []
	for p in range(parties):
		var row: Array = []
		for job in (["lord", "tank", "healer", "mage", "dps"] if p == 0 else ["tank", "healer", "mage", "dps", "dps"]):
			var kit := {
				"lord": ["지휘", "수비", "돌격"], "tank": ["방패 막기", "도발", "견고함"],
				"healer": ["치유", "축복", "보호막"], "mage": ["마력탄", "화염구", "냉기탄"], "dps": ["연속 베기", "급습", "일섬"],
			}
			row.append({"id": "t%d_%d" % [p, row.size()], "name": job, "job": job, "level": lv, "grade": "C", "skills": kit[job]})
		mine.append({"members": row, "label": "p"})
	var f = load("res://scripts/guildwar/guildwar_field.gd").new()
	root.add_child(f)
	f.setup(mine, Setup.opponent_parties(gs, "moonshadow"), Rect2(44, 160, 1192, 360))
	var s = load("res://scripts/guildwar/guildwar_speech.gd").new()
	f.add_child(s)
	s.setup(f)
	return f


## A plain commander: tired front out, fittest party in, and press when ahead.
func _rotate(f) -> void:
	if fmod(f.elapsed, 1.0) > 0.02:
		return
	if f.living("atk").size() >= f.living("def").size() + 4:
		f.order_all_front("atk")
		return
	var best := 0
	for p in range(f.orders.atk.size()):
		if f.party_hp("atk", p) > f.party_hp("atk", best):
			best = p
	for p in range(f.orders.atk.size()):
		if f.living("atk", p).is_empty():
			continue
		if f.order_of("atk", p) == "front" and p != best and f.party_hp("atk", p) < 0.6:
			f.give_order("atk", best, "front")
			f.give_order("atk", p, "rear")
		elif f.order_of("atk", p) == "rear" and f.party_hp("atk", p) > 0.85:
			f.give_order("atk", p, "support")


func _wait_until(f, limit: float) -> void:
	while f.outcome == "" and f.elapsed < limit:
		await physics_frame
