extends SceneTree

## The human world map moves, the other worlds stay as painted, and all three share one size.
## godot4 --headless --path . -s res://scripts/core/validate_world_map_life.gd
## Set OUT_DIR with a real display to save 1920×1080 frames and check the motion itself.
## SHOTS sets how many frames (default 6), GAP the seconds between them (default 0.5).

## On the 1280×720 painting, away from the markers.
const SPOTS := {
	"snow": Rect2(320, 20, 120, 60), "waterfall": Rect2(262, 192, 14, 26), "river": Rect2(300, 270, 24, 26),
	"lake": Rect2(800, 350, 90, 20), "fog": Rect2(1060, 270, 100, 40), "smoke": Rect2(1180, 370, 60, 40),
	"lava": Rect2(766, 605, 30, 30),
}

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").new_game()
	root.get_window().size = Vector2i(1920, 1080)
	root.set_meta("world_map_view_id", "human")
	root.set_meta("world_map_select_id", "elderwood")
	var map: Node = load("res://scenes/world_map/world_map.tscn").instantiate()
	root.add_child(map)
	await create_timer(0.4).timeout
	var bg: TextureRect = map.get("_bg")
	_check("human map uses the living shader", bg.material is ShaderMaterial)
	for map_name in ["flow", "light", "air", "puff"]:
		_check("human map has its %s map" % map_name, bg.material.get_shader_parameter(map_name) is Texture2D)
	var human := bg.texture.get_size()
	await _frames(map)
	for world in ["elf", "orc"]:
		map.call("_switch_world", world)
		await process_frame
		_check("%s map stays as painted" % world, bg.material == null)
		_check("%s map has the size of the human map" % world, bg.texture.get_size() == human)
	map.call("_switch_world", "human")
	await process_frame
	_check("human map moves again after a switch", bg.material is ShaderMaterial)
	map.free()
	print("=== validate_world_map_life: %d fail ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _frames(map: Node) -> void:
	var out := OS.get_environment("OUT_DIR")
	if out == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out)
	var env := OS.get_environment("SHOTS")
	var count := int(env) if env != "" else 6
	env = OS.get_environment("GAP")
	var gap := float(env) if env != "" else 0.5
	var first: Image
	var last: Image
	for i in count:
		await create_timer(gap).timeout
		await RenderingServer.frame_post_draw
		last = root.get_texture().get_image()
		last.save_png(out.path_join("life_%03d.png" % i))
		if first == null:
			first = last
	var bg: Control = map.get("_bg")
	var plate := Rect2(bg.get_global_rect())
	var zoom := float(first.get_width()) / root.get_visible_rect().size.x
	for spot: String in SPOTS:
		_check("%s moves" % spot, _change(first, last, SPOTS[spot], plate, zoom) > 0.01)
	_check("the castle wall stays still", _change(first, last, Rect2(560, 300, 30, 30), plate, zoom) < 0.002)


func _change(a: Image, b: Image, box: Rect2, plate: Rect2, zoom: float) -> float:
	var k := plate.size.x / 1280.0
	var from := (plate.position + box.position * k) * zoom
	var area := box.size * k * zoom
	var sum := 0.0
	for y in int(area.y):
		for x in int(area.x):
			sum += absf(a.get_pixel(int(from.x) + x, int(from.y) + y).get_luminance() - b.get_pixel(int(from.x) + x, int(from.y) + y).get_luminance())
	return sum / (int(area.x) * int(area.y))


func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failed += 1
