extends SceneTree

## Landscape captures for formation filters and the party duty page.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_assign_duty.gd

const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]

var _out_dir: String = "/opt/cursor/artifacts/party-duty-cp-tactics"
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _resolve(path: String) -> String:
	if path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


func _capture(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_fail("empty capture %s" % name)
		return
	var path := _resolve(_out_dir).path_join("%s.png" % name)
	img.save_png(path)
	print("wrote ", path)


func _add_recruits(gs: Node, count: int) -> void:
	gs.set("gold", 999999)
	gs.set("reputation", 999999)
	for n in count:
		gs.call("recruit_adventurer", {
			"id": "adv_cap_%d" % n,
			"name": "대기%d" % n,
			"job": ["tank", "dps", "healer", "mage"][n % 4],
			"level": 3,
			"str": 6, "vit": 6, "agi": 6, "int": 6, "wis": 6,
			"skills": [],
			"contract": 0,
			"req_reputation": 0,
			"grade": "C",
		})


func _run() -> void:
	var env_out := OS.get_environment("OUT_DIR")
	if env_out != "":
		_out_dir = env_out
	DirAccess.make_dir_recursive_absolute(_resolve(_out_dir))
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		gs.call("new_game")
		_add_recruits(gs, 7)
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
		for _i in 12:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue

		var fill_id := str(gs.get("expedition_party_id"))
		for pid in gs.call("list_guild_party_ids"):
			var ids: Array = gs.call("get_guild_party", str(pid))
			if ids.size() > 0 and ids.size() < 5:
				fill_id = str(pid)
				break
		if fill_id == str(gs.get("expedition_party_id")):
			fill_id = str(gs.call("ensure_open_party_slot"))
		hall.call("_open_formation", str(gs.get("expedition_party_id")))
		for _j in 14:
			await process_frame
		await create_timer(0.2).timeout
		await _capture("formation_main_%s" % tag)

		var panel = hall.get("_formation")
		if panel:
			panel.set("_filter_outside_party", true)
			panel.call("_populate_members")
			for _k in 8:
				await process_frame
			await _capture("formation_outside_%s" % tag)
			panel.set("_filter_outside_party", false)
			hall.call("_open_formation", fill_id)
			for _f in 10:
				await process_frame
			panel = hall.get("_formation")
			panel.call("_on_fill_party")
			for _m in 8:
				await process_frame
			await _capture("formation_auto_all_%s" % tag)

		## Start one delegated duty so the duty page shows a running row.
		for pid in gs.call("list_guild_party_ids"):
			if str(pid) == str(gs.get("expedition_party_id")):
				continue
			var ids: Array = gs.call("get_guild_party", str(pid))
			if ids.size() < 4:
				continue
			var running := false
			for entry in gs.get("guild_party_list"):
				if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == str(pid):
					running = str(entry.get("duty_status", "")) == "running"
					break
			if not running:
				gs.call("set_party_duty", str(pid), "hunt", "")
				gs.call("start_party_duty", str(pid))
			break
		hall.call("_set_mode", "duty")
		for _d in 14:
			await process_frame
		await create_timer(0.2).timeout
		await _capture("duty_page_%s" % tag)

		root.set_meta("hunt_id", "beginner_forest")
		root.set_meta("dungeon_id", "")
		root.set_meta("dungeon_floor", 0)
		root.set_meta("mission_quest_id", "")
		root.set_meta("hunt_spawn_at_start", true)
		root.set_meta("hunt_force_new", true)
		var combat_err := change_scene_to_file("res://scenes/combat/combat.tscn")
		if combat_err != OK:
			_fail("combat scene %s" % tag)
		else:
			await process_frame
			var combat := current_scene
			if combat == null or not combat.has_method("get_allies"):
				combat = _find_combat(root)
			if combat:
				combat.process_mode = Node.PROCESS_MODE_DISABLED
			await process_frame
			await _capture("combat_formation_%s" % tag)

	print("=== capture_party_assign_duty done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_combat(n: Node) -> Node:
	if n.has_method("get_allies") and n.has_method("get_stance_for"):
		return n
	for c in n.get_children():
		var f := _find_combat(c)
		if f:
			return f
	return null


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_duty_panel"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
