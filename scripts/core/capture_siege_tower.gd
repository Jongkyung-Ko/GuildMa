extends SceneTree

## Full-screen siege captures for the central keep.
## Landscape sizes plus the native siege 1648×928 plate.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_tower.gd

const OUT_DIR := "/opt/cursor/artifacts/siege-tower"
const SIZES := [
	Vector2i(1648, 928),
	Vector2i(1366, 768),
	Vector2i(844, 390),
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for size in SIZES:
		await _capture_size(size)
	quit()


func _capture_size(size: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = size
		win.content_scale_size = size
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	await process_frame
	await process_frame

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.45).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		push_error("siege scene missing battle/field")
		scene.queue_free()
		return

	var tag := "%dx%d" % [size.x, size.y]
	scene.set("_zoom", 0.42)
	scene.call("_camera_center_on", Vector2(2154, 1500))
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.25).timeout
	_save("deploy_plaza_%s" % tag)

	scene.set("_zoom", 1.0)
	scene.call("_camera_center_on", Vector2(2154, 1446))
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.25).timeout
	_save("deploy_tower_%s" % tag)

	if typeof(battle.lord) == TYPE_DICTIONARY:
		battle.lord["hp"] = 99999.0
		battle.lord["max_hp"] = 99999.0
	if battle.has_method("auto_deploy"):
		battle.auto_deploy()
	if field.has_method("sync"):
		field.sync()
	var lord_f = field.fighters.get("lord") if field.get("fighters") != null else null
	if lord_f != null and is_instance_valid(lord_f):
		lord_f.hp = 99999.0
		lord_f.hp_max = 99999.0
	var side = scene.get("_side_panels")
	if side != null and side.has_method("engage_all_gates"):
		side.call("engage_all_gates")
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.4).timeout

	battle.gate_hp["중문"] = 0.0
	if field.has_method("_refresh_door"):
		field.call("_refresh_door", "중문")
	battle.tower_hp = float(battle.TOWER_HP_MAX) * 0.82
	if field.has_method("_refresh_tower"):
		field.call("_refresh_tower")
	if scene.has_method("_move_lord"):
		scene.call("_move_lord", "탑")
	var lord_now = field.fighters.get("lord") if field.get("fighters") != null else null
	if lord_now != null and is_instance_valid(lord_now):
		lord_now.hp = 99999.0
		lord_now.hp_max = 99999.0
	if field.has_method("tick_tower_support"):
		field.tick_tower_support(0.2)
	await create_timer(1.6).timeout
	scene.set("_zoom", 0.85)
	scene.call("_camera_center_on", Vector2(2154, 1500))
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.3).timeout
	var end_dialog = scene.get("_end_dialog")
	if end_dialog != null and bool(end_dialog.visible):
		push_error("breach capture blocked by outcome dialog at %s" % tag)
	_save("breach_tower_%s" % tag)

	scene.queue_free()
	await process_frame
	await process_frame


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("null capture %s" % name)
		return
	var path := "%s/%s.png" % [OUT_DIR, name]
	img.save_png(path)
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())
