extends SceneTree

## Combat item-slot captures. Needs a real display.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_combat_item_slots.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/combat-item-slots/captures"
const ART := "/opt/cursor/artifacts/combat-item-slots"
const SIZES := [
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== COMBAT ITEM SLOT CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.add_item("potion_hp_s", 4)
	gs.add_item("potion_hp_m", 2)
	gs.add_item("potion_mp_s", 3)
	gs.add_item("potion_mp_m", 1)
	for spec in SIZES:
		await _resize(spec["size"])
		sr.go_combat()
		var combat: Node = null
		for _i in 40:
			await process_frame
			combat = current_scene
			if combat != null and combat.has_method("toggle_pause"):
				break
		if combat != null and str(combat.get_phase_name()) == "fighting":
			combat.toggle_pause()
		var bar := _find(combat, "CombatItemSlots")
		if bar != null:
			bar.assign_slot(0, "potion_hp_s")
			bar.assign_slot(1, "potion_mp_s")
			bar.assign_slot(4, "potion_hp_m")
			bar.assign_slot(5, "potion_mp_m")
			bar.assign_slot(9, "potion_hp_s")
		await _settle(4)
		await _shot("slots_%s.png" % spec["tag"])
		if bar != null:
			bar.open_slot(2)
		await _settle(3)
		await _shot("picker_%s.png" % spec["tag"])
		if bar != null:
			bar.open_slot(2)
			bar.clear_slot(5)
		await _settle(3)
		await _shot("cleared_%s.png" % spec["tag"])
	print("=== COMBAT ITEM SLOT CAPTURE DONE ===")
	quit(0)


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	await process_frame
	await process_frame


func _settle(frames: int) -> void:
	for _i in frames:
		await process_frame
	await create_timer(0.15).timeout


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
