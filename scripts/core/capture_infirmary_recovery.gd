extends SceneTree

## Full-screen infirmary captures at landscape sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_infirmary_recovery.gd

const OUT := "/opt/cursor/artifacts/infirmary-recovery"
const SIZES := [
	["844x390", Vector2i(844, 390)],
	["1366x768", Vector2i(1366, 768)],
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	gs.call("new_game")
	for spec in SIZES:
		var tag: String = spec[0]
		var sz: Vector2i = spec[1]
		if win:
			win.size = sz
		await process_frame
		await process_frame
		await _show_infirmary()
		await _capture("%s_empty" % tag)
		gs.call("apply_siege_knockouts", ["m_lord", "m_tank"])
		gs.call("set_injured_for_test", "m_healer", true)
		await _show_infirmary()
		await _capture("%s_patients" % tag)
		gs.call("new_game")
	print("infirmary captures written to ", OUT)
	quit(0)


func _show_infirmary() -> void:
	root.set_meta("facility_id", "infirmary")
	var packed := load("res://scenes/facilities/facility.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await process_frame
	## Drop the previous facility scene if one is still around.
	for child in root.get_children():
		if child != scene and child is Control and str(child.scene_file_path).ends_with("facility.tscn"):
			child.queue_free()
	await process_frame


func _capture(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		printerr("null image for ", name)
		return
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
