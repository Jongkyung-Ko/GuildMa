extends SceneTree

## Hunt captures: scaled dragon/golem/demon king, golem walk/attack, party-buff rainbow.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_summon_scale_buff.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/party-combat-items/captures"
const ART := "/opt/cursor/artifacts/summon-scale-buff"
const SIZES := [
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== SUMMON SCALE / GOLEM / BUFF CAPTURE === DisplayServer=", ds)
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
	print("=== SUMMON SCALE / GOLEM / BUFF CAPTURE DONE ===")
	quit(0)


func _capture_size(gs: Node, sr: Node, tag: String) -> bool:
	gs.new_game()
	for item_id in ["summon_dragon", "summon_golem", "summon_demon_king", "party_invuln", "party_atk_x2"]:
		gs.add_item(item_id, 1)
	sr.go_hunt("beginner_forest", true)
	var combat: Node = await _wait_combat()
	if combat == null:
		printerr("FAIL no combat ", tag)
		return false
	var golem_used: Dictionary = combat.use_combat_item("summon_golem")
	if not bool(golem_used.get("ok", false)):
		printerr("FAIL summon golem ", golem_used)
		return false
	var saw_walk := false
	var saw_attack := false
	var last_anim := ""
	for _i in 480:
		await process_frame
		var golem := _summon(combat, "summon_golem")
		if golem == null:
			continue
		var sprite: AnimatedSprite2D = golem.get("_sprite")
		if sprite == null:
			continue
		var anim := str(sprite.animation)
		last_anim = "%s:%d" % [anim, int(sprite.frame)]
		if anim == "walk" and int(sprite.frame) >= 1 and not saw_walk:
			saw_walk = true
			await _shot("golem_walk_%s.png" % tag)
		elif anim == "attack" and int(sprite.frame) >= 1 and not saw_attack:
			saw_attack = true
			await _shot("golem_attack_%s.png" % tag)
		if saw_walk and saw_attack:
			break
	if not saw_walk or not saw_attack:
		printerr("FAIL golem motion walk=", saw_walk, " attack=", saw_attack, " last=", last_anim, " ", tag)
		return false
	for item_id in ["summon_dragon", "summon_demon_king"]:
		var used: Dictionary = combat.use_combat_item(item_id)
		if not bool(used.get("ok", false)):
			printerr("FAIL summon ", item_id, " ", used)
			return false
	for _k in 16:
		await process_frame
	await _shot("summons_scaled_%s.png" % tag)
	var buff: Dictionary = combat.use_combat_item("party_invuln")
	if not bool(buff.get("ok", false)):
		printerr("FAIL invuln ", buff)
		return false
	for _j in 8:
		await process_frame
	var sparkle := false
	for a in combat.get_allies():
		if a != null and is_instance_valid(a) and a.has_method("party_item_buff_sparkle_active") and bool(a.party_item_buff_sparkle_active()):
			sparkle = true
			break
	if not sparkle:
		printerr("FAIL sparkle ", tag)
		return false
	await _shot("party_buff_rainbow_%s.png" % tag)
	print("OK ", tag, " walk=", saw_walk, " attack=", saw_attack)
	return true


func _summon(combat: Node, item_id: String) -> Node:
	for a in combat.get_allies():
		if a != null and is_instance_valid(a) and str(a.get("summon_item_id")) == item_id:
			return a
	return null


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
