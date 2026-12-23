extends SceneTree

## Full-screen combat captures of call-and-response speech bubbles.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_combat_barks.gd

const OUT := "/opt/cursor/artifacts/combat-barks"
const SIZES := [Vector2i(844, 390), Vector2i(1366, 768)]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	for _i in 10:
		await process_frame

	combat.phase = combat.Phase.PAUSED
	var director_early: Node = combat.call("get_bark_director")
	if director_early:
		director_early.call("clear_all")
	for a in combat.call("get_allies"):
		a.set_physics_process(false)
		a._atk_timer = 999.0
		if a._sprite:
			a.call("_play_anim", "idle", true)
	for e in combat.call("get_enemies"):
		e.set_physics_process(false)
		e._atk_timer = 999.0

	var director: Node = combat.call("get_bark_director")
	if director == null:
		printerr("bark director missing")
		quit(1)
		return

	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		await process_frame
		await process_frame
		await _shot("idle_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		director.call("force_situation", "encounter_start")
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("start_open_%dx%d" % [size.x, size.y])

		director.call("tick", 1.0, false)
		director.call("tick", 0.2, false)
		await _settle()
		print("exchange lines ", size, " ", director.call("active_lines"))
		await _shot("start_exchange_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		var dps: Node = _ally_by_job(combat, "dps")
		if dps:
			dps.hp = dps.hp_max * 0.22
			if dps._hp_bar:
				dps._hp_bar.value = dps.hp
		director.call("force_situation", "low_hp", dps)
		director.call("tick", 1.1, false)
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("low_hp_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		var enemies: Array = combat.call("get_enemies")
		if not enemies.is_empty() and enemies[0] != null:
			enemies[0].hp = enemies[0].hp_max * 0.18
			if enemies[0]._hp_bar:
				enemies[0]._hp_bar.value = enemies[0].hp
		director.call("force_situation", "near_death")
		director.call("tick", 1.1, false)
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("near_death_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		director.call("force_situation", "pressure")
		director.call("tick", 1.1, false)
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("pressure_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		director.call("force_situation", "defeat")
		director.call("tick", 1.1, false)
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("defeat_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		director.call("force_situation", "victory")
		director.call("tick", 1.1, false)
		director.call("tick", 0.2, false)
		await _settle()
		await _shot("victory_%dx%d" % [size.x, size.y])

		director.call("tick", 3.2, false)
		await _settle()
		await _shot("expired_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		var tank: Node = _ally_by_job(combat, "tank")
		director.call("force_skill_shout", tank, "SK_TNK_002")
		director.call("tick", 0.25, false)
		await _settle()
		print("skill shout ", size, " ", director.call("active_lines"))
		await _shot("skill_shout_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		for _try in 12:
			director.call("force_skill_shout", tank, "SK_TNK_001")
			var guard_lines: PackedStringArray = director.call("active_lines")
			if not guard_lines.is_empty() and str(guard_lines[0]) != "방패 막기!":
				break
		director.call("tick", 0.25, false)
		await _settle()
		print("skill phrase ", size, " ", director.call("active_lines"))
		await _shot("skill_phrase_%dx%d" % [size.x, size.y])

		director.call("clear_all")
		for _try in 12:
			director.call("force_skill_shout", tank, "SK_TNK_001")
			var guard_lines: PackedStringArray = director.call("active_lines")
			if not guard_lines.is_empty() and str(guard_lines[0]) != "방패 막기!":
				break
		director.call("tick", 0.25, false)
		await _settle()
		print("skill phrase ", size, " ", director.call("active_lines"))
		await _shot("skill_phrase_%dx%d" % [size.x, size.y])

		director.call("tick", 2.4, false)
		await _settle()
		await _shot("skill_expired_%dx%d" % [size.x, size.y])

	print("=== COMBAT BARK CAPTURE DONE → %s ===" % OUT)
	quit(0)


func _ally_by_job(combat: Node, job: String) -> Node:
	for a in combat.call("get_allies"):
		if str(a.job) == job:
			return a
	return null


func _settle() -> void:
	for _i in 4:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	if img == null:
		printerr("null capture %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())
