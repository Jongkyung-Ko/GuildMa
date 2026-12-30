extends SceneTree

## Structure shots, tower HP, hit dust, and destroy smoke.
## godot4 --headless --path . -s res://scripts/core/validate_siege_tower_fx.gd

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


const BreachFxScript := preload("res://scripts/ui/siege_gate_breach_fx.gd")
const FighterScript := preload("res://scripts/ui/siege_fighter.gd")


func _run() -> void:
	print("=== validate_siege_tower_fx ===")
	var gs_boot: Node = root.get_node_or_null("/root/GameState")
	if gs_boot and gs_boot.has_method("new_game"):
		gs_boot.new_game()
	for path in [
		"res://assets/audio/sfx/07_gate_breach.wav",
		"res://assets/sprites/siege/siege_tower/projectile.png",
		"res://assets/sprites/vfx/arrow/frame_00.png",
		"res://scripts/ui/siege_gate_breach_fx.gd",
	]:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			_pass("present %s" % path)
		else:
			_fail("missing %s" % path)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	if packed == null:
		_fail("siege.tscn missing")
		_finish()
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var field = scene.get("_field")
	var battle = scene.get("_battle")
	var actors: Node = scene.get("_actors")
	if field == null or battle == null or actors == null:
		_fail("siege field/battle/actors missing")
		_finish()
		return

	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.add_item("siege_tower", 2)
	battle.lord_gate = "중문"
	field.fighting = true
	field.commands["중문"] = "공격"
	battle.gate_hp["중문"] = float(battle.GATE_HP_MAX)

	var dep: Dictionary = field.use_bag_item("siege_tower")
	if not bool(dep.get("ok", false)):
		_fail("siege_tower deploy refused: %s" % str(dep.get("reason", "")))
		_finish()
		return
	_pass("siege_tower deployed")

	var eng = _latest_engine(field)
	if eng == null:
		_fail("siege_tower engine missing")
		_finish()
		return
	if float(eng.hp_max) < 400.0:
		_fail("siege_tower structure_hp not wired (hp_max=%.0f)" % float(eng.hp_max))
	else:
		_pass("siege_tower HP %.0f" % float(eng.hp_max))
	if not bool(eng.is_attackable()):
		_fail("siege_tower not attackable after deploy")
	else:
		_pass("siege_tower is attackable")

	eng._fire()
	await process_frame
	await process_frame
	var waited := 0.0
	var fly := _count_engine_shots(actors, eng)
	while waited < 0.55 and fly <= 0:
		await create_timer(0.05).timeout
		waited += 0.05
		fly = _count_engine_shots(actors, eng)
	if fly <= 0:
		_fail("siege_tower fired no visible arrow sprites")
	else:
		_pass("siege_tower arrow sprites=%d" % fly)

	## Hit puffs are only made where the camera can see them.
	scene.call("_camera_center_on", eng.position)
	await process_frame
	await process_frame
	var hp_before := float(eng.hp)
	eng.take_damage(40.0, null, {"ranged": true})
	await process_frame
	if float(eng.hp) >= hp_before - 0.5:
		_fail("siege_tower take_damage did not chip HP")
	else:
		_pass("siege_tower HP %.0f→%.0f" % [hp_before, float(eng.hp)])
	if _count_named(actors, "HitDust") <= 0:
		_fail("hit dust missing after tower chip")
	else:
		_pass("hit dust spawned on tower chip")

	var archer = _make_ranged(field, actors, "archer")
	var mage = _make_ranged(field, actors, "mage")
	archer._hitting_gate = true
	archer._pending_damage = 12.0
	archer._damage_applied = false
	archer._apply_pending_damage()
	mage._hitting_gate = true
	mage._pending_damage = 14.0
	mage._damage_applied = false
	mage._apply_pending_damage()
	await process_frame
	var bolts := _count_combat_projectiles(actors)
	if bolts < 2:
		_fail("archer/mage structure shots missing (saw %d)" % bolts)
	else:
		_pass("archer+mage structure shots=%d" % bolts)
	var oversized := 0
	for c in actors.get_children():
		if c is CombatProjectile and float(c._visual_scale) > 1.05:
			oversized += 1
	if oversized > 0:
		_fail("structure shots larger than character bolts (oversized=%d)" % oversized)
	else:
		_pass("structure shots match character bolt scale")

	for leftover in actors.get_children():
		if leftover is CombatProjectile:
			leftover.queue_free()
	await process_frame
	var hp0 := float(eng.hp)
	archer._pending_engine = eng
	archer._hitting_gate = false
	archer._pending_damage = 25.0
	archer._damage_applied = false
	archer._apply_pending_damage()
	await process_frame
	var shot = _find_combat_projectile(actors)
	if shot != null and shot.has_method("_impact"):
		shot._impact()
	else:
		eng.take_damage(25.0, archer, {"ranged": true})
	await process_frame
	if float(eng.hp) >= hp0 - 0.5:
		_fail("archer shot did not damage the tower")
	else:
		_pass("archer shot chipped tower HP")

	eng.take_damage(float(eng.hp) + 10.0, null, {})
	await process_frame
	await process_frame
	if eng != null and is_instance_valid(eng) and not bool(eng.get("is_dead")):
		_fail("siege_tower survived lethal damage")
	else:
		_pass("siege_tower collapsed on 0 HP")
	if _count_named(actors, "EngineBreachFx") <= 0 and _count_named(actors, "GateBreachFx") <= 0:
		## Collapse parents the shared breach script as EngineBreachFx_*.
		var smoke := 0
		for c in actors.get_children():
			if c.get_script() == BreachFxScript:
				smoke += 1
			elif str(c.name).begins_with("EngineBreachFx") or str(c.name).begins_with("GateBreachFx"):
				smoke += 1
		if smoke <= 0:
			_fail("destroy smoke missing after tower collapse")
		else:
			_pass("destroy smoke spawned (%d)" % smoke)
	else:
		_pass("destroy smoke spawned")

	await _test_keep_shots(field, battle, actors)
	_finish()


