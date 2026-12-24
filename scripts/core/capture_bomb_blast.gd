extends SceneTree

## Hunt captures: party bomb blasts and enemy flicker.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_bomb_blast.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/party-combat-items/captures"
const ART := "/opt/cursor/artifacts/bomb-blast"
const SIZES := [
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== BOMB BLAST CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	for spec in SIZES:
		await _resize(spec["size"])
		if not await _capture_size(gs, sr, str(spec["tag"])):
			quit(1)
			return
	print("=== BOMB BLAST CAPTURE DONE ===")
	quit(0)


func _capture_size(gs: Node, sr: Node, tag: String) -> bool:
	gs.new_game()
	gs.add_item("bomb_low", 1)
	sr.go_hunt("beginner_forest", true)
	var combat: Node = await _wait_combat()
	if combat == null:
		printerr("FAIL no combat ", tag)
		return false
	for _i in 40:
		await process_frame
	var used: Dictionary = combat.use_combat_item("bomb_low")
	if not bool(used.get("ok", false)):
		printerr("FAIL bomb ", used, " ", tag)
		return false
	var saw_hidden := false
	var saw_visible := false
	for _j in 48:
		await process_frame
		var bursts := combat.has_method("bomb_fx_burst_count") and int(combat.bomb_fx_burst_count()) >= 2
		if not bursts:
			continue
		var hidden := false
		var visible := false
		for e in combat.get_enemies():
			if e == null or not is_instance_valid(e) or bool(e.is_dead):
				continue
			var sprite: AnimatedSprite2D = e.get("_sprite")
			if sprite == null:
				continue
			if sprite.visible:
				visible = true
			else:
				hidden = true
		if hidden and not saw_hidden:
			saw_hidden = true
			await _shot("bomb_blast_hidden_%s.png" % tag)
		elif visible and saw_hidden and not saw_visible:
			saw_visible = true
			await _shot("bomb_blast_%s.png" % tag)
		if saw_hidden and saw_visible:
			break
	if not saw_hidden or not saw_visible:
		printerr("FAIL bomb fx hidden=", saw_hidden, " visible=", saw_visible, " ", tag)
		return false
	return true


func _wait_combat() -> Node:
	var combat: Node = null
	for _i in 50:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("use_combat_item"):
			return combat
	return null


func _resize(size: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = size
	for _i in 4:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	var tex: ViewportTexture = root.get_viewport().get_texture()
	var img: Image = tex.get_image() if tex else null
	if img == null or img.get_width() < 8:
		printerr("FAIL empty ", name)
		return
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name))
	img.save_png(ART.path_join(name))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())
