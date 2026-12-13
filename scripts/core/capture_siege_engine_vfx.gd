extends SceneTree

## Dense capture of siege engine attack pose + projectile flight (one weapon at a time).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_engine_vfx.gd

const OUT := "/opt/cursor/artifacts/siege-engine-vfx"
const CASES := [
	{"id": "siege_trebuchet", "tag": "trebuchet", "kind": "fly"},
	{"id": "siege_ballista", "tag": "ballista", "kind": "fly"},
	{"id": "siege_mortar", "tag": "mortar", "kind": "fly"},
	{"id": "siege_hwacha", "tag": "hwacha", "kind": "fly"},
	{"id": "siege_scatter_gun", "tag": "scatter", "kind": "fly"},
	{"id": "siege_battering_ram", "tag": "ram", "kind": "impact"},
	{"id": "siege_gate_hammer", "tag": "hammer", "kind": "impact"},
	{"id": "siege_thunder_bomb", "tag": "bomb", "kind": "impact"},
]

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.gold = 99999
	for c in CASES:
		gs.add_item(str(c["id"]), 5)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.55).timeout

	var battle = scene.get("_battle")
	if battle != null:
		var roster: Array = battle.roster
		var placed := 0
		for src in roster:
			if placed >= 3:
				break
			if str(battle.deploy("중문", str(src.get("id", "")))) == "":
				placed += 1
		if scene.has_method("_sync_tokens"):
			scene.call("_sync_tokens")
		battle.lord_gate = "중문"
		if scene.has_method("_camera_center_on") and battle.get("ANCHOR") != null:
			scene.call("_camera_center_on", battle.ANCHOR["중문"])
		scene.set("_zoom", 1.35)
		if scene.has_method("_apply_camera"):
			scene.call("_apply_camera")

	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.3).timeout

	var field = scene.get("_field")
	if field == null:
		printerr("FAIL: field missing")
		quit(1)
		return
	field.fighting = true

	var report := FileAccess.open("%s/vfx_check.log" % OUT, FileAccess.WRITE)
	for c in CASES:
		await _clear_engines(field)
		var iid := str(c["id"])
		var tag := str(c["tag"])
		var kind := str(c["kind"])
		var dep: Dictionary = field.use_bag_item(iid)
		print("deploy ", iid, " -> ", dep)
		if not bool(dep.get("ok", false)):
			_fail("%s deploy failed: %s" % [iid, dep], report)
			continue
		await process_frame
		var eng = _latest_engine(field)
		if eng == null:
			_fail("%s engine missing after deploy" % iid, report)
			continue
		## Idle / move pose
		_snap("%s_01_idle" % tag)
		## Force a fresh fire so pose + projectile are deterministic.
		eng._fire()
		await process_frame
		await process_frame
		var pose_ok := _is_attack_pose(eng)
		var proj_n := _count_projectiles(field, eng)
		_snap("%s_02_attack" % tag)
		if not pose_ok:
			_fail("%s attack pose not applied (tex_attack=%s)" % [iid, eng._tex_attack != null], report)
		else:
			_pass("%s attack pose OK" % iid, report)
		## Mid-flight frames. Frame engines release the shot after the wind-up.
		if kind == "fly":
			var waited := 0.0
			while waited < 0.55 and _count_projectiles(field, eng) <= 0:
				await create_timer(0.05).timeout
				waited += 0.05
			await create_timer(0.12).timeout
			proj_n = maxi(proj_n, _count_projectiles(field, eng))
			_snap("%s_03_projectile_a" % tag)
			await create_timer(0.22).timeout
			proj_n = maxi(proj_n, _count_projectiles(field, eng))
			_snap("%s_04_projectile_b" % tag)
			if proj_n <= 0 and eng._tex_projectile != null:
				## One more attempt with longer window
				eng._fire()
				await create_timer(0.25).timeout
				proj_n = _count_projectiles(field, eng)
				_snap("%s_05_projectile_retry" % tag)
			if eng._tex_projectile == null:
				_fail("%s missing projectile texture" % iid, report)
			elif proj_n <= 0:
				_fail("%s no projectile sprites observed" % iid, report)
			else:
				_pass("%s projectile flight OK (sprites=%d)" % [iid, proj_n], report)
		else:
			await create_timer(0.12).timeout
			proj_n = maxi(proj_n, _count_projectiles(field, eng))
			_snap("%s_03_impact" % tag)
			if eng._tex_projectile == null:
				_fail("%s missing impact texture" % iid, report)
			elif proj_n <= 0:
				_fail("%s no impact sprites observed" % iid, report)
			else:
				_pass("%s impact VFX OK (sprites=%d)" % [iid, proj_n], report)
		## Return to move after pose window
		await create_timer(0.65).timeout
		if eng != null and is_instance_valid(eng) and eng._tex_move != null and eng._sprite != null:
			if eng._sprite.texture == eng._tex_move:
				_pass("%s returned to move pose" % iid, report)
			else:
				## Still finishing attack pose is acceptable if timer remains
				if float(eng._attack_pose_left) > 0.0:
					_pass("%s still in attack window (%.2fs)" % [iid, eng._attack_pose_left], report)
				else:
					_fail("%s did not return to move pose" % iid, report)
		_snap("%s_06_after" % tag)

	if report:
		report.store_string("\nRESULT: %s (%d pass, %d fail)\n" % [
			"PASS" if _failed == 0 else "FAIL", _passed, _failed
		])
		report.close()
	print("=== RESULT: %s (%d pass / %d fail) ===" % ["PASS" if _failed == 0 else "FAIL", _passed, _failed])
	quit(0 if _failed == 0 else 1)


func _pass(msg: String, report: FileAccess) -> void:
	_passed += 1
	print("PASS: ", msg)
	if report:
		report.store_string("PASS: %s\n" % msg)


func _fail(msg: String, report: FileAccess) -> void:
	_failed += 1
	printerr("FAIL: ", msg)
	if report:
		report.store_string("FAIL: %s\n" % msg)


func _clear_engines(field) -> void:
	var live: Array = field.active_engines()
	for eng in live:
		if eng != null and is_instance_valid(eng):
			field._on_engine_finished(eng)
			eng.queue_free()
	## Clear leftover projectile sprites
	if field.actors != null:
		for c in field.actors.get_children():
			if c is Sprite2D and c.get_script() == null:
				c.queue_free()
	await process_frame
	await process_frame


func _latest_engine(field):
	var engines: Array = field.active_engines()
	if engines.is_empty():
		return null
	return engines[engines.size() - 1]


func _is_attack_pose(eng) -> bool:
	if eng == null or not is_instance_valid(eng):
		return false
	if eng._tex_attack == null or eng._sprite == null:
		return false
	if float(eng._attack_pose_left) > 0.0:
		return true
	return eng._sprite.texture == eng._tex_attack


func _count_projectiles(field, eng) -> int:
	var n := 0
	if field == null or field.actors == null:
		return 0
	var body = eng._sprite if eng != null and is_instance_valid(eng) else null
	for c in field.actors.get_children():
		if c is Sprite2D and c != body and c.get_script() == null:
			n += 1
	return n


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("saved ", path)
