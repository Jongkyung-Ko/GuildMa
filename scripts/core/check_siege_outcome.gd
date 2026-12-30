extends SceneTree

## Plays a whole siege on fixed steps and prints the result plus a state hash, to compare two builds.
## SIEGE_SEED=1 SIEGE_ARMY=roster|equal SIEGE_LORD=rear|attack godot4 --headless --fixed-fps 60 --path . -s res://scripts/core/check_siege_outcome.gd
## Two real-time inputs differ between any two runs: the wall clock behind assist calls and the
## object ids that spread target searches. Run both builds through tools/siege_fixed_clock.py first.

const Phases := preload("res://scripts/core/measure_siege_phases.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var seed_value := int(OS.get_environment("SIEGE_SEED"))
	var army := OS.get_environment("SIEGE_ARMY")
	seed(seed_value)
	root.get_window().size = Vector2i(1366, 768)
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	for i in 20:
		await process_frame
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	field.set_performance_mode("off")
	if army == "equal":
		## Attackers copied from the castle's own guild, so the fight goes past the gates.
		var pool: Array = battle._occupying_members()
		var n := 0
		for g in battle.GATES.size():
			var gate: String = battle.GATES[g]
			for i in Phases.PER_GATE[g]:
				var unit: Dictionary = battle._make_unit(pool[n % pool.size()], "eq_%d" % n, "atk")
				unit["source_id"] = "eq_%d" % n
				battle.attackers[gate].append(unit)
				n += 1
	else:
		Phases.fill_attackers(battle)
	field.sync()
	if OS.get_environment("SIEGE_LORD") == "attack":
		field.set_lord_policy("attack")
	scene.call("_begin_combat")
	seed(seed_value)
	var chain := 0
	var frame := 0
	while str(battle.outcome) == "" and frame < 60 * 660:
		await process_frame
		frame += 1
		if frame % 60 == 0:
			var state: Array = [chain, battle.gate_hp.values(), battle.tower_hp]
			for uid in field.fighters:
				var f = field.fighters[uid]
				if is_instance_valid(f):
					state.append([uid, f.position, f.hp, f.mp])
			chain = hash(state)
			if OS.get_environment("SIEGE_TRACE") == "1":
				print("TRACE %d %d" % [frame / 60, chain])
	var atk := 0
	for gate in battle.GATES:
		atk += battle.living_count(battle.attackers[gate])
	print("OUTCOME seed=%d army=%s lord=%s result=%s sec=%.2f attackers=%d defenders=%d tower=%.1f hash=%d" % [
		seed_value, army, field.lord_policy, battle.outcome, battle.elapsed_sec, atk,
		battle.living_castle_defenders(), battle.tower_hp, chain])
	scene.queue_free()
	await process_frame
	quit()
