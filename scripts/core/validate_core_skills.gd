extends SceneTree

## Core skill catalog, magic defense, and post-battle MP restore.
## godot4 --headless --path . -s res://scripts/core/validate_core_skills.gd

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
	print("=== CORE SKILLS RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== CORE SKILLS VALIDATION ===")
	_check_catalog()
	_check_formulas()
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.new_game()
	_check_roster(gs)
	_check_actors(gs)
	_finish()


func _check_catalog() -> void:
	if SkillCatalog.all_ids().size() != 15:
		_fail("expected 15 skills, got %d" % SkillCatalog.all_ids().size())
	else:
		_pass("15 core skills")
	for job in ["lord", "tank", "dps", "healer", "mage"]:
		var kit: Array = SkillCatalog.job_kit(job)
		if kit.size() != 3:
			_fail("%s kit size %d" % [job, kit.size()])
		else:
			_pass("%s kit %s" % [job, ", ".join(kit)])
	if SkillCatalog.display_name("SK_MAG_001") != "마력탄":
		_fail("display name")
	elif SkillCatalog.resolve_id("마력탄") != "SK_MAG_001":
		_fail("name resolves to id")
	else:
		_pass("id and name resolve")


func _check_formulas() -> void:
	var bolt := SkillCatalog.get_skill("SK_MAG_001")
	var magic_hits: Array = SkillCatalog.strike_amounts(bolt, 10.0, 30.0, 0.0, 40.0, 1.0, 0.5)
	if magic_hits.size() != 1 or not is_equal_approx(float(magic_hits[0]), 19.0):
		_fail("magic bolt should use MDEF, got %s" % str(magic_hits))
	else:
		_pass("마력탄 mitigated by MDEF (19)")
	var slash := SkillCatalog.get_skill("SK_DPS_001")
	var phys: Array = SkillCatalog.strike_amounts(slash, 40.0, 0.0, 10.0, 100.0, 1.0, 0.5)
	if phys.size() != 3 or not is_equal_approx(float(phys[0]), 17.0):
		_fail("physical multi-hit should use DEF, got %s" % str(phys))
	else:
		_pass("연속 베기 3 hits use DEF (17)")
	var finisher := SkillCatalog.get_skill("SK_DPS_003")
	var exec_low: Array = SkillCatalog.strike_amounts(finisher, 10.0, 0.0, 0.0, 0.0, 0.3, 0.5)
	var exec_high: Array = SkillCatalog.strike_amounts(finisher, 10.0, 0.0, 0.0, 0.0, 0.5, 0.5)
	if not is_equal_approx(float(exec_low[0]), 26.0) or not is_equal_approx(float(exec_high[0]), 20.0):
		_fail("execute coeffs %s / %s" % [str(exec_low), str(exec_high)])
	else:
		_pass("일섬 2.0 / 2.6")
	var charge := SkillCatalog.get_skill("SK_LRD_003")
	var mixed: Array = SkillCatalog.strike_amounts(charge, 10.0, 10.0, 0.0, 0.0, 1.0, 0.5)
	if mixed.is_empty() or not is_equal_approx(float(mixed[0]), 20.0):
		_fail("charge split damage %s" % str(mixed))
	else:
		_pass("돌격 ATK+MATK split (20)")
	if not is_equal_approx(SkillCatalog.restored_mp(40.0, 100.0), 55.0):
		_fail("mp restore 40/100")
	elif not is_equal_approx(SkillCatalog.restored_mp(90.0, 100.0), 100.0):
		_fail("mp restore clamps at max")
	else:
		_pass("battle MP restore is 15% of max")


func _check_roster(gs: Node) -> void:
	var lord: Dictionary = gs.get_member_by_id("m_lord")
	var skills: Array = lord.get("skills", [])
	if skills.size() != 3 or str(skills[0]) != "SK_LRD_001":
		_fail("lord skills %s" % str(skills))
	else:
		_pass("lord stores skill ids")
	var back: float = gs.restore_mp_after_battle("m_lord", 40.0, 80.0)
	if not is_equal_approx(back, 52.0) or not is_equal_approx(float(lord.get("mp", -1)), 52.0):
		_fail("saved mp %s member %s" % [back, lord.get("mp", null)])
	else:
		_pass("battle end writes member MP")


