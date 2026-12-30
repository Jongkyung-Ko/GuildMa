extends SceneTree

## Tests independent siege nameplate and HP bar settings, and retreat.
## DISPLAY=:1 godot4 --path . --display-driver x11 --audio-driver Dummy -s res://scripts/core/validate_siege_settings.gd

var failures := 0
var out_dir := "/opt/cursor/artifacts/siege-settings/latest"
var tag := ""

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	if ok:
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)

func settle(n: int = 4) -> void:
	for i in n:
		await process_frame

func click(c: Control) -> void:
	if c == null:
		check(false, "control missing")
		return
	var p := c.get_global_transform_with_canvas() * (c.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame
	await settle()

func button(scene: Node, n: String) -> Control:
	return scene.find_child(n, true, false) as Control

func save(n: String) -> void:
	if OS.get_environment("SIEGE_SETTINGS_CAPTURE") != "1":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [out_dir, n, tag]
	img.save_png(path)
	print("WROTE ", path)

func counts(field) -> Vector2i:
	var c := Vector2i.ZERO
	for f in field.fighters.values():
		if f == null or not is_instance_valid(f):
			continue
		if f._name_label != null and f._name_label.visible:
			c.x += 1
		if f._hp_bar != null and f._hp_bar.visible:
			c.y += 1
	return c

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var size := Vector2i(1366, 768)
	if OS.get_environment("CAPTURE_SMALL") == "1":
		size = Vector2i(844, 390)
	tag = "%dx%d" % [size.x, size.y]
	var win := root.get_window()
	win.size = size
	win.content_scale_size = size
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var had_config := FileAccess.file_exists("user://siege_display.cfg")
	var previous_config := FileAccess.get_file_as_bytes("user://siege_display.cfg") if had_config else PackedByteArray()
	if had_config:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://siege_display.cfg"))
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await settle()
	await create_timer(0.3).timeout
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	battle.auto_deploy()
	field.sync()
	scene.call("_begin_combat")
	scene.set("_zoom", 0.65)
	scene.call("_camera_center_on", Vector2(2154, 2050))
	await create_timer(0.4).timeout

	await click(button(scene, "SettingsHotspot"))
	check(scene.get("_siege_menu") != null, "top settings button opens siege menu")
	check(not field.fighting and battle.clock_paused, "menu pauses battle")
	await save("menu")

	await click(button(scene, "NameplatesHide"))
	check(not field.show_nameplates and field.show_hp_bars, "hide names only")
	await click(button(scene, "CloseMenu"))
	check(scene.get("_siege_menu") == null and field.fighting, "close resumes battle")
	await settle()
	var c := counts(field)
	check(c.x == 0 and c.y > 0, "only health bars visible %s" % c)
	await save("hp_only")

	await click(button(scene, "SettingsHotspot"))
	await click(button(scene, "NameplatesShow"))
	await click(button(scene, "HpBarsHide"))
	await click(button(scene, "CloseMenu"))
	await settle()
	c = counts(field)
	check(c.x > 0 and c.y == 0, "only names visible %s" % c)
	await save("names_only")

	await click(button(scene, "SettingsHotspot"))
	await click(button(scene, "NameplatesHide"))
	await save("menu_hidden")
	await click(button(scene, "CloseMenu"))
	await settle()
	field.layout_nameplates()
	field.sync()
	for f in field.fighters.values():
		if f != null and is_instance_valid(f) and not f.is_dead:
			f._name_label.visible = true
			f._hp_bar.visible = true
			break
	c = counts(field)
	check(c == Vector2i.ZERO, "both hidden %s" % c)
	var t := Time.get_ticks_usec()
	for i in 100:
		field.layout_nameplates()
		field._guard_nameplates()
	print("HIDDEN overhead ms=", float(Time.get_ticks_usec() - t) / 100000.0)
	await save("both_hidden")

	var second: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(second)
	await settle()
	var sf = second.get("_field")
	check(not sf.show_nameplates and not sf.show_hp_bars, "display settings persist in a new siege")
	second.queue_free()
	await settle()

	await click(button(scene, "SettingsHotspot"))
	await click(button(scene, "NameplatesShow"))
	await click(button(scene, "HpBarsShow"))
	await settle()
	c = counts(field)
	check(c.x > 0 and c.y > 0, "both restored %s" % c)

	await click(button(scene, "GeneralSettings"))
	check(scene.get("_settings_overlay") != null, "general settings open")
	scene.call("close_settings_overlay")
	await settle()
	check(scene.get("_siege_menu") != null and scene.get("_siege_menu").visible and not field.fighting, "general settings return to paused siege menu")

	check((scene.get("_siege_menu") as Node).find_child("Retreat", true, false) == null, "siege menu has no retreat button")
	check(button(scene, "Retreat") != null and button(scene, "Retreat").is_visible_in_tree(), "fixed retreat button is visible")
	await click(button(scene, "CloseMenu"))
	await click(button(scene, "Retreat"))
	check(not field.fighting and battle.clock_paused, "retreat confirmation pauses battle")
	check(bool(scene.get("_retreat_confirming")), "retreat asks for confirmation")
	await save("retreat")
	await click(button(scene, "RetreatCancel"))
	check(not bool(scene.get("_retreat_confirming")) and str(battle.outcome) == "" and not field.fighting, "cancel retreat keeps paused battle")

	await click(button(scene, "CloseMenu"))
	await click(button(scene, "Retreat"))
	current_scene = scene
	await click(button(scene, "RetreatConfirm"))
	await settle(8)
	check(str(battle.outcome) == "lose", "confirmed retreat ends siege as loss")
	check(not is_instance_valid(scene) or not scene.is_inside_tree(), "retreat leaves siege screen")
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/world_map/world_map.tscn", "retreat opens world map")

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://siege_display.cfg"))
	if had_config:
		var restore := FileAccess.open("user://siege_display.cfg", FileAccess.WRITE)
		restore.store_buffer(previous_config)
		restore.close()
	print("=== settings test done fails=%d ===" % failures)
	quit(0 if failures == 0 else 1)
