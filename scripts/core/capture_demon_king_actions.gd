extends SceneTree

## Demon king walk, strike, and skill poses on the throne fight.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_demon_king_actions.gd
## Sizes: 844x390 and 1366x768. Does not claim visual PASS.

const OUT_DIR := "docs/reviews/south-volcano/captures"
const ART := "/opt/cursor/artifacts/south-volcano"
const DID := "den_south_volcano"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]
const POSES := [
	{"tag": "walk", "anim": "walk", "frame": 2},
	{"tag": "strike", "anim": "attack", "frame": 2},
	{"tag": "skill", "anim": "skill", "frame": 2},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== DEMON KING ACTION CAPTURE === DisplayServer=", ds)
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
		for pose in POSES:
			await _pose_shot(spec["tag"], pose)

	print("=== DEMON KING ACTION CAPTURE DONE ===")
	quit(0)


func _pose_shot(size_tag: String, pose: Dictionary) -> void:
	root.set_meta("dungeon_id", DID)
	root.set_meta("dungeon_floor", 7)
	root.set_meta("combat_hunt_id", "dungeon_%s_f7" % DID)
	root.set_meta("hunt_id", "")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	var t := 0.0
	while t < 0.55:
		await process_frame
		t += 1.0 / 60.0
	var king := _find_king(combat)
	if king == null:
		printerr("FAIL no demon king for ", pose["tag"], " ", size_tag)
		combat.queue_free()
		return
	_hold_pose(king, str(pose["anim"]), int(pose["frame"]))
	await process_frame
	await process_frame
	var filename := "demon_king_%s_%s.png" % [pose["tag"], size_tag]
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
	var anim_name := ""
	var fr := -1
	if king._sprite:
		anim_name = str(king._sprite.animation)
		fr = int(king._sprite.frame)
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height(), " anim=", anim_name, " frame=", fr)
	combat.queue_free()
	await process_frame
	await process_frame


func _find_king(combat: Node) -> Node:
	if combat == null or not combat.has_method("get_enemies"):
		return null
	for e in combat.get_enemies():
		if e == null or not is_instance_valid(e):
			continue
		if str(e.get("boss_id")) == "demon_king":
			return e
	return null


func _hold_pose(king: Node, anim: String, frame: int) -> void:
	king.set_physics_process(false)
	king.set_process(false)
	var spr: AnimatedSprite2D = king._sprite
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation(anim):
		printerr("FAIL missing anim ", anim)
		return
	spr.modulate = Color(1, 1, 1, 1)
	spr.play(anim)
	spr.pause()
	spr.frame = clampi(frame, 0, spr.sprite_frames.get_frame_count(anim) - 1)


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	DisplayServer.window_set_size(sz)
	await process_frame
	await process_frame
