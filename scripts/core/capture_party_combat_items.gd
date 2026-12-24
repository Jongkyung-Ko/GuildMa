extends SceneTree

## Hunt / dungeon / mission party-item captures. Needs a real display.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_combat_items.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/party-combat-items/captures"
const ART := "/opt/cursor/artifacts/party-combat-items"
const SIZES := [
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]
const ITEMS := [
	"party_invuln", "party_atk_x2", "party_def_x2",
	"bomb_low", "bomb_mid", "bomb_high",
	"bot_mage", "bot_healer", "bot_archer",
	"summon_dragon", "summon_golem", "summon_goblin",
	"summon_demon_king", "summon_behemoth",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== PARTY COMBAT ITEM CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	for spec in SIZES:
		await _resize(spec["size"])
		if not await _capture_mode(gs, sr, "hunt", spec["tag"]):
			quit(1)
			return
		if spec["tag"] == "1366x768":
			if not await _capture_mode(gs, sr, "dungeon", spec["tag"]):
				quit(1)
				return
			if not await _capture_mode(gs, sr, "mission", spec["tag"]):
				quit(1)
				return
	print("=== PARTY COMBAT ITEM CAPTURE DONE ===")
	quit(0)


func _capture_mode(gs: Node, sr: Node, mode: String, tag: String) -> bool:
	gs.new_game()
	for item_id in ITEMS:
		gs.add_item(item_id, 2)
	match mode:
		"hunt":
			sr.go_hunt("beginner_forest", true)
		"dungeon":
			sr.go_dungeon("shadow_crypt")
		"mission":
			if not bool(gs.accept_quest("q_exterminate")):
				printerr("FAIL mission accept")
				return false
			var gate: Dictionary = sr.go_mission("q_exterminate")
			if not bool(gate.get("ok", false)):
				printerr("FAIL mission ", gate)
				return false
	var combat: Node = null
	for _i in 50:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("use_combat_item"):
			break
	if combat == null or not combat.has_method("use_combat_item"):
		printerr("FAIL no combat ", mode)
		return false
	var bar := _find(combat, "CombatItemSlots")
	if bar != null:
		bar.assign_slot(0, "party_invuln")
		bar.assign_slot(1, "bomb_high")
		bar.assign_slot(2, "bot_mage")
		bar.assign_slot(3, "summon_dragon")
		bar.open_slot(0)
	await _settle(4)
	await _shot("%s_picker_%s.png" % [mode, tag])
	if bar != null and bar.has_method("assign_slot"):
		bar.assign_slot(0, "party_invuln")
	combat.use_combat_item("party_invuln")
	combat.use_combat_item("bomb_low")
	combat.use_combat_item("bot_mage")
	combat.use_combat_item("bot_healer")
	combat.use_combat_item("bot_archer")
	combat.use_combat_item("summon_dragon")
	combat.use_combat_item("summon_goblin")
	await _settle(8)
	await _shot("%s_summons_%s.png" % [mode, tag])
	return true


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	await process_frame
	await process_frame


func _settle(frames: int) -> void:
	for _i in frames:
		await process_frame
	await create_timer(0.2).timeout


func _shot(name: String) -> void:
	await process_frame
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		printerr("FAIL no tex ", name)
		return
	var img: Image = tex.get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty image ", name)
		return
	var repo_path := ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name)
	img.save_png(repo_path)
	img.save_png(ART.path_join(name))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _find(n: Node, wanted: String) -> Node:
	if n == null:
		return null
	if str(n.name) == wanted:
		return n
	for c in n.get_children():
		var hit := _find(c, wanted)
		if hit != null:
			return hit
	return null
