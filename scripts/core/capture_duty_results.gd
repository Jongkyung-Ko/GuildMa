extends SceneTree

## Landscape captures of a completed delegated duty result.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_duty_results.gd

const ART := "/opt/cursor/artifacts/duty-results"
const SIZES := [
	["844x390", Vector2i(844, 390)],
	["1366x768", Vector2i(1366, 768)],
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
		gs.call("new_game")
		gs.set("duty_force_success", 1)
		if win:
			win.size = sz
			DisplayServer.window_set_size(sz)
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame

		var ids: Array = gs.call("list_guild_party_ids")
		var dispatch := str(ids[1]) if ids.size() > 1 else ""
		var link: Dictionary = gs.call("get_village_boss_link", "elderwood")
		var hunt_id := str(link.get("hunt_id", "beginner_forest"))
		gs.call("set_party_duty", dispatch, "hunt", hunt_id, "elderwood")
		gs.call("start_party_duty", dispatch)
		gs.call("advance_game_minutes", 360)

		var terr := change_scene_to_file("res://scenes/town/town.tscn")
		if terr != OK:
			printerr("town scene ", tag)
			continue
		for _t in 16:
			await process_frame
		await create_timer(0.25).timeout
		await _shot("town_duty_done_%s" % tag)

		var town := current_scene
		var status_btn := town.find_child("PartyStatus_%s" % dispatch, true, false) as Button if town else null
		if status_btn == null:
			printerr("missing party status result button ", tag)
		else:
			status_btn.emit_signal("pressed")
		if town and town.has_method("_hide_facility_hover_labels"):
			town.call("_hide_facility_hover_labels")
		Input.warp_mouse(Vector2(4, 4))
		for _o in 8:
			await process_frame
		await create_timer(0.15).timeout
		await _shot("town_duty_result_%s" % tag)

		if town:
			var overlay := town.get_node_or_null("DutyResultOverlay")
			if overlay and overlay.has_method("_on_close"):
				overlay.call("_on_close")
		for _c in 6:
			await process_frame
		await _shot("town_after_result_%s" % tag)

		gs.call("new_game")
		gs.set("duty_force_success", 1)
		ids = gs.call("list_guild_party_ids")
		dispatch = str(ids[1]) if ids.size() > 1 else ""
		gs.call("set_party_duty", dispatch, "hunt", hunt_id, "elderwood")
		gs.call("start_party_duty", dispatch)
		gs.call("advance_game_minutes", 360)
		if win:
			win.size = sz
			DisplayServer.window_set_size(sz)
		var herr := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if herr != OK:
			printerr("hall scene ", tag)
			continue
		if win:
			win.size = sz
		for _h in 16:
			await process_frame
		await create_timer(0.2).timeout
		await _shot("hall_duty_done_%s" % tag)

		var hall := _find_hall(root)
		if hall == null:
			printerr("hall missing ", tag)
			continue
		hall.call("_open_formation", dispatch)
		for _f in 12:
			await process_frame
		var panel = hall.get("_formation")
		if panel and panel.has_method("_sync_duty_controls"):
			panel.call("_sync_duty_controls")
		var start_b := hall.find_child("DutyStartButton", true, false) as Button
		if start_b == null:
			printerr("missing formation result button ", tag)
		else:
			start_b.emit_signal("pressed")
		for _r in 8:
			await process_frame
		await create_timer(0.15).timeout
		await _shot("hall_duty_result_%s" % tag)

	print("CAPTURE duty results done")
	quit(0)


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("null image ", name)
		return
	var path := "%s/%s.png" % [ART, name]
	img.save_png(path)
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_open_party_duty_result"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
