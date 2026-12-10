extends SceneTree

## Capture blacksmith enhance + socket tabs at 844×390 and 1366×768.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_blacksmith_sockets.gd

const SIZES := [
	{"tag": "landscape_844x390", "size": Vector2i(844, 390)},
	{"tag": "pc_1366x768", "size": Vector2i(1366, 768)},
]

var _out_dir: String = "res://docs/reviews/shop-blacksmith/socket_captures"
var _store_dir: String = ""
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	var env_out := OS.get_environment("OUT_DIR")
	if env_out != "":
		_out_dir = env_out
	_store_dir = OS.get_environment("STORE_DIR")
	DirAccess.make_dir_recursive_absolute(_resolve_user_path(_out_dir))
	if _store_dir != "":
		DirAccess.make_dir_recursive_absolute(_store_dir)

	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.gold = maxi(gs.gold, 8000)
	gs.buy_item("sword_steel", 1)
	gs.buy_item("armor_chain", 1)
	gs.add_item("enhance_stone", 6)
	gs.add_item("crystal_ice", 3)
	gs.add_item("crystal_shadow", 2)
	gs.add_item("crystal_mana", 2)
	gs.add_item("crystal_fire", 2)
	# Prefill one socketed sword for the socket-tab screenshot.
	var socked: Dictionary = gs.socket_gem_into_item("sword_steel", 0, [], "crystal_shadow", 0)
	if not bool(socked.get("ok", false)):
		_fail("seed socket failed: %s" % socked.get("message", ""))

	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		var sz: Vector2i = spec["size"]
		win.size = sz
		await process_frame
		await process_frame

		await _capture_blacksmith_mode("enhance", "%s_blacksmith_enhance" % tag)
		await _capture_blacksmith_mode("socket", "%s_blacksmith_socket" % tag)

	print("=== capture_blacksmith_sockets done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _capture_blacksmith_mode(mode: String, name: String) -> void:
	root.set_meta("facility_id", "blacksmith")
	var err := change_scene_to_file("res://scenes/facilities/facility.tscn")
	if err != OK:
		_fail("scene blacksmith")
		return
	await process_frame
	await process_frame
	await process_frame
	var gs: Node = root.get_node("/root/GameState")
	var panel := _find_blacksmith_root(root)
	if panel != null and "mode" in panel:
		panel.mode = mode
		# Prefer socketed uncommon sword when showing socket tab.
		for e in gs.inventory:
			var iid := str(e.get("id", ""))
			if iid != "sword_steel":
				continue
			panel.selected_id = iid
			panel.selected_enhance = int(e.get("enhance", 0))
			panel.selected_sockets = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
			if mode == "socket":
				panel.selected_gem_id = "crystal_ice"
				panel.selected_socket_slot = 0
			break
		if panel.has_method("_refresh"):
			panel.call("_refresh")
	await process_frame
	await process_frame
	await _capture(name)


func _find_blacksmith_root(n: Node) -> Node:
	if n.get_class() == "Control" and n.get_script() != null:
		var path := str(n.get_script().resource_path) if n.get_script() else ""
		# Inner class instance — detect by fields.
		if "selected_gem_id" in n and "mode" in n and n.has_method("_populate_socket_detail"):
			return n
	for c in n.get_children():
		var found := _find_blacksmith_root(c)
		if found != null:
			return found
	# Also check by duck-typing without script path.
	if "mode" in n and "selected_sockets" in n and n.has_method("_refresh"):
		return n
	return null


func _capture(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var path := _resolve_user_path(_out_dir).path_join("%s.png" % name)
	var err := img.save_png(path)
	if err != OK:
		_fail("save %s err=%s" % [path, err])
		return
	print("WROTE ", path)
	if _store_dir != "":
		var store_path := _store_dir.path_join("%s.png" % name)
		img.save_png(store_path)
		print("WROTE ", store_path)
	# Also copy into artifacts for chat display.
	var art := "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(art)
	img.save_png(art.path_join("%s.png" % name))


func _resolve_user_path(p: String) -> String:
	if p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	return p
