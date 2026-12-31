extends SceneTree

## Town nameplate hover: functional checks + captures with a real pointer event.
## OUT_DIR=/tmp/town-hover DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_town_hover.gd

const SIZES := [Vector2i(1920, 1080), Vector2i(1366, 768), Vector2i(844, 390)]
## Points on each painted building, read off the art (1280×720 plate) and away from its nameplate.
const ON_BUILDING := {
	"elderwood": {"blacksmith": Vector2(225, 235), "shop": Vector2(200, 360), "inn": Vector2(60, 430), "guild": Vector2(400, 200), "training": Vector2(860, 250), "warehouse": Vector2(320, 260), "quest": Vector2(875, 420), "infirmary": Vector2(1160, 270), "gate": Vector2(1050, 560)},
	"abyssgate": {"blacksmith": Vector2(245, 285), "shop": Vector2(220, 400), "inn": Vector2(90, 470), "guild": Vector2(410, 250), "training": Vector2(820, 290), "warehouse": Vector2(345, 305), "quest": Vector2(865, 455), "infirmary": Vector2(1140, 310), "gate": Vector2(1045, 570)},
	"moonshadow": {"blacksmith": Vector2(225, 290), "shop": Vector2(200, 410), "inn": Vector2(65, 480), "guild": Vector2(390, 270), "training": Vector2(830, 310), "warehouse": Vector2(315, 315), "quest": Vector2(865, 460), "infirmary": Vector2(1140, 340), "gate": Vector2(1045, 590)},
	"stoneguard": {"blacksmith": Vector2(290, 270), "shop": Vector2(300, 400), "inn": Vector2(150, 440), "guild": Vector2(450, 230), "training": Vector2(850, 265), "warehouse": Vector2(385, 285), "quest": Vector2(860, 420), "infirmary": Vector2(1070, 310), "gate": Vector2(990, 580)},
}
## Open ground that used to open the warehouse, the quest board and the infirmary.
const EMPTY_GROUND := [Vector2(1000, 450), Vector2(715, 520), Vector2(758, 340)]
const IDS := ["blacksmith", "shop", "inn", "guild", "training", "warehouse", "quest", "infirmary", "gate"]

var _out := "/tmp/town-hover"
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("OUT_DIR") != "":
		_out = OS.get_environment("OUT_DIR")
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node("/root/GameState").call("new_game")
	for sz: Vector2i in SIZES:
		root.size = sz
		DisplayServer.window_set_size(sz)
		root.get_node("/root/UIStyle").call("_apply_display_adapt")
		await _open_town("elderwood")
		var tag := "%dx%d" % [sz.x, sz.y]
		await _shot("idle_%s" % tag)
		await _wait(0.1) # Saving stalls a frame, which would swallow the next fade.
		for id: String in IDS:
			await _check_plate(id, tag)
		await _check_buildings("elderwood")
	root.size = SIZES[0]
	DisplayServer.window_set_size(SIZES[0])
	root.get_node("/root/UIStyle").call("_apply_display_adapt")
	for village in ["frostheim", "gravehall", "mistfall", "deadcrown", "demonfall", "abyssgate", "moonshadow", "stoneguard"]:
		await _open_town(village)
		await _shot("%s_idle" % village)
		_point_at(_plate("warehouse"))
		await _wait(0.4)
		await _shot("%s_warehouse" % village)
		await _wait(0.1) # Same stall as above.
		if ON_BUILDING.has(village):
			await _check_buildings(village)
	await _open_town("elderwood")
	await _check_tap()
	print("TOWN HOVER: %s" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _check_plate(id: String, tag: String) -> void:
	var plate := _plate(id)
	var rest_y := plate.position.y
	var rest_rect := plate.get_global_rect()
	_point_at(plate)
	await process_frame
	var glow := current_scene.get_node("TownWorld/Glow_%s" % id) as Control
	await _wait(0.05)
	_expect(plate.get("glow") > 0.0 and plate.get("glow") < 1.0, "%s fades in gradually" % id)
	if id == "guild":
		await _shot("mid_guild_%s" % tag)
	await _wait(0.4)
	_expect(plate.get("glow") == 1.0, "%s fully lit" % id)
	_expect(is_equal_approx(plate.position.y, rest_y - 3.0), "%s lifted" % id)
	_expect(glow.visible, "%s building lit" % id)
	await _shot("hover_%s_%s" % [id, tag])
	# The bottom edge must hold the hover although the plate has moved up.
	_move(Vector2(rest_rect.get_center().x, rest_rect.end.y - 1.0))
	await _wait(0.4)
	_expect(plate.get("glow") == 1.0, "%s steady at bottom edge" % id)
	_move(Vector2(640, 4))
	await _wait(0.5)
	_expect(plate.get("glow") == 0.0 and not glow.visible, "%s fades out" % id)
	_expect(is_equal_approx(plate.position.y, rest_y), "%s back in place" % id)


## Pointing at the painting itself must light exactly that facility.
func _check_buildings(village: String) -> void:
	for id: String in IDS:
		_move_on_plate(ON_BUILDING[village][id])
		await _wait(0.4)
		for other: String in IDS:
			_expect((_plate(other).get("glow") > 0.0) == (other == id), "%s: pointing at %s, checking %s" % [village, id, other])
		if village != "elderwood":
			await _shot("%s_on_%s" % [village, id])
			await _wait(0.1)
	if village == "elderwood":
		for spot: Vector2 in EMPTY_GROUND:
			_move_on_plate(spot)
			await _wait(0.4)
			for id: String in IDS:
				_expect(_plate(id).get("glow") == 0.0, "open ground %s lights %s" % [spot, id])


func _move_on_plate(spot: Vector2) -> void:
	_move((current_scene.get_node("TownWorld") as Control).global_position + spot)


func _check_tap() -> void:
	var plate := _plate("inn")
	plate.pressed.emit()
	await process_frame
	_expect(plate.get("glow") == 1.0, "tap lights at once")
	await _wait(0.5)
	_expect(current_scene != null and str(current_scene.scene_file_path).contains("facilit"), "tap opens the facility")


func _open_town(village: String) -> void:
	root.set_meta("village_town_id", village)
	change_scene_to_file("res://scenes/town/town.tscn")
	await _wait(0.5)
	_move(Vector2(640, 4))
	await _wait(0.4)


func _plate(id: String) -> Button:
	return current_scene.get_node("TownWorld/Nameplate_%s" % id)


func _point_at(c: Control) -> void:
	_move(c.get_global_rect().get_center())


func _move(canvas_pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = root.get_final_transform() * canvas_pos
	ev.global_position = ev.position
	root.push_input(ev)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL ", what)


func _shot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot])
