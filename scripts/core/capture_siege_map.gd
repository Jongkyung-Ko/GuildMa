extends SceneTree

## Captures the siege map at 1920×1080: whole castle, gates close up, and one collapsed gate, for each race.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --path . --rendering-driver opengl3 --resolution 1920x1080 -s res://scripts/core/capture_siege_map.gd

var out_dir := OS.get_environment("OUT_DIR") if OS.get_environment("OUT_DIR") != "" else "/tmp/cap"


func _init() -> void:
	call_deferred("_run")


func _shot(tag: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, tag])


func _look(scene: Node, at: Vector2, zoom: float) -> void:
	scene._zoom = zoom
	scene._camera_center_on(at)
	scene._apply_camera()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.get_window().size = Vector2i(1920, 1080)
	for race in ["human", "elf", "orc"]:
		root.set_meta("village_town_id", "elderwood")
		root.set_meta("siege_castle_id", "eldria")
		root.set_meta("siege_village_id", "elderwood")
		var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
		var began := Time.get_ticks_msec()
		root.add_child(scene)
		if race != "human":
			## Same screen with another castle's art.
			scene._world_id = race
			for child in scene._map_tex.get_children():
				child.free()
			scene._prepared_breaches.clear()
			scene._map_plate_tex = scene._build_world_map_plate()
			scene._map_tex.texture = scene._map_plate_tex
			if scene.has_method("_build_map_tiles"):
				scene._build_map_tiles()
		await process_frame
		print("OPEN ", race, " ms=", Time.get_ticks_msec() - began)
		await create_timer(1.0).timeout
		print("VRAM ", race, " MB=", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
		_look(scene, Vector2(2144, 1552), 0.25)
		await _shot(race + "_whole")
		_look(scene, Vector2(2144, 2050), 1.0)
		await _shot(race + "_front")
		_look(scene, Vector2(2144, 2050), 2.5)
		await _shot(race + "_front_max")
		_look(scene, Vector2(890, 1392), 1.0)
		await _shot(race + "_west")
		_look(scene, Vector2(3400, 1392), 1.0)
		await _shot(race + "_east")
		for gate in ["서문", "중문", "동문"]:
			scene.patch_breached_gate(gate)
		await _shot(race + "_east_breached")
		_look(scene, Vector2(2144, 2050), 1.0)
		await _shot(race + "_front_breached")
		_look(scene, Vector2(890, 1392), 1.0)
		await _shot(race + "_west_breached")
		scene.queue_free()
		await process_frame
	quit(0)
