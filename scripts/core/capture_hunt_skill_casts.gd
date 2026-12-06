extends SceneTree

## Full-screen hunt captures while allies play their skill cast overlays.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_hunt_skill_casts.gd

const OUT := "res://artifacts/hunt_skill_casts"
const SIZES := [
	Vector2i(844, 390),
	Vector2i(1366, 768),
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(abs_out)
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	for _i in 12:
		await process_frame
	combat.phase = combat.Phase.PAUSED
	var allies: Array = combat.call("get_allies")
	var enemies: Array = combat.call("get_enemies")
	for a in allies:
		a.set_physics_process(false)
		a._atk_timer = 999.0
		a.call("_end_skill_cast")
		a.call("_set_anim_state", CombatCharacter.AnimState.IDLE)
		if a._sprite:
			a._sprite.visible = true
			a.call("_play_anim", "idle", true)
	for e in enemies:
		e.set_physics_process(false)
	var by_job := {}
	for a in allies:
		by_job[str(a.job)] = a
	var foe: CombatCharacter = null
	for e in enemies:
		foe = e
		break
	if foe == null:
		printerr("no enemy")
		quit(1)
		return
	var shots := [
		["tank", "SK_TNK_001"],
		["dps", "SK_DPS_001"],
		["healer", "SK_HLR_001"],
		["mage", "SK_MAG_002"],
		["lord", "SK_LRD_003"],
	]
	for size in SIZES:
		DisplayServer.window_set_size(size)
		get_root().size = size
		await process_frame
		await process_frame
		for row in shots:
			var job := str(row[0])
			var sid := str(row[1])
			var who: CombatCharacter = by_job.get(job, null)
			if who == null:
				continue
			# Park everyone else away so the cast is readable.
			for a in allies:
				if a == who:
					continue
				a.visible = false
			for e in enemies:
				if e != foe:
					e.visible = false
			who.visible = true
			foe.visible = true
			who.mp = who.mp_max
			who.clear_skill_cooldowns()
			who.attack_range = 400.0
			who.call("_end_skill_cast")
			who.call("_set_anim_state", CombatCharacter.AnimState.IDLE)
			if who._sprite:
				who._sprite.visible = true
				who.call("_play_anim", "idle", true)
			who.global_position = Vector2(520, 360)
			foe.global_position = Vector2(620, 360)
			foe.hp = foe.hp_max
			# Heal needs a wounded ally; buff the caster so 치유 can fire.
			if sid.begins_with("SK_HLR_"):
				who.hp = maxf(1.0, who.hp_max * 0.4)
			var ok := who.cast_skill_now(sid, foe)
			if not ok or not bool(who.get("_skill_cast_active")):
				printerr("cast failed %s %s ok=%s active=%s" % [job, sid, ok, who.get("_skill_cast_active")])
				continue
			var cast: AnimatedSprite2D = who.get("_skill_cast")
			var n := cast.sprite_frames.get_frame_count(&"play")
			cast.frame = mini(6, maxi(n - 1, 0))
			cast.pause()
			print("capture %s %s active=%s sprite_vis=%s cast_frame=%d scale=%s" % [
				job, sid, who._skill_cast_active, who._sprite.visible, cast.frame, cast.scale
			])
			await process_frame
			await process_frame
			await _shot("%s_%s_%dx%d" % [job, sid, size.x, size.y], abs_out)
			who.call("_end_skill_cast")
			for a in allies:
				a.visible = true
			for e in enemies:
				e.visible = true
	print("=== HUNT SKILL CAST CAPTURE DONE → %s ===" % abs_out)
	quit(0)


func _shot(name: String, abs_out: String) -> void:
	await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	if img == null:
		printerr("null capture %s" % name)
		return
	var path := "%s/%s.png" % [abs_out, name]
	img.save_png(path)
	print("wrote ", path, " ", img.get_width(), "x", img.get_height())
