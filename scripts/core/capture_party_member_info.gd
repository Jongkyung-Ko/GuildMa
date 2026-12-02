extends SceneTree

## Capture party-member info UI at design + PC sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_member_info.gd

const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "1536x864", "size": Vector2i(1536, 864)},
]

var _out_dir: String = "res://docs/reviews/party-member-info/captures"
var _store_dir: String = ""
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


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
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame

		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("guild hall scene")
			continue
		for _i in 10:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		if gs.get("members").size() > 0:
			gs.call("select_guild_member", str(gs.get("members")[0].get("id", "")))
		hall.call("_open_member_info")
		for _j in 16:
			await process_frame
		await create_timer(0.35).timeout
		await _capture("member_info_main_%s" % tag)

		var panel = hall.get("_member_info")
		if panel:
			var members: Array = gs.get("members")
			if members.size() > 2:
				panel.call("_select_member", str(members[2].get("id", "")))
				for _k in 12:
					await process_frame
				await create_timer(0.35).timeout
				await _capture("member_info_member2_%s" % tag)
			var skills: Array = []
			var focus_m: Dictionary = gs.call("get_member_by_id", str(panel.get("_focus_id")))
			if typeof(focus_m) == TYPE_DICTIONARY:
				skills = focus_m.get("skills", [])
			if skills.size() > 0:
				panel.call("_select_skill", str(skills[0]))
				for _m in 14:
					await process_frame
				await create_timer(0.45).timeout
				await _capture("member_info_skill_%s" % tag)

	print("=== capture_party_member_info done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _capture(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var path := _resolve(_out_dir).path_join("%s.png" % name)
	var err := img.save_png(path)
	if err != OK:
		_fail("save %s" % path)
		return
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
	if _store_dir != "":
		img.save_png(_store_dir.path_join("%s.png" % name))


func _resolve(res_path: String) -> String:
	if res_path.begins_with("res://"):
		return ProjectSettings.globalize_path(res_path)
	return res_path
