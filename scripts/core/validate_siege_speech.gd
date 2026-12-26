extends SceneTree

## Checks siege dialogue events, lord-location restriction, and the two-bubble limit.
## SIEGE_SPEECH_CAPTURE=1 saves full-screen landscape captures.

var failures := 0
var out_dir := "/opt/cursor/artifacts/siege-speech"
var scene: Node
var speech
var field
var battle


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	if ok:
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)


func _run() -> void:
	seed(12345)
	var config := "user://siege_display.cfg"
	var had_config := FileAccess.file_exists(config)
	var previous := FileAccess.get_file_as_bytes(config) if had_config else PackedByteArray()
	if had_config:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config))
	for sz in [Vector2i(1366, 768), Vector2i(844, 390)]:
		await run_size(sz)
	if had_config:
		var file := FileAccess.open(config, FileAccess.WRITE)
		file.store_buffer(previous)
		file.close()
	elif FileAccess.file_exists(config):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config))
	print("=== validate_siege_speech done fails=%d ===" % failures)
	quit(0 if failures == 0 else 1)


func advance(delta: float = 1.0) -> void:
	speech.tick(delta)
	await process_frame


func inspect(expected: String, msg: String) -> void:
	var ok: bool = str(speech.situation) == expected and speech.bubbles.size() >= 1 and speech.bubbles.size() <= 2
	var visible_count := 0
	for b in speech.bubbles:
		var f = b["speaker"]
		if not speech.same_location(f):
			ok = false
		if bool(b["visible"]):
			visible_count += 1
			if not Rect2(Vector2.ZERO, speech.size).encloses(b["panel"]):
				ok = false
	check(ok and visible_count > 0, "%s (%s, %d bubbles)" % [msg, str(speech.situation), speech.bubbles.size()])
	for b in speech.bubbles:
		print("  ", b["speaker"].gate_id, ": ", b["text"])


func capture(name: String, sz: Vector2i) -> void:
	if OS.get_environment("SIEGE_SPEECH_CAPTURE") != "1":
		return
	field.update_offscreen_visuals()
	field.layout_nameplates()
	speech.tick(0.0, true)
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := "%s/%s_%dx%d.png" % [out_dir, name, sz.x, sz.y]
	root.get_texture().get_image().save_png(path)
	print("WROTE ", path)


func focus_lord() -> void:
	scene.call("_camera_center_on", field.lord_position())
	field.view_rect = Rect2(scene.get("_cam"), Vector2(936, 746) / float(scene.get("_zoom")))
	field.update_offscreen_visuals()


