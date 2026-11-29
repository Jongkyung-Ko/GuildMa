extends SceneTree

## Measure top composition vertical proportions @1280.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/measure_party_summary_props.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	var spec := OS.get_environment("WIN_SIZE")
	if spec == "":
		spec = "1280x720"
	var bits := spec.split("x")
	win.size = Vector2i(int(bits[0]), int(bits[1]))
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

	var face_side := 0.0
	var card_w := 0.0
	var overlap_name_x := false
	var overlap_portrait_x := false
	var overlap_name_portrait := false
	var job_rows := 0
	var roster: Node = panel.find_child("JobRoster", true, false)
	if roster:
		job_rows = roster.get_child_count()
	if slots and slots.get_child_count() > 0:
		var c0: Control = slots.get_child(0)
		card_w = c0.size.x
		var portrait: Control = c0.find_child("SlotPortrait", true, false)
		var name_l: Control = c0.find_child("SlotName", true, false)
		var xbtn: Control = c0.find_child("SlotRemove", true, false)
		if portrait:
			face_side = portrait.size.x
		var pr := portrait.get_global_rect() if portrait else Rect2()
		var nr := name_l.get_global_rect() if name_l else Rect2()
		var xr := xbtn.get_global_rect() if xbtn else Rect2()
		overlap_name_x = _rects_overlap(nr, xr)
		overlap_portrait_x = _rects_overlap(pr, xr)
		overlap_name_portrait = _rects_overlap(nr, pr)
		print("portrait_rect=", pr)
		print("name_rect=", nr)
		print("remove_rect=", xr)
		print("card0_rect=", c0.get_global_rect())
		for ci in slots.get_child_count():
			var card: Control = slots.get_child(ci)
			var sn := card.find_child("SlotName", true, false) as Label
			var sj := card.find_child("SlotJob", true, false) as Control
			var sp := card.find_child("SlotPortrait", true, false) as Control
			var sx := card.find_child("SlotRemove", true, false) as Control
			var job_text := ""
			if sj:
				for ch in sj.get_children():
					if ch is Label:
						job_text = (ch as Label).text
			print("slot", ci, " name=", sn.text if sn else "", " name_w=", sn.size.x if sn else 0, " job=", job_text, " job_w=", sj.size.x if sj else 0, " face=", sp.size.x if sp else 0, " x_overlaps_name=", _rects_overlap(sn.get_global_rect() if sn else Rect2(), sx.get_global_rect() if sx else Rect2()))

	var count_l := panel.find_child("PartyCountValue", true, false) as Label
	var avg_l := panel.find_child("AvgLevelValue", true, false) as Label

	print("=== MEASURE @1280 ===")
	print("panel_H=", panel_r.size.y)
	print("summary_tiles_H=", tiles_r.size.y)
	print("card_H=", card_h)
	print("card_W=", card_w)
	print("portrait_px=", face_side)
	print("tiles_center_Y=", tiles_cy)
	print("cards_center_Y=", card_cy)
	print("center_delta_Y=", delta_y)
	print("list_start_Y=", list_y)
	print("gap_panel_to_list=", gap)
	print("summary_width_ratio=", sum_w_ratio)
	print("win=", win.size)
	print("panel_rect=", panel_r)
	print("left_rect=", left_r)
	print("tiles_rect=", tiles_r)
	var overflow_l := tiles_r.position.x < left_r.position.x - 1.0
	var overflow_r := tiles_r.position.x + tiles_r.size.x > left_r.position.x + left_r.size.x + 1.0
	print("summary_overflow_left=", overflow_l)
	print("summary_overflow_right=", overflow_r)
	print("slots_rect=", slots_r)
	print("job_rows=", job_rows)
	print("party_count=", count_l.text if count_l else "")
	print("avg_level=", avg_l.text if avg_l else "")
	print("overlap_name_x=", overlap_name_x)
	print("overlap_portrait_x=", overlap_portrait_x)
	print("overlap_name_portrait=", overlap_name_portrait)
	print("=== END MEASURE ===")
	var bad := overlap_name_x or overlap_portrait_x or overlap_name_portrait
	quit(1 if bad else 0)


func _rects_overlap(a: Rect2, b: Rect2) -> bool:
	if a.size.x <= 1.0 or a.size.y <= 1.0 or b.size.x <= 1.0 or b.size.y <= 1.0:
		return false
	return a.intersects(b, true)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
