extends SceneTree

## Every fighter keeps the smooth outline material through tints, party buffs, skill casts and death.
## godot4 --headless --path . -s res://scripts/core/validate_smooth_sprites.gd

var _fails := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	print("OK: " if ok else "FAIL: ", what)
	if not ok:
		_fails += 1


func _smooth(sprite: CanvasItem) -> bool:
	var mat := sprite.material as ShaderMaterial
	return mat != null and mat.shader.code.contains("smooth_sprite_fragment") \
		and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").new_game()
	var router: Node = root.get_node("/root/SceneRouter")
	for place in ["hunt", "boss"]:
		if place == "hunt":
			router.go_hunt("beginner_forest", true)
		else:
			router.go_dungeon_combat("shadow_crypt", 5)
			await process_frame
		for i in 80:
			await process_frame
			if current_scene != null and current_scene.has_method("get_enemies") and not current_scene.get_enemies().is_empty():
				break
		current_scene.toggle_pause()
		for u in current_scene.get_allies() + current_scene.get_enemies():
			_check(_smooth(u.get("_sprite")), "%s %s" % [place, u.display_name])
			var frames: SpriteFrames = u.get("_sprite").sprite_frames
			for anim in frames.get_animation_names():
				for i in frames.get_frame_count(anim):
					if frames.get_frame_texture(anim, i) is AtlasTexture:
						_check(false, "%s %s is cut from a sheet; the shader needs sheet_cell" % [u.display_name, anim])

	var lord: Node = current_scene.get_allies()[0]
	lord._buffs.append({"id": "item_atk_x2", "t": 10.0})
	lord._sync_party_buff_fx()
	_check(lord.party_item_buff_sparkle_active() and _smooth(lord._sprite), "party buff")
	lord._buffs.clear()
	lord._sync_party_buff_fx()
	_check(not lord.party_item_buff_sparkle_active() and _smooth(lord._sprite), "party buff over")

	var enemy: Node = current_scene.get_enemies()[0]
	enemy.enemy_tier = "elite"
	enemy._restore_sprite_tint()
	_check(_smooth(enemy._sprite), "elite tint")

	var casts := 0
	for u in current_scene.get_allies():
		for id in ["SK_LRD_001", "SK_TNK_001", "SK_DPS_001", "SK_HLR_001", "SK_MAG_001"]:
			if not u._begin_skill_cast(id):
				continue
			casts += 1
			var part := u._skill_cast.sprite_frames.get_frame_texture("play", 0) as AtlasTexture
			var cell: Vector2 = u._skill_cast.material.get_shader_parameter("sheet_cell")
			if not _smooth(u._skill_cast) or cell != (part.region.size if part != null else Vector2.ZERO):
				_check(false, "%s casts %s" % [u.display_name, id])
			u._end_skill_cast()
	_check(casts > 0, "%d skill casts" % casts)
	lord.take_damage(999999.0, null, {})
	_check(_smooth(lord._sprite), "fallen")
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL")
	quit(0 if _fails == 0 else 1)
