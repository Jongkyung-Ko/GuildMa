extends SceneTree

## Attackers, gate defenders, and reserves reach the tower through every breached gate.
## godot4 --headless --path . -s res://scripts/core/validate_siege_tower_routes.gd

const Zones := preload("res://scripts/ui/siege_zones.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	for gate in ["서문", "중문", "동문"]:
		root.set_meta("village_town_id", "elderwood")
		root.set_meta("siege_castle_id", "eldria")
		root.set_meta("siege_village_id", "elderwood")
		var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
		root.add_child(scene)
		await process_frame
		await process_frame
		scene.set_process(false)
		var battle = scene.get("_battle")
		var field = scene.get("_field")
		for m in battle.roster.slice(0, 3):
			battle.deploy(gate, str(m.get("id", "")))
		field.sync()
		field.fighting = true
		field.commands[gate] = "공격"
		battle.gate_hp[gate] = 0.0
		field.damage_tower(10.0)
		field.tick_tower_support(0.1)
		for _frame in 100:
			if battle.occupying_reserves.is_empty():
				break
			await process_frame
			field.tick_tower_support(0.1)
		print("GATE ", gate, " reserves left ", battle.occupying_reserves.size())
		var tested := 0
		for uid in field.fighters.keys():
			var f = field.fighters[uid]
			if not is_instance_valid(f):
				continue
			var is_atk: bool = str(f.siege_side) == "atk" and str(f.gate_id) == gate
			var is_sup: bool = str(f.siege_side) == "def" and bool(f.supporting_tower)
			if not is_atk and not is_sup:
				continue
			f.set_physics_process(false)
			var start: Vector2 = f.position
			var goal: Vector2 = Zones.TOWER_CENTER + Vector2(-150, 0) if is_atk else f.home
			var bad := 0
			for i in 600:
				if f.position.distance_to(goal) <= 12.0:
					break
				if is_atk and f.position.distance_to(Zones.TOWER_CENTER) <= 120.0:
					break
				f._step_toward(goal, 0.1)
				if Zones.in_tower(f.position) and f.position.distance_to(Zones.TOWER_CENTER) < Zones.TOWER_STATUE_RADIUS - 0.1:
					bad += 1
			var reached: bool = Zones.in_tower(f.position)
			tested += 1
			if not reached or bad > 0:
				failures += 1
				print("FAIL ", gate, " ", uid, " ", f.siege_side, " ", f.gate_id, " start=", start, " end=", f.position, " goal=", goal, " bad=", bad)
		print("tested ", tested)
		if tested == 0 or not battle.occupying_reserves.is_empty():
			failures += 1
			print("FAIL missing fighters or reserves")
		for g in battle.GATES:
			var stay := 0
			for f in field.fighters_on(str(g)):
				if str(f.siege_side) == "def" and not bool(f.supporting_tower) and f != field.fighters.get("def_lord"):
					stay += 1
			print("stay ", g, " ", stay)
			if g != gate and stay < 2:
				failures += 1
				print("FAIL too few defenders remain at ", g)
		field._def_lord_retarget_t = 0.0
		field.tick_def_lord(3.0)
		print("def lord ", battle.def_lord_gate)
		if str(battle.def_lord_gate) != str(battle.TOWER):
			failures += 1
			print("FAIL defending lord did not prioritize the tower")
		scene.queue_free()
		await process_frame
	print("FAILURES ", failures)
	quit(failures)
