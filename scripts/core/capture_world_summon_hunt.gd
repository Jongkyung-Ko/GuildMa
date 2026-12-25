extends SceneTree

## Hunt captures: elf normal/elite tints and a moonlight summon.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_world_summon_hunt.gd

const OUT := "/opt/cursor/artifacts/world_summon_hunt"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.add_item("elf_summon_goblin", 1)
	gs.add_item("elf_summon_dragon", 1)
	root.set_meta("village_town_id", "silvaren")
	sr.go_hunt("elf_beginner_forest", true)
	var combat: Node = await _wait_combat()
	if combat == null:
		push_error("combat missing")
		quit(1)
		return
	_ensure_elite(combat)
	combat.use_combat_item("elf_summon_goblin")
	combat.use_combat_item("elf_summon_dragon")
	if "phase" in combat:
		combat.phase = combat.Phase.PAUSED
	for e in combat.get_enemies():
		if e != null and is_instance_valid(e) and str(e.enemy_tier) == "elite":
			e.global_position = Vector2(860, 300)
	await process_frame
	await process_frame
	for e in combat.get_enemies():
		if e == null or not is_instance_valid(e):
			continue
		var mat = e._sprite.material if e.get("_sprite") != null else null
		print("enemy ", e.display_name, " tier=", e.enemy_tier, " tint=", e._enemy_tint, " mat=", mat, " pos=", e.global_position)
	for a in combat.get_allies():
		if a != null and is_instance_valid(a) and bool(a.get("is_summon")):
			print("summon ", a.display_name, " kind=", a.get("summon_kind"), " pos=", a.global_position)
	DirAccess.make_dir_recursive_absolute(OUT)
	await _shot(Vector2i(844, 390), "hunt_grades_844x390.png")
	await _shot(Vector2i(1366, 768), "hunt_grades_1366x768.png")
	quit(0)


func _ensure_elite(combat: Node) -> void:
	var has_elite := false
	for e in combat.get_enemies():
		if e != null and is_instance_valid(e) and str(e.enemy_tier) == "elite":
			has_elite = true
			break
	if has_elite:
		return
	if combat.has_method("_spawn_one_enemy"):
		var elite: Node = combat.call("_spawn_one_enemy", {
			"id": "elite_elf_forest_goblin",
			"name": "엘리트 숲 정령",
			"sprite": "goblin",
			"tier": "elite",
			"design_type": "melee",
			"design_level": 206,
			"hp": 100,
			"atk": 10,
			"def": 4,
		}, combat.get_enemies().size())
		if elite != null and is_instance_valid(elite):
			# Keep the elite and its nameplate inside the field, clear of the roster.
			elite.global_position = Vector2(860, 300)


func _shot(size: Vector2i, filename: String) -> void:
	DisplayServer.window_set_size(size)
	root.size = size
	for _i in 8:
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	var path := "%s/%s" % [OUT, filename]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())


func _wait_combat() -> Node:
	for _i in 80:
		await process_frame
		var combat: Node = current_scene
		if combat != null and combat.has_method("use_combat_item") and combat.has_method("get_enemies"):
			return combat
	return null
