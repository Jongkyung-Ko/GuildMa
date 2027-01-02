extends SceneTree

## Hunt: the ring under a selected ally or focused enemy is flat, under the feet and centred on the body.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_select_ring.gd
## Alignment is measured from the pictures. This is not a visual review.

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.has_method("is_selected_ally") and current_scene.get_enemies().size() > 0:
			break
	var combat: Node = current_scene
	combat.set_process(false)
	var ally = combat.get_allies()[1]
	var foe = combat.get_enemies()[0]
	_expect(ally._ring_kind() == "" and foe._ring_kind() == "", "nobody wears a ring at first")
	combat.select_ally(ally)
	combat.set_focus_enemy(foe)
	_expect(ally._ring_kind() == "selected" and foe._ring_kind() == "focus", "the chosen ally and enemy do")
	combat.clear_selected_ally()
	combat.clear_focus_enemy()
	_expect(ally._ring_kind() == "" and foe._ring_kind() == "", "and lose it again")

	var bad: Array = []
	for who in combat.get_allies():
		_check(who, bad)
	var n := 0
	for e in combat.enemy_catalog.enemies:
		var who = combat._spawn_one_enemy(e, n)
		_check(who, bad)
		combat._enemies.erase(who)
		who.free()
		n += 1
	_expect(bad.is_empty(), "%d enemies and the party: centred both ways, feet inside %s" % [n, str(bad.slice(0, 8))])
	print("=== SELECT RING RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _check(who, bad: Array) -> void:
	var ring_script = load("res://scripts/combat/ground_ring.gd")
	for right in [true, false]:
		who._face_right = right
		who._apply_facing()
		var ring: Rect2 = ring_script.shape(who)
		## The picture's own box as it is drawn, without the ring's code.
		var sprite: AnimatedSprite2D = who._sprite
		var tex := sprite.sprite_frames.get_frame_texture("idle", 0)
		var used := Rect2(tex.get_image().get_used_rect())
		if sprite.flip_h:
			used.position.x = tex.get_size().x - used.end.x
		if sprite.centered:
			used.position -= tex.get_size() * 0.5
		used.position += who._shake_base
		var body: Rect2 = who._visual_root.transform * used
		var off := absf(ring.get_center().x - body.get_center().x) / body.size.x
		var flat := ring.size.y < ring.size.x * 0.5
		var feet := body.end.y > ring.get_center().y and body.end.y < ring.end.y
		if off > 0.17 or not flat or not feet:
			bad.append("%s %.2f" % [who.display_name, off])
