extends SceneTree

## Hunt screen with the buff list folded, open and full, 1920x1080.
## DISPLAY=:1 godot4 --path . --display-driver x11 --fixed-fps 60 -s res://scripts/core/capture_status_panel.gd

const OUT := "res://docs/reviews/status-panel/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel") and current_scene.get_enemies().size() >= 3:
			break
	var combat: Node = current_scene
	for i in 40:
		await process_frame
	var who := {}
	for a in combat.get_allies():
		who[a.job] = a
		a.clear_skill_cooldowns()
		a.set_physics_process(false)
	for e in combat.get_enemies():
		e.set_physics_process(false)
	who.lord.cast_skill_now("SK_LRD_001")
	who.tank.cast_skill_now("SK_TNK_001")
	who.tank.apply_move_slow(0.7, 2.0)
	who.dps.apply_aspd_slow(0.8, 2.0)
	who.dps._barrier = 66.0
	who.dps._barrier_t = 5.0
	await _save(combat, "folded")
	combat._ui._status_panel.toggle()
	await _save(combat, "open")
	for a in combat.get_allies():
		a.lord_aura = {"def": 0.06, "guard": 0.05}
		a.apply_move_slow(0.55, 3.0 + a.formation_slot)
	who.mage.apply_socket_dot(3.0, 4.0)
	who.mage.apply_stun(1.0)
	who.dps.apply_item_buff("item_invuln", 10.0, {"atk_bonus": 1.0, "invuln": true})
	who.healer.apply_socket_regen(0.01, 4.0)
	combat.select_ally(who.tank)
	await _save(combat, "full")
	quit(0)


func _save(combat: Node, tag: String) -> void:
	for i in 4:
		combat._ui.refresh()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OUT, tag])
	print("wrote ", tag)
