extends SceneTree

## Headless check: party buffs, bombs, and summons work in hunt / dungeon / mission.
## godot4 --path . --headless -s res://scripts/core/validate_party_combat_items.gd

const ITEMS := [
	"party_invuln", "party_atk_x2", "party_def_x2",
	"bomb_low", "bomb_mid", "bomb_high",
	"bot_mage", "bot_healer", "bot_archer",
	"summon_dragon", "summon_golem", "summon_goblin",
	"summon_demon_king", "summon_behemoth",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	for item_id in ITEMS:
		var item: Dictionary = gs.get_item(item_id)
		if item.is_empty() or str(item.get("icon", "")) == "":
			_fail("missing catalog %s" % item_id)
			return
		if not FileAccess.file_exists(str(item.get("icon", ""))):
			_fail("missing icon %s" % item_id)
			return
		gs.add_item(item_id, 2)
	if not FileAccess.file_exists("res://assets/sprites/monsters/summon_dragon/idle.png"):
		_fail("missing dragon sprite")
		return
	if not SpriteFactory.has_boss_anim_pack("bone_golem"):
		_fail("golem missing walk/attack pack")
		return
	var golem_frames: SpriteFrames = SpriteFactory.enemy_frames("bone_golem")
	if golem_frames.get_frame_count("walk") < 4 or golem_frames.get_frame_count("attack") < 4:
		_fail("golem walk/attack frames %d/%d" % [golem_frames.get_frame_count("walk"), golem_frames.get_frame_count("attack")])
		return

	# Test combat must refuse the new field items.
	sr.go_combat()
	var combat: Node = await _wait_combat()
	if combat == null:
		_fail("no test combat")
		return
	var blocked: Dictionary = combat.use_combat_item("party_invuln")
	if bool(blocked.get("ok", false)) or int(gs.inventory_qty("party_invuln")) != 2:
		_fail("test combat spent party item %s" % str(blocked))
		return

	if not await _check_mode(sr, gs, "hunt"):
		return
	if not await _check_mode(sr, gs, "dungeon"):
		return
	if not await _check_mode(sr, gs, "mission"):
		return
	if not await _check_siege_combat(sr, gs):
		return
	if not _check_world_summon_shop(gs):
		return
	if not await _check_world_summon_and_tint(sr, gs):
		return
	print("PASS party combat items hunt/dungeon/mission/siege")
	quit(0)


func _shop_has(gs: Node, item_id: String) -> bool:
	for it in gs.shop_items_by_category("consumable"):
		if str(it.get("id", "")) == item_id:
			return true
	return false


func _check_world_summon_shop(gs: Node) -> bool:
	gs.new_game()
	var elf: Dictionary = gs.get_item("elf_summon_goblin")
	var orc: Dictionary = gs.get_item("orc_summon_dragon")
	if int(elf.get("summon_hp", 0)) != 173 or int(elf.get("summon_atk", 0)) != 27 or int(elf.get("price", 0)) != 1600:
		_fail("elf goblin stats %s" % str(elf))
		return false
	if str(elf.get("name", "")) != "달빛 고블린 소환" or str(elf.get("summon_kind", "")) != "summon_goblin":
		_fail("elf goblin name/kind")
		return false
	if int(orc.get("summon_hp", 0)) != 432 or int(orc.get("price", 0)) != 8400 or str(orc.get("name", "")) != "잿불 드래곤 소환":
		_fail("orc dragon stats %s" % str(orc))
		return false
	root.set_meta("village_town_id", "elderwood")
	if not _shop_has(gs, "summon_goblin") or _shop_has(gs, "elf_summon_goblin") or _shop_has(gs, "orc_summon_goblin"):
		_fail("human shop summon filter")
		return false
	root.set_meta("village_town_id", "silvaren")
	if _shop_has(gs, "summon_goblin") or not _shop_has(gs, "elf_summon_goblin") or _shop_has(gs, "orc_summon_goblin"):
		_fail("elf shop summon filter")
		return false
	root.set_meta("village_town_id", "bloodbanner")
	if _shop_has(gs, "summon_goblin") or _shop_has(gs, "elf_summon_goblin") or not _shop_has(gs, "orc_summon_goblin"):
		_fail("orc shop summon filter")
		return false
	root.set_meta("village_town_id", "elderwood")
	print("OK world summon shop")
	return true


func _check_world_summon_and_tint(sr: Node, gs: Node) -> bool:
	gs.new_game()
	gs.add_item("summon_goblin", 1)
	gs.add_item("elf_summon_goblin", 1)
	gs.add_item("elf_summon_dragon", 1)
	sr.go_hunt("elf_beginner_forest", true)
	var combat: Node = await _wait_combat()
	if combat == null or not bool(combat.is_hunt_combat()):
		_fail("elf hunt missing")
		return false
	var goblin: Dictionary = combat.use_combat_item("summon_goblin")
	if not bool(goblin.get("ok", false)):
		_fail("human goblin in elf hunt %s" % str(goblin))
		return false
	var again: Dictionary = combat.use_combat_item("elf_summon_goblin")
	if bool(again.get("ok", false)) or int(gs.inventory_qty("elf_summon_goblin")) != 1:
		_fail("same role summon should refuse across worlds %s" % str(again))
		return false
	var dragon: Dictionary = combat.use_combat_item("elf_summon_dragon")
	if not bool(dragon.get("ok", false)):
		_fail("elf dragon %s" % str(dragon))
		return false
	var dragon_hp := -1.0
	for a in combat.get_allies():
		if a != null and is_instance_valid(a) and str(a.get("summon_item_id")) == "elf_summon_dragon":
			dragon_hp = float(a.hp_max)
			if str(a.get("summon_kind")) != "summon_dragon":
				_fail("elf dragon kind %s" % str(a.get("summon_kind")))
				return false
	if absf(dragon_hp - 432.0) > 0.5:
		_fail("elf dragon hp %.1f" % dragon_hp)
		return false
	var EnemyScript: Script = load("res://scripts/combat/enemy_base.gd")
	var normal: Node = EnemyScript.new()
	var elite: Node = EnemyScript.new()
	var enhanced: Node = EnemyScript.new()
	root.add_child(normal)
	root.add_child(elite)
	root.add_child(enhanced)
	normal.setup_from_enemy({"id": "elf_forest_goblin", "name": "숲 정령", "sprite": "goblin", "tier": "normal", "hp": 100, "atk": 10, "def": 4})
	elite.setup_from_enemy({"id": "elite_elf_forest_goblin", "name": "엘리트 숲 정령", "sprite": "goblin", "tier": "elite", "hp": 100, "atk": 10, "def": 4})
	enhanced.setup_from_enemy({"id": "elf_forest_goblin", "name": "숲 정령(강화)", "sprite": "goblin", "tier": "enhanced", "hp": 100, "atk": 10, "def": 4})
	var nt: Color = normal._enemy_tint
	var et: Color = elite._enemy_tint
	var ht: Color = enhanced._enemy_tint
	normal.queue_free()
	elite.queue_free()
	enhanced.queue_free()
	if nt.is_equal_approx(Color(1, 1, 1, 1)) == false:
		_fail("normal tint %s" % str(nt))
		return false
	if et.is_equal_approx(nt) or ht.is_equal_approx(nt) or et.is_equal_approx(ht):
		_fail("grade tints not distinct n=%s e=%s h=%s" % [str(nt), str(et), str(ht)])
		return false
	var live_elite := false
	var live_normal := false
	for e in combat.get_enemies():
		if e == null or not is_instance_valid(e):
			continue
		if str(e.enemy_tier) == "elite":
			live_elite = true
			if Color(e._enemy_tint).is_equal_approx(Color(1, 1, 1, 1)):
				_fail("live elite kept normal tint")
				return false
		elif str(e.enemy_tier) == "normal":
			live_normal = true
	if not live_normal:
		_fail("elf hunt spawned no normal monster")
		return false
	print("OK world summon and tint elite_live=%s" % str(live_elite))
	return true


func _check_mode(sr: Node, gs: Node, mode: String) -> bool:
	gs.new_game()
	for item_id in ITEMS:
		gs.add_item(item_id, 2)
	match mode:
		"hunt":
			sr.go_hunt("beginner_forest", true)
		"dungeon":
			sr.go_dungeon("shadow_crypt")
		"mission":
			if not bool(gs.accept_quest("q_exterminate")):
				_fail("mission accept failed")
				return false
			var gate: Dictionary = sr.go_mission("q_exterminate")
			if not bool(gate.get("ok", false)):
				_fail("mission start %s" % str(gate))
				return false
		_:
			_fail("bad mode")
			return false
	var combat: Node = await _wait_combat()
	if combat == null:
		_fail("%s combat missing" % mode)
		return false
	if str(combat.get_phase_name()) != "fighting":
		# Cleared rooms can open already victorious; still require the mode flag.
		pass
	var mode_ok := false
	match mode:
		"hunt":
			mode_ok = bool(combat.is_hunt_combat())
		"dungeon":
			mode_ok = bool(combat.is_dungeon_combat())
		"mission":
			mode_ok = bool(combat.is_mission_combat())
	if not mode_ok:
		_fail("%s mode flag" % mode)
		return false
	if str(combat.get_phase_name()) != "fighting":
		_fail("%s not fighting (%s)" % [mode, combat.get_phase_name()])
		return false

	var allies: Array = combat.get_allies()
	if allies.is_empty():
		_fail("%s no allies" % mode)
		return false
	var ally: Node = allies[0]
	var atk_before := float(ally.atk)
	var used_inv: Dictionary = combat.use_combat_item("party_invuln")
	if not bool(used_inv.get("ok", false)):
		_fail("%s invuln %s" % [mode, str(used_inv)])
		return false
	if float(ally.atk) < atk_before * 1.9:
		_fail("%s invuln atk %s -> %s" % [mode, atk_before, ally.atk])
		return false
	if not ally.has_method("party_item_buff_sparkle_active") or not bool(ally.party_item_buff_sparkle_active()):
		_fail("%s party buff sparkle missing" % mode)
		return false
	var hp_before := float(ally.hp)
	ally.take_damage(9999.0, null, {})
	if float(ally.hp) < hp_before - 0.1:
		_fail("%s invuln took damage" % mode)
		return false

	var def_before := float(ally.defense)
	var used_def: Dictionary = combat.use_combat_item("party_def_x2")
	if not bool(used_def.get("ok", false)) or float(ally.defense) < def_before * 1.9:
		_fail("%s def x2 %s def %s -> %s" % [mode, str(used_def), def_before, ally.defense])
		return false

	var enemies: Array = combat.get_enemies()
	var living: Array = []
	for e in enemies:
		if e != null and is_instance_valid(e) and not bool(e.is_dead):
			living.append(e)
	if living.is_empty():
		_fail("%s no enemies for bomb" % mode)
		return false
	var enemy_hp: Array = []
	for e2 in living:
		enemy_hp.append(float(e2.hp))
	var bomb: Dictionary = combat.use_combat_item("bomb_low")
	if not bool(bomb.get("ok", false)):
		_fail("%s bomb %s" % [mode, str(bomb)])
		return false
	var hurt := 0
	for i in living.size():
		var e3: Node = living[i]
		if e3 != null and is_instance_valid(e3) and float(e3.hp) < float(enemy_hp[i]) - 0.1:
			hurt += 1
	if hurt <= 0:
		_fail("%s bomb hurt nobody" % mode)
		return false
	var blinked := false
	for e4 in living:
		if e4 != null and is_instance_valid(e4) and e4.has_method("bomb_flicker_active") and bool(e4.bomb_flicker_active()):
			blinked = true
			break
	if not blinked:
		_fail("%s bomb flicker missing" % mode)
		return false
	if not combat.has_method("bomb_fx_burst_count") or int(combat.bomb_fx_burst_count()) <= 0:
		_fail("%s bomb burst fx missing" % mode)
		return false
	if not SpriteFactory.vfx_frames("bomb").get_frame_count("play") >= 6:
		_fail("%s bomb vfx frames" % mode)
		return false

	var mage: Dictionary = combat.use_combat_item("bot_mage")
	if not bool(mage.get("ok", false)):
		_fail("%s mage bot %s" % [mode, str(mage)])
		return false
	var again: Dictionary = combat.use_combat_item("bot_mage")
	if bool(again.get("ok", false)):
		_fail("%s duplicate mage bot" % mode)
		return false
	var dragon: Dictionary = combat.use_combat_item("summon_dragon")
	if not bool(dragon.get("ok", false)):
		_fail("%s dragon %s" % [mode, str(dragon)])
		return false
	var golem: Dictionary = combat.use_combat_item("summon_golem")
	if not bool(golem.get("ok", false)):
		_fail("%s golem %s" % [mode, str(golem)])
		return false
	var king: Dictionary = combat.use_combat_item("summon_demon_king")
	if not bool(king.get("ok", false)):
		_fail("%s demon king %s" % [mode, str(king)])
		return false

	var summons := 0
	var timed := false
	var mage_job := false
	var goblin_scale := -1.0
	var large_scales := {}
	for a in combat.get_allies():
		if a == null or not is_instance_valid(a) or not bool(a.get("is_summon")):
			continue
		summons += 1
		if str(a.get("summon_item_id")) == "bot_mage" and str(a.job) == "mage":
			mage_job = true
		if str(a.get("summon_item_id")) == "summon_demon_king" and float(a.get("summon_time_left")) > 0.0:
			timed = true
		if str(a.get("summon_item_id")) == "summon_dragon" and not bool(a.get("summon_monster")):
			_fail("%s dragon missing monster art flag" % mode)
			return false
		if a.has_method("combat_draw_scale"):
			var sid := str(a.get("summon_item_id"))
			if sid in ["summon_dragon", "summon_golem", "summon_demon_king"]:
				large_scales[sid] = float(a.combat_draw_scale())
	var goblin_used: Dictionary = combat.use_combat_item("summon_goblin")
	if not bool(goblin_used.get("ok", false)):
		_fail("%s goblin %s" % [mode, str(goblin_used)])
		return false
	for g in combat.get_allies():
		if g != null and is_instance_valid(g) and str(g.get("summon_item_id")) == "summon_goblin" and g.has_method("combat_draw_scale"):
			goblin_scale = float(g.combat_draw_scale())
	if goblin_scale <= 0.0 or large_scales.size() < 3:
		_fail("%s summon scales missing goblin=%s large=%s" % [mode, goblin_scale, str(large_scales)])
		return false
	for sid2 in large_scales.keys():
		var ratio := float(large_scales[sid2]) / goblin_scale
		if ratio < 0.68 or ratio > 0.72:
			_fail("%s %s scale ratio %.3f" % [mode, sid2, ratio])
			return false
	if summons < 4 or not mage_job or not timed:
		_fail("%s summons=%d mage=%s timed=%s" % [mode, summons, mage_job, timed])
		return false

	# A dead summon must not come back on the next encounter prep.
	var doomed: Node = null
	for a2 in combat.get_allies():
		if a2 != null and str(a2.get("summon_item_id")) == "summon_dragon":
			doomed = a2
			break
	if doomed == null:
		_fail("%s dragon node missing" % mode)
		return false
	doomed.hp = 0.0
	doomed.is_dead = true
	combat.call("_prep_allies_for_next_encounter")
	await process_frame
	for a3 in combat.get_allies():
		if a3 != null and is_instance_valid(a3) and str(a3.get("summon_item_id")) == "summon_dragon" and not bool(a3.is_dead):
			_fail("%s dead dragon revived" % mode)
			return false
	print("OK ", mode)
	return true


func _check_siege_combat(sr: Node, gs: Node) -> bool:
	gs.new_game()
	for item_id in ITEMS:
		gs.add_item(item_id, 2)
	var gate: Dictionary = sr.go_siege_combat("eldria")
	if not bool(gate.get("ok", false)):
		_fail("siege combat start %s" % str(gate))
		return false
	var combat: Node = await _wait_combat()
	if combat == null or not bool(combat.is_siege_combat()):
		_fail("siege combat flag missing")
		return false
	if str(combat.get_phase_name()) != "fighting":
		_fail("siege combat not fighting (%s)" % combat.get_phase_name())
		return false
	var buffed: Dictionary = combat.use_combat_item("party_invuln")
	if not bool(buffed.get("ok", false)):
		_fail("siege combat party buff %s" % str(buffed))
		return false
	gs.add_item("potion_hp_s", 1)
	for iid in ["bomb_low", "bomb_mid", "bomb_high"]:
		gs.add_item(iid, 1)
		var before := int(gs.inventory_qty(iid))
		var refused: Dictionary = combat.use_combat_item(iid)
		if bool(refused.get("ok", false)) or int(gs.inventory_qty(iid)) != before:
			_fail("siege combat should refuse %s without spending: %s" % [iid, str(refused)])
			return false
	var bar := combat.find_child("CombatItemSlots", true, false)
	if bar == null:
		_fail("siege combat item slots missing")
		return false
	var saved_shortcut := str(gs.combat_item_shortcut(9))
	gs.set_combat_item_shortcut(9, "bomb_high")
	bar.call("_load_shortcuts")
	bar.call("refresh_qty")
	bar.open_slot(9)
	var picks: Array = bar.picker_item_ids()
	if str(bar.assigned_id(9)) != "" or not bar.is_picker_open():
		_fail("siege combat shows blocked shortcut")
		return false
	if picks.has("bomb_low") or not picks.has("summon_goblin") or not picks.has("potion_hp_s"):
		_fail("siege combat picker contents: %s" % str(picks))
		return false
	if str(gs.combat_item_shortcut(9)) != "bomb_high":
		_fail("siege combat erased saved shortcut")
		return false
	bar.call("_close_picker")
	gs.set_combat_item_shortcut(9, saved_shortcut)
	bar.call("_load_shortcuts")
	bar.call("refresh_qty")
	var goblin: Dictionary = combat.use_combat_item("summon_goblin")
	if not bool(goblin.get("ok", false)):
		_fail("siege combat summon %s" % str(goblin))
		return false
	var found := false
	for ally in combat.get_allies():
		if ally != null and is_instance_valid(ally) and str(ally.get("summon_item_id")) == "summon_goblin" and not bool(ally.is_dead):
			found = true
			break
	if not found:
		_fail("siege combat summon missing")
		return false
	print("OK siege")
	return true


func _wait_combat() -> Node:
	var combat: Node = null
	for _i in 50:
		await process_frame
		combat = current_scene
		if combat != null and combat.has_method("use_combat_item") and combat.has_method("get_allies"):
			return combat
	return null


func _fail(msg: String) -> void:
	push_error("FAIL " + msg)
	quit(1)
