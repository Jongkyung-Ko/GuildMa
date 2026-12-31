extends SceneTree

## Gate collapse checks: one breached gate patches only that passage.
## godot4 --headless --path . -s res://scripts/core/validate_siege_gate_breach.gd

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	failed += 1
	print("FAIL: ", msg)


func _run() -> void:
	print("=== validate_siege_gate_breach ===")
	for path in [
		"res://assets/backgrounds/siege/siege_battlefield_map_breached.png",
		"res://assets/backgrounds/siege/siege_battlefield_map_elf_breached.png",
		"res://assets/backgrounds/siege/siege_battlefield_map_orc_breached.png",
		"res://assets/audio/sfx/07_gate_breach.wav",
		"res://data/siege/gate_breach_patches.json",
	]:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			_pass("present %s" % path)
		else:
			_fail("missing %s" % path)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		_fail("siege battle/field missing")
		_finish()
		return

	var before: Image = scene.get("_map_plate_img")
	if before == null:
		_fail("plate image missing")
		_finish()
		return
	before = before.duplicate()
	## Field points on the small plate.
	var plate_scale: float = scene.PLATE_SCALE
	var west := Vector2i(Vector2(890, 1392) * plate_scale)
	var east := Vector2i(Vector2(3400, 1392) * plate_scale)
	var court := Vector2i(Vector2(2144, 1200) * plate_scale)
	var tiles: int = scene.get("_map_tex").find_children("MapTile_*", "TextureRect", true, false).size()
	if tiles == 8:
		_pass("all sharp map tiles are loaded")
	else:
		_fail("sharp map tiles loaded: %d of 8" % tiles)
	var west_before := before.get_pixelv(west)
	var east_before := before.get_pixelv(east)
	var court_before := before.get_pixelv(court)

	battle.gate_hp["서문"] = 0.0
	field.call("_refresh_door", "서문")
	await process_frame

	var after: Image = scene.get("_map_plate_img")
	if after == null:
		_fail("plate image missing after breach")
		_finish()
		return
	after = after.duplicate()
	var prepared: Dictionary = scene.get("_prepared_breaches")
	var west_overlay = prepared.get("서문", {}).get("overlay")
	if west_overlay is TextureRect and west_overlay.visible and west_overlay.is_inside_tree():
		_pass("west gate collapse overlay is visible")
	else:
		_fail("west gate collapse overlay is missing or hidden")
	for gate in prepared:
		var entry: Dictionary = prepared[gate]
		var overlay: TextureRect = entry["overlay"]
		if overlay.visible:
			var region: Rect2i = entry["region"]
			var art: Image = overlay.texture.get_image()
			art.clear_mipmaps()
			art.convert(Image.FORMAT_RGBA8)
			art.resize(region.size.x, region.size.y, Image.INTERPOLATE_LANCZOS)
			after.blend_rect(art, Rect2i(Vector2i.ZERO, region.size), region.position)
	var west_after := after.get_pixelv(west)
	var east_after := after.get_pixelv(east)
	var court_after := after.get_pixelv(court)
	if _near(west_before, west_after):
		_fail("west gate plate pixel did not change after breach")
	else:
		_pass("west gate plate pixel changed after breach")
	if _near(east_before, east_after):
		_pass("east gate stayed intact while west breached")
	else:
		_fail("east gate plate pixel changed when only west breached")
	if _near(court_before, court_after):
		_pass("courtyard plate pixel stayed intact")
	else:
		_fail("courtyard plate pixel changed after west breach")

	var door = field.get("_doors").get("서문")
	if door != null and door.visible:
		_fail("west door icon still visible after breach")
	else:
		_pass("west door icon hidden after breach")

	var fx = scene.get("_actors").get_node_or_null("GateBreachFx_서문")
	if fx == null:
		_fail("west breach smoke missing")
	else:
		_pass("west breach smoke spawned")

	## A second refresh must not announce the same collapse again.
	var announced: Dictionary = field.get("_breach_announced")
	if bool(announced.get("서문", false)) and not bool(announced.get("동문", false)):
		_pass("breach announced once for west only")
	else:
		_fail("breach announce flags %s" % str(announced))

	_finish()


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _finish() -> void:
	print("RESULT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
