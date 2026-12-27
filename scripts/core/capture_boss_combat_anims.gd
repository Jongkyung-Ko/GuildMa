extends SceneTree

## Full-screen combat poses for every boss attack / hit / death pack.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_boss_combat_anims.gd
## Sizes: 844x390 and 1366x768. Does not claim visual PASS.

const OUT_DIR := "docs/reviews/boss-action-anims/captures"
const ART := "/opt/cursor/artifacts/boss-action-anims"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]
const BOSSES := [
	"fenrir", "malkav", "malachi", "gorgon", "lilith", "bone_golem",
	"behemoth", "vorak", "volcano_warden", "morgana", "demon_king",
]
const POSES := [
	{"tag": "attack", "anim": "attack", "frame": 2},
	{"tag": "hit", "anim": "hit", "frame": 2},
	{"tag": "death", "anim": "death", "frame": 3},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== BOSS COMBAT ANIM CAPTURE === DisplayServer=", ds)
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
			m["level"] = 40
		await _resize(spec["size"])
		for bid in BOSSES:
			for pose in POSES:
				await _pose_shot(str(spec["tag"]), str(bid), pose)

	print("=== BOSS COMBAT ANIM CAPTURE DONE ===")
	quit(0)


func _clear_combat_metas() -> void:
	for key in [
		"hunt_id", "combat_hunt_id", "dungeon_id", "special_encounter_id",
		"mission_quest_id", "siege_castle_id", "siege_boss_id",
	]:
		root.set_meta(key, "")
	root.set_meta("dungeon_floor", 0)


func _pose_shot(size_tag: String, bid: String, pose: Dictionary) -> void:
	_clear_combat_metas()
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_boss_id", bid)
	root.set_meta("castle_id", "eldria")
	root.set_meta("combat_hunt_id", "siege_eldria_%s" % bid)
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	var t := 0.0
	while t < 0.45:
		await process_frame
		t += 1.0 / 60.0
	var boss = combat.get_active_boss() if combat.has_method("get_active_boss") else null
	if boss == null:
		printerr("FAIL no boss ", bid, " ", pose["tag"], " ", size_tag)
		combat.queue_free()
		await process_frame
		return
	_hold_pose(boss, str(pose["anim"]), int(pose["frame"]))
	await process_frame
	await process_frame
	var filename := "%s_%s_%s.png" % [bid, pose["tag"], size_tag]
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		printerr("FAIL no tex ", filename)
		combat.queue_free()
		await process_frame
		return
	var img: Image = tex.get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty ", filename)
		combat.queue_free()
		await process_frame
		return
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + filename))
	img.save_png(ART.path_join(filename))
	var anim_name := ""
	var fr := -1
	if boss._sprite:
		anim_name = str(boss._sprite.animation)
		fr = int(boss._sprite.frame)
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height(), " anim=", anim_name, " frame=", fr)
	combat.queue_free()
	await process_frame
	await process_frame


func _hold_pose(boss: Node, anim: String, frame: int) -> void:
	boss.set_physics_process(false)
	boss.set_process(false)
	var spr: AnimatedSprite2D = boss._sprite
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
