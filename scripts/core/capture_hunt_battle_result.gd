extends SceneTree

## Hunt battle result card captures. Needs a real display.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_hunt_battle_result.gd
## Not a visual PASS.

const OUT_DIR := "docs/reviews/hunt-battle-result/captures"
const ART := "/opt/cursor/artifacts/hunt-battle-result"
const SIZES := [
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== HUNT BATTLE RESULT CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)

	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	for m in gs.members:
		if str(m.get("id", "")) == "m_lord":
			m["exp"] = 99
	for h in gs.hunt_catalog.get("hunts", []):
		if typeof(h) == TYPE_DICTIONARY and str(h.get("id", "")) == "beginner_forest":
			var table: Dictionary = h.get("reward_table", {})
			table["material_chance"] = 1.0
			h["reward_table"] = table

	for spec in SIZES:
		await _resize(spec["size"])
		sr.go_hunt("beginner_forest", true)
		var combat: Node = null
		for _i in 40:
			await process_frame
			combat = current_scene
			if combat != null and combat.has_method("get_enemies"):
				break
		var guard := 0
		while combat != null and str(combat.get_phase_name()) == "fighting" and guard < 40:
			guard += 1
			var living := 0
			for e in combat.get_enemies():
				if e != null and is_instance_valid(e) and not bool(e.is_dead):
					living += 1
					e.take_damage(999999.0, null, {"heavy": true})
			await process_frame
			if living == 0:
				for _f in 6:
					await process_frame
		while combat != null and combat.is_last_blow_playing(): ## The card opens after the last fall.
			await process_frame
		await _settle(6)
		await _shot("result_%s.png" % spec["tag"])
		var ui := combat.get_node_or_null("UILayer") if combat != null else null
		var card := ui.get_node_or_null("HuntBattleResult") if ui != null else null
		var cont := _find_button(card, "계속") if card != null else null
		if cont:
			cont.pressed.emit()
		await _settle(4)
		await _shot("after_continue_%s.png" % spec["tag"])

	print("=== HUNT BATTLE RESULT CAPTURE DONE ===")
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
	await create_timer(0.2).timeout


func _shot(name: String) -> void:
	await process_frame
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


func _find_button(n: Node, text: String) -> Button:
	if n == null:
		return null
	if n is Button and str((n as Button).text) == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null
