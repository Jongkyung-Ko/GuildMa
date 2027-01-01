extends SceneTree

## The right-hand list while skills and items take effect.
## DISPLAY=:1 godot4 --path . --display-driver x11 --fixed-fps 60 -s res://scripts/core/capture_effect_notes.gd

const OUT := "res://docs/reviews/effect-notes/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel") and current_scene.get_enemies().size() >= 3:
			break
	var combat: Node = current_scene
	combat._spawn_item_summon(gs.get_item("summon_golem"))
	for who in combat.get_allies() + combat.get_enemies():
		who.set_physics_process(false)
		who.hp_max = 400.0
		who.hp = 250.0
	var allies := {}
	for a in combat.get_allies():
		if not a.is_summon:
			allies[a.job] = a
	var foes: Array = combat.get_enemies()
	for f in foes:
		f.hp_max = 100000.0
		f.hp = 60000.0
		f.global_position = allies.tank.global_position + Vector2(60, 0)
	allies.healer.cast_skill_now("SK_HLR_002")
	await _shot("blessing")
	_clear(combat)
	allies.lord.cast_skill_now("SK_LRD_001")
	allies.tank.cast_skill_now("SK_TNK_002", foes[0])
	allies.healer.effect_notes.clear()
	allies.healer.note_effect("shield", 66, 6.0)
	allies.mage.effect_notes.clear()
	allies.mage.note_effect("mana", 50)
	allies.tank.effect_notes.clear()
	allies.tank.note_effect("guard", -40, 4.0)
	allies.dps.effect_notes.clear()
	allies.dps.apply_move_slow(0.5, 3.0)
	foes[1].effect_notes.clear()
	foes[1].apply_move_slow(0.6, 3.0)
	foes[2].effect_notes.clear()
	foes[2].note_effect("damage", -93)
	await _shot("mixed")
	quit(0)


func _clear(combat: Node) -> void:
	for who in combat.get_allies() + combat.get_enemies():
		who.effect_notes.clear()
		who._end_skill_cast()


func _shot(name: String) -> void:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, name])
	print("wrote ", name)
