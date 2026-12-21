extends SceneTree

## Landscape captures: hall strip with many parties, formation duty repeat.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_roster_duty.gd

const ART := "/opt/cursor/artifacts/party-roster-duty"
const SIZES := [
	["844x390", Vector2i(844, 390)],
	["1366x768", Vector2i(1366, 768)],
]

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	for entry in SIZES:
		var tag: String = entry[0]
		var sz: Vector2i = entry[1]
		gs.call("new_game")
		_grow_roster(gs, 30)
		gs.call("auto_form_all_parties", false)
		gs.set("gold", 999999)
		gs.call("accept_quest", "q_exterminate")
		if win:
			win.size = sz
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("scene %s" % tag)
			continue
		for _i in 12:
			await process_frame
		await create_timer(0.3).timeout
		await _capture("hall_top4_%s" % tag)

		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		var dispatch := ""
		for pid in gs.call("list_guild_party_ids"):
			if str(pid) != str(gs.get("expedition_party_id")):
				dispatch = str(pid)
				break
		hall.call("_open_formation", dispatch if dispatch != "" else "p2")
		for _j in 14:
			await process_frame
		await create_timer(0.25).timeout
		var panel = hall.get("_formation")
		if panel:
			var scroll = panel.get("_member_scroll")
			if scroll is ScrollContainer:
				var bar := (scroll as ScrollContainer).get_v_scroll_bar()
				print("scroll %s max=%.1f page=%.1f members=%d parties=%d" % [
					tag, bar.max_value, bar.page, gs.get("members").size(), gs.call("list_guild_party_ids").size()
				])
		await _capture("formation_duty_%s" % tag)

		if panel and panel.has_method("_on_even_distribute"):
			panel.call("_on_even_distribute")
			for _k in 8:
				await process_frame
			await create_timer(0.2).timeout
			await _capture("formation_even_%s" % tag)

		hall.call("_on_formation_closed")
		for _m in 10:
			await process_frame
		await create_timer(0.25).timeout
		await _capture("hall_after_even_%s" % tag)

	print("=== capture_party_roster_duty fails=%d ===" % _failed)
	quit(1 if _failed > 0 else 0)


func _grow_roster(gs: Node, target: int) -> void:
	gs.set("gold", 999999)
	gs.set("reputation", 999999)
	var n := 0
	while int(gs.get("members").size()) < target:
		n += 1
		gs.call("recruit_adventurer", {
			"id": "adv_cap_%d" % n,
			"name": "신입%d" % n,
			"job": ["tank", "dps", "healer", "mage"][n % 4],
			"level": 1,
			"str": 5, "vit": 5, "agi": 5, "int": 5, "wis": 5,
			"skills": [],
			"contract": 0,
			"req_reputation": 0,
			"grade": "C",
		})


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_on_formation_closed"):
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
	var path := ART.path_join("%s.png" % name)
	var err := img.save_png(path)
	if err != OK:
		_fail("save %s" % path)
		return
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
