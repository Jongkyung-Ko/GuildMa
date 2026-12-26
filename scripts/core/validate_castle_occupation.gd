extends SceneTree

## Functional check: siege win rules, castle occupation, tax, castle map routing.
## godot4 --headless --path . -s res://scripts/core/validate_castle_occupation.gd

const BattleScript := preload("res://scripts/ui/siege_battle.gd")

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== validate_castle_occupation: %d pass / %d fail ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _wipe_gate_defenders(battle) -> void:
	for gate in battle.GATES:
		battle.defenders[gate] = []
	battle.occupying_reserves.clear()
	if typeof(battle.def_lord) == TYPE_DICTIONARY:
		battle.def_lord["hp"] = 0.0


func _run() -> void:
	print("=== validate_castle_occupation ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if gs == null or sr == null:
		_fail("autoloads missing")
		_finish()
		return
	gs.call("new_game")

	if not sr.has_method("go_castle_town"):
		_fail("SceneRouter.go_castle_town missing")
	else:
		_pass("SceneRouter.go_castle_town present")
	if not ResourceLoader.exists("res://scenes/world_map/castle_town.tscn"):
		_fail("castle_town.tscn missing")
	else:
		_pass("castle_town.tscn present")

	root.set_meta("siege_castle_id", "eldria")
	var battle = BattleScript.new()
	battle.setup()
	if battle.occupying_reserves.size() != 10:
		_fail("eldria reserves %d (want 10)" % battle.occupying_reserves.size())
	else:
		_pass("eldria keeps 10 occupying reserves inside")
	var named := 0
	for gate in battle.GATES:
		named += battle.named_defender_count(gate)
	if named != 30:
		_fail("named defenders %d" % named)
	else:
		_pass("30 named defenders deployed")
	if battle.named_defender_count("탑") != 10:
		_fail("tower garrison %d" % battle.named_defender_count("탑"))
	else:
		_pass("10 named defenders hold the central tower")

	## Drop one named defender; a reserve should fill that gate.
	var west: Array = battle.defenders["서문"]
	var drop_uid := ""
	for u in west:
		if str(u.get("name", "")) != "무명 궁수":
			drop_uid = str(u.get("uid", ""))
			break
	var kept: Array = []
	for u in west:
		if str(u.get("uid", "")) != drop_uid:
			kept.append(u)
	battle.defenders["서문"] = kept
	battle.reinforce_defenders()
	if battle.named_defender_count("서문") != 10:
		_fail("reserve did not refill west gate")
	elif battle.occupying_reserves.size() != 9:
		_fail("reserve count after refill %d" % battle.occupying_reserves.size())
	else:
		_pass("fallen gate slot filled from reserves")

	battle.begin_clock()
	for gate in battle.GATES:
		battle.gate_hp[gate] = 0.0
	battle.tick(0.1)
	if str(battle.outcome) == "win":
		_fail("gates alone should not win while the tower stands")
	else:
		_pass("breaching gates is not enough while the tower stands")

	battle.tower_hp = 0.0
	battle.tick(0.1)
	if str(battle.outcome) != "win":
		_fail("win missing after a gate and the tower fell: %s" % str(battle.outcome))
	else:
		_pass("win after a gate breach and tower destroy")

	if gs.player_owns_castle("eldria"):
		_fail("eldria should start AI-owned")
	else:
		_pass("eldria AI-owned at start")
	gs.capture_castle("eldria")
	if not gs.player_owns_castle("eldria"):
		_fail("capture_castle did not assign player")
	else:
		_pass("capture_castle assigns player guild")
	if str(gs.castle_owner_display_name("eldria")) != str(gs.guild_name):
		_fail("owner display %s" % str(gs.castle_owner_display_name("eldria")))
	else:
		_pass("occupied castle shows player guild name")

	var villages: Array = gs.list_castle_villages("eldria")
	if villages.size() != 3:
		_fail("eldria villages %d" % villages.size())
	else:
		_pass("eldria taxes 3 villages")
	gs.advance_game_minutes(60)
	var summary: Dictionary = gs.castle_tax_summary("eldria")
	var pending := int(summary.get("pending", 0))
	if pending <= 0:
		_fail("tax did not accrue after 1 hour")
	else:
		_pass("tax accrued %d G after 1 hour" % pending)
	var gold_before := int(gs.gold)
	var collected: Dictionary = gs.collect_castle_tax("eldria")
	if not bool(collected.get("ok", false)) or int(gs.gold) != gold_before + pending:
		_fail("collect tax failed %s" % str(collected))
	else:
		_pass("accounting office collects village tax")

	sr.go_castle("eldria")
	await process_frame
	await process_frame
	if str(root.get_meta("castle_town_id", "")) != "eldria":
		_fail("owned go_castle did not open castle town meta")
	else:
		_pass("owned castle routes to castle town")
	if str(root.get_meta("hub_kind", "")) != "castle":
		_fail("hub_kind not castle")
	else:
		_pass("hub_kind castle")
	var current := current_scene
	if current == null or current.name != "CastleTown":
		_fail("current scene is not CastleTown (got %s)" % (current.name if current else "null"))
	else:
		_pass("CastleTown scene active")
		if current.find_child("Hotspot_guild", true, false) == null:
			_fail("guild statue hotspot missing")
		else:
			_pass("guild statue hotspot present")
		if current.find_child("Hotspot_accounting", true, false) == null:
			_fail("accounting hotspot missing")
		else:
			_pass("accounting hotspot present")
		if current.find_child("Hotspot_warehouse", true, false) == null:
			_fail("warehouse hotspot missing")
		else:
			_pass("warehouse hotspot present")
		if current.find_child("Hotspot_inn", true, false) != null:
			_fail("castle map should not have an inn")
		else:
			_pass("castle map has no inn")

	sr.go_facility("accounting")
	await process_frame
	await process_frame
	if str(root.get_meta("facility_id", "")) != "accounting":
		_fail("accounting facility not opened")
	else:
		_pass("accounting facility opens")

	_finish()
