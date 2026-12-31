extends SceneTree

## Every village of every race opens with the life that belongs to its painting.
## godot4 --headless --path . -s res://scripts/core/validate_town_ambience.gd

const MARKERS := ["world_map_markers", "elf_world_map_markers", "orc_world_map_markers"]
const EXPECT := {
	"frostheim": "Snow", "stoneguard": "Snow", "gravehall": "Snow",
	"abyssgate": "Glints", "demonfall": "Glints", "deadcrown": "Glints",
	"elderwood": "Petals", "moonshadow": "Fireflies", "mistfall": "",
}

var _pass := 0
var _fail := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.get_node("/root/GameState").call("new_game")
	for file: String in MARKERS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % file))
		for marker: Dictionary in data["markers"]:
			if marker.has("town_bg"):
				await _check(marker)
	print("=== TOWN AMBIENCE: %d pass / %d fail ===" % [_pass, _fail])
	quit(mini(_fail, 1))


func _check(marker: Dictionary) -> void:
	var art := str(marker["town_bg"]).get_file().get_basename()
	var id := str(marker["id"])
	var town := (load("res://scenes/town/town.tscn") as PackedScene).instantiate()
	root.set_meta("village_town_id", id)
	root.add_child(town)
	await process_frame
	var world := town.get_node("TownWorld")
	var amb := world.get_node("Ambience")
	var plate := world.get_child(0) as TextureRect
	var shown := plate.texture.resource_path.get_file().get_basename()
	_expect(shown == art, "%s shows its painting" % id)
	_expect(plate.material.get_shader_parameter("life") != null, "%s has a motion map" % id)
	_expect(amb.has_node("Fountain"), "%s fountain" % id)
	if EXPECT[shown] != "":
		_expect(amb.has_node(EXPECT[shown]), "%s (%s) shows %s" % [id, shown, EXPECT[shown]])
	_expect(amb.get("_fit") == town.ART_FIT.get(shown, {"scale": Vector2.ONE, "offset": Vector2.ZERO}), "%s fit" % id)
	var sizes := {}
	var headings := {}
	for i in 60:
		amb.set("_birds", [] as Array[Dictionary])
		amb.call("launch_flock")
		var birds: Array = amb.get("_birds")
		sizes[birds.size()] = true
		var velocity: Vector2 = birds[0]["velocity"]
		headings[roundi(rad_to_deg(velocity.angle()) / 15.0)] = true
	_expect(sizes.size() >= 4 and headings.size() >= 4, "%s flocks differ in size and heading" % id)
	for i in 45:
		amb.call("_step_birds", 1.0)
		amb.set("_next_flock", 99.0)
	_expect((amb.get("_birds") as Array).is_empty(), "%s birds leave" % id)
	town.queue_free()
	await process_frame


func _expect(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		printerr("FAIL ", what)
