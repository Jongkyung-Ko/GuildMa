extends SceneTree

## All three world maps move, and they share one size.
## godot4 --headless --path . -s res://scripts/core/validate_world_map_life.gd
## Set OUT_DIR with a real display to save 1920×1080 frames and check the motion itself.
## SHOTS sets how many frames per world (default 6), GAP the seconds between them (default 0.5).
## WORLDS picks worlds, e.g. "elf,orc".

## On the 1280×720 painting, away from the markers.
const SPOTS := {
	"human": {
		"snow": Rect2(320, 20, 120, 60), "waterfall": Rect2(262, 192, 14, 26), "river": Rect2(300, 270, 24, 26),
		"lake": Rect2(800, 350, 90, 20), "fog": Rect2(1060, 270, 100, 40), "smoke": Rect2(1180, 370, 60, 40),
		"lava": Rect2(766, 605, 30, 30),
	},
	"elf": {
		"snow": Rect2(380, 20, 120, 60), "waterfall": Rect2(258, 184, 16, 30), "river": Rect2(374, 404, 24, 16),
		"lake": Rect2(800, 370, 110, 18), "northern lake": Rect2(780, 112, 60, 22), "fog": Rect2(1095, 280, 34, 34),
		"glowing tree": Rect2(120, 220, 110, 60), "petals": Rect2(1010, 350, 70, 40), "amber lights": Rect2(120, 480, 60, 50),
	},
	"orc": {
		"ash": Rect2(500, 20, 60, 60), "camp smoke": Rect2(260, 30, 40, 40), "volcano smoke": Rect2(1130, 380, 50, 30),
		"lava": Rect2(780, 480, 30, 30), "clouds": Rect2(60, 30, 100, 40), "embers": Rect2(750, 500, 80, 80),
	},
}
const STILL := {"human": Rect2(560, 300, 30, 30), "elf": Rect2(420, 560, 40, 20), "orc": Rect2(420, 290, 20, 20)}
const HOME := {"human": "elderwood", "elf": "silvaren", "orc": "bloodbanner"}

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").new_game()
	root.get_window().size = Vector2i(1920, 1080)
	root.set_meta("world_map_view_id", "human")
	var map: Node = load("res://scenes/world_map/world_map.tscn").instantiate()
	root.add_child(map)
	await create_timer(0.4).timeout
	var bg: TextureRect = map.get("_bg")
	var human := bg.texture.get_size()
	var picked := OS.get_environment("WORLDS")
	for world: String in (picked.split(",") if picked != "" else PackedStringArray(SPOTS.keys())):
		map.call("_switch_world", world)
		map.call("_select_marker", HOME[world])
		await create_timer(0.2).timeout
		_check("%s map uses the living shader" % world, bg.material is ShaderMaterial)
		for map_name: String in map.LIFE[world]["maps"]:
			_check("%s map has its %s map" % [world, map_name], bg.material.get_shader_parameter(map_name) is Texture2D)
		_check("%s map has the size of the human map" % world, bg.texture.get_size() == human)
		await _frames(map, world)
	map.free()
	print("=== validate_world_map_life: %d fail ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _frames(map: Node, world: String) -> void:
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
		last.save_png(out.path_join("%s_%03d.png" % [world, i]))
		if first == null:
			first = last
	var plate := Rect2((map.get("_bg") as Control).get_global_rect())
	var zoom := float(first.get_width()) / root.get_visible_rect().size.x
	for spot: String in SPOTS[world]:
		_check("%s %s moves" % [world, spot], _change(first, last, SPOTS[world][spot], plate, zoom) > 0.008)
	_check("%s: untouched ground stays still" % world, _change(first, last, STILL[world], plate, zoom) < 0.002)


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
