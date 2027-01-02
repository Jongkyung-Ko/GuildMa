extends SceneTree

## Castle lord faces, guild banner and guild marks on the world map.
## godot4 --headless --path . -s res://scripts/core/validate_world_map_emblems.gd
## Set OUT_DIR with a real display to also save 1920×1080 captures.

var _failed := 0
var _gs: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	_gs.new_game()
	root.get_window().size = Vector2i(1920, 1080)
	await create_timer(0.3).timeout

	for spec in [["human", "eldria"], ["human", "icecrown"], ["elf", "arcadia"], ["orc", "mordum"]]:
		var map := await _open(spec[0], spec[1])
		for castle in _castles(map):
			var pin := _pin(map, castle)
			_check("%s shows its lord" % castle, pin.has_node("LordFrame/LordFace") and not pin.has_node("GuildMark"))
			_check("%s has no letter" % castle, not _texts(pin).has("성"))
			_check("%s banner only when selected" % castle, pin.get_node("GuildBanner").visible == (castle == spec[1]))
		var banner: Control = _pin(map, spec[1]).get_node("GuildBanner")
		var total: int = int(_gs.compute_combat_power_detail(_gs.get_occupying_lord(spec[1]), {}, _gs.get_occupying_members(spec[1])).cp) ## Its guild's mean stats.
		for m in _gs.get_occupying_members(spec[1]):
			total += _gs.get_member_combat_power_value(m)
		var texts := _texts(banner)
		print(texts)
		_check("%s banner names guild and CP" % spec[1], texts.has(_gs.get_occupying_guild_name(spec[1])) \
			and total > 0 and str(texts).contains(_gs.format_combat_power(total)))
		_check("%s banner sits above the button, below the top bar" % spec[1],
			banner.get_global_rect().end.y <= _pin(map, spec[1]).global_position.y and banner.global_position.y >= 64.0)
		await _shot("%s_%s" % spec)
		map.free()

	_gs.mark_guildwar_won("moonshadow")
	_gs.capture_castle("eldria")
	var after := await _open("human", "eldria")
	_check("captured castle shows our mark", _pin(after, "eldria").has_node("GuildMark") and not _pin(after, "eldria").has_node("LordFrame"))
	_check("captured castle banner names our guild", _texts(_pin(after, "eldria")).has(_gs.guild_name))
	_check("won village shows our mark", _pin(after, "moonshadow").has_node("GuildMark") and not _pin(after, "moonshadow").has_node("GuildwarMark"))
	_check("locked village keeps the sword", _pin(after, "mistfall").has_node("GuildwarMark"))
	_check("home village has no mark", not _pin(after, "elderwood").has_node("GuildMark"))
	after.call("_select_marker", "elderwood")
	for b in _pin(after, "eldria").get_children():
		if b is Button:
			b.pressed.emit()
	await create_timer(0.3).timeout
	_check("clicking our castle stays on the map and selects it",
		current_scene == null and after.get("_selected_id") == "eldria" and _pin(after, "eldria").get_node("GuildBanner").visible)
	var enter: Button = after.get("_siege_btn")
	_check("enter castle button is offered", enter.visible and enter.text == "성 입장")
	await _shot("human_captured")
	enter.pressed.emit()
	await create_timer(0.8).timeout
	_check("the button enters the castle", current_scene != null and str(current_scene.scene_file_path).contains("castle_town"))
	after.free()
	print("=== validate_world_map_emblems: %d fail ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _open(world: String, select: String) -> Node:
	root.set_meta("world_map_view_id", world)
	root.set_meta("world_map_select_id", select)
	var map: Node = load("res://scenes/world_map/world_map.tscn").instantiate()
	root.add_child(map)
	await create_timer(0.4).timeout
	return map


func _pin(map: Node, id: String) -> Control:
	return map.get("_marker_buttons")[id]


func _castles(map: Node) -> Array:
	return map.get("_markers").filter(func(m): return m.get("kind") == "castle").map(func(m): return m["id"])


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(l): return l.text)


func _shot(shot_name: String) -> void:
	var out := OS.get_environment("OUT_DIR")
	if out == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(shot_name + ".png"))


func _check(what: String, ok: bool) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failed += 1
