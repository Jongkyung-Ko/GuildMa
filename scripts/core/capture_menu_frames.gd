extends SceneTree

## Every facility menu plus the settings window, to compare frame outlines.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_menu_frames.gd
## Optional OUT_DIR.

const SIZES := [Vector2i(1366, 768), Vector2i(844, 390)]
const FACILITIES := ["guild", "inn", "shop", "blacksmith", "training", "warehouse", "infirmary", "quest", "gate", "accounting", "workshop", "mine"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("OUT_DIR")
	if out == "":
		out = "/opt/cursor/artifacts/menu-frames"
	DirAccess.make_dir_recursive_absolute(out)
	var gs: Node = root.get_node("/root/GameState")
	for sz in SIZES:
		root.size = sz
		DisplayServer.window_set_size(sz)
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		gs.call("new_game")
		root.set_meta("village_town_id", "elderwood")
		for fid in FACILITIES:
			root.set_meta("facility_id", fid)
			await _shot("res://scenes/facilities/facility.tscn", "%s/%s_%dx%d.png" % [out, fid, sz.x, sz.y])
		await _shot("res://scenes/town/town.tscn", "%s/town_%dx%d.png" % [out, sz.x, sz.y])
		await _shot("res://scenes/title/settings.tscn", "%s/settings_%dx%d.png" % [out, sz.x, sz.y])
	print("CAPTURE menu frames done")
	quit(0)


func _shot(scene: String, path: String) -> void:
	change_scene_to_file(scene)
	for _i in 16:
		await process_frame
	root.get_texture().get_image().save_png(path)
