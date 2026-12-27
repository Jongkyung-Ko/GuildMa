extends SceneTree

## Right-panel 교체하기 on a 빈사 attacker, then after replacement.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_attacker_replace.gd

const OUT := "/opt/cursor/artifacts/siege-attacker-replace"
const REVIEW := "res://docs/reviews/siege-attacker-replace/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REVIEW))
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("new_game"):
		gs.new_game()

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout

	var battle = scene.get("_battle")
	if battle == null:
		printerr("no battle")
		quit(1)
		return
	battle.auto_deploy()
	_ensure_reserves(battle)
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	var field = scene.get("_field")
	if field != null:
		field.fighting = false
	await create_timer(0.2).timeout

	var fallen_id := _first_attacker(battle)
	if fallen_id == "":
		printerr("no attacker to drop")
		quit(1)
		return
	var fallen: Dictionary = battle._find_roster(fallen_id)
	var gate := str(battle.gate_of(fallen_id))
	battle.mark_incapacitated(fallen_id, {
		"name": str(fallen.get("name", fallen_id)),
		"job": str(fallen.get("job", "dps")),
		"level": int(fallen.get("level", 1)),
		"gate": gate,
		"max_hp": 100,
	})
	battle._remove_attacker(fallen_id)
	if scene.has_method("_on_replace_member") == false:
		pass
	scene.set("_member_sig", "")
	if scene.has_method("_push_members_if_needed"):
		scene.call("_push_members_if_needed")
	if scene.has_method("_sync_tokens"):
		scene.call("_sync_tokens")
	await process_frame
	await create_timer(0.25).timeout
	_snap("replace_01_button")

	var err := str(battle.replace_incapacitated(fallen_id))
	print("replace -> ", err, " | ", battle.log_line)
	scene.set("_member_sig", "")
	if scene.has_method("_push_members_if_needed"):
		scene.call("_push_members_if_needed")
	if scene.has_method("_sync_tokens"):
		scene.call("_sync_tokens")
	if scene.has_method("_refresh_bottom_live"):
		scene.call("_refresh_bottom_live")
	await process_frame
	await create_timer(0.25).timeout
	_snap("replace_02_after")
	quit(0)


func _ensure_reserves(battle) -> void:
	var used: Dictionary = {}
	for m in battle.roster:
		used[str(m.get("id", ""))] = true
	var extra := [
		{"id": "r_tank", "name": "교체탱", "job": "tank", "level": 9},
		{"id": "r_dps", "name": "교체딜", "job": "dps", "level": 12},
		{"id": "r_heal", "name": "교체힐", "job": "healer", "level": 8},
		{"id": "r_mage", "name": "교체법", "job": "mage", "level": 8},
	]
	for row in extra:
		if used.has(str(row.id)):
			continue
		battle.roster.append(row)


func _first_attacker(battle) -> String:
	for gate in battle.GATES:
		for u in battle.attackers[gate]:
			var sid := str(u.get("source_id", ""))
			if sid != "":
				return sid
	return ""


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("null capture ", name)
		return
	var art := "%s/%s.png" % [OUT, name]
	img.save_png(art)
	var review := ProjectSettings.globalize_path("%s/%s.png" % [REVIEW, name])
	img.save_png(review)
	print("saved ", art)
