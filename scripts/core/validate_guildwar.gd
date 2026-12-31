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

	_check_cast_sheets()
	await _check_village_lock()
	await _check_damage_and_items()
	await _check_hud()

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


func _check_damage_and_items() -> void:
	var f = _field(3, 18)
	f.begin()
	var foe = f.living("def", 1)[0]
	foe._damage_taken_mult = 1.0
	foe._barrier = 0.0
	var before: float = foe.hp
	foe.take_damage(90.0)
	var took: float = before - foe.hp
	var mine = f.living("atk", 1)[0]
	mine._damage_taken_mult = 1.0
	mine._barrier = 0.0
	before = mine.hp
	mine.take_damage(90.0)
	_check(absf(took - 30.0) < 0.1 and absf(before - mine.hp - 30.0) < 0.1, "both guilds take one third of the damage")

	for id in ["potion_hp_s", "potion_hp_party", "party_def_x2", "summon_golem", "bomb_low", "elixir_str"]:
		gs.add_item(id, 2)
	var qty: int = gs.inventory_qty("potion_hp_s")
	before = mine.hp
	_check(f.use_item("potion_hp_s", mine).ok and gs.inventory_qty("potion_hp_s") == qty - 1 and mine.hp > before, "potion heals the chosen member and is spent")
	var fresh = f.living("atk", 0)[0]
	_check(not f.use_item("potion_hp_s", fresh).ok and gs.inventory_qty("potion_hp_s") == qty - 1, "full HP refuses a potion and keeps it")
	qty = gs.inventory_qty("bomb_low")
	_check(not f.use_item("bomb_low").ok and gs.inventory_qty("bomb_low") == qty, "bombs are refused")
	var def_before: float = mine.defense
	_check(f.use_item("party_def_x2").ok and mine.defense > def_before * 1.5, "defense boost reaches the guild")
	var atk_before: float = mine.atk
	_check(f.use_item("elixir_str").ok and mine.atk > atk_before, "strength elixir raises attack")
	_check(f.use_item("summon_golem").ok and not f.use_item("summon_golem").ok, "one golem at a time")
	_check(f.living("atk").size() == 16 and f.members_of("atk").size() == 15, "a summon is not a member")
	for x in f.living("atk"):
		if x.is_summon:
			x.take_damage(1e9)
	_check(f.outcome == "" and f.fallen_ids("atk").is_empty(), "a fallen summon changes nothing")
	f.free()


## Presses the painted areas the way a finger would.
func _check_hud() -> void:
	var f = _field(3, 18)
	f.begin()
	var hud = load("res://scripts/guildwar/guildwar_hud.gd").new()
	root.add_child(hud)
	hud.setup(f, "A", "B", "T", f.PARTY_COLORS)
	var got: Array = []
	hud.order_pressed.connect(func(p, o): got.append([p, o]))
	hud.item_used.connect(func(id, who): got.append([id, who]))
	await process_frame
	await process_frame
	_tap(hud, "order", [2, "rear"])
	_check(got == [[2, "rear"]], "order buttons send party and order")
	got.clear()
	var who = f.living("atk", 1)[0]
	_tap(hud, "item", ["potion_hp_s"])
	hud.queue_redraw()
	await process_frame
	await process_frame
	_check(got.is_empty() and hud.armed_item == "potion_hp_s", "a single potion waits for a member")
	_tap(hud, "member", [who])
	_check(got.size() == 1 and got[0][0] == "potion_hp_s" and got[0][1] == who, "tapping a portrait uses it on that member")
	got.clear()
	_tap(hud, "item", ["party_def_x2"])
	_check(got.size() == 1, "guild-wide items work with one tap")
	hud.free()
	f.free()


func _tap(hud, id: String, args: Array) -> void:
	for h in hud._hits:
		if h.id == id and h.args == args:
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = h.rect.get_center()
				hud._gui_input(e)
			return
	_check(false, "no touch area for %s %s" % [id, args])


