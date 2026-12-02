extends SceneTree

## Functional check: skill-demo opaque body stays inside the demo host (not visual PASS).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_member_info_skill_demo.gd

const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		gs.call("new_game")
		win.size = spec["size"]
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("%s guild hall" % tag)
			continue
		for _i in 16:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("%s hall missing" % tag)
			continue
		var focus := ""
		for m in gs.get("members"):
			if str(m.get("job", "")) == "dps":
				focus = str(m.get("id", ""))
				break
		if focus == "" and gs.get("members").size() > 0:
			focus = str(gs.get("members")[0].get("id", ""))
		gs.call("select_guild_member", focus)
		hall.call("_open_member_info")
		for _j in 24:
			await process_frame
		await create_timer(0.35).timeout
		var panel = hall.get("_member_info")
		if panel == null:
			_fail("%s panel missing" % tag)
			continue
		var skills: Array = gs.call("get_member_by_id", focus).get("skills", [])
		if skills.is_empty():
			_fail("%s no skills" % tag)
			continue
		panel.call("_select_skill", str(skills[0]))
		for _k in 24:
			await process_frame
		await create_timer(0.25).timeout
		panel.call("_play_skill_demo")
		for _m in 12:
			await process_frame
		await create_timer(0.1).timeout
		var demo: Control = panel.get("_demo_host")
		var sprite: AnimatedSprite2D = null
		for c in demo.get_children():
			if c is AnimatedSprite2D and (c as AnimatedSprite2D).z_index == 2:
				sprite = c
		if sprite == null or sprite.sprite_frames == null:
			_fail("%s sprite missing" % tag)
			continue
		var anim := sprite.animation
		if anim == &"idle" and sprite.sprite_frames.has_animation(&"attack"):
			anim = &"attack"
		var opaque: Rect2 = panel.call("_anim_union_opaque_rect", sprite.sprite_frames, anim)
		var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
		var tc := Vector2(tex.get_width(), tex.get_height()) * 0.5
		var sc: float = sprite.scale.x
		var top := sprite.position.y + (opaque.position.y - tc.y) * sc
		var bot := sprite.position.y + (opaque.position.y + opaque.size.y - tc.y) * sc
		var left := sprite.position.x + (opaque.position.x - tc.x) * sc
		var right := sprite.position.x + (opaque.position.x + opaque.size.x - tc.x) * sc
		var pad := 1.0
		var clipped := top < -pad or bot > demo.size.y + pad or left < -pad or right > demo.size.x + pad
		print(
			"LOG %s demo=%s scale=%.3f opaque_bounds=[%.1f,%.1f,%.1f,%.1f] clearance T/B/L/R=%.1f/%.1f/%.1f/%.1f"
			% [tag, demo.size, sc, top, bot, left, right, top, demo.size.y - bot, left, demo.size.x - right]
		)
		if clipped:
			_fail("%s opaque body clipped by demo host" % tag)
		else:
			_pass("%s opaque body inside demo host" % tag)
		## Crop evidence
		var img: Image = win.get_texture().get_image()
		if img:
			var x := clampi(int(demo.global_position.x), 0, img.get_width() - 1)
			var y := clampi(int(demo.global_position.y), 0, img.get_height() - 1)
			var w := mini(int(demo.size.x), img.get_width() - x)
			var h := mini(int(demo.size.y), img.get_height() - y)
			if w > 2 and h > 2:
				var crop := img.get_region(Rect2i(x, y, w, h))
				DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts/member-info-skill-demo")
				crop.save_png("/opt/cursor/artifacts/member-info-skill-demo/validate_%s.png" % tag)

	print("=== validate_member_info_skill_demo fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
