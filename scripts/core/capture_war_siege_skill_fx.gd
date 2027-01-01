extends SceneTree

## Guild war and siege field with skill marks and notes, 1920x1080.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_war_siege_skill_fx.gd

const OUT := "res://docs/reviews/war-siege-skill-fx/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await process_frame
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	var gs := root.get_node("/root/GameState")
	gs.new_game()
	await _guildwar()
	await _siege()
	quit(0)


func _save(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, tag])
	print("wrote ", tag)


func _hold(all: Array) -> void:
	for f in all:
		f.set_physics_process(false)
		f._finish_attack_cycle()
		f.hp_max = 400.0
		f.hp = 250.0
		f.mp = f.mp_max
		f.clear_skill_cooldowns()
		f.effect_notes.clear()


func _guildwar() -> void:
	root.set_meta("guildwar_village_id", "moonshadow")
	var scene: Node = load("res://scenes/guildwar/guildwar.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.4).timeout
	await scene.start_battle()
	await create_timer(2.5).timeout
	## A natural moment, then staged ones.
	await _save("guildwar_play")
	var field = scene.field
	field.set_physics_process(false)
	var who := {}
	for f in field.living("atk"):
		who[f.job] = f
	_hold(field.fighters)
	field.set_context(who.healer)
	who.healer.cast_skill_now("SK_HLR_002")
	await create_timer(0.45).timeout
	await _save("guildwar_heal")
	_hold(field.fighters)
	var foes: Array = field.living("def")
	who.tank.position = Vector2(700, 300)
	for i in foes.size():
		foes[i].position = Vector2(760 + (i % 5) * 95, 200 + (i / 5) * 105)
	field.set_context(who.tank)
	who.tank.cast_skill_now("SK_TNK_002", foes[0])
	field.set_context(who.lord)
	who.lord.cast_skill_now("SK_LRD_002")
	who.healer.note_effect("shield", 66, 6.0)
	who.healer.effect_notes.tick(1.1)
	who.mage.effect_notes.clear()
	who.mage.note_effect("damage", -36)
	who.tank.effect_notes.clear()
	who.tank.note_effect("slow", -40, 3.0)
	foes[7].apply_taunt(who.tank, 5.0)
	foes[7].show_skill_target("taunt")
	foes[8].apply_move_slow(0.6, 3.0)
	foes[8].show_skill_target("ice")
	await create_timer(0.35).timeout
	await _save("guildwar_mixed")
	scene.queue_free()
	await process_frame


func _siege() -> void:
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.8).timeout
	scene._battle.auto_deploy()
	scene._field.sync()
	scene._begin_combat()
	await create_timer(0.3).timeout
	var field = scene._field
	field.set_physics_process(false)
	_hold(field.fighters.values())
	scene._refresh_panels()
	await process_frame
	var rows: Array = scene._side_panels.members
	var shown: Array = []
	for r in rows:
		if field.fighters.has(r.uid):
			shown.append(field.fighters[r.uid])
	scene._camera_center_on(shown[0].position + Vector2(200, 0))
	var kinds := ["heal", "shield", "defense_up", "attack_up", "taunt"]
	for i in shown.size():
		match kinds[i % 5]:
			"heal": shown[i].note_effect("heal", 79)
			"shield":
				shown[i]._barrier = 60.0
				shown[i]._barrier_t = 6.0
				shown[i].note_effect("shield", 60, 6.0)
			"defense_up": shown[i].note_effect("defense", 15, 6.0)
			"attack_up": shown[i].note_effect("attack", 15, 6.0)
			"taunt": shown[i].apply_taunt(field.fighters.values()[0], 5.0)
		shown[i].show_skill_target(kinds[i % 5])
	await create_timer(0.4).timeout
	await _save("siege_mixed")
	scene.queue_free()
	await process_frame
