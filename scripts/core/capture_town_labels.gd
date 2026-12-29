extends SceneTree

## Landscape town captures: facility nameplates + bottom party status.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_town_labels.gd

const ART := "/opt/cursor/artifacts/town-labels"
const SIZES := [
	["1366x768", Vector2i(1366, 768)],
	["844x390", Vector2i(844, 390)],
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	for entry in SIZES:
		var tag: String = entry[0]
		var sz: Vector2i = entry[1]
		await _prepare(gs, win, sz)
		gs.call("new_game")
		await _open_town()
		await _shot("town_main_%s" % tag)

		var town := current_scene
		if town and town.has_method("_toggle_party_status"):
			town.call("_toggle_party_status")
		await _settle()
		await _shot("town_party_folded_%s" % tag)

		await _prepare(gs, win, sz)
		gs.call("new_game")
		_seed_parties(gs, 10)
		var ids: Array = gs.call("list_guild_party_ids")
		if ids.size() > 2:
			var link: Dictionary = gs.call("get_village_boss_link", "elderwood")
			var hunt_id := str(link.get("hunt_id", "beginner_forest"))
			gs.set("duty_force_success", 1)
			gs.call("set_party_duty", str(ids[2]), "hunt", hunt_id, "elderwood")
			gs.call("start_party_duty", str(ids[2]))
			gs.call("advance_game_minutes", 360)
		await _open_town()
		await _shot("town_party_compact_%s" % tag)

		town = current_scene
		if ids.size() > 2 and town:
			var status_btn := town.find_child("PartyStatus_%s" % str(ids[2]), true, false) as Button
			if status_btn == null:
				printerr("missing compact result button ", tag, " ", ids[2])
			else:
				status_btn.emit_signal("pressed")
			await _settle()
			await _shot("town_party_result_%s" % tag)

	print("CAPTURE town labels done")
	quit(0)


func _prepare(gs: Node, win: Window, sz: Vector2i) -> void:
	if win:
		win.size = sz
		DisplayServer.window_set_size(sz)
	var ui: Node = root.get_node_or_null("/root/UIStyle")
	if ui and ui.has_method("_apply_display_adapt"):
		ui.call("_apply_display_adapt")
	await process_frame
	await process_frame


func _open_town() -> void:
	root.set_meta("village_town_id", "elderwood")
	var err := change_scene_to_file("res://scenes/town/town.tscn")
	if err != OK:
		printerr("town scene failed")
		return
	for _i in 16:
		await process_frame
	Input.warp_mouse(Vector2(4, 4))
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw


func _settle() -> void:
	for _i in 8:
		await process_frame
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw


func _seed_parties(gs: Node, party_count: int) -> void:
	var members: Array = gs.get("members")
	var template: Dictionary = members[0] if members.size() > 0 and typeof(members[0]) == TYPE_DICTIONARY else {}
	var n := 0
	while members.size() < party_count * 5 and not template.is_empty():
		var copy: Dictionary = template.duplicate(true)
		n += 1
		copy["id"] = "qa_member_%d" % n
		copy["name"] = "대원%d" % n
		copy["in_party"] = false
		members.append(copy)
	gs.set("members", members)
	var cursor := 0
	var ids: Array = gs.call("list_guild_party_ids")
	while ids.size() < party_count:
		var made := str(gs.call("create_guild_party", false))
		if made == "":
			# Fill the open party so the next slot can open.
			pass
		ids = gs.call("list_guild_party_ids")
		var open_id := str(gs.call("party_id_with_open_slot"))
		if open_id == "":
			break
		var chunk: Array = []
		for _k in 5:
			if cursor >= members.size():
				break
			chunk.append(str(members[cursor].get("id", "")))
			cursor += 1
		if chunk.is_empty():
			break
		gs.call("set_guild_party", open_id, chunk)
		ids = gs.call("list_guild_party_ids")
	# Fill any party that is still short so every created party appears in status.
	ids = gs.call("list_guild_party_ids")
	for pid in ids:
		var current: Array = gs.call("get_guild_party", str(pid))
		if current.size() >= 5:
			continue
		var chunk2: Array = current.duplicate()
		while chunk2.size() < 5 and cursor < members.size():
			chunk2.append(str(members[cursor].get("id", "")))
			cursor += 1
		if not chunk2.is_empty():
			gs.call("set_guild_party", str(pid), chunk2)
	var status_rows: Array = gs.call("party_status_rows")
	print("SEEDED parties=", gs.call("list_guild_party_ids").size(), " members=", members.size(), " status=", status_rows.size())


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("null image ", name)
		return
	var path := "%s/%s.png" % [ART, name]
	img.save_png(path)
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())
