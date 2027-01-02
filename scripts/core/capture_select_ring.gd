extends SceneTree

## Selected and focused rings in the hunt: every ally and foe in turn, facing both ways.
## DISPLAY=:1 godot4 --path . --display-driver x11 --fixed-fps 60 -s res://scripts/core/capture_select_ring.gd

const MOBS := ["wolf", "slime", "boar", "skeleton", "field_rat_pack", "forest_goblin", "flame_lizard", "storm_wyvern", "ancient_war_golem", "abyss_priest", "black_iron_orc", "shell_warrior"]
const BOSSES := ["boss_fenrir", "boss_gorgon", "boss_behemoth"]
const OUT := "res://docs/reviews/select-ring/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("RING_OUT")
	if out == "":
		out = ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.has_method("is_selected_ally") and current_scene.get_enemies().size() >= 3:
			break
	var combat: Node = current_scene
	await _play(combat, out)
	await _sheet(combat, out)
	quit(0)


func _play(combat: Node, out: String) -> void:
	## As in play: one ally selected, one foe focused.
	for i in 60:
		await process_frame
	combat.select_ally(combat.get_allies()[1])
	combat.set_focus_enemy(combat.get_enemies()[0])
	for i in 20:
		await process_frame
	await _save(out + "/play.png")


## Marks everyone at once; the game itself marks one ally and one enemy.
class Marker extends Node:
	func is_focus_target(who) -> bool:
		return who.team == 1

	func is_selected_ally(_who) -> bool:
		return true


func _sheet(combat: Node, out: String) -> void:
	## Small foes, then bosses, each page facing right and left.
	var marker := Marker.new()
	root.add_child(marker)
	combat.set_process(false)
	for child in combat.find_children("*", "", true, false):
		if child.get_script() != null and child.get_script().resource_path.ends_with("speech_bubble.gd"):
			child.queue_free()
	var allies: Array = combat.get_allies()
	var by_id := {}
	for e in combat.enemy_catalog.enemies:
		by_id[str(e.id)] = e
	for page in [["mobs", MOBS], ["bosses", BOSSES]]:
		for e in combat._enemies:
			e.queue_free()
		combat._enemies.clear()
		for id in page[1]:
			combat._spawn_one_enemy(by_id[id], combat._enemies.size())
		for i in 30: ## Let running skills and numbers end.
			for who in allies + combat._enemies:
				_still(who)
			await process_frame
		for i in allies.size():
			allies[i].global_position = Vector2(230 + i * 130, 260)
		for i in combat._enemies.size():
			combat._enemies[i].global_position = Vector2(230 + i % 6 * 110, 380 + i / 6 * 110) if page[0] == "mobs" else Vector2(290 + i * 210, 500)
		for who in allies + combat._enemies:
			who._manager = marker
		for face in ["right", "left"]:
			for who in allies + combat._enemies:
				who._face_right = face == "right"
				who._apply_facing()
				who.queue_redraw()
			for f in 3:
				await process_frame
			await _save("%s/%s_%s.png" % [out, page[0], face])
		for who in allies:
			who._manager = combat


func _still(who) -> void:
	who.set_physics_process(false)
	who._finish_attack_cycle()
	who._end_skill_cast()
	who._barrier = 0.0
	who._set_anim_state(0)
	who._play_anim("idle")
	who._restore_sprite_tint()


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("wrote ", path.get_file())
