extends SceneTree

## Headless checks for Settings debug mode gates, resources, and ally revive.
## godot4 --headless --path . -s res://scripts/core/validate_debug_mode.gd

var _ok := true
var gs: Node
var sr: Node


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_ok = false
	print("FAIL: ", msg)


func _finish() -> void:
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)


func _run() -> void:
	print("=== Debug mode validation ===")
	gs = root.get_node_or_null("/root/GameState")
	sr = root.get_node_or_null("/root/SceneRouter")
	if gs == null or sr == null:
		_fail("autoloads missing")
		_finish()
		return

	gs.debug_mode = false
	gs.new_game()
	if bool(gs.is_debug_mode()):
		_fail("debug should start off")
	else:
		_pass("debug starts off")

	var start_gold := int(gs.gold)
	var start_rep := int(gs.reputation)
	var lair: Dictionary = gs.can_enter_lair("south_volcano")
	if bool(lair.get("ok", false)):
		_fail("fresh guild should not enter south volcano")
	else:
		_pass("lair gated without debug: %s" % str(lair.get("reason")))

	root.set_meta("village_town_id", "elderwood")
	var remote: Dictionary = sr._village_local_entry_gate("frostheim")
	if bool(remote.get("ok", false)):
		_fail("remote village entry should stay gated without debug")
	else:
		_pass("remote village gated without debug")

	if gs.dungeon_is_floor_unlocked("den_south_volcano", 7):
		_fail("volcano floor 7 should be locked without debug")
	else:
		_pass("volcano floor 7 locked without debug")

	gs.set_debug_mode(true)
	if int(gs.gold) < int(gs.DEBUG_GOLD) or int(gs.reputation) < int(gs.DEBUG_REPUTATION):
		_fail("debug enable should raise gold/reputation (gold=%d rep=%d)" % [int(gs.gold), int(gs.reputation)])
	else:
		_pass("debug gold=%d reputation=%d" % [int(gs.gold), int(gs.reputation)])

	lair = gs.can_enter_lair("south_volcano")
	if not bool(lair.get("ok", false)):
		_fail("debug should open south volcano: %s" % str(lair.get("reason")))
	else:
		_pass("debug opens south volcano")

	## Debug mode does not skip the guild war that opens a village.
	remote = sr._village_local_entry_gate("frostheim")
	if bool(remote.get("ok", false)):
		_fail("debug should not open a village before its guild war")
	else:
		_pass("debug keeps villages locked until the guild war is won")
	gs.mark_guildwar_won("frostheim")
	remote = sr._village_local_entry_gate("frostheim")
	if not bool(remote.get("ok", false)):
		_fail("debug should allow remote village entry")
	else:
		_pass("debug allows remote village entry")

	if not gs.dungeon_is_floor_unlocked("den_south_volcano", 7):
		_fail("debug should unlock volcano floor 7")
	else:
		_pass("debug unlocks volcano floor 7")
	gs.ensure_dungeon_progress("den_south_volcano")
	gs.dungeon_set_floor("den_south_volcano", 1)
	if not gs.dungeon_can_go_next("den_south_volcano"):
		_fail("debug should allow next dungeon floor without a clear")
	else:
		_pass("debug skips dungeon floor clear gate")

	var special: Dictionary = gs.can_start_special_encounter("morgana_sanctum")
	if not bool(special.get("ok", false)):
		_fail("debug should open special encounter: %s" % str(special.get("reason")))
	else:
		_pass("debug opens special encounter")

	await _check_revive()

	var kept_gold := int(gs.gold)
	var kept_rep := int(gs.reputation)
	gs.set_debug_mode(false)
	if int(gs.gold) != kept_gold or int(gs.reputation) != kept_rep:
		_fail("turning debug off must keep gold/reputation")
	else:
		_pass("debug off keeps gold=%d reputation=%d" % [int(gs.gold), int(gs.reputation)])

	lair = gs.can_enter_lair("south_volcano")
	if bool(lair.get("ok", false)):
		_fail("lair should lock again after debug off on a fresh guild")
	else:
		_pass("lair gated again after debug off")

	gs.set_debug_mode(true)
	gs.new_game()
	if int(gs.gold) < int(gs.DEBUG_GOLD) or int(gs.reputation) < int(gs.DEBUG_REPUTATION):
		_fail("new game with debug on should keep max gold/reputation")
	else:
		_pass("new game keeps debug gold/reputation")

	gs.set_debug_mode(false)
	## Restore a normal purse only for cleanliness of later local saves in this process.
	gs.gold = start_gold
	gs.reputation = start_rep
	_finish()


func _check_revive() -> void:
	var CombatCharacterScript = load("res://scripts/combat/character_base.gd")
	var SiegeFighterScript = load("res://scripts/ui/siege_fighter.gd")
	if CombatCharacterScript == null or SiegeFighterScript == null:
		_fail("combat scripts missing")
		return

	var ally = CombatCharacterScript.new()
	root.add_child(ally)
	var member: Dictionary = gs.members[0]
	ally.setup_from_member(member, gs.balance)
	ally.take_damage(ally.hp_max * 4.0)
	if ally.is_dead or ally.hp <= 0.0:
		_fail("debug ally should revive after lethal hit (hp=%s dead=%s)" % [str(ally.hp), str(ally.is_dead)])
	else:
		_pass("debug ally revived hp=%s/%s" % [str(ally.hp), str(ally.hp_max)])
	ally.queue_free()

	var enemy = CombatCharacterScript.new()
	root.add_child(enemy)
	enemy.setup_from_enemy({"id": "wolf", "name": "늑대", "hp": 40, "atk": 4})
	enemy.take_damage(9999.0)
	if not enemy.is_dead:
		_fail("debug must not revive enemies")
	else:
		_pass("enemy still dies in debug")
	enemy.queue_free()

	var defender = SiegeFighterScript.new()
	root.add_child(defender)
	defender.siege_side = "def"
	defender.setup_from_member(member, gs.balance)
	defender.take_damage(defender.hp_max * 8.0)
	if not defender.is_dead:
		_fail("debug must not revive siege defenders")
	else:
		_pass("siege defender still dies in debug")
	defender.queue_free()

	var attacker = SiegeFighterScript.new()
	root.add_child(attacker)
	attacker.siege_side = "atk"
	attacker.setup_from_member(member, gs.balance)
	attacker.take_damage(attacker.hp_max * 8.0)
	if attacker.is_dead or attacker.hp <= 0.0:
		_fail("debug siege attacker should revive")
	else:
		_pass("debug siege attacker revived")
	attacker.queue_free()
	await process_frame
