extends SceneTree

## Before/after polish captures for opaque leads, soft outlines, and monsters.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_combat_visual_polish.gd

const OUT := "res://artifacts/combat_visual_polish"
const SIZES := [Vector2i(844, 390), Vector2i(1366, 768)]
const LIVE_PARTY := ["m_lord", "m_tank", "m_ysolde", "m_nia", "m_mage"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	for m in gs.members:
		m["in_party"] = LIVE_PARTY.has(str(m.get("id", "")))
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	for _i in 14:
		await process_frame
	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		for n in 3:
			await create_timer(0.55).timeout
			await _shot("live_%dx%d_%d" % [size.x, size.y, n + 1], abs_out)
	combat.phase = combat.Phase.PAUSED
	await create_timer(0.8).timeout
	# Line up every ally idle + the three monsters for a still compare.
	var allies: Array = combat.call("get_allies")
	var enemies: Array = combat.call("get_enemies")
	for a in allies:
		a.set_physics_process(false)
		a.call("_end_skill_cast")
		if a._sprite:
			a._sprite.visible = true
			a._sprite.modulate = Color(1, 1, 1, 1)
			a.call("_play_anim", "idle", true)
			a._sprite.frame = 0
			a._sprite.pause()
	for e in enemies:
		e.set_physics_process(false)
		e.visible = true
		if e._sprite:
			e._sprite.modulate = Color(1, 1, 1, 1)
			e.call("_play_anim", "idle", true)
			e._sprite.frame = 0
			e._sprite.pause()
	var view := _field_rect()
	var n_all := allies.size()
	for i in n_all:
		var a: Node2D = allies[i]
		a.visible = true
		a.global_position = Vector2(
			view.position.x + view.size.x * (0.12 + 0.7 * float(i) / maxf(1.0, float(n_all - 1))),
			view.position.y + view.size.y * 0.42
		)
	for i in enemies.size():
		var e: Node2D = enemies[i]
		e.global_position = Vector2(
			view.position.x + view.size.x * (0.25 + 0.45 * float(i) / maxf(1.0, float(enemies.size() - 1))),
			view.position.y + view.size.y * 0.72
		)
	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		await process_frame
		await process_frame
		await _shot("lineup_%dx%d" % [size.x, size.y], abs_out)
	# Force lead mage cast mid-frame so cast opacity is visible.
	var mage: CombatCharacter = null
	for a in allies:
		if str(a.job) == "mage" and str(a.sprite_dir) == "":
			mage = a
			break
	if mage != null:
		for a in allies:
			a.visible = a == mage
		for e in enemies:
			e.visible = false
		mage.global_position = Vector2(view.position.x + view.size.x * 0.45, view.position.y + view.size.y * 0.55)
		mage.mp = mage.mp_max
		mage.clear_skill_cooldowns()
		if mage.call("_begin_skill_cast", "SK_MAG_002"):
			var cast: AnimatedSprite2D = mage.get("_skill_cast")
			cast.frame = mini(6, cast.sprite_frames.get_frame_count(&"play") - 1)
			cast.pause()
		for size in SIZES:
			DisplayServer.window_set_size(size)
			get_root().size = size
			await process_frame
			await process_frame
			await _shot("mage_cast_%dx%d" % [size.x, size.y], abs_out)
	print("=== COMBAT VISUAL POLISH CAPTURE DONE → %s ===" % abs_out)
	quit(0)


func _field_rect() -> Rect2:
	var vp := get_root().get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	var size := vp.get_visible_rect().size
	var top_left := inv * Vector2(size.x * 0.10, size.y * 0.14)
	var bottom_right := inv * Vector2(size.x * 0.78, size.y * 0.82)
	return Rect2(top_left, bottom_right - top_left)


func _shot(name: String, abs_out: String) -> void:
	for _i in 3:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	if img == null:
		printerr("null capture %s" % name)
		return
	var path := "%s/%s.png" % [abs_out, name]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())
