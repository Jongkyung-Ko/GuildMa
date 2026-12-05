extends SceneTree

## Member-info skill row and action stills.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_skill_actions.gd

const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]

var _out_dir: String = "res://docs/reviews/skill-actions/captures"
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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("guild hall %s" % tag)
			continue
		for _i in 12:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		## Tank is the second starter. Show the shield-block action still.
		gs.call("select_guild_member", "m_tank")
		hall.call("_open_member_info")
		for _j in 16:
			await process_frame
		var panel = hall.get("_member_info")
		if panel == null:
			_fail("panel missing %s" % tag)
			continue
		panel.call("_select_skill", "SK_TNK_001")
		for _k in 10:
			await process_frame
		await create_timer(0.3).timeout
		await _capture("tank_guard_%s" % tag)
		panel.call("_select_skill", "SK_TNK_002")
		for _n in 8:
			await process_frame
		await create_timer(0.25).timeout
		await _capture("tank_taunt_%s" % tag)
		panel.call("_select_member", "m_mage")
		for _p in 8:
			await process_frame
		panel.call("_select_skill", "SK_MAG_002")
		for _q in 8:
			await process_frame
		await create_timer(0.25).timeout
		await _capture("mage_fire_%s" % tag)
	print("=== capture_skill_actions fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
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
	var path := "%s/%s.png" % [_out_dir, name]
	var abs := ProjectSettings.globalize_path(path)
	img.save_png(abs)
	print("WROTE ", abs, " ", img.get_width(), "x", img.get_height())
