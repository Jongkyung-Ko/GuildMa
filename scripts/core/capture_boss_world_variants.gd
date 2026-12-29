extends SceneTree

## Same boss in the human, elf and orc worlds, drawn by the combat actor at combat scale (zoomed in).
## BOSS=vorak OUT=/tmp xvfb-run godot4 --path . --rendering-driver opengl3 -s res://scripts/core/capture_boss_world_variants.gd

const ZOOM := 2.0
const NAMES := {"": "인간", "elf_": "엘프", "orc_": "오크"}


func _init() -> void:
	call_deferred("_run")


func _shot(boss: String, file: String, cell: Vector2, frames: Array, rows: bool) -> void:
	var vp := SubViewport.new()
	var worlds: Array = NAMES.keys()
	vp.size = Vector2i(int(cell.x * (frames.size() if rows else 3)), int(cell.y * (3 if rows else 1)))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.36, 0.38, 0.31)
	bg.size = vp.size
	vp.add_child(bg)
	var gs: Node = root.get_node("/root/GameState")
	for w in worlds.size():
		for f in frames.size():
			var a: Node2D = load("res://scripts/combat/boss_actor.gd").new()
			vp.add_child(a)
			a.setup_from_boss(gs.get_boss_def(worlds[w] + boss))
			a.set_physics_process(false)
			a.set_process(false)
			await process_frame
			a.scale = Vector2(ZOOM, ZOOM)
			a.position = Vector2(cell.x * ((f if rows else w) + 0.5), cell.y * ((w if rows else 0) + 0.93))
			a._sprite.stop()
			a._sprite.animation = frames[f][0]
			a._sprite.frame = frames[f][1]
			for ui in [a._name_label, a._hp_bar]:
				if ui:
					ui.visible = false
			var tag := Label.new()
			tag.text = NAMES[worlds[w]] if not rows else "%s %s %d" % [NAMES[worlds[w]], frames[f][0], frames[f][1]]
			tag.position = Vector2(cell.x * (f if rows else w) + 8, cell.y * (w if rows else 0) + 4)
			vp.add_child(tag)
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), file])
	vp.queue_free()


func _run() -> void:
	var boss := OS.get_environment("BOSS")
	await _shot(boss, "boss_%s_idle" % boss, Vector2(455, 400), [["idle", 0]], false)
	var frames: Array = []
	for anim in ["attack", "hit", "death"]:
		for i in [1, 2, 3]:
			frames.append([anim, i])
	await _shot(boss, "boss_%s_actions" % boss, Vector2(310, 330), frames, true)
	quit()
