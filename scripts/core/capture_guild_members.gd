extends SceneTree

## Capture guild member management UI at multiple landscape sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_guild_members.gd

const SIZES := [
	{"tag": "1280x720", "size": Vector2i(1280, 720)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]

var _out_dir: String = "res://docs/reviews/guild-members/evidence"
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
		await process_frame
		await process_frame

		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("guild hall scene %s" % tag)
			continue
		for _i in 10:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		hall.call("_open_members_panel")
		for _j in 12:
			await process_frame

		# Full roster view — 5-col default selection.
		await _capture("members_full_%s" % tag)

		# Top / header emphasis — same frame (layout evidence); alias for report naming.
		await _capture("members_top_%s" % tag)

		var panel = hall.get("_members_panel")
		var members: Array = gs.get("members")
		if panel and members.size() > 1:
			# Select a non-lord member for detail evidence.
			var pick := str(members[1].get("id", "m_tank"))
			panel.call("set_focus_id", pick)
			for _k in 6:
				await process_frame
			await _capture("members_detail_%s" % tag)

			# Skill preview section emphasis (real skill data + scroll into view).
			if panel.has_method("focus_skill_preview"):
				await panel.focus_skill_preview()
				for _ks in 6:
					await process_frame
				await _capture("members_skill_preview_%s" % tag)

			# Filter combat
			panel.set("_filter", "combat")
			panel.call("_style_filters")
			panel.call("_refresh_grid_only")
			for _k2 in 4:
				await process_frame
			await _capture("members_filter_combat_%s" % tag)

			# Support filter
			panel.set("_filter", "support")
			panel.call("_style_filters")
			panel.call("_refresh_grid_only")
			for _k3 in 4:
				await process_frame
			await _capture("members_filter_support_%s" % tag)

			panel.set("_filter", "all")
			panel.call("_style_filters")
			panel.call("_refresh_grid_only")
			# Detail overlay via 상세 정보
			if hall.has_method("_on_members_detail_requested"):
				hall.call("_on_members_detail_requested", pick)
				for _k4 in 6:
					await process_frame
				await _capture("members_detail_overlay_%s" % tag)
				if hall.has_method("_close_overlay"):
					hall.call("_close_overlay")
					for _k5 in 3:
						await process_frame

	print("=== capture_guild_members done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_members_panel") and n.has_method("_fit_members_panel"):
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
	print("WROTE ", path)
	if _store_dir != "":
		var sp := _store_dir.path_join("%s.png" % name)
		img.save_png(sp)
		print("WROTE ", sp)


func _resolve(p: String) -> String:
	if p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	return p
