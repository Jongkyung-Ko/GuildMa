extends SceneTree

## Menu bars + shared column ratios on hall, formation, and member info.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_guild_menu_frames.gd

const SIZES := [
	{"tag": "1794x876", "size": Vector2i(1794, 876)},
	{"tag": "1536x864", "size": Vector2i(1536, 864)},
]

var _out_dir := "res://docs/reviews/party-member-info/captures"
var _store_dir := ""
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var env_out := OS.get_environment("OUT_DIR")
	if env_out != "":
		_out_dir = env_out
	_store_dir = OS.get_environment("STORE_DIR")
	DirAccess.make_dir_recursive_absolute(_resolve(_out_dir))
	if _store_dir != "":
		DirAccess.make_dir_recursive_absolute(_store_dir)
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		if change_scene_to_file("res://scenes/facilities/guild_hall.tscn") != OK:
			_failed += 1
			continue
		for _i in 12:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_failed += 1
			continue
		hall.call("_set_mode", "members")
		for _j in 8:
			await process_frame
		await create_timer(0.25).timeout
		await _shot("menu_hall_%s" % tag)
		hall.call("_open_formation", "hunt")
		for _k in 10:
			await process_frame
		await create_timer(0.3).timeout
		await _shot("menu_formation_%s" % tag)
		hall.call("_open_member_info")
		for _m in 12:
			await process_frame
		await create_timer(0.35).timeout
		await _shot("menu_members_%s" % tag)
	print("=== capture_guild_menu_frames fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_failed += 1
		return
	var path := _resolve(_out_dir).path_join("%s.png" % name)
	if img.save_png(path) != OK:
		_failed += 1
		return
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
	if _store_dir != "":
		img.save_png(_store_dir.path_join("%s.png" % name))


func _resolve(res_path: String) -> String:
	if res_path.begins_with("res://"):
		return ProjectSettings.globalize_path(res_path)
	return res_path