func run_size(sz: Vector2i) -> void:
	var win := root.get_window()
	win.size = sz
	win.content_scale_size = sz
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	scene = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	battle = scene.get("_battle")
	field = scene.get("_field")
	speech = scene.get("_speech")
	check(speech != null, "siege creates speech overlay")
	battle.auto_deploy()
	field.sync()
	scene.call("_begin_combat")
	field.set_performance_mode("off")
	await process_frame
	scene.set_process(false)
	field.set_physics_process(false)
	for f in field.fighters.values():
		f.set_physics_process(false)
		f.hp = 5000.0
		f.hp_max = 5000.0
	check(str(speech.situation) == "start", "battle start triggers lord dialogue")

	var panels = scene.get("_side_panels")
	var first := "서문" if sz.x == 1366 else "동문"
	var second := "중문"
	scene.call("_move_lord", first)
	await advance()
	inspect("arrive", "lord arrival")
	check(speech.bubbles.size() == 2, "local ally replies to lord")
	await capture("arrival", sz)

	var old_speakers: Array = []
	for b in speech.bubbles:
		old_speakers.append(b["speaker"])
	scene.call("_move_lord", second)
	await advance()
	inspect("arrive", "moving lord replaces previous location dialogue")

	scene.call("_set_lord_policy", "attack")
	await advance()
	inspect("policy_attack", "forward attack policy")
	scene.call("_set_lord_policy", "rear")
	await advance()
	inspect("policy_rear", "rear support policy")
	var unchanged: String = str(speech.bubbles[0]["text"])
	scene.call("_set_lord_policy", "rear")
	check(str(speech.bubbles[0]["text"]) == unchanged, "unchanged policy does not repeat dialogue")

	panels._on_command_selected(second, "방어")
	await advance()
	inspect("cmd_defend", "gate defense command")
	panels._on_command_selected(second, "성문 돌파")
	await advance()
	inspect("cmd_breach", "gate breach command")
	await capture("command", sz)
	panels._on_command_selected(second, "공격")
	await advance()
	inspect("cmd_attack", "gate attack command")
	panels._on_command_selected(first, "방어")
	await advance()
	inspect("cmd_defend", "remote gate order is spoken by local lord")
	check(speech.bubbles.size() == 1 and speech.bubbles[0]["speaker"] == field.fighters["lord"], "remote gate members do not reply")
	panels._set_all_commands("지원")
	await advance()
	inspect("all_support", "all gates support command")
	panels._set_all_commands("공격")
	await advance()
	inspect("all_attack", "all gates attack command")

	panels._on_buff_clicked("rally")
	await advance()
	inspect("buff_rally", "rally buff")
	speech.item_used("siege")
	await advance()
	inspect("item_siege", "siege item")

	speech.clear()
	field.damage_gate(second, 1000000.0)
	await advance()
	inspect("breach", "local gate destruction")
	await capture("breach", sz)

	field.damage_gate(first, 1000000.0)
	await advance(0.2)
	check(not speech._queue.is_empty(), "second destruction waits briefly")
	await advance(1.5)
	inspect("breach_remote", "queued destruction is announced")

	scene.call("_move_lord", "탑")
	await advance()
	inspect("arrive_tower", "lord arrival at central tower")
	await capture("tower", sz)

	scene.call("_move_lord", first)
	await advance()
	inspect("arrive_breached", "lord arrival at destroyed gate")

	var remote = null
	for f in field.fighters.values():
		if str(f.siege_side) == "atk" and str(f.gate_id) == second:
			remote = f
			break
	if remote != null:
		var count: int = speech.bubbles.size()
		speech._show(remote, "다른 성문", 3.0)
		check(speech.bubbles.size() == count, "speaker at another gate is rejected")

	var seen := {}
	speech._bags.erase("arrive")
	speech._last_pick.erase("arrive")
	for i in 6:
		speech.say_lord("arrive", first, 3)
		seen[str(speech.bubbles[0]["text"])] = true
		if speech.bubbles.size() > 2:
			check(false, "bubble limit exceeded")
	check(seen.size() == 6, "arrival dialogue cycles through six distinct lines")

	speech.clear()
	var conversations := 0
	for i in 12:
		speech.clear()
		if speech._member_conversation():
			await advance()
			conversations += 1
			check(speech.bubbles.size() <= 2, "member conversation respects limit")
	check(conversations > 0, "local members start conversations")

	speech.clear()
	speech._ambient_wait = 0.0
	await advance(0.1)
	check(speech.bubbles.size() > 0, "periodic dialogue starts during combat")

	var saved_cam = scene.get("_cam")
	scene.call("_camera_center_on", Vector2(2154, 300))
	speech.tick(0.0)
	var hidden := true
	for b in speech.bubbles:
		if bool(b["visible"]) and not speech._on_screen(field.fighters["lord"]):
			hidden = false
	check(hidden, "dialogue hides when camera leaves the lord")
	scene.set("_cam", saved_cam)
	scene.call("_apply_camera")

	scene.call("_open_siege_menu")
	await process_frame
	await capture("settings", sz)
	var life_before := 0.0
	if not speech.bubbles.is_empty():
		life_before = float(speech.bubbles[0]["life"])
	speech.tick(1.0, true)
	if not speech.bubbles.is_empty():
		check(is_equal_approx(life_before, float(speech.bubbles[0]["life"])), "settings pause dialogue")
	scene.call("_on_speech_choice", false)
	check(speech.bubbles.is_empty() and not speech.enabled, "setting disables and clears dialogue")
	scene.call("_set_lord_policy", "attack")
	check(speech.bubbles.is_empty(), "disabled dialogue ignores commands")
	scene.call("_on_speech_choice", true)
	scene.call("_close_siege_menu")

	speech.say_lord("arrive", first, 3)
	await advance(1.0)
	speech._ambient_wait = 100.0
	await advance(4.0)
	check(speech.bubbles.is_empty(), "dialogue expires")

	speech.say_lord("arrive", first, 3)
	await advance(1.0)
	var measured_count: int = speech.bubbles.size()
	var started := Time.get_ticks_usec()
	for i in 1000:
		for b in speech.bubbles:
			b["life"] = 3.0
			b["speaker"].position.x += 0.1
		speech.tick(1.0 / 60.0)
	print("SPEECH_TICK average_usec=", float(Time.get_ticks_usec() - started) / 1000.0, " bubbles=", measured_count)

	var lord = field.fighters["lord"]
	lord.hp = 0.0
	lord._die()
	check(speech.bubbles.is_empty(), "lord death clears dialogue")

	scene.queue_free()
	await process_frame
	await process_frame
