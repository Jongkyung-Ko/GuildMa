extends SceneTree

## Landscape captures for delegated party formation, hall cards, and town status.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_duties.gd

const ART := "/opt/cursor/artifacts/party-duties"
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
		if win:
			win.size = sz
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame

		var herr := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if herr != OK:
			printerr("hall scene ", tag)
			continue
		for _i in 12:
			await process_frame
		await create_timer(0.2).timeout
		await _shot("hall_parties_%s" % tag)

		var hall := _find_hall(root)
		if hall:
			var ids: Array = gs.call("list_guild_party_ids")
			var dispatch := str(ids[1]) if ids.size() > 1 else str(gs.get("expedition_party_id"))
			hall.call("_open_formation", dispatch)
			for _j in 12:
				await process_frame
			var panel = hall.get("_formation")
			if panel:
				gs.call("accept_quest", "q_exterminate")
				gs.call("set_party_duty", dispatch, "mission", "q_exterminate", "elderwood")
				gs.call("start_party_duty", dispatch)
				if panel.has_method("_sync_duty_controls"):
					panel.call("_sync_duty_controls")
			for _k in 8:
				await process_frame
			await create_timer(0.2).timeout
			await _shot("formation_duty_%s" % tag)

		var terr := change_scene_to_file("res://scenes/town/town.tscn")
		if terr != OK:
			printerr("town scene ", tag)
			continue
		for _t in 12:
			await process_frame
		await create_timer(0.25).timeout
		await _shot("town_party_status_%s" % tag)

	print("CAPTURE party duties done")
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
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
