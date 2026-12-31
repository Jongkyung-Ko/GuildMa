extends SceneTree

## Top bar, minimap and map window of the hunting ground, during a fight and after a few rooms.
## OUT_DIR=/tmp/huntmap LANG_CODE=ko DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_hunt_map.gd

var _out := "/tmp/huntmap"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if OS.get_environment("OUT_DIR") != "":
		_out = OS.get_environment("OUT_DIR")
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	seed(7)
	var lang := OS.get_environment("LANG_CODE")
	root.get_node("/root/UIStyle").set_language(lang if lang != "" else "ko")
	var gs := root.get_node("/root/GameState")
	gs.new_game()
	root.get_node("/root/SceneRouter").go_village_hunt("elderwood", true)
	await _wait(40)
	var ui = current_scene._ui
	await _shot("start")
	ui._open_hunt_modal()
	await _wait(6)
	await _shot("map_fighting")
	ui._modal._close()
	## Walk through the maze so the map has cleared, open and boss rooms.
	var map: Dictionary = gs.get_active_hunt_map()
	var rooms: Dictionary = map.rooms
	var queue: Array = [str(map.current_room_id)]
	var seen := {}
	while not queue.is_empty() and seen.size() < rooms.size() * 0.6:
		var id: String = queue.pop_front()
		if seen.has(id):
			continue
		seen[id] = true
		rooms[id].discovered = true
		rooms[id].cleared = true
		map.current_room_id = id
		for o in rooms[id].connected_rooms.values():
			if o != null:
				rooms[str(o)].discovered = true
				queue.append(str(o))
	for id in rooms:
		if rooms[id].get("boss_flag", false):
			rooms[id].discovered = true
			for o in rooms[id].connected_rooms.values():
				if o != null:
					rooms[str(o)].discovered = true
	current_scene.phase = 2
	await _wait(10)
	await _shot("explored")
	ui._open_hunt_modal()
	await _wait(6)
	await _shot("map_explored")
	for id in rooms:
		if gs.hunt_can_move_to(id): ## Any neighbour, so another room is always picked.
			ui._modal._selected = id
	ui._modal._refresh_detail()
	ui._modal._map_view.queue_redraw()
	await _wait(6)
	await _shot("map_selected")
	print("DONE ", _out)
	quit()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
