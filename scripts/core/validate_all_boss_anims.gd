extends SceneTree

## All boss anim packs: Fenrir timing for attack / hit / death. Not a visual PASS.
## godot4 --headless --path . -s res://scripts/core/validate_all_boss_anims.gd

const BOSSES := [
	"fenrir", "malkav", "malachi", "gorgon", "lilith", "bone_golem",
	"behemoth", "vorak", "volcano_warden", "morgana", "demon_king",
]

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== ALL BOSS ANIM RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== ALL BOSS ANIM VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.new_game()
	if not FileAccess.file_exists("res://data/combat/boss_animation_manifests.json"):
		_fail("boss_animation_manifests.json missing")
	else:
		_pass("boss_animation_manifests.json present")
	_check_packs()
	_check_clones()
	await _check_runtime()
	_finish()


func _root_dir(bid: String) -> String:
	return "res://assets/sprites/monsters/bosses/%s" % bid


func _file_ok(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


func _check_packs() -> void:
	for bid in BOSSES:
		var root_dir := _root_dir(bid)
		if not _file_ok(root_dir + "/idle.png"):
			_fail("%s idle.png missing" % bid)
			continue
		if not SpriteFactory.has_boss_anim_pack(bid):
			_fail("has_boss_anim_pack(%s) false" % bid)
			continue
		var missing := false
		for anim in ["attack", "hit", "death"]:
			for i in range(4):
				var p := "%s/%s/%s_%02d.png" % [root_dir, anim, anim, i]
				if not _file_ok(p):
					_fail("missing %s" % p)
					missing = true
		if missing:
			continue
		var sf: SpriteFrames = SpriteFactory.enemy_frames("bosses/%s" % bid)
		if sf.get_frame_count("idle") < 1:
			_fail("%s idle frames empty" % bid)
		for anim in ["attack", "hit", "death"]:
			if sf.get_frame_count(anim) != 4:
				_fail("%s %s frames %d != 4" % [bid, anim, sf.get_frame_count(anim)])
			if sf.get_animation_loop(anim):
				_fail("%s %s must be non-loop" % [bid, anim])
		if sf.get_animation_speed("attack") != 8.0:
			_fail("%s attack fps %.1f != 8" % [bid, sf.get_animation_speed("attack")])
		if sf.get_animation_speed("hit") != 10.0:
			_fail("%s hit fps %.1f != 10" % [bid, sf.get_animation_speed("hit")])
		if sf.get_animation_speed("death") != 6.0:
			_fail("%s death fps %.1f != 6" % [bid, sf.get_animation_speed("death")])
		var active := SpriteFactory.attack_active_frame_for_enemy("bosses/%s" % bid)
		if active != 2:
			_fail("%s attack hitframe %d != 2" % [bid, active])
		else:
			_pass("%s attack/hit/death pack ready" % bid)
	# Existing walk / skill packs must stay.
	var golem: SpriteFrames = SpriteFactory.enemy_frames("bosses/bone_golem")
	if golem.get_frame_count("walk") != 4 or not golem.get_animation_loop("walk"):
		_fail("bone_golem walk pack changed")
	else:
		_pass("bone_golem walk stays 4-frame loop")
	var king: SpriteFrames = SpriteFactory.enemy_frames("bosses/demon_king")
	if king.get_frame_count("walk") != 4 or king.get_frame_count("skill") != 4:
		_fail("demon_king walk/skill pack changed")
	elif king.get_animation_loop("skill"):
		_fail("demon_king skill must stay non-loop")
	else:
		_pass("demon_king walk and skill packs kept")
	# Regional Fenrir aliases reuse the same pack.
	for alias in ["elf_fenrir", "orc_fenrir", "boss_fenrir"]:
		if not SpriteFactory.has_boss_anim_pack(alias):
			_fail("alias %s lost Fenrir pack" % alias)
		else:
			var asf: SpriteFrames = SpriteFactory.enemy_frames(alias)
			if asf.get_frame_count("attack") != 4 or asf.get_frame_count("death") != 4:
				_fail("alias %s frames incomplete" % alias)
			else:
				_pass("alias %s uses Fenrir pack" % alias)


func _md5(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(f.get_buffer(f.get_length()))
	return ctx.finish().hex_encode()


func _check_clones() -> void:
	var same := true
	for anim in ["attack", "hit", "death"]:
		for i in range(4):
			var a := "res://assets/sprites/monsters/bosses/vorak/%s/%s_%02d.png" % [anim, anim, i]
			var b := "res://assets/sprites/monsters/bosses/volcano_warden/%s/%s_%02d.png" % [anim, anim, i]
			if _md5(a) == "" or _md5(a) != _md5(b):
				_fail("volcano_warden %s_%02d does not match vorak" % [anim, i])
				same = false
	if same:
		_pass("volcano_warden pack matches vorak")


func _clear_combat_metas() -> void:
	for key in [
		"hunt_id", "combat_hunt_id", "dungeon_id", "special_encounter_id",
		"mission_quest_id", "siege_castle_id", "siege_boss_id",
	]:
		root.set_meta(key, "")
	root.set_meta("dungeon_floor", 0)


func _spawn_boss(bid: String) -> Node:
	_clear_combat_metas()
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_boss_id", bid)
	root.set_meta("castle_id", "eldria")
	root.set_meta("combat_hunt_id", "siege_eldria_%s" % bid)
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	await process_frame
	await process_frame
	await process_frame
	var boss = combat.get_active_boss() if combat.has_method("get_active_boss") else null
	if boss == null:
		_fail("no boss spawned for %s" % bid)
		combat.queue_free()
		await process_frame
		return null
	return combat


func _check_runtime() -> void:
	for bid in BOSSES:
		var combat: Node = await _spawn_boss(bid)
		if combat == null:
			continue
		var boss = combat.get_active_boss()
		if str(boss.get("boss_id")) != bid and str(boss.enemy_kind) != "bosses/%s" % bid:
			# enemy_kind is the sprite path; boss_id should match.
			if str(boss.get("boss_id")) != bid:
				_fail("%s runtime boss_id=%s kind=%s" % [bid, boss.get("boss_id"), boss.enemy_kind])
		if boss._sprite == null or boss._sprite.sprite_frames == null:
			_fail("%s runtime sprite frames missing" % bid)
			combat.queue_free()
			await process_frame
			continue
		var sf: SpriteFrames = boss._sprite.sprite_frames
		if sf.get_frame_count("attack") != 4 or sf.get_frame_count("hit") != 4 or sf.get_frame_count("death") != 4:
			_fail("%s runtime frames attack=%d hit=%d death=%d" % [
				bid, sf.get_frame_count("attack"), sf.get_frame_count("hit"), sf.get_frame_count("death")
			])
		elif int(boss._attack_active_idx) != 2:
			_fail("%s runtime hitframe %d != 2" % [bid, int(boss._attack_active_idx)])
		else:
			_pass("%s runtime pack attack/hit/death=4 hitframe=2" % bid)

		var ally = null
		for a in combat.get_allies():
			if a and not a.is_dead:
				ally = a
				break
		if ally == null:
			_fail("%s no ally for hit/death cycle" % bid)
			combat.queue_free()
			await process_frame
			continue

		boss.hp = maxf(float(boss.hp), 400.0)
		boss.take_damage(4.0, ally, {})
		if boss.get_anim_state_name() != "HIT":
			_fail("%s expected HIT, got %s" % [bid, boss.get_anim_state_name()])
		elif str(boss._sprite.animation) != "hit":
			_fail("%s HIT anim=%s" % [bid, boss._sprite.animation])
		elif sf.get_frame_count("hit") != 4:
			_fail("%s hit frames dropped at runtime" % bid)
		else:
			_pass("%s entered HIT on 4-frame pack" % bid)

		boss.take_damage(999999.0, ally, {"heavy": true})
		if not boss.is_dead:
			_fail("%s not dead after lethal" % bid)
		elif str(boss._sprite.animation) != "death":
			_fail("%s death anim=%s" % [bid, boss._sprite.animation])
		else:
			_pass("%s death plays 4-frame pack" % bid)

		combat.queue_free()
		await process_frame
		await process_frame
	_clear_combat_metas()