func _check_actors(gs: Node) -> void:
	var host := Node.new()
	host.name = "SkillTest"
	root.add_child(host)
	var mgr := Node.new()
	mgr.set_script(load("res://scripts/core/validate_core_skills_manager.gd"))
	host.add_child(mgr)
	var tank := CombatCharacter.new()
	var enemy := CombatCharacter.new()
	host.add_child(tank)
	host.add_child(enemy)
	tank.bind_manager(mgr)
	enemy.bind_manager(mgr)
	mgr.allies = [tank]
	mgr.enemies = [enemy]
	var member: Dictionary = gs.get_member_by_id("m_tank")
	tank.setup_from_member(member, {})
	tank.set_physics_process(false)
	tank.global_position = Vector2(100, 100)
	enemy.setup_from_enemy({
		"id": "dummy",
		"name": "허수아비",
		"hp": 500,
		"atk": 5,
		"def": 0,
		"mdef": 40,
		"tier": "boss_hunt",
		"boss_id": "test_boss",
	})
	enemy.set_physics_process(false)
	enemy.global_position = Vector2(140, 100)
	tank.attack_range = 80.0
	if not is_equal_approx(enemy.cc_duration_mult, 0.3):
		_fail("boss cc mult %s" % enemy.cc_duration_mult)
	else:
		_pass("boss control duration is 30%")
	var mp_before := tank.mp
	if not tank.cast_skill_now("SK_TNK_001"):
		_fail("방패 막기 did not cast")
	elif tank.mp >= mp_before:
		_fail("방패 막기 did not spend MP")
	elif not is_equal_approx(tank._damage_taken_mult, 0.6):
		_fail("guard DR %s" % tank._damage_taken_mult)
	else:
		var hp_before := tank.hp
		tank.take_damage(100.0, enemy, {})
		var lost := hp_before - tank.hp
		if not is_equal_approx(lost, 60.0):
			_fail("guarded hit lost %s" % lost)
		else:
			_pass("방패 막기 spends MP and cuts damage to 60%")
	enemy.apply_taunt(tank, 5.0)
	if not is_equal_approx(enemy._taunt_t, 1.5):
		_fail("boss taunt time %s" % enemy._taunt_t)
	elif enemy._find_target() != tank:
		_fail("taunt did not retarget")
	else:
		_pass("boss taunt lasts 1.5s and retargets")
	var mage := CombatCharacter.new()
	host.add_child(mage)
	mage.bind_manager(mgr)
	mgr.allies = [mage]
	var mage_member: Dictionary = gs.get_member_by_id("m_mage")
	mage.setup_from_member(mage_member, {})
	mage.set_physics_process(false)
	mage.matk = 30.0
	mage.commit_base_stats()
	mage.mp = mage.mp_max
	mage.attack_range = 200.0
	mage.global_position = Vector2(100, 100)
	enemy.hp = enemy.hp_max
	enemy.defense = 0.0
	enemy.mdef = 40.0
	enemy.commit_base_stats()
	var foe_hp := enemy.hp
	if not mage.cast_skill_now("SK_MAG_001", enemy):
		_fail("마력탄 did not cast")
	else:
		var dealt := foe_hp - enemy.hp
		if not is_equal_approx(dealt, 19.0):
			_fail("마력탄 dealt %s, want 19" % dealt)
		else:
			_pass("마력탄 in combat uses MDEF")
		if not bool(mage.get("_skill_cast_active")):
			_fail("mage skill cast overlay missing")
		else:
			var mage_cast := mage.get("_skill_cast") as AnimatedSprite2D
			if mage_cast == null or mage_cast.sprite_frames == null \
					or mage_cast.sprite_frames.get_frame_count(&"play") < 12:
				_fail("mage cast frame count")
			else:
				_pass("mage hunt cast plays 12 frames")
	# Lead tank cast uses shared SK_TNK frames.
	tank.mp = tank.mp_max
	tank.clear_skill_cooldowns()
	if not tank.cast_skill_now("SK_TNK_002", enemy):
		_fail("도발 did not cast for lead overlay check")
	elif not bool(tank.get("_skill_cast_active")):
		_fail("lead tank skill cast overlay missing")
	else:
		var lead_cast := tank.get("_skill_cast") as AnimatedSprite2D
		var lead_tex: Texture2D = null
		if lead_cast != null and lead_cast.sprite_frames != null:
			lead_tex = lead_cast.sprite_frames.get_frame_texture(&"play", 0)
		var lead_path := _art_path(lead_tex)
		if lead_path.get_file() == "SK_TNK_002.png" or (lead_path.contains("/frames/SK_TNK_002/") and not lead_path.contains("/members/")):
			_pass("lead tank cast uses shared frames")
		else:
			_fail("lead tank cast path %s" % lead_path)
	# Bench tank cast uses member-specific frames.
	var bram := CombatCharacter.new()
	host.add_child(bram)
	bram.bind_manager(mgr)
	mgr.allies = [bram]
	var bram_member: Dictionary = gs.get_member_by_id("m_bram")
	bram.setup_from_member(bram_member, {})
	bram.set_physics_process(false)
	bram.global_position = Vector2(100, 140)
	bram.mp = bram.mp_max
	if not bram.cast_skill_now("SK_TNK_001", enemy):
		_fail("브람 방패 막기 did not cast")
	elif not bool(bram.get("_skill_cast_active")):
		_fail("bench tank skill cast overlay missing")
	else:
		var bench_cast := bram.get("_skill_cast") as AnimatedSprite2D
		var bench_tex: Texture2D = null
		if bench_cast != null and bench_cast.sprite_frames != null:
			bench_tex = bench_cast.sprite_frames.get_frame_texture(&"play", 0)
		var bench_path := _art_path(bench_tex)
		if bench_path.contains("tank_bram") and bench_cast.sprite_frames.get_frame_count(&"play") >= 12:
			_pass("bench tank cast uses own frames")
		else:
			_fail("bench tank cast path %s" % bench_path)
	host.queue_free()


## Combat casts are cut from a sheet, so the file name is on the atlas.
func _art_path(tex: Texture2D) -> String:
	if tex is AtlasTexture and (tex as AtlasTexture).atlas != null:
		return (tex as AtlasTexture).atlas.resource_path
	return tex.resource_path if tex != null else ""
