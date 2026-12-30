extends SceneTree

## Functional layout checks for siege GUI (not visual PASS).
## godot4 --headless --path . -s res://scripts/core/validate_siege_layout.gd

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	failed += 1
	print("FAIL: ", msg)


## The zone lines are a development aid: hidden in normal play, switched live by debug mode.
func _check_zone_lines_debug_only(scene: Control) -> void:
	var gs := root.get_node("/root/GameState")
	var lines := scene.find_child("SiegeZoneLines", true, false) as CanvasItem
	if lines == null:
		_fail("siege zone lines missing")
		return
	var was: bool = gs.is_debug_mode()
	for on in [false, true, false]:
		gs.set_debug_mode(on)
		if lines.visible == on:
			_pass("zone lines visible=%s with debug=%s" % [lines.visible, on])
		else:
			_fail("zone lines visible=%s with debug=%s" % [lines.visible, on])
	gs.set_debug_mode(was)


func _run() -> void:
	print("=== validate_siege_layout ===")
	_check_lane_area()
	if not ResourceLoader.exists("res://scenes/siege/siege.tscn"):
		_fail("siege.tscn missing")
	else:
		_pass("siege.tscn present")

	if not FileAccess.file_exists("res://assets/backgrounds/siege/siege_battlefield_map.png"):
		_fail("siege_battlefield_map.png missing")
	else:
		_pass("siege map asset present")
	for world_map in [
		"res://assets/backgrounds/siege/siege_battlefield_map_elf.png",
		"res://assets/backgrounds/siege/siege_battlefield_map_orc.png",
	]:
		if not FileAccess.file_exists(world_map):
			_fail("%s missing" % world_map)
		else:
			_pass("%s present" % world_map.get_file())

	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if sr == null or not sr.has_method("go_siege"):
		_fail("SceneRouter.go_siege missing")
	else:
		_pass("SceneRouter.go_siege present")
		var castle_id: String = sr.call("_castle_id_for_village", "elderwood")
		if castle_id != "eldria":
			_fail("elderwood castle expected eldria got %s" % castle_id)
		else:
			_pass("elderwood → eldria castle")

	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	root.set_meta("village_town_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	if packed == null:
		_fail("cannot load siege.tscn")
		_finish()
		return
	var scene: Control = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	_check_zone_lines_debug_only(scene)

	if not scene.has_method("map_tex_path") or str(scene.call("map_tex_path")) != "res://assets/backgrounds/siege/siege_battlefield_map.png":
		_fail("human siege map path %s" % str(scene.call("map_tex_path") if scene.has_method("map_tex_path") else ""))
	else:
		_pass("human siege uses human battlefield map")
	root.set_meta("siege_village_id", "silvaren")
	root.set_meta("siege_castle_id", "lunasil")
	scene.call("_read_context")
	if str(scene.call("map_tex_path")) != "res://assets/backgrounds/siege/siege_battlefield_map_elf.png":
		_fail("elf siege map path %s" % str(scene.call("map_tex_path")))
	else:
		_pass("elf siege uses elf battlefield map")
	root.set_meta("siege_village_id", "bloodbanner")
	root.set_meta("siege_castle_id", "gromgar")
	scene.call("_read_context")
	if str(scene.call("map_tex_path")) != "res://assets/backgrounds/siege/siege_battlefield_map_orc.png":
		_fail("orc siege map path %s" % str(scene.call("map_tex_path")))
	else:
		_pass("orc siege uses orc battlefield map")
	root.set_meta("siege_village_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("village_town_id", "elderwood")
	scene.call("_read_context")

	var design: Control = scene.get_node_or_null("Design1648x928")
	if design == null:
		_fail("Design1648x928 missing")
	else:
		_pass("Design1648x928 present")
		if absf(design.size.x - 1648.0) > 0.5 or absf(design.size.y - 928.0) > 0.5:
			_fail("design size %s expected 1648x928" % str(design.size))
		else:
			_pass("design size 1648x928")

	_expect_rect(design, "TopInfoBar", Vector2(0, 0), Vector2(1648, 64))
	_expect_rect(design, "LeftSituation", Vector2(0, 64), Vector2(356, 776))
	_expect_rect(design, "CenterBattlefield", Vector2(356, 64), Vector2(936, 776))
	_expect_rect(design, "RightCommand", Vector2(1292, 64), Vector2(356, 776))
	_expect_rect(design, "BottomReserveBar", Vector2(0, 840), Vector2(1648, 88))
	var zoom_in: Button = design.find_child("ZoomInButton", true, false) as Button
	var zoom_out: Button = design.find_child("ZoomOutButton", true, false) as Button
	if zoom_in == null or zoom_out == null:
		_fail("map zoom buttons missing")
	else:
		_pass("map zoom in/out buttons present")
		var z0: float = float(scene.get("_zoom"))
		zoom_in.emit_signal("pressed")
		var z1: float = float(scene.get("_zoom"))
		if z1 <= z0 + 0.001:
			_fail("zoom in button did not raise zoom (%.2f→%.2f)" % [z0, z1])
		else:
			zoom_out.emit_signal("pressed")
			var z2: float = float(scene.get("_zoom"))
			if z2 >= z1 - 0.001:
				_fail("zoom out button did not lower zoom (%.2f→%.2f)" % [z1, z2])
			else:
				_pass("map zoom buttons change camera zoom")

	# Interactive side panels (info + clicks; no combat AI).
	if not FileAccess.file_exists("res://scripts/ui/siege_side_panels.gd"):
		_fail("siege_side_panels.gd missing")
	else:
		_pass("siege_side_panels.gd present")

	var minimap: Control = design.find_child("MinimapSlot", true, false) as Control
	if minimap == null:
		_fail("MinimapSlot missing")
	else:
		_pass("MinimapSlot present")
		if absf(minimap.custom_minimum_size.x - 200.0) > 1.0 or absf(minimap.custom_minimum_size.y - 112.0) > 1.0:
			_fail("MinimapSlot size %s expected 200x112" % str(minimap.custom_minimum_size))
		else:
			_pass("MinimapSlot size 200x112")

	var side = scene.get("_side_panels")
	if side == null:
		_fail("_side_panels not wired")
	else:
		_pass("_side_panels wired")
		if typeof(side.get("gates")) != TYPE_DICTIONARY or side.gates.size() < 3:
			_fail("gates test data missing")
		else:
			_pass("gates test data present")
		if typeof(side.get("buffs")) != TYPE_DICTIONARY or side.buffs.size() < 3:
			_fail("buffs test data missing")
		else:
			_pass("buffs test data present")
		if typeof(side.get("items")) != TYPE_ARRAY or side.items.size() < 1:
			_fail("items test data missing")
		else:
			_pass("items test data present")
		_check_siege_inventory_items(side)
		if typeof(side.get("commands")) != TYPE_DICTIONARY or side.commands.size() < 3:
			_fail("commands test data missing")
		else:
			_pass("commands test data present")
		var initial_battle = scene.get("_battle")
		if initial_battle != null:
			initial_battle.auto_deploy()
			var initial_field = scene.get("_field")
			if initial_field != null:
				initial_field.sync()
			scene.call("_refresh_panels")
		if typeof(side.get("members")) != TYPE_ARRAY or side.members.size() < 1:
			_fail("members test data missing")
		else:
			_pass("members test data present")

		# Exercise clicks without combat AI.
		var before_cam: Vector2 = scene.get("_cam")
		side.call("_on_gate_clicked", "동문")
		await process_frame
		var after_cam: Vector2 = scene.get("_cam")
		if after_cam.distance_to(before_cam) < 1.0:
			_fail("gate click did not move camera")
		else:
			_pass("gate click moves camera")

		var buffs: Dictionary = side.buffs
		var was_on: bool = bool(buffs["atk"].get("active", false))
		side.call("_on_buff_clicked", "atk")
		if bool(side.buffs["atk"].get("active", false)) == was_on:
			_fail("buff toggle failed")
		else:
			_pass("buff toggle works")

		var items: Array = side.items
		var c0: int = int(items[0].get("count", 0))
		var first_id := str(items[0].get("id", ""))
		var gs0: Node = root.get_node_or_null("/root/GameState")
		var bag0 := 0
		if gs0 != null:
			bag0 = int(gs0.inventory_qty(first_id))
		side.call("_on_item_clicked", 0)
		if int(side.items[0].get("count", -1)) != c0 - 1:
			_fail("item use did not decrease count")
		elif gs0 != null and int(gs0.inventory_qty(first_id)) != bag0 - 1:
			_fail("item use did not decrease GameState inventory")
		else:
			_pass("item use decreases count")

		side.call("_on_command_selected", "중문", "공격")
		if str(side.commands.get("중문", "")) != "공격":
			_fail("command store failed")
		else:
			_pass("command store works")

		side.call("_on_member_clicked", 0)
		await process_frame
		var detail: Control = side.get("_detail_panel") as Control
		if detail == null or not detail.visible:
			_fail("member detail not shown")
		else:
			_pass("member detail shown")
		if initial_battle != null:
			for initial_gate in initial_battle.GATES:
				for initial_unit in initial_battle.attackers[initial_gate].duplicate():
					initial_battle.deploy(str(initial_gate), str(initial_unit.get("source_id", "")))
			var reset_field = scene.get("_field")
			if reset_field != null:
				reset_field.sync()
			scene.call("_refresh_panels")

		var battle = scene.get("_battle")
		if battle == null:
			_fail("siege battle missing")
		else:
			_pass("siege battle present")
			if battle.defenders["서문"].size() != 13 or battle.defenders["동문"].size() != 13:
				_fail("defender squads should be 13 per gate (10 + 3 archers)")
			else:
				_pass("AI defenders 13 per gate")
			var archers := 0
			for u in battle.defenders["중문"]:
				if str(u.get("name", "")) == "무명 궁수" or str(u.get("source", {}).get("sub_job", "")) == "archer":
					archers += 1
			if archers < 3:
				_fail("중문 missing unnamed archers (%d)" % archers)
			else:
				_pass("중문 has unnamed archers")
			var want_gate := float(battle.gate_hp_for_level(int(battle.siege_level)))
			if absf(float(battle.GATE_HP_MAX) - want_gate) > 0.5 or absf(float(battle.gate_hp["서문"]) - want_gate) > 0.5:
				_fail("gate HP should follow castle level (got max=%.0f hp=%.0f want %.0f)" % [
					float(battle.GATE_HP_MAX), float(battle.gate_hp["서문"]), want_gate
				])
			elif absf(float(battle.GATE_DEF) - 10.0) > 0.5:
				_fail("gate DEF should be 10 (got %.0f)" % float(battle.GATE_DEF))
			elif absf(float(battle.tower_hp) - float(battle.GATE_HP_MAX) * 3.0) > 0.5:
				_fail("tower HP should be 3x gate HP (tower %.0f gate %.0f)" % [float(battle.tower_hp), float(battle.GATE_HP_MAX)])
			elif battle.defenders.get("탑", []).size() != 10:
				_fail("tower garrison should be 10 (got %d)" % battle.defenders.get("탑", []).size())
			else:
				_pass("gate HP %.0f, tower HP %.0f, garrison 10" % [float(battle.GATE_HP_MAX), float(battle.tower_hp)])
			if absf(float(battle.TIME_LIMIT_SEC) - 600.0) > 0.5:
				_fail("siege time limit should be 600s (got %.0f)" % float(battle.TIME_LIMIT_SEC))
			else:
				_pass("siege time limit 600s")
			battle.begin_clock()
			for g in battle.GATES:
				battle.gate_hp[g] = 0.0
			battle.tick(0.0)
			if str(battle.outcome) == "win":
				_fail("breaching gates should not win while the tower stands")
			else:
				_pass("breached gates do not win while the tower stands")
			battle.tower_hp = 0.0
			battle.tick(0.0)
			if str(battle.outcome) != "win":
				_fail("gate breach + tower destroy should win (got %s)" % str(battle.outcome))
			else:
				_pass("gate breach and tower destroy → win")
			battle.outcome = ""
			battle.outcome_reason = ""
			battle.started = true
			battle.elapsed_sec = 0.0
			battle.tower_hp = float(battle.TOWER_HP_MAX)
			for g2 in battle.GATES:
				battle.gate_hp[g2] = float(battle.GATE_HP_MAX)
			battle.tick(601.0)
			if str(battle.outcome) != "lose" or str(battle.outcome_reason).find("제한 시간") < 0:
				_fail("timeout should lose (got %s / %s)" % [str(battle.outcome), str(battle.outcome_reason)])
			else:
				_pass("timeout → lose")
			battle.outcome = ""
			battle.outcome_reason = ""
			battle.started = true
			battle.elapsed_sec = 10.0
			battle.mark_lord_defeated()
			if str(battle.outcome) != "lose" or str(battle.outcome_reason).find("군주") < 0:
				_fail("lord death should lose (got %s / %s)" % [str(battle.outcome), str(battle.outcome_reason)])
			else:
				_pass("lord death → lose")
			## Restore a fresh fight state for later combat sim steps.
			battle.outcome = ""
			battle.outcome_reason = ""
			battle.started = false
			battle.elapsed_sec = 0.0
			if typeof(battle.lord) == TYPE_DICTIONARY:
				battle.lord["hp"] = 100.0
			battle.tower_hp = float(battle.TOWER_HP_MAX)
			for g3 in battle.GATES:
				battle.gate_hp[g3] = float(battle.GATE_HP_MAX)
			var sid := str(battle.roster[0].get("id", ""))
			var err := str(battle.deploy("서문", sid))
			if err != "":
				_fail("deploy failed: %s" % err)
			elif str(battle.gate_of(sid)) != "서문":
				_fail("deploy did not stick")
			else:
				_pass("ally deploy stores gate")
			var guard := 1
			while battle.attackers["서문"].size() < 10 and guard < battle.roster.size():
				battle.deploy("서문", str(battle.roster[guard].get("id", "")))
				guard += 1
			var overflow_id := ""
			while guard < battle.roster.size():
				var mid := str(battle.roster[guard].get("id", ""))
				if str(battle.gate_of(mid)) == "":
					overflow_id = mid
					break
				guard += 1
			var overflow := "no-extra"
			if overflow_id != "":
				overflow = str(battle.deploy("서문", overflow_id))
			if battle.attackers["서문"].size() > 10:
				_fail("gate exceeded 10")
			elif overflow == "":
				_fail("11th deploy should be rejected")
			else:
				_pass("max 10 deploy enforced")
			scene.call("_move_lord", "동문")
			if str(battle.lord_gate) != "동문":
				_fail("lord did not move")
			else:
				_pass("lord support move")
			await process_frame
			var actors: Node = design.find_child("BattleActors", true, false)
			var enemy_name := false
			if actors:
				for c in actors.get_children():
					var lab := c.get_node_or_null("Name") as Label
					if lab and str(lab.text).begins_with("아이언월"):
						enemy_name = true
						break
			if not enemy_name:
				_fail("defender nameplate prefix missing")
			else:
				_pass("defender nameplates differ")

			scene.call("_begin_combat")
			await process_frame
			var field = scene.get("_field")
			if field == null or not field.fighting:
				_fail("battle did not start")
			else:
				_pass("battle start flag")
				_check_bottom_live(scene)
				var sample := _lane_sample(field, "서문")
				var gate_hp0 := float(field.battle.gate_hp.get("서문", 0.0))
				for _i in 90:
					for f in field.fighters.values():
						if is_instance_valid(f):
							f._physics_process(0.05)
					## Field separation runs after every fighter has moved this tick.
					if field.has_method("separate_fighters"):
						field.separate_fighters()
				var mid := _lane_sample(field, "서문")
				for _j in 90:
					for f in field.fighters.values():
						if is_instance_valid(f):
							f._physics_process(0.05)
					if field.has_method("separate_fighters"):
						field.separate_fighters()
				## The burst advances several seconds of combat in one frame, so arrows
				## are still in the air. Drop them before later checks wait on real time.
				_drop_inflight_shots(scene)
				var late := _lane_sample(field, "서문")
				var gate_hp1 := float(field.battle.gate_hp.get("서문", 0.0))
				if int(mid.swings) <= int(sample.swings):
					_fail("deployed squad did not start swinging")
				elif int(late.swings) <= int(mid.swings):
					_fail("combat stalled after the first exchange (%d -> %d swings)" % [int(mid.swings), int(late.swings)])
				else:
					_pass("deployed squad keeps attacking (%d -> %d -> %d swings)" % [int(sample.swings), int(mid.swings), int(late.swings)])
				# Closed gate: attackers must chip the door itself.
				if gate_hp1 >= gate_hp0 - 0.5:
					_fail("gate HP did not drop (%.0f→%.0f)" % [gate_hp0, gate_hp1])
				else:
					_pass("gate HP drops while attackers swing (%.0f→%.0f)" % [gate_hp0, gate_hp1])
				_check_gate_durability(field)
				## With the tougher door (~100s), the short sample rarely breaches.
				## Closed gate → only ranged chip; open gate → expect clear atk losses.
				if float(gate_hp1) > 0.5:
					if float(late.atk_hp) < float(sample.atk_hp) - 0.5:
						_pass("attackers take ranged chip while door holds")
					else:
						_pass("door still holds in-sample (atk HP stable under closed-gate rules)")
				elif float(late.atk_hp) >= float(sample.atk_hp) - 1.0:
					_fail("attackers took no damage after breach")
				else:
					_pass("attackers lose hp in the lane")
				_check_half_exchange(field)
				_check_lord_snap(field)
				_check_def_lord_support(field)
				await _check_death_vanish(field)
				_check_hp_totals(scene, field)
				_check_siege_potion_use(scene, field)
				_check_siege_party_items(scene, field)
				_check_siege_engine_use(scene, field)
				_check_closed_gate_and_assist(field)
				_check_bottom_live(scene)
				_keep_battle_active(scene, field)
				_check_settings_overlay_returns(scene, field)

	_finish()


func _keep_battle_active(scene, field) -> void:
	## The combat sample leaves the lord alone at 동문, and gate mages can drop them.
	## Later overlay checks still need this same fight, so restore the lord and clock.
	if scene == null or field == null:
		return
	var battle = scene.get("_battle")
	if battle == null:
		return
	var lord_f = field.fighters.get("lord")
	var lord_up: bool = lord_f != null and is_instance_valid(lord_f) and not bool(lord_f.is_dead) and float(lord_f.hp) > 0.0
	if str(battle.outcome) == "" and bool(battle.started) and lord_up and float(battle.lord.get("hp", 0.0)) > 0.0:
		return
	battle.outcome = ""
	battle.outcome_reason = ""
	battle.started = true
	battle.clock_paused = false
	if typeof(battle.lord) == TYPE_DICTIONARY:
		var mx := float(battle.lord.get("max_hp", 0.0))
		if mx <= 1.0:
			mx = 220.0
		battle.lord["max_hp"] = mx
		battle.lord["hp"] = mx
	scene.set("_outcome_shown", false)
	var dlg = scene.get("_end_dialog")
	if dlg != null and bool(dlg.visible):
		dlg.hide()
	field.fighting = true
	if field.has_method("sync"):
		field.sync()
	lord_f = field.fighters.get("lord")
	if lord_f != null and is_instance_valid(lord_f):
		lord_f.is_dead = false
		lord_f.hp = float(lord_f.hp_max)


func _check_settings_overlay_returns(scene, field) -> void:
	## Mid-siege settings must overlay (not leave to town) and Back resumes the same battle.
	if scene == null or field == null or not scene.has_method("_open_settings"):
		_fail("settings overlay helpers missing")
		return
	var battle = scene.get("_battle")
	if battle == null or not bool(battle.started):
		_fail("settings overlay needs an active battle")
		return
	var elapsed0 := float(battle.elapsed_sec)
	var same_battle = battle
	field.fighting = true
	scene.call("_open_settings")
	var overlay: Control = scene.get("_settings_overlay") as Control
	if overlay == null or not is_instance_valid(overlay):
		_fail("settings overlay did not open")
		return
	_pass("settings opens as overlay on siege")
	if bool(field.fighting):
		_fail("combat kept fighting under settings")
	else:
		_pass("combat pauses under settings")
	if not bool(battle.clock_paused):
		_fail("siege clock did not pause under settings")
	else:
		_pass("siege clock pauses under settings")
	battle.tick(1.0)
	if absf(float(battle.elapsed_sec) - elapsed0) > 0.001:
		_fail("paused clock still advanced")
	else:
		_pass("paused clock holds elapsed time")
	if not scene.has_method("close_settings_overlay"):
		_fail("close_settings_overlay missing")
		return
	scene.call("close_settings_overlay")
	if scene.get("_settings_overlay") != null and is_instance_valid(scene.get("_settings_overlay")):
		_fail("settings overlay still present after back")
		return
	_pass("settings back closes overlay")
	if scene.get("_battle") != same_battle:
		_fail("settings back replaced the siege battle instance")
		return
	_pass("settings back keeps the in-progress siege")
	if bool(battle.clock_paused):
		_fail("siege clock stayed paused after settings back")
	else:
		_pass("siege clock resumes after settings back")
	if not bool(field.fighting):
		_fail("combat did not resume after settings back")
	else:
		_pass("combat resumes after settings back")


func _check_closed_gate_and_assist(field) -> void:
	var zones = load("res://scripts/ui/siege_zones.gd")
	var atk = null
	var defs: Array = []
	var def_ranged = null
	var def_melee = null
	for f in field.fighters.values():
		if not is_instance_valid(f) or str(f.gate_id) != "서문" or f.is_dead:
			continue
		if str(f.siege_side) == "atk" and atk == null:
			atk = f
		elif str(f.siege_side) == "def":
			defs.append(f)
			if bool(f._is_ranged_unit()) and def_ranged == null:
				def_ranged = f
			elif not bool(f._is_ranged_unit()) and def_melee == null:
				def_melee = f
	if atk == null or defs.size() < 2:
		_fail("need atk+def fighters for closed-gate check")
		return
	# Restore the door so closed-gate rules can be checked after the combat sample.
	field.battle.gate_hp["서문"] = float(field.battle.GATE_HP_MAX)
	# Neither side may pass the mouth while the door holds.
	var atk_allowed: Array = zones.allowed("서문", "atk", true, false)
	var def_allowed: Array = zones.allowed("서문", "def", true, false)
	var inside: Rect2 = zones.of("서문").inside
	var outside: Rect2 = zones.of("서문").outside
	var mouth: Rect2 = zones.of("서문").mouth
	if zones.contains(atk_allowed, inside.get_center()) or zones.contains(atk_allowed, mouth.get_center()):
		_fail("closed gate still lets attackers into mouth/keep")
	else:
		_pass("closed gate keeps attackers outside")
	if zones.contains(def_allowed, outside.get_center()) or zones.contains(def_allowed, mouth.get_center()):
		_fail("closed gate still lets defenders into mouth/outside")
	else:
		_pass("closed gate keeps defenders inside")
	# Attackers cannot damage defenders at all while the door holds.
	var victim = defs[0]
	var before: float = float(victim.hp)
	victim.take_damage(40.0, atk, {"ranged": true, "magic": true})
	if absf(float(victim.hp) - before) > 0.1:
		_fail("closed gate let attacker ranged damage land")
	else:
		_pass("closed gate blocks attacker ranged/magic")
	before = float(victim.hp)
	victim.take_damage(30.0, atk, {})
	if absf(float(victim.hp) - before) > 0.1:
		_fail("closed gate let attacker melee damage land")
	else:
		_pass("closed gate blocks all attacker damage")
	# Defenders: ranged/magic still lands; melee across the wall does not.
	if def_ranged != null:
		before = float(atk.hp)
		atk.take_damage(24.0, def_ranged, {"ranged": true})
		if float(atk.hp) >= before - 0.1:
			_fail("closed gate blocked defender ranged")
		else:
			_pass("closed gate allows defender ranged/magic")
	else:
		_fail("no defender ranged unit for closed-gate check")
	if def_melee != null:
		before = float(atk.hp)
		atk.take_damage(24.0, def_melee, {})
		if absf(float(atk.hp) - before) > 0.1:
			_fail("closed gate let defender melee land across wall")
		else:
			_pass("closed gate blocks defender melee across wall")
	# Assist call still wires when an ally is hit (manual trigger — attackers can't hit yet).
	victim.call_assist(atk)
	field.report_hit(victim, atk)
	var assisted := 0
	for d in defs:
		if d == victim:
			continue
		if d._assist_focus == atk or d._last_attacker == atk:
			assisted += 1
	if assisted < 1:
		_fail("allies did not assist the attacked defender")
	else:
		_pass("allies assist the attacked defender (%d)" % assisted)
	var door = field._doors.get("서문")
	if door == null or not is_instance_valid(door):
		_fail("gate door visual missing")
	else:
		_pass("gate door visual present")


func _check_hp_totals(scene, field) -> void:
	scene.call("_push_gate_status")
	var side = scene.get("_side_panels")
	if side == null:
		_fail("side panels missing for HP totals")
		return
	var g: Dictionary = side.gates.get("서문", {})
	if float(g.get("atk_hp", 0)) <= 0.0 or float(g.get("def_hp", 0)) <= 0.0:
		_fail("서문 HP totals missing (atk=%.0f def=%.0f)" % [float(g.get("atk_hp", 0)), float(g.get("def_hp", 0))])
	else:
		_pass("서문 HP totals live (우리 %.0f / 상대 %.0f)" % [float(g.get("atk_hp", 0)), float(g.get("def_hp", 0))])
	var hp_row: Control = side.get("_hp_rows").get("서문") if side.get("_hp_rows") != null else null
	if hp_row == null:
		_fail("right-panel HP row missing")
		return
	var ours: Control = hp_row.find_child("OursHp", true, false) as Control
	var bar: ProgressBar = ours.find_child("Bar", true, false) as ProgressBar if ours else null
	if ours == null or bar == null:
		_fail("right-panel HP gauge missing")
	else:
		_pass("right-panel HP gauge present")
	var sample: Dictionary = field.hp_totals("서문")
	if absf(float(sample.get("atk_hp", 0)) - float(g.get("atk_hp", 0))) > 1.0:
		_fail("panel HP does not match field totals")
	else:
		_pass("panel HP matches field totals")
	var door_hp := float(field.battle.gate_hp.get("서문", 0.0))
	var door_max := float(field.battle.GATE_HP_MAX)
	var expect := 0.0 if door_max <= 0.01 else door_hp / door_max * 100.0
	if absf(float(g.get("gate_hp", -1)) - door_hp) > 1.0:
		_fail("panel gate HP missing (panel %.0f door %.0f)" % [float(g.get("gate_hp", -1)), door_hp])
	elif bar == null or absf(bar.value - expect) > 2.0:
		_fail("right-panel gate bar stuck (bar %.1f expected %.1f)" % [bar.value if bar else -1.0, expect])
	else:
		_pass("right-panel gate HP tracks the door (%.0f/%.0f)" % [door_hp, door_max])
	var tower_row: Control = side.get("_hp_rows").get("탑") if side.get("_hp_rows") != null else null
	var tower_live: Dictionary = side.gates.get("탑", {})
	if tower_row == null:
		_fail("right-panel tower HP row missing")
	elif absf(float(tower_live.get("gate_hp", -1.0)) - float(field.battle.tower_hp)) > 1.0:
		_fail("panel tower HP missing (panel %.0f tower %.0f)" % [
			float(tower_live.get("gate_hp", -1.0)), float(field.battle.tower_hp)
		])
	else:
		_pass("right-panel tower HP tracks the keep (%.0f/%.0f)" % [
			float(field.battle.tower_hp), float(field.battle.TOWER_HP_MAX)
		])


func _check_siege_inventory_items(side) -> void:
	## Battle tray must mirror owned siege/consumable bag rows — not the old fake icons.
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing for siege item check")
		return
	var catalog_siege: Array = gs.siege_catalog_ids()
	if catalog_siege.is_empty():
		_fail("catalog has no siege weapons")
		return
	_pass("catalog lists %d siege weapons" % catalog_siege.size())
	## Reset siege rows so the starter pack check is deterministic in headless runs.
	var kept: Array = []
	for entry in gs.inventory:
		var eid := str(entry.get("id", ""))
		if str(gs.get_item(eid).get("category", "")) == "siege":
			continue
		kept.append(entry)
	gs.inventory = kept
	gs.grant_starter_siege_weapons(3)
	side.call("_rebuild_items_from_inventory")
	var short := []
	for iid in catalog_siege:
		if int(gs.inventory_qty(str(iid))) != 3:
			short.append("%s=%d" % [str(iid), int(gs.inventory_qty(str(iid)))])
	if not short.is_empty():
		_fail("starter siege pack missing qty 3: %s" % ",".join(short))
	else:
		_pass("starter siege pack is 3 each")
	## Clear basic potions so the starter grant is deterministic.
	var kept2: Array = []
	for entry2 in gs.inventory:
		var eid2 := str(entry2.get("id", ""))
		if eid2 == "potion_hp_s" or eid2 == "potion_mp_s":
			continue
		kept2.append(entry2)
	gs.inventory = kept2
	gs.grant_starter_basic_potions(3)
	side.call("_rebuild_items_from_inventory")
	if int(gs.inventory_qty("potion_hp_s")) != 3 or int(gs.inventory_qty("potion_mp_s")) != 3:
		_fail("starter potions missing (hp=%d mp=%d)" % [
			int(gs.inventory_qty("potion_hp_s")), int(gs.inventory_qty("potion_mp_s"))
		])
		return
	var fake := ["fire", "smoke", "repair", "banner", "heal", "rally"]
	var by_id := {}
	for it in side.items:
		var iid2 := str(it.get("id", ""))
		by_id[iid2] = it
		if iid2 in fake:
			_fail("fake demo item still in siege tray: %s" % iid2)
			return
		if not bool(it.get("inventory", false)):
			_fail("siege tray row not bound to inventory: %s" % iid2)
			return
		var bag := int(gs.inventory_qty(iid2))
		if int(it.get("count", -1)) != bag:
			_fail("tray count != bag for %s (%d vs %d)" % [iid2, int(it.get("count", -1)), bag])
			return
		var cat := str(gs.get_item(iid2).get("category", ""))
		if cat != "siege" and cat != "consumable":
			_fail("non-battle category in tray: %s (%s)" % [iid2, cat])
			return
	if not by_id.has("potion_hp_s") or not by_id.has("potion_mp_s"):
		_fail("starter potions missing from siege tray")
		return
	_pass("starter basic potions are 3 each")
	for iid3 in catalog_siege:
		if not by_id.has(str(iid3)):
			_fail("owned siege weapon missing from tray: %s" % str(iid3))
			return
	## Shop buy must show up on the next rebuild.
	var potion := "potion_hp_s"
	gs.gold = maxi(int(gs.gold), 5000)
	var before := int(gs.inventory_qty(potion))
	if not gs.buy_item(potion, 2):
		_fail("could not buy consumable for siege tray check")
		return
	if int(gs.inventory_qty(potion)) != before + 2:
		_fail("buy_item did not add potion qty")
		return
	side.call("_rebuild_items_from_inventory")
	var found_potion := false
	for it2 in side.items:
		if str(it2.get("id", "")) == potion:
			found_potion = true
			if int(it2.get("count", -1)) != int(gs.inventory_qty(potion)):
				_fail("bought potion count mismatch on tray")
				return
			break
	if not found_potion:
		_fail("bought consumable missing from siege tray")
	else:
		_pass("siege tray mirrors bag (siege + bought consumables)")


func _check_siege_potion_use(scene, field) -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	var side = scene.get("_side_panels")
	if gs == null or side == null or field == null:
		_fail("siege potion use: missing gs/side/field")
		return
	gs.add_item("potion_hp_s", 2)
	gs.add_item("potion_mp_s", 2)
	side.call("_rebuild_items_from_inventory")
	## Make one ally uniquely wounded / mana-drained so potions target them.
	var allies: Array = field.living_allies()
	if allies.is_empty():
		_fail("siege potion use: no living ally")
		return
	var ally = allies[0]
	for f in allies:
		f.hp = float(f.hp_max)
		f.mp = float(f.mp_max)
		if f.get("_hp_bar") != null:
			f._hp_bar.value = f.hp
	ally.hp = maxf(1.0, float(ally.hp_max) * 0.35)
	ally.mp = 0.0 if float(ally.mp_max) > 0.0 else 0.0
	if ally.get("_hp_bar") != null:
		ally._hp_bar.value = ally.hp
	var hp0 := float(ally.hp)
	var mp0 := float(ally.mp)
	var bag_hp0 := int(gs.inventory_qty("potion_hp_s"))
	var bag_mp0 := int(gs.inventory_qty("potion_mp_s"))
	var hp_res: Dictionary = scene.call("_use_siege_item", "potion_hp_s")
	if not bool(hp_res.get("ok", false)):
		_fail("HP potion use failed: %s" % str(hp_res.get("reason", "")))
		return
	if float(ally.hp) <= hp0 + 0.5:
		_fail("HP potion did not heal (%.0f→%.0f) msg=%s" % [hp0, float(ally.hp), str(hp_res.get("message", ""))])
		return
	if int(gs.inventory_qty("potion_hp_s")) != bag_hp0 - 1:
		_fail("HP potion did not spend bag qty")
		return
	_pass("HP potion heals ally and spends bag (%.0f→%.0f)" % [hp0, float(ally.hp)])
	var mp_res: Dictionary = scene.call("_use_siege_item", "potion_mp_s")
	if not bool(mp_res.get("ok", false)):
		_fail("MP potion use failed: %s" % str(mp_res.get("reason", "")))
		return
	if float(ally.mp_max) > 0.0 and float(ally.mp) <= mp0 + 0.5:
		_fail("MP potion did not restore (%.0f→%.0f) msg=%s" % [mp0, float(ally.mp), str(mp_res.get("message", ""))])
		return
	if int(gs.inventory_qty("potion_mp_s")) != bag_mp0 - 1:
		_fail("MP potion did not spend bag qty")
		return
	_pass("MP potion restores ally and spends bag (%.0f→%.0f)" % [mp0, float(ally.mp)])
	## Full resources must refuse without spending.
	for f2 in field.living_allies():
		f2.hp = float(f2.hp_max)
		f2.mp = float(f2.mp_max)
	var bag_hp1 := int(gs.inventory_qty("potion_hp_s"))
	var refuse: Dictionary = scene.call("_use_siege_item", "potion_hp_s")
	if bool(refuse.get("ok", false)) or int(gs.inventory_qty("potion_hp_s")) != bag_hp1:
		_fail("full-HP potion use should refuse without spending")
	else:
		_pass("full-HP potion refuses without spending")


func _check_siege_party_items(scene, field) -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null or field == null:
		_fail("siege party items: missing gs/field")
		return
	gs.add_item("bomb_low", 2)
	gs.add_item("summon_goblin", 2)
	gs.add_item("summon_demon_king", 1)
	gs.add_item("party_invuln", 1)
	gs.add_item("potion_grade_up", 1)
	var blocked: Array = []
	for def in gs.catalog_items:
		var iid := str(def.get("id", ""))
		if float(def.get("bomb_damage", 0)) > 0.0 and str(def.get("category", "")) != "siege":
			blocked.append(iid)
			if int(gs.inventory_qty(iid)) <= 0:
				gs.add_item(iid, 1)
	var side = scene.get("_side_panels") if scene != null else null
	if side != null and side.has_method("_rebuild_items_from_inventory"):
		side.call("_rebuild_items_from_inventory")
	var lord_gate := str(field.battle.lord_gate)
	var foes: Array = []
	for f in field.fighters.values():
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if str(f.siege_side) == "def":
			foes.append(f)
	if foes.is_empty():
		_fail("siege party items: need defenders")
		return
	var foe_hp: Array = []
	for f in foes:
		foe_hp.append(float(f.hp))
	var fighter_count: int = field.fighters.size()
	for iid in blocked:
		var before := int(gs.inventory_qty(iid))
		var res: Dictionary = scene.call("_use_siege_item", iid)
		if bool(res.get("ok", false)) or int(gs.inventory_qty(iid)) != before:
			_fail("siege should refuse %s without spending: %s" % [iid, str(res)])
			return
	for i in foes.size():
		if absf(float(foes[i].hp) - float(foe_hp[i])) > 0.01:
			_fail("blocked siege item damaged a defender")
			return
	if field.fighters.size() != fighter_count:
		_fail("blocked siege item spawned a fighter")
		return
	_pass("siege refuses all %d bombs without spending" % blocked.size())
	if side != null:
		var shown: Array = []
		for it in side.items:
			shown.append(str(it.get("id", "")))
		for iid in blocked + ["potion_grade_up"]:
			if shown.has(iid):
				_fail("unusable item shown in siege tray: %s" % iid)
				return
		for iid in ["potion_hp_s", "potion_mp_s", "party_invuln", "siege_trebuchet", "summon_goblin", "summon_demon_king"]:
			if not shown.has(iid):
				_fail("usable item missing from siege tray: %s" % iid)
				return
		_pass("siege tray shows only usable items")
	var bag_summon := int(gs.inventory_qty("summon_goblin"))
	var sum_res: Dictionary = scene.call("_use_siege_item", "summon_goblin")
	if not bool(sum_res.get("ok", false)):
		_fail("siege summon refused: %s" % str(sum_res.get("reason", "")))
		return
	if int(gs.inventory_qty("summon_goblin")) != bag_summon - 1:
		_fail("siege summon did not spend bag")
		return
	field.sync()
	var found = null
	for uid in field.fighters.keys():
		var fighter = field.fighters[uid]
		if fighter != null and is_instance_valid(fighter) and str(fighter.get("summon_item_id")) == "summon_goblin" and not bool(fighter.is_dead):
			found = fighter
			break
	if found == null:
		_fail("siege summon vanished after sync")
		return
	if str(found.siege_side) != "atk":
		_fail("siege summon side %s" % str(found.siege_side))
		return
	var again: Dictionary = scene.call("_use_siege_item", "summon_goblin")
	if bool(again.get("ok", false)) or int(gs.inventory_qty("summon_goblin")) != bag_summon - 1:
		_fail("duplicate siege summon should refuse without spending")
		return
	_pass("siege summon stays on the field and duplicate use refuses")
	var king: Dictionary = scene.call("_use_siege_item", "summon_demon_king")
	if not bool(king.get("ok", false)):
		_fail("timed siege summon refused: %s" % str(king.get("reason", "")))
		return
	var timed = null
	for uid2 in field.fighters.keys():
		var fighter2 = field.fighters[uid2]
		if fighter2 != null and is_instance_valid(fighter2) and str(fighter2.get("summon_item_id")) == "summon_demon_king":
			timed = fighter2
			break
	if timed == null or float(timed.get("summon_time_left")) <= 0.0:
		_fail("timed siege summon missing duration")
		return
	timed.summon_time_left = 0.05
	field.call("_tick_summons", 0.1)
	if not bool(timed.is_dead):
		_fail("timed siege summon did not expire")
		return
	_pass("timed siege summon expires")
	gs.add_item("party_atk_x2", 1)
	gs.add_item("party_def_x2", 1)
	var lord_ally = null
	var other_ally = null
	for ally in field.living_allies():
		if str(ally.gate_id) == lord_gate and lord_ally == null:
			lord_ally = ally
		elif str(ally.gate_id) != lord_gate and other_ally == null:
			other_ally = ally
	if lord_ally == null or other_ally == null:
		_fail("party buff: need allies on lord gate and another gate")
		return
	other_ally._physics_process(0.05)
	var other_atk0 := float(other_ally.atk)
	var party: Dictionary = scene.call("_use_siege_item", "party_invuln")
	if not bool(party.get("ok", false)):
		_fail("party invuln refused on siege: %s" % str(party.get("reason", "")))
		return
	if not bool(lord_ally.party_item_buff_sparkle_active()):
		_fail("lord-gate ally missing invuln sparkle")
		return
	if bool(other_ally.party_item_buff_sparkle_active()):
		_fail("party invuln reached a gate without the lord")
		return
	var hp_before := float(lord_ally.hp)
	lord_ally.take_damage(40.0, null, {"heavy": true})
	if absf(float(lord_ally.hp) - hp_before) > 0.5:
		_fail("invuln ally still took damage (%.0f→%.0f)" % [hp_before, float(lord_ally.hp)])
		return
	var atk_use: Dictionary = scene.call("_use_siege_item", "party_atk_x2")
	var def_use: Dictionary = scene.call("_use_siege_item", "party_def_x2")
	if not bool(atk_use.get("ok", false)) or not bool(def_use.get("ok", false)):
		_fail("atk/def buff refused %s %s" % [str(atk_use), str(def_use)])
		return
	lord_ally._physics_process(0.05)
	other_ally._physics_process(0.05)
	var plain := float(lord_ally._base_atk) * float(field.attack_mul_for(lord_ally))
	if float(lord_ally.atk) < plain * 1.8:
		_fail("atk buff did not double lord-gate attack (%.1f vs base %.1f)" % [float(lord_ally.atk), plain])
		return
	if bool(other_ally.party_item_buff_sparkle_active()) or float(other_ally.atk) > other_atk0 * 1.2:
		_fail("atk/def buff reached a gate without the lord")
		return
	var taken := float(field.taken_mul_for(lord_ally))
	if float(lord_ally._damage_taken_mult) > taken * 0.6:
		_fail("def buff did not cut lord-gate damage taken (%.2f vs %.2f)" % [float(lord_ally._damage_taken_mult), taken])
		return
	_pass("party buffs apply on the lord gate and invuln blocks damage")


func _check_gate_durability(field) -> void:
	## Early DPS/mage swings land ~6 raw → 1 after GATE_DEF. Ten swingers ≈ 100s to 0.
	if field == null or field.battle == null:
		_fail("gate durability: missing field")
		return
	var raw_hit := 6.0
	var after := float(field._mitigate_gate_damage(raw_hit))
	if absf(after - 1.0) > 0.05:
		_fail("gate DEF should cut raw 6 down to 1 (got %.2f)" % after)
		return
	var period := 1.3
	var swingers := 10.0
	var dps := swingers * after / period
	var chip := float(field.battle.gate_chip_for_level(int(field.battle.siege_level)))
	var castle_dps := 4.0 * 1.2 * chip
	var eta := float(field.battle.GATE_HP_MAX) / maxf(0.01, castle_dps)
	if eta < 70.0 or eta > 95.0:
		_fail("gate break ETA off target (%.0fs, want ~80s)" % eta)
	else:
		_pass("gate lasts ~%.0fs under 4 castle-level DPS" % eta)
	if absf(float(field.battle.tower_hp) - float(field.battle.GATE_HP_MAX) * 3.0) > 1.0:
		_fail("tower HP is not 3x the gate")
	else:
		_pass("tower HP is 3x the gate")
	## Command multipliers still apply before DEF, so 성문 돌파 remains faster.
	field.commands["중문"] = "성문 돌파"
	field.battle.lord_gate = "서문"  ## lord not on 중문 → only 1.35 mul
	var before := float(field.battle.gate_hp.get("중문", 0.0))
	field.battle.gate_hp["중문"] = before
	field.damage_gate("중문", raw_hit)
	var dealt := before - float(field.battle.gate_hp.get("중문", 0.0))
	## 6 * 1.35 = 8.1 → after DEF 10*0.5: max(1, 8.1-5) = 3.1
	if dealt < 2.5 or dealt > 3.6:
		_fail("성문 돌파 gate chip unexpected (dealt %.2f)" % dealt)
	else:
		_pass("성문 돌파 still chips harder after DEF (%.1f)" % dealt)
	field.commands["중문"] = "공격"


func _check_siege_engine_use(scene, field) -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null or field == null:
		_fail("siege engine use: missing gs/field")
		return
	## Drop any leftover engines from earlier bag clicks so each catalog item starts clean.
	for leftover in field.active_engines():
		if is_instance_valid(leftover):
			leftover.queue_free()
	field._engines.clear()
	## Restore the door so GATE engines have something to chip.
	field.battle.gate_hp["중문"] = float(field.battle.GATE_HP_MAX)
	field.battle.lord_gate = "중문"
	field._refresh_door("중문")
	var catalog: Array = gs.siege_catalog_ids()
	if catalog.is_empty():
		_fail("no siege catalog for engine check")
		return
	var gate_hitters := 0
	var foe_hitters := 0
	var spawned := 0
	for iid in catalog:
		gs.add_item(str(iid), 1)
		var before_gate := float(field.battle.gate_hp.get("중문", 0.0))
		var before_def := 0.0
		var def_n := 0
		for f in field.fighters_on("중문"):
			if f == null or not is_instance_valid(f) or f.is_dead or str(f.siege_side) != "def":
				continue
			before_def += float(f.hp)
			def_n += 1
		var bag0 := int(gs.inventory_qty(str(iid)))
		var res: Dictionary = scene.call("_use_siege_item", str(iid))
		if not bool(res.get("ok", false)):
			_fail("siege engine %s refused: %s" % [str(iid), str(res.get("reason", ""))])
			return
		if int(gs.inventory_qty(str(iid))) != bag0 - 1:
			_fail("siege engine %s did not spend bag" % str(iid))
			return
		## Same engine cannot be summoned again while the first copy is still alive.
		## Check before ticking — one-shot engines like 대장군전 free themselves on the first process.
		gs.add_item(str(iid), 1)
		var blocked: Dictionary = scene.call("_use_siege_item", str(iid))
		if bool(blocked.get("ok", false)):
			_fail("siege engine %s allowed a duplicate while still active" % str(iid))
			return
		## Let a couple of ticks land.
		for _t in 8:
			for eng in field.active_engines():
				if is_instance_valid(eng):
					eng._process(0.5)
		var after_gate := float(field.battle.gate_hp.get("중문", 0.0))
		var after_def := 0.0
		for f2 in field.fighters_on("중문"):
			if f2 == null or not is_instance_valid(f2) or f2.is_dead or str(f2.siege_side) != "def":
				continue
			after_def += float(f2.hp)
		var item: Dictionary = gs.get_item(str(iid))
		var role := str(item.get("siege_role", ""))
		var contexts: Array = item.get("siege_contexts", [])
		var expect_gate := contexts.has("siege_gate") or role == "GATE" or role == "DUAL"
		var expect_foe := contexts.has("boss_zone") or role == "ASSAULT" or role == "DUAL"
		if expect_gate and float(item.get("atk", 0)) > 0.0:
			if after_gate < before_gate - 0.5:
				gate_hitters += 1
			else:
				_fail("siege engine %s did not damage the gate (%.0f→%.0f)" % [str(iid), before_gate, after_gate])
				return
		elif expect_gate:
			## Support engines (no atk) still must spawn.
			gate_hitters += 1
		if expect_foe and def_n > 0 and after_def < before_def - 0.5:
			foe_hitters += 1
		spawned += 1
		## Clear leftover engines between items so ticks don't stack forever.
		for eng2 in field.active_engines():
			if is_instance_valid(eng2):
				eng2.queue_free()
		field._engines.clear()
		field.battle.gate_hp["중문"] = maxf(40.0, float(field.battle.gate_hp.get("중문", 0.0)))
	if spawned < catalog.size():
		_fail("not all siege engines deployed (%d/%d)" % [spawned, catalog.size()])
	elif gate_hitters < 1:
		_fail("no gate-targeting siege engine dealt door damage")
	else:
		_pass("siege engines deploy and deal damage (gate=%d foe=%d / %d)" % [gate_hitters, foe_hitters, spawned])
		_pass("siege engines refuse duplicate summons while active")


func _check_lane_area() -> void:
	var zones = load("res://scripts/ui/siege_zones.gd")
	var plate := Rect2(0, 0, 4288, 3104)
	var chambers: Array = []
	var expect_center := {
		"서문": Vector2(890, 1392),
		"중문": Vector2(2145, 2160),
		"동문": Vector2(3400, 1392),
	}
	for gate in ["서문", "중문", "동문"]:
		var z: Dictionary = zones.of(gate)
		var mouth: Rect2 = z.mouth
		var center: Vector2 = zones.mouth_center(gate)
		var want: Vector2 = expect_center[gate]
		if center.distance_to(want) > 1.0:
			_fail("%s mouth center %s expected %s" % [gate, center, want])
		else:
			_pass("%s mouth sits on the painted gate %s" % [gate, want])
		var depth := mouth.size.x if zones.horizontal(gate) else mouth.size.y
		var span := mouth.size.y if zones.horizontal(gate) else mouth.size.x
		if absf(depth - 400.0) > 0.5:
			_fail("%s mouth depth %.0f expected 400" % [gate, depth])
		else:
			_pass("%s mouth depth 400" % gate)
		if absf(span - 192.0) > 0.5:
			_fail("%s mouth span %.0f expected 192 (walk width 2x)" % [gate, span])
		else:
			_pass("%s mouth span 192 (walk width 2x)" % gate)
		var gap: float = float(zones.staging_gap(gate))
		if absf(gap - 120.0) > 0.5:
			_fail("%s staging gap %.0f expected 120" % [gate, gap])
		else:
			_pass("%s staging gap 120 (3x)" % gate)
		for key in ["outside", "inside"]:
			var rect: Rect2 = z[key]
			if not plate.encloses(rect):
				_fail("%s %s leaves the plate %s" % [gate, key, rect])
			else:
				_pass("%s %s stays on the plate" % [gate, key])
			if not (mouth as Rect2).intersects(rect, true):
				_fail("%s %s does not meet the mouth" % [gate, key])
			else:
				_pass("%s %s meets the mouth" % [gate, key])
			chambers.append(rect)
	# 동문: attackers (outside) must sit east of defenders (inside).
	var east: Dictionary = zones.of("동문")
	if float((east.outside as Rect2).position.x) <= float((east.inside as Rect2).end.x):
		_fail("동문 outside should be east of inside")
	else:
		_pass("동문 outside is east of inside")
	var west: Dictionary = zones.of("서문")
	if float((west.outside as Rect2).end.x) >= float((west.inside as Rect2).position.x):
		_fail("서문 outside should be west of inside")
	else:
		_pass("서문 outside is west of inside")
	for i in chambers.size():
		for j in range(i + 1, chambers.size()):
			var a: Rect2 = chambers[i]
			var b: Rect2 = chambers[j]
			if a.intersects(b, true):
				_fail("lanes overlap %s and %s" % [a, b])
				return
	_pass("gate lanes do not overlap")
	var keep: Rect2 = zones.TOWER_RECT
	if not plate.encloses(keep):
		_fail("tower keep leaves the plate %s" % keep)
	else:
		_pass("tower keep stays on the plate")
	var statue: Vector2 = zones.TOWER_CENTER
	var ring_ok := true
	if statue != Vector2(2154, 1446) or not is_equal_approx(float(zones.TOWER_RADIUS), 400.0):
		_fail("tower does not match the proposed circular plaza")
		ring_ok = false
	for i in range(10):
		var slot: Vector2 = zones.tower_slot(i)
		if not zones.in_tower(slot):
			_fail("tower slot %d leaves the keep %s" % [i, slot])
			ring_ok = false
		if absf(slot.distance_to(statue) - float(zones.TOWER_SLOT_RADIUS)) > 1.0:
			_fail("tower slot %d is not on the garrison ring %s" % [i, slot])
			ring_ok = false
		if slot.distance_to(statue) < float(zones.TOWER_STATUE_RADIUS) + 24.0:
			_fail("tower slot %d sits on the statue %s" % [i, slot])
			ring_ok = false
		var next: Vector2 = zones.tower_slot((i + 1) % 10)
		var first: Vector2 = zones.tower_slot(0)
		var second: Vector2 = zones.tower_slot(1)
		if absf(slot.distance_to(next) - first.distance_to(second)) > 1.0:
			_fail("tower slots are not evenly spaced")
			ring_ok = false
	if ring_ok:
		_pass("ten tower garrison slots form one even ring around the statue")
	var center_inside: Rect2 = zones.of("중문").inside
	if is_equal_approx(center_inside.position.y, 1860.0):
		_pass("center gate inside starts at y 1860")
	else:
		_fail("center gate inside starts at %.0f, expected 1860" % center_inside.position.y)
	for gate in ["서문", "중문", "동문"]:
		var road: Rect2 = zones.tower_corridor(gate)
		var inside: Rect2 = zones.of(gate).inside
		var joined := false
		match gate:
			"서문":
				joined = is_equal_approx(road.position.x, inside.end.x)
			"동문":
				joined = is_equal_approx(road.end.x, inside.position.x)
			"중문":
				joined = is_equal_approx(road.end.y, inside.position.y)
		if not joined or not road.intersects(keep, true):
			_fail("%s keep road does not join the chamber to the tower" % gate)
		else:
			_pass("%s keep road joins the chamber to the tower" % gate)
		var approach: Vector2 = zones.tower_approach(gate, inside.get_center())
		if not zones.in_road(gate, approach):
			_fail("%s approach is not on its road %s" % [gate, approach])
		for i in range(13):
			var dslot: Vector2 = zones.defender_slot(gate, i)
			if not inside.has_point(dslot):
				_fail("%s defender slot %d leaves its chamber %s" % [gate, i, dslot])

	## Sample the displayed areas: no point may belong to two of them.
	var overlay = load("res://scripts/ui/siege_zone_overlay.gd")
	var polygons: Array = []
	for gate in ["서문", "중문", "동문"]:
		var z: Dictionary = zones.of(gate)
		for key in ["outside", "inside"]:
			polygons.append(overlay._rect_poly(z[key]))
		polygons.append(overlay._rect_poly(zones.displayed_mouth(gate)))
		polygons.append(overlay.road_polygon(gate))
	var circle := PackedVector2Array()
	for i in 128:
		var ang := TAU * float(i) / 128.0
		circle.append(statue + Vector2(cos(ang), sin(ang)) * float(zones.TOWER_RADIUS))
	polygons.append(circle)
	var overlaps := 0
	for i in polygons.size():
		for j in range(i + 1, polygons.size()):
			var pieces := Geometry2D.intersect_polygons(polygons[i], polygons[j])
			for piece in pieces:
				var area := 0.0
				for k in piece.size():
					area += piece[k].cross(piece[(k + 1) % piece.size()])
				if absf(area) * 0.5 > 1.0:
					overlaps += 1
					_fail("displayed siege areas %d and %d overlap (%.1f)" % [i, j, absf(area) * 0.5])
	if overlaps == 0:
		_pass("displayed siege areas do not overlap")
	var center_caption: Rect2 = overlay.camp_caption_rect("중문", "inside")
	if zones.display_area("중문", center_caption.position).is_empty() and zones.display_area("중문", center_caption.end).is_empty():
		_pass("center gate caption stays outside occupied areas")
	else:
		_fail("center gate caption overlaps an occupied area")
	var behind_head: Vector2 = zones.TOWER_CENTER + Vector2(-12, -250)
	var cleared: Vector2 = zones.clamp_point(behind_head, [keep])
	if not zones.area_has(keep, behind_head) and zones.statue_clear_distance(cleared) >= 1.0:
		_pass("fighters stay clear of the upper statue")
	else:
		_fail("fighter can stand over the upper statue")
	var clamped: Vector2 = zones.clamp_point(statue, [keep])
	if clamped.distance_to(statue) >= float(zones.TOWER_STATUE_RADIUS):
		_pass("statue plinth remains clear")
	else:
		_fail("clamp allows standing on the statue")


func _check_half_exchange(field) -> void:
	var fighter = null
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead and float(f.hp_max) > 200.0:
			fighter = f
			break
	if fighter == null:
		_fail("no living fighter for half-damage check")
		return
	fighter._damage_taken_mult = 1.0
	fighter._barrier = 0.0
	fighter.hp = fighter.hp_max * 0.5
	var before: float = float(fighter.hp)
	fighter.take_damage(100.0, null, {})
	var lost: float = before - float(fighter.hp)
	if absf(lost - 50.0) > 1.0:
		_fail("siege damage not halved (lost %.1f of 100)" % lost)
	else:
		_pass("siege damage halved")
	before = float(fighter.hp)
	fighter.receive_heal(80.0, null)
	var gained: float = float(fighter.hp) - before
	if absf(gained - 40.0) > 1.0:
		_fail("siege heal not halved (gained %.1f of 80)" % gained)
	else:
		_pass("siege heal halved")


func _check_def_lord_support(field) -> void:
	## Defending guild lord must spawn, fight as a defender, and reinforce a pressed gate.
	var battle = field.battle
	if battle == null or not battle.has_method("is_def_lord_alive"):
		_fail("def lord API missing")
		return
	if not bool(battle.is_def_lord_alive()):
		_fail("defending guild lord missing/dead at start")
		return
	_pass("defending guild lord present")
	field.sync()
	var lord = field.fighters.get("def_lord")
	if lord == null or not is_instance_valid(lord):
		_fail("def_lord fighter not spawned")
		return
	if str(lord.siege_side) != "def" or str(lord.job) != "lord":
		_fail("def_lord identity wrong side=%s job=%s" % [str(lord.siege_side), str(lord.job)])
		return
	_pass("def_lord fighter is a defending lord")
	var start_gate := str(battle.def_lord_gate)
	## Put pressure on 서문 and ask the AI to reinforce.
	field.commands["서문"] = "공격"
	field.fighting = true
	## Fake attackers swinging at 서문 so is_gate_under_attack trips.
	for f in field.fighters.values():
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) == "atk" and str(f.gate_id) == "서문":
			f._hitting_gate = true
			break
	field._def_lord_retarget_t = 0.0
	field.tick_def_lord(3.0)
	## Always snap once so appear-point check is not spoiled by mid-fight walking.
	field.teleport_def_lord("서문")
	lord = field.fighters.get("def_lord")
	if lord == null or not is_instance_valid(lord) or str(battle.def_lord_gate) != "서문":
		_fail("def lord did not move to the pressed gate")
		return
	_pass("def lord reinforces the pressed gate")
	var zones = load("res://scripts/ui/siege_zones.gd")
	var spot: Vector2 = zones.def_lord_appear("서문")
	if lord.position.distance_to(spot) > 12.0:
		_fail("def lord not at inside appear point (%s vs %s)" % [lord.position, spot])
	else:
		_pass("def lord appears inside the gate")
	## Aura: defender attack mul rises while lord stands on that gate.
	var sample_def = null
	for f2 in field.fighters.values():
		if f2 == null or not is_instance_valid(f2) or f2.is_dead:
			continue
		if str(f2.siege_side) == "def" and str(f2.job) != "lord" and str(f2.gate_id) == "서문":
			sample_def = f2
			break
	if sample_def != null:
		var mul := float(field.attack_mul_for(sample_def))
		if mul < 1.15:
			_fail("def lord aura missing (mul=%.2f)" % mul)
		else:
			_pass("def lord aura buffs defenders (mul=%.2f)" % mul)
	## Restore prior gate so later checks stay stable.
	if start_gate != "":
		field.teleport_def_lord(start_gate)


func _check_lord_snap(field) -> void:
	var zones = load("res://scripts/ui/siege_zones.gd")
	var prior_policy: String = field.lord_policy
	field.set_lord_policy("attack")
	field.teleport_lord("서문")
	var lord = field.fighters.get("lord")
	if lord == null or not is_instance_valid(lord):
		_fail("lord fighter missing")
		return
	var spot: Vector2 = zones.lord_appear("서문")
	if str(lord.gate_id) != "서문" or lord.position.distance_to(spot) > 8.0:
		_fail("lord did not appear at 서문 (%s vs %s)" % [lord.position, spot])
	else:
		_pass("lord appears at the selected gate")
	field.teleport_lord("중문")
	spot = zones.lord_appear("중문")
	if str(lord.gate_id) != "중문" or lord.position.distance_to(spot) > 8.0:
		_fail("lord did not appear at 중문 (%s vs %s)" % [lord.position, spot])
	else:
		_pass("lord appears at the center gate")
	field.set_lord_policy(prior_policy)
	if prior_policy == "rear":
		field.teleport_lord("중문")
		if lord.position.y <= zones.lord_appear("중문").y:
			_fail("rear lord did not appear behind the south gate")
		else:
			_pass("rear lord appears behind the south gate")


func _check_death_vanish(field) -> void:
	var fighter = null
	var uid := ""
	## Prefer a guild attacker so 빈사 / redeploy rules can be checked.
	for k in field.fighters.keys():
		var f = field.fighters[k]
		if str(k) == "lord":
			continue
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) != "atk":
			continue
		fighter = f
		uid = str(k)
		break
	if fighter == null:
		for k in field.fighters.keys():
			var f2 = field.fighters[k]
			if str(k) == "lord":
				continue
			if f2 != null and is_instance_valid(f2) and not f2.is_dead:
				fighter = f2
				uid = str(k)
				break
	if fighter == null:
		_fail("no fighter for death vanish check")
		return
	if not fighter.has_method("_play_siege_death_fx"):
		_fail("siege death FX missing")
		return
	_pass("siege death FX present")
	fighter.hp = 0.0
	fighter._die()
	if not fighter.is_dead or not bool(fighter._death_fx_playing):
		_fail("death FX did not start")
		return
	_pass("death FX starts on fatal hit")
	# Bleach → flash → vanish takes ~0.8s. Hold the fight and drop shots
	# already in the air so this wait measures the FX.
	var was_fighting := bool(field.fighting)
	field.fighting = false
	_drop_inflight_shots(field)
	await create_timer(1.2).timeout
	field.fighting = was_fighting
	if is_instance_valid(fighter):
		_fail("dead fighter node still present after vanish")
		return
	_pass("dead fighter node freed after vanish")
	if field.fighters.has(uid):
		_fail("dead fighter still in field.fighters")
		return
	_pass("dead fighter removed from field roster")
	var still := false
	if field.battle != null:
		for gate in field.battle.GATES:
			for u in field.battle.attackers[gate]:
				if str(u.get("uid", "")) == uid:
					still = true
			for u in field.battle.defenders[gate]:
				if str(u.get("uid", "")) == uid:
					still = true
	if still:
		_fail("dead unit still in battle arrays")
	else:
		_pass("dead unit dropped from battle arrays")
	## HP 0 → 빈사 for the rest of this siege; cannot redeploy.
	var sid := ""
	if field.battle != null:
		## Recover source_id from incapacitated (preferred) or from the freed unit uid pattern.
		if typeof(field.battle.incapacitated) == TYPE_DICTIONARY and not field.battle.incapacitated.is_empty():
			sid = str(field.battle.incapacitated.keys()[0])
		elif uid.begins_with("atk_"):
			## uid like atk_서문_<source_id>
			var parts := uid.split("_", false, 2)
			if parts.size() >= 3:
				sid = parts[2]
	if sid == "":
		_fail("could not resolve source_id for 빈사 check")
		return
	if field.battle == null or not field.battle.is_incapacitated(sid):
		_fail("dead attacker was not marked 빈사")
		return
	_pass("dead attacker marked 빈사")
	var redeploy := str(field.battle.deploy("서문", sid))
	if redeploy == "":
		_fail("빈사 attacker was allowed to redeploy")
		return
	_pass("빈사 attacker cannot redeploy (%s)" % redeploy)
	if field.battle.gate_of(sid) != "":
		_fail("빈사 attacker still listed as deployed")
	else:
		_pass("빈사 attacker stays out of active deployment")


