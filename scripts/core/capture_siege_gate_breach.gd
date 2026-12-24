extends SceneTree

## Capture intact gates, collapse smoke, and the patched rubble for each race.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_gate_breach.gd

const OUT_DIR := "/opt/cursor/artifacts/siege-gate-breach"
const WORLDS := [
	{"id": "human", "village": "elderwood", "castle": "eldria"},
	{"id": "elf", "village": "silvaren", "castle": "lunasil"},
	{"id": "orc", "village": "bloodbanner", "castle": "gromgar"},
]
const GATES := [
	{"id": "서문", "tag": "west"},
	{"id": "중문", "tag": "mid"},
	{"id": "동문", "tag": "east"},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	for world in WORLDS:
		await _capture_world(world)
	quit()


func _capture_world(world: Dictionary) -> void:
	root.set_meta("village_town_id", str(world.village))
	root.set_meta("siege_castle_id", str(world.castle))
	root.set_meta("siege_village_id", str(world.village))
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		push_error("missing battle/field for %s" % str(world.id))
		scene.queue_free()
		return

	## Human: every gate. Elf/orc: west and mid, enough to check race art.
	var gates: Array = GATES if str(world.id) == "human" else [GATES[0], GATES[1]]
	for gate in gates:
		var gate_id := str(gate.id)
		var tag := str(gate.tag)
		battle.gate_hp[gate_id] = float(battle.GATE_HP_MAX)
		field.call("_refresh_door", gate_id)
		scene.set("_zoom", 1.25)
		scene.call("_camera_center_on", battle.ANCHOR[gate_id])
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.18).timeout
		_save("%s_%s_intact" % [str(world.id), tag])

		battle.gate_hp[gate_id] = 0.0
		field.call("_refresh_door", gate_id)
		await process_frame
		await create_timer(0.22).timeout
		_save("%s_%s_smoke" % [str(world.id), tag])
		await create_timer(1.5).timeout
		_save("%s_%s_breached" % [str(world.id), tag])

	scene.set("_zoom", 0.25)
	scene.set("_cam", Vector2.ZERO)
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.2).timeout
	_save("%s_full_after" % str(world.id))

	scene.queue_free()
	await process_frame
	await process_frame


func _save(tag: String) -> void:
	var img := root.get_texture().get_image()
	if img == null:
		push_error("null capture %s" % tag)
		return
	var path := "%s/%s_1648x928.png" % [OUT_DIR, tag]
	img.save_png(path)
	print("WROTE ", path)
