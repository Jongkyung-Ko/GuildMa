extends SceneTree

## Attack frames of every ally pack side by side, drawn with the combat pivot, scale and shader.
## The thin line is the actor's foot position: the body should stay over it.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot4 --path . -s res://scripts/core/capture_attack_frames.gd
## CAPTURE_IDLE=1 draws idle and walk instead of the attack.
## OUT_DIR sets the folder, CAPTURE_TAG the file prefix.

const CHARS := "res://assets/sprites/characters"
const SMOOTH := preload("res://shaders/smooth_sprite.gdshader")
const DRAW_SCALE := 0.95
const COLS := 2
const ROWS := 9


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("OUT_DIR")
	if out == "":
		out = "user://attack_frames"
	var tag := OS.get_environment("CAPTURE_TAG")
	if tag == "":
		tag = "attack_frames"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = Vector2i(1920, 1080)
	await process_frame
	var human: Array = []
	for job in ["lord", "tank", "dps", "healer", "mage"]:
		human.append([job, ""])
	for who in DirAccess.get_directories_at(CHARS + "/motion_drafts"):
		human.append([_job_of(who), "%s/motion_drafts/%s" % [CHARS, who]])
	var race: Array = []
	for who in DirAccess.get_directories_at(CHARS + "/look_kits"):
		if ResourceLoader.exists("%s/look_kits/%s/combat_00.png" % [CHARS, who]):
			race.append([_job_of(who), "%s/look_kits/%s" % [CHARS, who]])
	await _page(human, "%s/%s_human.png" % [out, tag])
	await _page(race, "%s/%s_race.png" % [out, tag])
	quit(0)


func _job_of(who: String) -> String:
	for job in ["lord", "tank", "dps", "healer", "mage"]:
		if who.contains(job):
			return job
	return "dps"


func _page(packs: Array, path: String) -> void:
	var page := Node2D.new()
	root.add_child(page)
	page.scale = Vector2.ONE * (root.get_visible_rect().size.x / 1920.0)
	var bg := ColorRect.new()
	bg.color = Color(0.27, 0.36, 0.27)
	bg.size = Vector2(1920, 1080)
	page.add_child(bg)
	var mat := ShaderMaterial.new()
	mat.shader = SMOOTH
	var cell := Vector2(1920.0 / COLS, 1080.0 / ROWS)
	for n in range(mini(packs.size(), COLS * ROWS)):
		var job: String = packs[n][0]
		var dir: String = packs[n][1]
		var origin := Vector2(float(n % COLS) * cell.x, float(n / COLS) * cell.y)
		var name_label := Label.new()
		name_label.text = job if dir == "" else dir.get_file()
		name_label.position = origin + Vector2(6, 2)
		page.add_child(name_label)
		var sf := SpriteFactory.ally_frames(job, dir)
		var pivot := SpriteFactory.ally_pivot(job, dir)
		var size := DRAW_SCALE * SpriteFactory.ally_scale(dir)
		var shots: Array = [["idle", 0]]
		if OS.get_environment("CAPTURE_IDLE") == "1":
			shots = [["idle", 0], ["idle", 1], ["walk", 0], ["walk", 1], ["walk", 2], ["walk", 3]]
		for i in range(0 if shots.size() > 1 else sf.get_frame_count("attack")):
			shots.append(["attack", i])
		for i in range(shots.size()):
			var foot := origin + Vector2(84.0 + float(i) * 156.0, cell.y - 8.0)
			var line := ColorRect.new()
			line.color = Color(0.4, 1, 1, 0.6)
			line.position = foot - Vector2(0, 104)
			line.size = Vector2(1, 110)
			page.add_child(line)
			var spr := Sprite2D.new()
			spr.texture = sf.get_frame_texture(shots[i][0], shots[i][1])
			spr.centered = false
			spr.material = mat
			spr.scale = Vector2(size, size)
			spr.position = foot - pivot * size
			page.add_child(spr)
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
	page.queue_free()
	await process_frame