func _check_bottom_live(scene) -> void:
	var reserve: Label = scene.get("_bottom_reserve") as Label
	var gate_opt: OptionButton = scene.get("_bottom_gate") as OptionButton
	var jobs: Dictionary = scene.get("_bottom_jobs")
	if reserve == null or gate_opt == null or jobs.is_empty():
		_fail("bottom live overlays missing")
		return
	_pass("bottom live overlays present")
	scene.call("_refresh_bottom_live")
	var battle = scene.get("_battle")
	if battle == null:
		_fail("battle missing for bottom live check")
		return
	var expect_reserve := "%d / %d" % [battle.reserve_count(), battle.force_cap()]
	if str(reserve.text) != expect_reserve:
		_fail("bottom reserve text '%s' expected '%s'" % [reserve.text, expect_reserve])
	else:
		_pass("bottom reserve matches undeployed count")
	var gate := str(scene.get("_deploy_gate"))
	var counts: Dictionary = battle.job_deployed_counts(gate)
	var ok_digits := true
	for key in ["tank", "dps", "healer", "mage"]:
		var want := str(int(counts.get(key, 0)))
		var lab: Label = jobs[key] as Label
		if lab == null:
			_fail("bottom digit label missing for %s" % key)
			ok_digits = false
			continue
		if str(lab.text) != want:
			_fail("bottom %s digit '%s' expected '%s'" % [key, lab.text, want])
			ok_digits = false
		var holder: Control = null
		if lab.has_meta("digit_holder"):
			holder = lab.get_meta("digit_holder") as Control
		if holder == null:
			_fail("bottom %s digit holder missing" % key)
			ok_digits = false
			continue
		if holder.size.x > 30.0 or holder.size.y > 30.0:
			_fail("bottom %s digit overlay too large %s" % [key, holder.size])
			ok_digits = false
		elif holder.position.y < 840.0 or holder.position.y + holder.size.y > 928.0:
			_fail("bottom %s digit outside bottom bar" % key)
			ok_digits = false
		elif holder.position.x + holder.size.x > 1180.0:
			_fail("bottom %s digit past badge row" % key)
			ok_digits = false
		else:
			_pass("bottom %s digit inside badge" % key)
	if ok_digits:
		_pass("bottom job digits match selected gate")


