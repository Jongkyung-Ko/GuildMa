extends SceneTree

## Ephemeral: verify settings panel is viewport-centered at several sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s /tmp/capture_settings_center.gd

const SIZES := [
	{"tag": "1280x720", "size": Vector2i(1280, 720)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]

var _failed := 0
var _out := "/opt/cursor/artifacts"
var _repo_out := "res://docs/reviews/settings-center/captures"


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_repo_out))
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		root.set_meta("settings_from_title", true)
		var err := change_scene_to_file("res://scenes/title/settings.tscn")
		if err != OK:
			_fail("load settings %s" % tag)
			continue
		for _i in 12:
			await process_frame
		var screen := _find_settings(root)
		if screen == null:
			_fail("settings screen missing %s" % tag)
			continue
		if screen.has_method("_fit_panel_center"):
			screen.call("_fit_panel_center")
		for _j in 4:
			await process_frame
		var panel: Control = screen.find_child("SettingsPanel", true, false) as Control
		if panel == null:
			_fail("SettingsPanel missing %s" % tag)
			continue
		var vp := root.get_visible_rect().size
		var pr := panel.get_global_rect()
		var panel_c := pr.position + pr.size * 0.5
		var view_c := vp * 0.5
		var dx := absf(panel_c.x - view_c.x)
		var dy := absf(panel_c.y - view_c.y)
		print("CENTER %s vp=%s panel=%s center_delta=(%.1f, %.1f)" % [tag, vp, pr, dx, dy])
		if dx > 8.0 or dy > 8.0:
			_fail("%s panel not centered delta=(%.1f, %.1f)" % [tag, dx, dy])
		else:
			_pass("%s centered (Δ≤8px)" % tag)
		if pr.position.x < -1.0 or pr.position.y < -1.0 \
				or pr.end.x > vp.x + 1.0 or pr.end.y > vp.y + 1.0:
			_fail("%s panel clipped/outside viewport" % tag)
		else:
			_pass("%s fully inside viewport" % tag)
		await _capture("settings_center_%s" % tag)
	## Also open via town → settings path meta.
	win.size = Vector2i(1280, 720)
	await process_frame
	root.set_meta("settings_from_title", false)
	change_scene_to_file("res://scenes/title/settings.tscn")
	for _k in 10:
		await process_frame
	var s2 := _find_settings(root)
	if s2 and s2.has_method("_fit_panel_center"):
		s2.call("_fit_panel_center")
	await process_frame
	await _capture("settings_center_from_town_1280x720")
	_pass("town-entry settings captured")
	print("=== SETTINGS CENTER RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(1 if _failed > 0 else 0)


func _find_settings(n: Node) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with("settings_screen.gd"):
		return n
	for c in n.get_children():
		var f := _find_settings(c)
		if f:
			return f
	return null


func _capture(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var art := "%s/%s.png" % [_out, name]
	var repo := ProjectSettings.globalize_path(_repo_out) + "/%s.png" % name
	img.save_png(art)
	img.save_png(repo)
	print("WROTE ", art)