## Every cast the hunts use has an up-to-date sheet, and a second use needs no loading.
func _check_cast_sheets() -> void:
	var Catalog = load("res://scripts/combat/skill_catalog.gd")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills/skill_frames.json"))
	var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills/cast_sheets.json")).sheets
	var rows: Array = doc.skills.values()
	for member in doc.members.values():
		rows.append_array(member.values())
	var bad: Array = []
	for row in rows:
		var info: Dictionary = sheets.get(str(row.dir), {})
		if info.is_empty() or int(info.count) != row.frames.size() - int(row.get("combat_from", 0)) or not ResourceLoader.exists(str(info.sheet)):
			bad.append(row.dir)
	_check(bad.is_empty(), "cast sheets match skill_frames.json %s" % str(bad))
	var first: Dictionary = Catalog.combat_cast("SK_MAG_002")
	_check(not first.is_empty() and first.frames == Catalog.combat_cast("SK_MAG_002").frames, "a cast stays in memory")


## Villages open only by winning their guild war; debug mode opens them without a win. Old saves start over.
func _check_village_lock() -> void:
	var router: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.debug_mode = false
	var open: Array = []
	var no_war: Array = []
	for link in gs.list_village_boss_links():
		var vid := str(link.village_id)
		if gs.is_village_open(vid):
			open.append(vid)
		elif GuildwarSetup.opponent_level(gs, vid) <= 0 or GuildwarSetup.opponent_parties(gs, vid).size() != 3:
			no_war.append(vid)
	_check(open == ["elderwood"], "only the starting village is open %s" % str(open))
	_check(no_war.is_empty(), "every locked village has a guild war %s" % str(no_war))
	router.go_village_town("moonshadow")
	_check(gs.current_village_town_id() == "elderwood", "a locked village cannot be entered")
	_check(not router.go_village_hunt("moonshadow").ok and not router.go_village_dungeon("moonshadow").ok \
		and not router.go_village_expedition("moonshadow").ok, "its hunt and dungeon are closed too")
	var map: Control = load("res://scenes/world_map/world_map.tscn").instantiate()
	root.add_child(map)
	map._on_marker_pressed("moonshadow", "village")
	_check(map._guildwar_btn.visible and not map._town_btn.visible and map._guild_btn.visible \
		and gs.current_village_town_id() == "elderwood", "map offers the guild war instead")
	gs.mark_guildwar_won("moonshadow")
	map._select_marker("moonshadow")
	_check(not map._guildwar_btn.visible and map._town_btn.visible, "map offers entry after a win")
	map.free()
	gs.guildwar_wins = {}
	_check(gs.load_game() and gs.is_village_open("moonshadow") and not gs.is_village_open("mistfall"), "the win is saved")
	gs.new_game()
	gs.debug_mode = true
	router.go_village_town("moonshadow")
	_check(gs.current_village_town_id() == "moonshadow" and gs.guildwar_wins.is_empty(), "debug enters a locked village without recording a win")
	gs.debug_mode = false
	root.set_meta("village_town_id", "elderwood")
	## A finished battle opens the village only on victory.
	for kind in ["defeat", "retreat", "victory"]:
		gs.new_game()
		root.set_meta("guildwar_village_id", "moonshadow")
		var sc: Node = load("res://scenes/guildwar/guildwar.tscn").instantiate()
		root.add_child(sc)
		await sc.start_battle()
		sc.field.fighting = false
		sc._on_finished(kind, "")
		_check(gs.is_village_open("moonshadow") == (kind == "victory"), "%s leaves the village %s" % [kind, "open" if kind == "victory" else "locked"])
		await create_timer(1.8).timeout
		sc.free()
	## Outdated save.
	for path in [gs.slot_path(gs.current_slot), gs.LEGACY_SAVE_PATH]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string('{"gold": 77}')
		f.close()
	_check(not gs.load_game(), "an old save is not loaded")
	gs._set_aside_old_save()
	_check(gs.save_was_reset and not FileAccess.file_exists(gs.LEGACY_SAVE_PATH) and FileAccess.file_exists(gs.OLD_SAVE_PATH), "an old save is set aside")
	gs.new_game()
	gs.save_was_reset = false
	gs._set_aside_old_save()
	_check(not gs.save_was_reset and gs.load_game(), "a new save is kept")
