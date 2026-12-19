extends SceneTree

## Guild hall member detail EXP, after the leveling curve.
## DISPLAY=:1 godot --path . --display-driver x11 -s res://scripts/core/capture_leveling_ui.gd

const ART := "/opt/cursor/artifacts/leveling-ui"
const SIZES := [
	["844x390", Vector2i(844, 390)],
	["1366x768", Vector2i(1366, 768)],
]


func _init() -> void:
	call_deferred("_run")


func _settle() -> void:
	for _i in range(8):
		await process_frame


func _shot(name: String) -> void:
	await _settle()
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		print("FAIL null image ", name)
		return
	var path := "%s/%s" % [ART, name]
	img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height())


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	await process_frame
	var gs: Node = root.get_node("/root/GameState")
	var ui: Node = root.get_node_or_null("/root/UIStyle")
	var win := root.get_window()
	for entry in SIZES:
		var tag: String = entry[0]
		var sz: Vector2i = entry[1]
		gs.call("new_game")
		for m in gs.members:
			if str(m.get("id", "")) == "m_lord":
				m["level"] = 12
				m["exp"] = 40
		if win:
			win.size = sz
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await _settle()
		var hall: Node = load("res://scenes/facilities/guild_hall.tscn").instantiate()
		root.add_child(hall)
		await _settle()
		if hall.has_method("_set_mode"):
			hall.call("_set_mode", "stats")
		gs.call("select_guild_member", "m_lord")
		if hall.has_method("_refresh_all"):
			hall.call("_refresh_all")
		if hall.has_method("_apply_responsive_layout"):
			hall.call("_apply_responsive_layout")
		await _shot("hall_stats_lord_%s.png" % tag)
		gs.call("select_guild_member", "m_dps")
		if hall.has_method("_set_mode"):
			hall.call("_set_mode", "stats")
		if hall.has_method("_refresh_all"):
			hall.call("_refresh_all")
		await _shot("hall_stats_dps_%s.png" % tag)
		hall.queue_free()
		await _settle()
		var sr: Node = root.get_node("/root/SceneRouter")
		root.set_meta("facility_id", "training")
		sr.call("go_facility", "training")
		await _shot("training_curve_%s.png" % tag)
	print("=== LEVELING HALL DETAIL CAPTURE DONE ===")
	quit(0)
