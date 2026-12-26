extends SceneTree

## A lord's death ends only the current siege; a new siege starts with a living lord.
## godot4 --headless --path . --audio-driver Dummy -s res://scripts/core/validate_siege_lord_retry.gd

var failures := 0
var passed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)

func settle(n: int = 4) -> void:
	for i in n:
		await process_frame

func open_siege() -> Node:
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await settle()
	var battle = scene.get("_battle")
	battle.auto_deploy()
	scene.get("_field").sync()
	scene.call("_begin_combat")
	await settle()
	return scene

func close_siege(scene: Node) -> void:
	root.remove_child(scene)
	scene.queue_free()
	await settle()

func _run() -> void:
	var gs := root.get_node("/root/GameState")
	gs.call("new_game")
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var lord: Dictionary = {}
	for m in gs.members:
		if str(m.get("job", "")) == "lord":
			lord = m
			break
	var original_hp = lord.get("hp", null)
	print("Initial lord: id=", lord.get("id"), " hp=", original_hp)

	for attempt in 3:
		var scene: Node = await open_siege()
		var battle = scene.get("_battle")
		var field = scene.get("_field")
		var fighter = field.fighters.get("lord")
		var tag := "attempt %d" % (attempt + 1)
		check(str(battle.outcome) == "" and bool(field.fighting), tag + ": siege starts without defeat")
		check(not battle.is_lord_dead(), tag + ": lord is alive")
		check(fighter != null and not fighter.is_dead and fighter.hp > 0.0 and is_equal_approx(fighter.hp, fighter.hp_max), tag + ": lord fighter has full HP")
		check(lord.get("hp", null) == original_hp, tag + ": persistent lord HP unchanged")
		if fighter != null:
			fighter.hp = 0.0
			fighter._die()
			fighter._finish_siege_death()
		await settle()
		check(str(battle.outcome) == "lose", tag + ": lord death loses current siege")
		check(battle.is_lord_dead(), tag + ": current siege records lord death")
		check(bool(lord.get("injured", false)), tag + ": fallen lord is injured")
		check(lord.get("hp", null) == original_hp, tag + ": defeat preserves persistent lord HP")
		await close_siege(scene)

	# Saves written before this fix may already contain a zero HP value.
	lord["hp"] = 0.0
	lord["injured"] = false
	var legacy: Node = await open_siege()
	var legacy_battle = legacy.get("_battle")
	var legacy_fighter = legacy.get("_field").fighters.get("lord")
	check(str(legacy_battle.outcome) == "" and not legacy_battle.is_lord_dead(), "previous save with zero lord HP can start a new siege")
	check(legacy_fighter != null and not legacy_fighter.is_dead and legacy_fighter.hp > 0.0, "previous save spawns a living lord")
	await close_siege(legacy)

	print("=== SIEGE LORD RETRY: %d pass / %d fail ===" % [passed, failures])
	quit(1 if failures > 0 else 0)
