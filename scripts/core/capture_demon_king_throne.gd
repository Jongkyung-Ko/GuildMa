extends SceneTree

## Demon king throne fight: king plus tank / dealer / healer escorts.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_demon_king_throne.gd
## Sizes: 844x390 and 1366x768. Does not claim visual PASS.

const OUT_DIR := "docs/reviews/south-volcano/captures"
const ART := "/opt/cursor/artifacts/south-volcano"
const DID := "den_south_volcano"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== DEMON KING THRONE CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)

	var gs: Node = root.get_node("/root/GameState")
	for spec in SIZES:
		gs.new_game()
		for m in gs.members:
			m["level"] = 100
		gs.castle_owners["abysscal"] = "player"
		gs.ensure_dungeon_progress(DID)
		for floor in range(1, 7):
			gs.mark_dungeon_floor_cleared(DID, floor)
		gs.dungeon_set_floor(DID, 7)
		await _resize(spec["size"])
		await _combat_shot("demon_king_throne_%s.png" % spec["tag"], 0.7)
		await _combat_shot("demon_king_throne_fight_%s.png" % spec["tag"], 5.0)

	print("=== DEMON KING THRONE CAPTURE DONE ===")
	quit(0)


func _combat_shot(filename: String, settle: float) -> void:
	root.set_meta("dungeon_id", DID)
	root.set_meta("dungeon_floor", 7)
	root.set_meta("combat_hunt_id", "dungeon_%s_f7" % DID)
	root.set_meta("hunt_id", "")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	var t := 0.0
	while t < settle:
		await process_frame
		t += 1.0 / 60.0
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		printerr("FAIL no tex ", filename)
		combat.queue_free()
		return
	var img: Image = tex.get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty ", filename)
		combat.queue_free()
		return
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + filename))
	img.save_png(ART.path_join(filename))
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height(), " enemies=", combat.get_enemies().size())
	combat.queue_free()
	await process_frame
	await process_frame


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	DisplayServer.window_set_size(sz)
	await process_frame
	await process_frame
