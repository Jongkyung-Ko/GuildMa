extends SceneTree

## Skill casts of the twelve bench members as the hunt draws them (cast sheets, pivots, scale).
## Each row: the idle sprite, then cast frames 0 2 4 5 6 7 9. The line is the foot position.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --path . -s res://scripts/core/capture_member_casts.gd
## OUT_DIR sets the folder, CAPTURE_TAG the file prefix. One 1920x1080 page per skill slot.

const DRAFTS := "res://assets/sprites/characters/motion_drafts"
const SMOOTH := preload("res://shaders/smooth_sprite.gdshader")
const DRAW_SCALE := 0.95
const SHOTS := [0, 2, 4, 5, 6, 7, 9]
const CODE := {"tank": "TNK", "dps": "DPS", "healer": "HLR", "mage": "MAG"}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("OUT_DIR")
	if out == "":
		out = "user://member_casts"
	var tag := OS.get_environment("CAPTURE_TAG")
	if tag == "":
		tag = "casts"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = Vector2i(1920, 1080)
	await process_frame
	for slot in [1, 2, 3]:
		await _page(slot, "%s/%s_%d.png" % [out, tag, slot])
	quit(0)


func _page(slot: int, path: String) -> void:
	var page := Node2D.new()
	root.add_child(page)
	page.scale = Vector2.ONE * (root.get_visible_rect().size.x / 1920.0)
	var bg := ColorRect.new()
	bg.color = Color(0.27, 0.36, 0.27)
	bg.size = Vector2(1920, 1080)
	page.add_child(bg)
	var n := 0
	for who in DirAccess.get_directories_at(DRAFTS):
		var job := who.get_slice("_", 0)
		var dir := "%s/%s" % [DRAFTS, who]
		var sid := "SK_%s_%03d" % [CODE[job], slot]
		var origin := Vector2(float(n % 2) * 960.0, float(n / 2) * 180.0)
		n += 1
		var label := Label.new()
		label.text = "%s  %s" % [who, SkillCatalog.display_name(sid)]
		label.position = origin + Vector2(6, 2)
		page.add_child(label)
		var size := DRAW_SCALE * SpriteFactory.ally_scale(dir)
		var cast := SkillCatalog.combat_cast(sid, dir)
		var meta := SkillCatalog.cast_meta(sid, dir)
		for i in range(SHOTS.size() + 1):
			var foot := origin + Vector2(60.0 + float(i) * 118.0, 168.0)
			var line := ColorRect.new()
			line.color = Color(0.4, 1, 1, 0.6)
			line.position = foot - Vector2(0, 130)
			line.size = Vector2(1, 136)
			page.add_child(line)
			var spr := Sprite2D.new()
			spr.centered = false
			var mat := ShaderMaterial.new()
			mat.shader = SMOOTH
			spr.material = mat
			if i == 0:
				spr.texture = SpriteFactory.ally_frames(job, dir).get_frame_texture("idle", 0)
				spr.scale = Vector2(size, size)
				spr.position = foot - SpriteFactory.ally_pivot(job, dir) * size
			else:
				## Same placement as CombatCharacter's skill cast.
				mat.set_shader_parameter("sheet_cell", cast.cell)
				mat.set_shader_parameter("rim_alpha", 0.55)
				var sc := float(meta.scale) * size
				var full: Vector2 = cast.size
				var shift: Vector2 = cast.offset
				spr.texture = (cast.frames as SpriteFrames).get_frame_texture("play", SHOTS[i - 1])
				spr.scale = Vector2(sc, sc) * float(cast.shrink)
				spr.position = foot + Vector2(shift.x - float(meta.anchor[0]) * full.x, shift.y - float(meta.anchor[1]) * full.y) * sc
			page.add_child(spr)
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
	page.queue_free()
	await process_frame
