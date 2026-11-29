extends SceneTree

## Geometry check: party-info strip and the menu under it stay inside the window.
## Not a visual PASS. 편성, 파티 저장, and 닫기 must be fully visible and unclipped.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_party_menu_layout.gd

const SIZES := [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(844, 390),
]

var _failed := 0
var _passed := 0
var _out_dir := ""
var _edit_n := 0
var _footer_n := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	_out_dir = OS.get_environment("OUT_DIR")
	if _out_dir != "":
		DirAccess.make_dir_recursive_absolute(_out_dir)
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for sz in SIZES:
		win.size = sz
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("load hall %s" % sz)
			continue
		for _i in 16:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % sz)
			continue
		if hall.has_method("_fit_party_strip"):
			hall.call("_fit_party_strip")
		for _k in 4:
			await process_frame
		print("--- hall %s win=%s viewport=%s ---" % [sz, win.size, root.get_visible_rect().size])
		_check_hall(hall, str(sz.x) + "x" + str(sz.y))
		await _maybe_save("hall_full_%dx%d" % [sz.x, sz.y])
	print("=== PARTY MENU LAYOUT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _check_hall(hall: Node, tag: String) -> void:
	var vis := root.get_visible_rect()
	var root_panel := _find_named(hall, "PartyRoot") as Control
	var vb := _find_named(hall, "PartyVB") as Control
	if root_panel == null or vb == null:
		_fail("%s party strip missing" % tag)
		return
	var over := vb.get_global_rect().end.y - root_panel.get_global_rect().end.y
	print("  PartyVB over PartyRoot %.1f" % over)
	if over > 1.0:
		_fail("%s party info clipped by panel (%.1fpx)" % [tag, over])
	else:
		_pass("%s party info inside panel" % tag)
	_edit_n = 0
	_footer_n = 0
	_walk_buttons(hall, vis, tag)
	if _edit_n < 3:
		_fail("%s expected 3 편성 buttons, saw %d" % [tag, _edit_n])
	else:
		_pass("%s 편성 x%d fully inside" % [tag, _edit_n])
	if _footer_n < 2:
		_fail("%s expected 파티 저장 and 닫기, saw %d" % [tag, _footer_n])
	else:
		_pass("%s footer menu fully inside window" % tag)


func _walk_buttons(n: Node, vis: Rect2, tag: String) -> void:
	if n is Button and (n as Control).is_visible_in_tree():
		var b := n as Button
		var label := b.text
		if label == "편성" or label == "파티 저장" or label == "닫기":
			var r := b.get_global_rect()
			var past_vis := r.end.y - vis.end.y
			var past_top := vis.position.y - r.position.y
			print("  BTN '%s' %s vis_over=%.1f" % [label, r, past_vis])
			if past_vis > 1.0 or past_top > 1.0 or r.end.x > vis.end.x + 1.0 or r.position.x < vis.position.x - 1.0:
				_fail("%s '%s' outside window" % [tag, label])
			elif r.size.y < 24.0 or r.size.x < 36.0:
				_fail("%s '%s' too small %s" % [tag, label, r.size])
			else:
				if label == "편성":
					var clip := _clip_ancestor(b)
					var over_clip := 0.0
					if clip:
						over_clip = r.end.y - clip.get_global_rect().end.y
						print("    clip_over=%.1f by %s" % [over_clip, clip.name])
					if over_clip > 1.0:
						_fail("%s 편성 clipped by %s (%.1fpx)" % [tag, clip.name if clip else "?", over_clip])
					else:
						_edit_n += 1
				else:
					_footer_n += 1
	for ch in n.get_children():
		_walk_buttons(ch, vis, tag)


func _clip_ancestor(c: Control) -> Control:
	var p := c.get_parent()
	while p is Control:
		if (p as Control).clip_contents:
			return p as Control
		p = p.get_parent()
	return null


func _find_named(n: Node, wanted: String) -> Node:
	if str(n.name) == wanted:
		return n
	for c in n.get_children():
		var f := _find_named(c, wanted)
		if f:
			return f
	return null


func _maybe_save(name: String) -> void:
	if _out_dir == "":
		return
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		_fail("capture %s" % name)
		return
	var path := _out_dir.path_join("%s.png" % name)
	if img.save_png(path) != OK:
		_fail("save %s" % path)
	else:
		print("WROTE ", path)