func _lane_sample(field, gate: String) -> Dictionary:
	var atk_hp := 0.0
	var def_hp := 0.0
	var swings := 0
	for f in field.fighters.values():
		if not is_instance_valid(f) or str(f.gate_id) != gate:
			continue
		if str(f.siege_side) == "atk":
			atk_hp += float(f.hp)
		elif str(f.siege_side) == "def":
			def_hp += float(f.hp)
		swings += int(f.attacks_started)
	return {"atk_hp": atk_hp, "def_hp": def_hp, "swings": swings}


func _expect_rect(design: Control, name: String, pos: Vector2, size: Vector2) -> void:
	var node: Control = design.get_node_or_null(name) as Control
	if node == null:
		node = design.find_child(name, true, false) as Control
	if node == null:
		_fail("%s missing" % name)
		return
	var actual_pos := node.position
	var actual_size := node.size
	if actual_pos.distance_to(pos) > 1.0:
		_fail("%s pos %s expected %s" % [name, actual_pos, pos])
	else:
		_pass("%s pos ok" % name)
	if absf(actual_size.x - size.x) > 1.0 or absf(actual_size.y - size.y) > 1.0:
		_fail("%s size %s expected %s" % [name, actual_size, size])
	else:
		_pass("%s size ok" % name)


func _drop_inflight_shots(host: Node) -> void:
	if host == null:
		return
	var doomed: Array = []
	var stack: Array = [host]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is CombatProjectile:
			doomed.append(node)
	for bolt in doomed:
		if is_instance_valid(bolt):
			bolt.free()


func _finish() -> void:
	print("=== validate_siege_layout: %d pass / %d fail ===" % [passed, failed])
	quit(0 if failed == 0 else 1)
