extends SceneTree

## Preview shots for the core skill combat pass.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_skill_preview.gd

const OUT := "/opt/cursor/artifacts/skill-preview"

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	await _hall_shots(gs)
	await _combat_shots(gs)
	print("=== skill preview fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _hall_shots(gs: Node) -> void:
	var win := root.get_window()
	var sizes := [
		{"tag": "1366x768", "size": Vector2i(1366, 768)},
		{"tag": "844x390", "size": Vector2i(844, 390)},
	]
	for spec in sizes:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		if change_scene_to_file("res://scenes/facilities/guild_hall.tscn") != OK:
			_fail("hall %s" % tag)
			continue
		for _i in 14:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		gs.call("select_guild_member", "m_tank")
		hall.call("_open_member_info")
		for _j in 12:
			await process_frame
		var panel = hall.get("_member_info")
		if panel == null:
			_fail("panel %s" % tag)
			continue
		panel.call("_select_skill", "SK_TNK_001")
		for _k in 8:
			await process_frame
		await create_timer(0.2).timeout
		await _shot("hall_tank_guard_%s" % tag)
		if tag == "1366x768":
			gs.call("select_guild_member", "m_lord")
			panel.call("_select_member", "m_lord")
			for _n in 8:
				await process_frame
			panel.call("_select_skill", "SK_LRD_001")
			for _p in 6:
				await process_frame
			await _shot("hall_lord_command_%s" % tag)
			panel.call("_select_member", "m_mage")
			for _q in 8:
				await process_frame
			panel.call("_select_skill", "SK_MAG_002")
			for _r in 6:
				await process_frame
			await _shot("hall_mage_fire_%s" % tag)


func _combat_shots(gs: Node) -> void:
	var win := root.get_window()
	win.size = Vector2i(1366, 768)
	await process_frame
	gs.call("new_game")
	Engine.time_scale = 0.0
	if change_scene_to_file("res://scenes/combat/combat.tscn") != OK:
		_fail("combat scene")
		return
	var combat: Node = null
	for _i in 20:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("get_allies"):
			break
	if combat == null or not combat.has_method("get_allies"):
		_fail("combat missing")
		return
	combat.phase = combat.Phase.FIGHTING
	var allies: Array = combat.call("get_allies")
	var enemies: Array = combat.call("get_enemies")
	var by_job := {}
	for a in allies:
		a.set_physics_process(false)
		a.visible = true
		a.mp = a.mp_max
		by_job[str(a.job)] = a
	var live: Array = []
	for i in enemies.size():
		var e: CombatCharacter = enemies[i]
		e.set_physics_process(false)
		if i < 2:
			e.visible = true
			e.is_dead = false
			e.hp = e.hp_max
			live.append(e)
		else:
			e.visible = false
	var tank: CombatCharacter = by_job.get("tank")
	var healer: CombatCharacter = by_job.get("healer")
	var mage: CombatCharacter = by_job.get("mage")
	var dps: CombatCharacter = by_job.get("dps")
	var lord: CombatCharacter = by_job.get("lord")
	if tank == null or healer == null or mage == null or live.is_empty():
		_fail("roster")
		return
	if lord:
		lord.global_position = Vector2(300, 280)
	mage.global_position = Vector2(250, 360)
	healer.global_position = Vector2(220, 460)
	tank.global_position = Vector2(430, 390)
	if dps:
		dps.global_position = Vector2(390, 500)
	live[0].global_position = Vector2(760, 360)
	if live.size() > 1:
		live[1].global_position = Vector2(860, 450)
	for a in allies:
		a.attack_range = 900.0
	for e in live:
		e.is_dead = false
		e.hp = e.hp_max
		e.visible = true
	tank.hp = tank.hp_max * 0.42
	tank.hp_changed.emit(tank.hp, tank.hp_max)
	combat._log_lines = PackedStringArray()
	Engine.time_scale = 1.0
	if healer.cast_skill_now("SK_HLR_001", tank):
		_refresh(combat)
		for _h in 3:
			await process_frame
		await _shot("combat_heal")
	else:
		_fail("heal cast")
	if mage.cast_skill_now("SK_MAG_002", live[0]):
		_refresh(combat)
		for _m in 3:
			await process_frame
		await _shot("combat_fireball")
	else:
		_fail("fireball cast")
	if dps and dps.cast_skill_now("SK_DPS_001", live[0]):
		_refresh(combat)
		for _d in 2:
			await process_frame
		await _shot("combat_slash")
	else:
		_fail("slash cast")
	print("LOG:")
	print(combat.call("get_log_text"))


func _refresh(combat: Node) -> void:
	var ui = combat.get("_ui")
	if ui and ui.has_method("refresh"):
		ui.refresh()


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())
