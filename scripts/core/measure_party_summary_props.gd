extends SceneTree

## Measure top composition vertical proportions @1280.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/measure_party_summary_props.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	win.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	for _i in 10:
		await process_frame
	var hall = _find_hall(root)
	if hall == null:
		printerr("FAIL: hall missing")
		quit(1)
		return
	hall.call("_open_formation", "hunt")
	for _j in 12:
		await process_frame

	var panel = hall.get("_formation")
	if panel == null:
		printerr("FAIL: formation missing")
		quit(1)
		return

	var summary: Control = panel.find_child("PartySummaryPanel", true, false)
	var tiles: Control = panel.find_child("SummaryTiles", true, false)
	var slots: Control = panel.find_child("PartySlots", true, false)
	var left: Control = panel.find_child("CompSummaryLeft", true, false)
	var mid: Control = panel.find_child("FormationMid", true, false)
	var grid_host: Control = panel.find_child("GridHost", true, false)
	var member_col: Control = panel.find_child("MemberColumn", true, false)

	var panel_r := summary.get_global_rect() if summary else Rect2()
	var tiles_r := tiles.get_global_rect() if tiles else Rect2()
	var left_r := left.get_global_rect() if left else Rect2()
	var slots_r := slots.get_global_rect() if slots else Rect2()
	var card_h := 0.0
	var card_cy := 0.0
	if slots and slots.get_child_count() > 0:
		var c0: Control = slots.get_child(0)
		card_h = c0.size.y
		card_cy = c0.get_global_rect().position.y + card_h * 0.5
	var tiles_cy := tiles_r.position.y + tiles_r.size.y * 0.5 if tiles else 0.0
	var delta_y := absf(tiles_cy - card_cy)
	var list_y := 0.0
	if grid_host:
		list_y = grid_host.get_global_rect().position.y
	elif member_col:
		list_y = member_col.get_global_rect().position.y
	elif mid:
		list_y = mid.get_global_rect().position.y
	var gap := list_y - (panel_r.position.y + panel_r.size.y) if summary else -1.0
	var sum_w_ratio := left_r.size.x / panel_r.size.x if summary and panel_r.size.x > 0 else 0.0

	print("=== MEASURE @1280 ===")
	print("panel_H=", panel_r.size.y)
	print("summary_tiles_H=", tiles_r.size.y)
	print("card_H=", card_h)
	print("tiles_center_Y=", tiles_cy)
	print("cards_center_Y=", card_cy)
	print("center_delta_Y=", delta_y)
	print("list_start_Y=", list_y)
	print("gap_panel_to_list=", gap)
	print("summary_width_ratio=", sum_w_ratio)
	print("panel_rect=", panel_r)
	print("=== END MEASURE ===")
	quit(0)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
