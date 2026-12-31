extends SceneTree

## One 1920x1080 sheet: the party beside all 18 field monsters of one world in the hunt field,
## plus one elite and one enhanced monster. WORLD=human|elf|orc (default human).
## LIVE=1 captures a running hunt instead; HUNT=<id> picks the ground.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_field_mobs.gd

const OUT := "/opt/cursor/artifacts/field-mobs"
const COLUMNS := 5


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await process_frame
	root.get_window().size = Vector2i(1920, 1080)
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt(_env("HUNT", "beginner_forest"), true)
	for i in 80:
		await process_frame
		if current_scene != null and current_scene.has_method("get_enemies") and not current_scene.get_enemies().is_empty():
			break
	if OS.get_environment("LIVE") == "1":
		await create_timer(3.0).timeout
		await _shot("live_%s_1920x1080" % _env("HUNT", "beginner_forest"))
		quit(0)
		return
	current_scene.toggle_pause()
	var inv: Transform2D = root.get_viewport().get_canvas_transform().affine_inverse()
	var view := root.get_viewport().get_visible_rect().size
	var host: Node = current_scene.get_enemies()[0].get_parent()
	for e in current_scene.get_enemies():
		e.visible = false
	var allies: Array = current_scene.get_allies()
	for i in allies.size():
		allies[i].global_position = inv * Vector2(view.x * 0.12, view.y * (0.28 + 0.13 * i))
	## Loaded here: the autoloads it names do not exist yet while this script is parsed.
	var enemy_script: GDScript = load("res://scripts/combat/enemy_base.gd")
	var rows: Array = []
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat/enemies.json"))
	var world := _env("WORLD", "human")
	for e in catalog.get("enemies", []):
		if _world_of(str(e.get("id", ""))) != world:
			continue
		if SpriteFactory.has_mob_pack(str(e.get("sprite", ""))) and str(e.get("tier", "")) == "normal":
			rows.append(e)
	for tier in ["elite", "enhanced"]:
		var extra: Dictionary = rows[5].duplicate()
		extra["tier"] = tier
		rows.append(extra)
	for i in rows.size():
		var actor: Node = enemy_script.new()
		host.add_child(actor)
		actor.bind_manager(current_scene)
		actor.setup_from_enemy(rows[i])
		actor.set_physics_process(false)
		actor.set_process(false)
		actor.global_position = inv * Vector2(
			view.x * (0.34 + 0.1 * (i % COLUMNS)), view.y * (0.28 + 0.165 * (i / COLUMNS)))
	await _shot("lineup_%s_1920x1080" % world)
	quit(0)


func _env(key: String, fallback: String) -> String:
	var value := OS.get_environment(key)
	return value if value != "" else fallback


func _world_of(id: String) -> String:
	for world in ["elf", "orc"]:
		if id.begins_with(world + "_"):
			return world
	return "human"


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	var path := "%s/%s.png" % [OUT, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
