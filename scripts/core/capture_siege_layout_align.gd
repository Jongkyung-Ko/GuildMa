extends SceneTree

## Capture siege battle lanes on the current human / elf / orc plates.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_layout_align.gd

const OUT_DIR := "res://docs/reviews/siege-layout-align/captures"
const WORLDS := [
	{"id": "human", "village": "elderwood", "castle": "eldria"},
	{"id": "elf", "village": "silvaren", "castle": "lunasil"},
	{"id": "orc", "village": "bloodbanner", "castle": "gromgar"},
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

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	if packed == null:
		push_error("siege.tscn missing")
		quit(1)
		return

	for world in WORLDS:
		await _capture_world(packed, world)
	quit(0)


func _capture_world(packed: PackedScene, world: Dictionary) -> void:
	root.set_meta("village_town_id", str(world.village))
	root.set_meta("siege_village_id", str(world.village))
	root.set_meta("siege_castle_id", str(world.castle))

	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.45).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		push_error("missing battle/field for %s" % str(world.id))
		scene.queue_free()
		await process_frame
		return

	var placed := {"서문": 0, "중문": 0, "동문": 0}
	for src in battle.roster:
		var gate := _next_gate(placed)
		if gate == "":
			break
		var err := str(battle.deploy(gate, str(src.get("id", ""))))
		if err == "":
			placed[gate] = int(placed[gate]) + 1
	scene.call("_sync_tokens")
	await process_frame
	_report_alignment(world.id, battle, field)

	var lines: CanvasItem = scene.find_child("SiegeZoneLines", true, false) as CanvasItem
	if lines != null:
		lines.visible = true

	scene.set("_zoom", 0.25)
	scene.set("_cam", Vector2.ZERO)
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.25).timeout
	_save(world.id, "lanes_full")

	## Wide enough that both camps stay in the 936×776 map view.
	scene.set("_zoom", 0.72)
	for gate in ["서문", "중문", "동문"]:
		scene.call("_camera_center_on", battle.ANCHOR[gate])
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.2).timeout
		_save(world.id, "lanes_%s" % _gate_slug(gate))

	if lines != null:
		lines.visible = false
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(1.4).timeout
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()

	scene.set("_zoom", 0.28)
	scene.set("_cam", Vector2.ZERO)
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.2).timeout
	_save(world.id, "battle_full")

	scene.set("_zoom", 0.78)
	for gate in ["서문", "중문", "동문"]:
		scene.call("_camera_center_on", battle.ANCHOR[gate])
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.2).timeout
		if field.has_method("layout_nameplates"):
			field.layout_nameplates()
		_save(world.id, "battle_%s" % _gate_slug(gate))

	scene.queue_free()
	await process_frame
	await process_frame


func _next_gate(placed: Dictionary) -> String:
	for gate in ["서문", "중문", "동문"]:
		if int(placed[gate]) < 6:
			return gate
	return ""


func _gate_slug(gate: String) -> String:
	match gate:
		"서문":
			return "west"
		"동문":
			return "east"
		_:
			return "center"


func _report_alignment(world_id: String, battle, field) -> void:
	var Zones = load("res://scripts/ui/siege_zones.gd")
	for gate in ["서문", "중문", "동문"]:
		var center: Vector2 = Zones.gate_center(gate)
		var mouth: Vector2 = Zones.mouth_center(gate)
		print("ALIGN %s %s mouth=%s center=%s anchor=%s" % [world_id, gate, mouth, center, battle.ANCHOR[gate]])
		if field == null:
			continue
		var atk_n := 0
		var def_n := 0
		var atk_sum := Vector2.ZERO
		var def_sum := Vector2.ZERO
		for uid in field.fighters.keys():
			var fighter = field.fighters[uid]
			if fighter == null or not is_instance_valid(fighter):
				continue
			if str(fighter.gate_id) != gate:
				continue
			if str(fighter.siege_side) == "atk":
				atk_n += 1
				atk_sum += fighter.position
			elif str(fighter.siege_side) == "def" and str(uid) != "def_lord":
				def_n += 1
				def_sum += fighter.position
		if atk_n > 0:
			print("ALIGN %s %s atk_avg=%s n=%d" % [world_id, gate, atk_sum / float(atk_n), atk_n])
		if def_n > 0:
			print("ALIGN %s %s def_avg=%s n=%d" % [world_id, gate, def_sum / float(def_n), def_n])


func _save(world_id: String, tag: String) -> void:
	var path := "%s/%s_%s_1648x928.png" % [OUT_DIR, world_id, tag]
	root.get_texture().get_image().save_png(path)
	print("WROTE ", path)
