extends SceneTree

## Hunt hits: skill damage lands on the drawn strike, effects draw above actors, numbers stay apart.
## godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_hunt_hit_feel.gd

var _failed := 0
var _combat: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.has_method("uses_hunt_hit_feel"):
			break
	_combat = current_scene
	## Hold every actor still; each check drives one of them by its own animation.
	for who in _combat.get_allies() + _combat.get_enemies():
		who.set_physics_process(false)
		who._end_skill_cast()
		who._skill_hits = {}
	await _combo()
	await _paused()
	await _swing_without_cast_art()
	await _area_and_bolt()
	await _caster_falls()
	await _target_falls()
	await _numbers()
	_shake_returns()
	_layers()
	await _levels()
	await _body_motion()
	await _fall()
	await _trail()
	await _looks_and_sounds()
	_other_modes()
	await _last_blow()
	print("=== HUNT HIT FEEL RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _ally(job: String):
	for a in _combat.get_allies():
		if a.job == job:
			return a
	return null


func _stage(job: String) -> Array:
	## One caster next to the first enemy; the other enemies stand far away.
	var who = _ally(job)
	var foes: Array = _combat.get_enemies()
	for i in foes.size():
		foes[i].hp_max = 100000.0
		foes[i].hp = 100000.0
		foes[i].global_position = Vector2(700, 300) if i == 0 else Vector2(200, 300 + i * 60)
	who._finish_attack_cycle()
	who.mp = who.mp_max
	who.clear_skill_cooldowns()
	who.global_position = Vector2(660, 300)
	return [who, foes[0], foes[1]]


## Casts, then returns the animation frame of every hit on `foe`.
func _cast(who, skill: String, foe, frames: int = 90) -> Array:
	var landed: Array = []
	var before: float = foe.hp
	who.cast_skill_now(skill, foe)
	if foe.hp < before:
		landed.append(-1)
	for i in frames:
		before = foe.hp
		await process_frame
		if foe.hp < before:
			landed.append(who._skill_cast.frame if who._skill_cast != null else who._sprite.frame)
	return landed


func _combo() -> void:
	var s := _stage("dps")
	_expect(await _cast(s[0], "SK_DPS_001", s[1]) == [2, 6, 10], "the three-hit combo lands on its three drawn slashes")
	_expect(not s[0]._is_attacking() and s[0]._skill_hits.is_empty(), "the combo ends clean")


func _paused() -> void:
	var s := _stage("dps")
	s[0].cast_skill_now("SK_DPS_001", s[1])
	var before: float = s[1].hp
	_combat.toggle_pause()
	for i in 90:
		s[0]._sync_anim_speed()
		await process_frame
	_expect(s[1].hp == before, "a pause holds the hits back")
	_combat.toggle_pause()
	s[0]._sync_anim_speed()
	for i in 90:
		await process_frame
	_expect(s[1].hp < before, "the hits land after the pause")


func _swing_without_cast_art() -> void:
	var s := _stage("dps")
	var dir: String = s[0].sprite_dir
	s[0].sprite_dir = "res://assets/sprites/characters/look_kits/none"
	_expect(await _cast(s[0], "SK_DPS_001", s[1]) == [1, 2, 3], "without cast art each hit takes its own swing frame")
	s[0].sprite_dir = dir


func _area_and_bolt() -> void:
	var s := _stage("mage")
	s[2].global_position = s[1].global_position + Vector2(40, 0)
	var other: float = s[2].hp
	_expect(await _cast(s[0], "SK_MAG_002", s[1]) == [7], "the fireball lands on its impact frame")
	_expect(s[2].hp < other, "the fireball reaches the foe beside the target")
	s = _stage("mage")
	await _cast(s[0], "SK_MAG_003", s[1])
	_expect(s[1]._move_slow_t > 0.0, "the ice bolt slows on impact")
	s = _stage("tank")
	s[0].cast_skill_now("SK_TNK_002", s[1])
	_expect(s[1]._taunt_target == s[0], "the taunt turns foes at once")
	for i in 90:
		await process_frame
	_expect(s[1].hp < 100000.0, "the taunt damage follows on the slam")


func _caster_falls() -> void:
	var s := _stage("dps")
	s[0].cast_skill_now("SK_DPS_003", s[1])
	s[0]._die()
	for i in 90:
		await process_frame
	_expect(s[1].hp == 100000.0, "a fallen caster deals no damage")
	s[0].reset_for_next_encounter()
	s[0].hp = s[0].hp_max
	s[0].set_physics_process(false)


func _target_falls() -> void:
	var s := _stage("dps")
	s[2].global_position = s[0].global_position + Vector2(0, 20)
	s[0].cast_skill_now("SK_DPS_003", s[1])
	s[1].is_dead = true
	for i in 90:
		await process_frame
	s[1].is_dead = false
	_expect(s[1].hp == 100000.0 and s[2].hp < 100000.0, "the nearest foe in reach takes the hit of a fallen target")
	s = _stage("dps")
	s[0].cast_skill_now("SK_DPS_003", s[1])
	s[1].is_dead = true
	for i in 90:
		await process_frame
	s[1].is_dead = false
	_expect(s[2].hp == 100000.0, "a foe out of reach is left alone")


func _numbers() -> void:
	var s := _stage("dps")
	for i in 60:
		await process_frame
	var foe = s[1]
	foe.take_damage(foe.atk * 50.0, s[0], {"heavy": true})
	foe.take_damage(1.0, s[0], {"crit": true})
	foe.take_damage(20.0, s[0], {})
	s[2].global_position = foe.global_position + Vector2(20, 4)
	s[2].take_damage(20.0, s[0], {})
	var nums := get_nodes_in_group("hunt_numbers")
	_expect(nums.size() == 4, "every hit shows a number")
	_expect(nums[0]._font_size == 19 and nums[1]._font_size == 22, "only a real critical gets the critical number")
	var apart := true
	for a in nums:
		for b in nums:
			if a != b and a._pop_rect.intersects(b._pop_rect):
				apart = false
	_expect(apart, "numbers do not cover each other")
	for i in 60:
		await process_frame
	_expect(get_nodes_in_group("hunt_numbers").is_empty(), "numbers go away")
	## An ally stands right where the number of a lower foe would go.
	foe.global_position = Vector2(700, 420)
	s[2].global_position = Vector2(200, 300)
	s[0].global_position = Vector2(700, 365)
	foe.take_damage(20.0, null, {})
	var num = get_nodes_in_group("hunt_numbers")[0]
	var at: Vector2 = num._pop_rect.get_center()
	_expect(at.distance_to(foe.global_position + num.POP_BODY) <= at.distance_to(s[0].global_position + num.POP_BODY), "a number stays nearer to its own actor")
	foe.global_position += Vector2(60, 0)
	await process_frame
	_expect(num._pop_rect.get_center().is_equal_approx(at + Vector2(60, 0)), "a number travels with its actor")
	for i in 60:
		await process_frame


func _shake_returns() -> void:
	var foe = _stage("dps")[1]
	var rest: Vector2 = foe._sprite.position
	for i in 6:
		foe._shake_hit(5.0)
		foe._shake_tween.custom_step(0.05)
	foe._shake_tween.custom_step(1.0)
	_expect(foe._sprite.position.is_equal_approx(rest), "repeated hits leave the sprite on its spot")


func _layers() -> void:
	var highest := 0
	for who in _combat.get_allies() + _combat.get_enemies():
		highest = maxi(highest, int(who.global_position.y))
	var s := _stage("dps")
	_expect(s[0]._fx_z(40) > maxi(highest, 1000) and CombatFx.HUNT_NUMBER_Z > s[0]._fx_z(60), "effects draw above actors, numbers above effects")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _levels() -> void:
	var s := _stage("dps")
	var seen: Array = []
	for hit in [{}, {"heavy": true}, {"crit": true}]:
		await _wait(60)
		_combat._shake_amp = 0.0
		_combat._hit_stop_t = 0.0
		s[1].take_damage(10.0, s[0], hit)
		seen.append([s[1]._feel._squash, _combat._shake_amp, _combat._hit_stop_t])
	_expect(seen[0][0] < seen[1][0] and seen[1][0] < seen[2][0], "the body gives way more to harder hits")
	_expect(seen[0][1] < seen[1][1] and seen[1][1] < seen[2][1], "the camera shakes more for harder hits")
	_expect(seen[0][2] == 0.0 and seen[1][2] < seen[2][2], "only hard hits stop the fight, criticals longer")
	await _wait(60)
	_combat._shake_amp = 0.0
	s[0].take_damage(1.0, s[1], {})
	_expect(_combat._shake_amp == 0.0, "light hits on the party leave the camera alone")
	_combat._shake_amp = 0.0
	s[1].take_damage(1.0, null, {"socket_dot": true})
	_expect(_combat._shake_amp == 0.0, "damage over time leaves the camera alone")


func _body_motion() -> void:
	var s := _stage("dps")
	await _wait(60)
	var foe = s[1]
	var body: Vector2 = foe._feel.global_position
	foe.take_damage(10.0, s[0], {"heavy": true})
	_expect(foe._feel.to_global(Vector2.ZERO).distance_to(body) < 1.0 or foe._feel._slide.length() > 5.0, "a knocked foe glides instead of jumping")
	await _wait(90)
	_expect(foe._feel.position.length() < 0.1 and foe._feel.scale.is_equal_approx(Vector2.ONE) and absf(foe._feel.rotation) < 0.001, "the body settles back on its feet")
	s = _stage("lord")
	await _wait(60)
	s[0]._atk_timer = 0.0
	s[0]._perform_attack(s[1])
	var back := 0.0
	var ahead := 0.0
	var at: Vector2 = s[0].global_position
	for i in 60:
		await process_frame
		back = minf(back, s[0]._feel._swing.x)
		ahead = maxf(ahead, s[0]._feel._swing.x)
	_expect(back < -2.0 and ahead > 6.0, "a swing pulls back, then lunges")
	_expect(s[0].global_position.distance_to(at) <= 5.5, "the lunge moves the picture, not the fighter")


func _fall() -> void:
	var s := _stage("dps")
	await _wait(60)
	var foe = s[2]
	foe.enemy_tier = "elite"
	foe._restore_sprite_tint()
	var painted = foe._sprite.material
	foe.hp = 1.0
	foe.global_position = s[0].global_position + Vector2(30, 0)
	foe.take_damage(50.0, s[0], {})
	var at: Vector2 = foe.global_position
	await _wait(5)
	_expect(foe._sprite.modulate.r >= 1.0, "a slain foe keeps the hit flash in the air")
	await _wait(60)
	_expect(foe._sprite.modulate.r < 0.7, "and dims on the ground")
	_expect(foe._sprite.material == painted and painted != foe._smooth_material(), "a slain elite keeps its grade color")
	_expect(foe._feel.position.x > 20.0 and absf(foe._feel.position.y) < 1.0 and foe.global_position == at, "a slain foe is thrown back and lands")
	var ally = s[0]
	ally._die()
	await _wait(60)
	_expect(absf(ally._feel.rotation) > 1.0, "a fallen ally lies down")
	ally.reset_for_next_encounter()
	ally.hp = ally.hp_max
	ally.set_physics_process(false)
	await _wait(3)
	_expect(ally._feel.position.length() < 0.1 and absf(ally._feel.rotation) < 0.001, "a revived ally stands again")


func _trail() -> void:
	var foe = _stage("dps")[1]
	await _wait(200)
	foe.hp_max = 100.0
	foe.hp = 100.0
	await _wait(2)
	foe.hp = 50.0
	await _wait(3)
	_expect(foe._feel._trail.visible and absf(foe._feel._trail.size.x / foe._hp_bar.size.x - 0.5) < 0.02, "the lost health stays on the bar for a moment")
	await _wait(90)
	_expect(not foe._feel._trail.visible, "then it drains away")


func _impacts() -> Array:
	## Impact pictures on the field right now, by folder name.
	var out: Array = []
	for who in _combat.get_allies() + _combat.get_enemies():
		for n in who._feel._overhead.get_children():
			if n is AnimatedSprite2D and not n.is_queued_for_deletion() and n.sprite_frames.has_animation("play"):
				var path: String = n.sprite_frames.get_frame_texture("play", 0).resource_path
				if path.contains("/hunt_"):
					out.append(path.get_base_dir().get_file().trim_prefix("hunt_"))
	return out


func _hit_by(who, foe, opts: Dictionary) -> Array:
	## [pictures, sounds] of one hit. The wait clears earlier pictures and the sound gap.
	await _wait(30)
	OS.delay_msec(130)
	foe.hp = foe.hp_max
	foe.take_damage(5.0, who, opts)
	return [_impacts(), root.get_node("/root/AudioManager").last_hunt_hit_ids.duplicate()]


func _looks_and_sounds() -> void:
	var s := _stage("dps")
	var foe = s[1]
	for row in [["dps", {}, "stab", "slash"], ["lord", {}, "blade", "slash"], ["tank", {}, "smash", "blunt"],
			["mage", {"magic": true}, "fire", "magic"], ["healer", {}, "light", "magic"], ["dps", {"ranged": true}, "pierce", "arrow"]]:
		var got: Array = await _hit_by(_ally(row[0]), foe, row[1])
		_expect(got[0] == [row[2]] and got[1].size() == 1 and got[1][0].begins_with("hit_" + row[3]), "%s %s shows %s and sounds %s" % [row[0], row[1], row[2], row[3]])
	var bite: Array = await _hit_by(foe, s[0], {})
	_expect(bite[0] == ["claw"] and bite[1][0].begins_with("hit_claw"), "a monster rakes")
	s[0].hp = s[0].hp_max
	var crit: Array = await _hit_by(s[0], foe, {"crit": true})
	_expect(crit[0] == ["stab", "crit"] and crit[1].size() == 2 and crit[1][1].begins_with("hit_crit"), "a critical adds its glint and accent")
	var drawn: Array = await _hit_by(s[0], foe, {"heavy": true, "drawn": true})
	_expect(drawn[0].is_empty() and drawn[1].size() == 1, "a blow drawn by the cast sounds, but is not drawn twice")
	s = _stage("mage")
	await _wait(30)
	s[0].cast_skill_now("SK_MAG_003", s[1])
	var seen := false
	for i in 90:
		await process_frame
		seen = seen or _impacts().has("ice")
	_expect(seen, "the ice bolt breaks on its target")
	var unset: Array = []
	var gs = root.get_node("/root/GameState")
	var boss_script = load("res://scripts/combat/boss_actor.gd")
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/combat/bosses.json")).bosses:
		var skills: Dictionary = gs.get_boss_def(row.id).get("skills", {})
		for id in skills:
			var kind := str(skills[id].get("kind", ""))
			if not kind in ["self_buff", "rally"] and boss_script.impact_look(id, kind, {}) == "arcane" \
					and not _combat.hit_feel.boss_skills.has(id.trim_prefix("SK_BOS_").trim_prefix("ELF_").trim_prefix("ORC_")):
				unset.append(id)
	_expect(unset.is_empty(), "every far-reaching boss skill has its own look %s" % str(unset))
	_expect(boss_script.impact_look("SK_BOS_ORC_V01_03", "aoe_near", _combat.hit_feel.boss_skills) == "ice", "the frost roar looks like frost")
	var audio = root.get_node("/root/AudioManager")
	var missing := 0
	for family in audio.HIT_SFX_TAKES:
		for take in int(audio.HIT_SFX_TAKES[family]):
			if not ResourceLoader.exists("res://assets/audio/sfx/hit/%s%d.wav" % [family, take + 1]):
				missing += 1
	_expect(missing == 0, "every take is on disk")


func _last_blow() -> void:
	var s := _stage("dps")
	await _wait(60)
	_combat._spawn_queue.clear()
	for foe in _combat.get_enemies():
		if not foe.is_dead:
			foe.hp = 1.0
			foe.take_damage(50.0, s[0], {"heavy": true})
	_expect(_combat.get_phase_name() == "victory" and Engine.time_scale < 1.0, "the last blow keeps its pause")
	await _wait(12)
	_expect(is_equal_approx(Engine.time_scale, 1.0), "the pause ends after the victory")
	var ui = _combat._ui
	_expect(_combat.is_battle_result_open() and (ui._result_card == null or not ui._result_card.visible), "the result card waits for the last fall")
	await _wait(60)
	_expect(ui._result_card != null and ui._result_card.visible, "then the result card opens")


func _other_modes() -> void:
	for path in ["res://scripts/ui/siege_screen.gd", "res://scripts/ui/siege_field.gd", "res://scripts/guildwar/guildwar_field.gd", "res://scripts/guildwar/guildwar_screen.gd"]:
		_expect(not FileAccess.get_file_as_string(path).contains("uses_hunt_hit_feel"), "%s keeps its own hits" % path.get_file())