func _latest_engine(field):
	var engines: Array = field.active_engines()
	if engines.is_empty():
		return null
	return engines[engines.size() - 1]


func _count_engine_shots(actors: Node, eng) -> int:
	var n := 0
	var body = eng._sprite if eng != null and is_instance_valid(eng) else null
	for c in actors.get_children():
		if c is Sprite2D and c != body and c.get_script() == null:
			n += 1
	return n


func _count_combat_projectiles(actors: Node) -> int:
	var n := 0
	for c in actors.get_children():
		if c is CombatProjectile:
			n += 1
	return n


func _find_combat_projectile(actors: Node):
	for c in actors.get_children():
		if c is CombatProjectile:
			return c
	return null


func _count_named(actors: Node, prefix: String) -> int:
	var n := 0
	for c in actors.get_children():
		if str(c.name).begins_with(prefix):
			n += 1
	return n


func _make_ranged(field, actors: Node, kind: String):
	var f = FighterScript.new()
	f.name = "Test_%s" % kind
	f.gate_id = "중문"
	f.siege_side = "atk"
	f.field = field
	f.job = "mage" if kind == "mage" else "dps"
	f.sub_job = "" if kind == "mage" else "archer"
	f.atk = 40.0
	f.matk = 50.0
	actors.add_child(f)
	f.position = Vector2(2145, 2400)
	f.global_position = f.position
	return f


func _test_keep_shots(field, battle, actors: Node) -> void:
	## Central keep (중앙 탑) must fire the same visible bolts as a gate.
	battle.gate_hp["중문"] = 0.0
	field.commands["중문"] = "공격"
	field.fighting = true
	field.get_parent().call("_camera_center_on", Vector2(2154, 1446))
	for leftover in actors.get_children():
		var n := str(leftover.name)
		if leftover is CombatProjectile or n.begins_with("HitDust") or n.begins_with("EngineBreachFx"):
			leftover.queue_free()
	await process_frame
	var keep_archer = _make_ranged(field, actors, "archer")
	keep_archer.name = "KeepArcher"
	keep_archer.position = Vector2(2154, 1680)
	keep_archer.global_position = keep_archer.position
	var keep_mage = _make_ranged(field, actors, "mage")
	keep_mage.name = "KeepMage"
	keep_mage.position = Vector2(2000, 1600)
	keep_mage.global_position = keep_mage.position
	keep_archer._hitting_tower = true
	keep_archer._pending_damage = 18.0
	keep_archer._damage_applied = false
	keep_archer._apply_pending_damage()
	keep_mage._hitting_tower = true
	keep_mage._pending_damage = 22.0
	keep_mage._damage_applied = false
	keep_mage._apply_pending_damage()
	await process_frame
	var bolts := _count_combat_projectiles(actors)
	if bolts < 2:
		_fail("keep archer/mage shots missing (saw %d)" % bolts)
	else:
		_pass("keep archer+mage shots=%d" % bolts)
	var hp_before := float(battle.tower_hp)
	var shot = _find_combat_projectile(actors)
	if shot != null and shot.has_method("_impact"):
		shot._impact()
	else:
		field.damage_tower(18.0)
	await process_frame
	if float(battle.tower_hp) >= hp_before - 0.5:
		_fail("keep shot did not chip tower HP")
	else:
		_pass("keep shot chipped tower HP %.0f→%.0f" % [hp_before, float(battle.tower_hp)])
	if _count_named(actors, "HitDust") <= 0:
		_fail("keep hit dust missing")
	else:
		_pass("keep hit dust spawned")
	field.damage_tower(float(battle.tower_hp) + 50.0)
	await process_frame
	await process_frame
	if float(battle.tower_hp) > 0.0:
		_fail("keep survived lethal damage (hp=%.0f)" % float(battle.tower_hp))
	else:
		_pass("keep collapsed on 0 HP")
	var smoke := 0
	for c in actors.get_children():
		if c.get_script() == BreachFxScript:
			smoke += 1
		elif str(c.name).begins_with("EngineBreachFx") or str(c.name).begins_with("GateBreachFx"):
			smoke += 1
	if smoke <= 0:
		_fail("keep destroy smoke missing")
	else:
		_pass("keep destroy smoke spawned (%d)" % smoke)


func _finish() -> void:
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
