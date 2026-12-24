extends SceneTree

## Hunt capture of the summoned dragon walk and attack frames.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_dragon_motion.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/party-combat-items/captures"
const ART := "/opt/cursor/artifacts/dragon-motion"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== DRAGON MOTION CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)
	var win := root.get_window()
	if win:
		win.size = Vector2i(1366, 768)
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.add_item("summon_dragon", 1)
	sr.go_hunt("beginner_forest", true)
	var combat: Node = null
	for _i in 50:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("use_combat_item"):
			break
	if combat == null:
		printerr("FAIL no combat")
		quit(1)
		return
	var used: Dictionary = combat.use_combat_item("summon_dragon")
	if not bool(used.get("ok", false)):
		printerr("FAIL summon ", used)
		quit(1)
		return
	var seen_walk := false
	var seen_attack := false
	var walk_shot := false
	var attack_shot := false
	for i in 180:
		await process_frame
		var dragon := _dragon(combat)
		if dragon == null:
			continue
		var sprite: AnimatedSprite2D = dragon.get("_sprite")
		if sprite == null:
			continue
		var anim := str(sprite.animation)
		var frame := int(sprite.frame)
		if anim == "walk":
			seen_walk = true
			if not walk_shot and frame >= 1:
				await _shot("dragon_walk_%s_f%d.png" % [anim, frame])
				walk_shot = true
		elif anim == "attack":
			seen_attack = true
			if not attack_shot and frame >= 1:
				await _shot("dragon_attack_%s_f%d.png" % [anim, frame])
				attack_shot = true
		if walk_shot and attack_shot:
			break
		if i == 90 and not walk_shot:
			await _shot("dragon_mid.png")
	print("seen_walk=", seen_walk, " seen_attack=", seen_attack, " walk_shot=", walk_shot, " attack_shot=", attack_shot)
	if not walk_shot or not attack_shot:
		printerr("FAIL dragon motion shots")
		quit(1)
		return
	print("=== DRAGON MOTION CAPTURE DONE ===")
	quit(0)


func _dragon(combat: Node) -> Node:
	for a in combat.get_allies():
		if a != null and is_instance_valid(a) and str(a.get("summon_item_id")) == "summon_dragon":
			return a
	return null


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
