extends SceneTree

## Look-kit matching: every roster source resolves, ready shared kits paint,
## and planned or owner-locked kits keep the job sheet.
## godot4 --headless --path . -s res://scripts/core/validate_look_kit_catalog.gd

const LookCatalogScript := preload("res://scripts/combat/look_catalog.gd")
const SkillCatalogScript := preload("res://scripts/combat/skill_catalog.gd")

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== validate_look_kit_catalog ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")

	var kits: Dictionary = LookCatalogScript.kits()
	if kits.size() < 37:
		_fail("kit count %d" % kits.size())
	else:
		_pass("kit count %d" % kits.size())

	var members: Array = gs.get("members")
	if members.size() != 17:
		_fail("starting roster %d" % members.size())
	else:
		_pass("starting roster 17")
	for raw in members:
		if typeof(raw) != TYPE_DICTIONARY:
			_fail("member row")
			continue
		var m: Dictionary = raw
		var look_id := str(m.get("look_id", ""))
		if look_id == "" or LookCatalogScript.kit(look_id).is_empty():
			_fail("starter look %s" % str(m.get("id", "")))
			continue
		var drawn := str(LookCatalogScript.draw_dir(m))
		var own := str(m.get("sprite_dir", ""))
		if own != "":
			if drawn != own:
				_fail("%s draw %s" % [str(m.get("id", "")), drawn])
			elif not LookCatalogScript.sheet_ready(drawn):
				_fail("%s sheet missing" % str(m.get("id", "")))
			else:
				_pass("%s keeps %s" % [str(m.get("id", "")), look_id])
		else:
			if drawn != "":
				_fail("%s lead sheet rebound to %s" % [str(m.get("id", "")), drawn])
			else:
				_pass("%s keeps job sheet %s" % [str(m.get("id", "")), look_id])
		var job := str(m.get("job", "dps"))
		var frames: SpriteFrames = SpriteFactory.ally_frames(job, drawn)
		if frames == null or frames.get_frame_count("idle") < 1:
			_fail("%s idle frames" % str(m.get("id", "")))

	var pool: Array = gs.get("adventurer_pool")
	var adv_ok := 0
	for raw_adv in pool:
		if typeof(raw_adv) != TYPE_DICTIONARY:
			continue
		var adv: Dictionary = raw_adv
		var look_id := str(adv.get("look_id", ""))
		if look_id == "" or LookCatalogScript.kit(look_id).is_empty():
			_fail("adventurer look %s" % str(adv.get("id", "")))
			continue
		var kit: Dictionary = LookCatalogScript.kit(look_id)
		if str(kit.get("job", "")) != str(adv.get("job", "")):
			_fail("adventurer job %s %s" % [str(adv.get("id", "")), look_id])
			continue
		var drawn := str(LookCatalogScript.draw_dir(adv))
		var expect := _expected_draw(adv)
		if drawn != expect:
			_fail("adventurer draw %s %s != %s" % [str(adv.get("id", "")), drawn, expect])
			continue
		if drawn != "" and not LookCatalogScript.sheet_ready(drawn):
			_fail("adventurer sheet missing %s" % str(adv.get("id", "")))
			continue
		adv_ok += 1
	if adv_ok == pool.size():
		_pass("adventurers %d" % adv_ok)

	var occ_ok := 0
	var occ_n := 0
	for castle_id in ["eldria", "icecrown", "abysscal", "lunasil", "arcadia", "sylphid", "gromgar", "kargash", "mordum"]:
		var guild: Dictionary = gs.call("get_occupying_guild", castle_id)
		var rows: Array = []
		var lord = guild.get("lord", {})
		if typeof(lord) == TYPE_DICTIONARY:
			rows.append(lord)
		for raw_m in guild.get("members", []):
			if typeof(raw_m) == TYPE_DICTIONARY:
				rows.append(raw_m)
		for row in rows:
			occ_n += 1
			var m: Dictionary = row
			var look_id := str(m.get("look_id", ""))
			var kit: Dictionary = LookCatalogScript.kit(look_id)
			if kit.is_empty():
				_fail("%s look missing %s" % [castle_id, str(m.get("id", ""))])
				continue
			var job := str(m.get("job", ""))
			if job != "lord" and str(kit.get("job", "")) != job:
				_fail("%s job %s vs %s" % [str(m.get("id", "")), job, look_id])
				continue
			if job == "lord" and str(kit.get("job", "")) != "lord":
				_fail("%s lord kit %s" % [castle_id, look_id])
				continue
			var drawn := str(LookCatalogScript.draw_dir(m))
			var expect := _expected_draw(m)
			if drawn != expect:
				_fail("%s occupying draw %s != %s" % [str(m.get("id", "")), drawn, expect])
				continue
			if drawn != "":
				var job_frames: SpriteFrames = SpriteFactory.ally_frames(job if job != "" else "dps", drawn)
				if job_frames == null or job_frames.get_frame_count("idle") < 1:
					_fail("%s occupying frames %s" % [str(m.get("id", "")), drawn])
					continue
			occ_ok += 1
	if occ_ok == occ_n and occ_n == 459:
		_pass("occupying %d" % occ_ok)
	else:
		_fail("occupying resolved %d / %d" % [occ_ok, occ_n])

	var elf := {
		"id": "adv_elf_probe",
		"job": "tank",
		"portrait": "res://assets/sprites/characters/occupying/lunasil/lunasil_tank_01.png",
	}
	LookCatalogScript.apply(elf)
	if str(elf.get("look_id", "")) != "elf_tank_heavy":
		_fail("lunasil tank_01 %s" % str(elf.get("look_id", "")))
	elif str(LookCatalogScript.draw_dir(elf)) != "res://assets/sprites/characters/look_kits/elf_tank_heavy":
		_fail("lunasil tank_01 draw %s" % str(LookCatalogScript.draw_dir(elf)))
	else:
		_pass("lunasil tank_01 elf_tank_heavy")
	var fur := {
		"id": "lord_arcadia",
		"job": "lord",
		"portrait": "res://assets/sprites/characters/occupying/arcadia/arcadia_lord.png",
	}
	LookCatalogScript.apply(fur)
	if str(fur.get("look_id", "")) != "elf_lord_fur":
		_fail("arcadia lord %s" % str(fur.get("look_id", "")))
	else:
		_pass("arcadia lord elf_lord_fur")

	_check_kit_sheets()
	_finish()


func _expected_draw(member: Dictionary) -> String:
	var own := str(member.get("sprite_dir", ""))
	if LookCatalogScript.sheet_ready(own):
		return own
	var look_id := str(member.get("look_id", ""))
	var kit: Dictionary = LookCatalogScript.kit(look_id)
	if kit.is_empty() or not bool(kit.get("bind_draw", false)):
		return ""
	var owners: Variant = kit.get("owner_ids", [])
	var mid := str(member.get("id", ""))
	if typeof(owners) == TYPE_ARRAY and not (owners as Array).is_empty() and not (owners as Array).has(mid):
		return ""
	var dir := str(kit.get("combat_dir", ""))
	if LookCatalogScript.sheet_ready(dir):
		return dir
	return ""


func _check_kit_sheets() -> void:
	var ready_n := 0
	var planned_n := 0
	for look_id in LookCatalogScript.kits().keys():
		var kit: Dictionary = LookCatalogScript.kit(str(look_id))
		var race := str(kit.get("race", ""))
		var dir := str(kit.get("combat_dir", ""))
		var status := str(kit.get("art_status", ""))
		if race == "elf" or race == "orc":
			var bow := str(look_id).ends_with("_dps_bow")
			if bow:
				if status != "planned" or LookCatalogScript.sheet_ready(dir):
					_fail("%s bow kit should stay planned" % str(look_id))
				else:
					planned_n += 1
					_pass("%s reserved" % str(look_id))
				continue
			if status != "ready" or not LookCatalogScript.sheet_ready(dir):
				_fail("%s sheet not ready" % str(look_id))
				continue
			var frames_ok := true
			for i in range(8):
				var path := "%s/combat_%02d.png" % [dir, i]
				if not FileAccess.file_exists(path):
					_fail("%s missing %s" % [str(look_id), path])
					frames_ok = false
					break
			if frames_ok:
				ready_n += 1
				_pass("%s ready" % str(look_id))
	if ready_n == 18 and planned_n == 2:
		_pass("elf/orc sheets 18 ready, 2 reserved")
	else:
		_fail("elf/orc sheets ready %d reserved %d" % [ready_n, planned_n])
	_check_kit_casts()


func _check_kit_casts() -> void:
	## Shared job casts draw the human lead. Elf and orc kits use their own casts.
	var kits: Dictionary = LookCatalogScript.kits()
	for look_id in kits:
		var kit: Dictionary = kits[look_id]
		if str(kit.get("race", "")) not in ["elf", "orc"] or str(kit.get("art_status", "")) != "ready":
			continue
		var kit_dir := str(kit["combat_dir"])
		for skill in SkillCatalogScript.job_kit(str(kit["job"])):
			var sid := SkillCatalogScript.resolve_id(str(skill))
			var expected := "res://assets/sprites/skills/frames/members/%s/%s" % [str(look_id), sid]
			var kit_cast: Dictionary = SkillCatalogScript.cast_meta(sid, kit_dir)
			var frames: SpriteFrames = SkillCatalogScript.cast_frames(sid, kit_dir)
			if str(kit_cast.get("dir", "")) != expected or frames == null or frames.get_frame_count("play") != 12:
				_fail("%s %s missing dedicated race cast" % [str(look_id), sid])
			else:
				_pass("%s %s dedicated race cast" % [str(look_id), sid])
	var missing_cast: Dictionary = SkillCatalogScript.cast_meta(
		"SK_HLR_003", "res://assets/sprites/characters/look_kits/unknown_kit"
	)
	if not missing_cast.is_empty():
		_fail("unknown look kit fell through to shared human cast")
	else:
		_pass("unknown look kit does not use shared human cast")
	var shared: Dictionary = SkillCatalogScript.cast_meta("SK_HLR_003", "")
	if str(shared.get("dir", "")) != "res://assets/sprites/skills/frames/SK_HLR_003":
		_fail("shared healer cast %s" % str(shared.get("dir", "")))
	else:
		_pass("shared healer cast stays on the job sheet")
	var lune: Dictionary = SkillCatalogScript.cast_meta(
		"SK_HLR_003", "res://assets/sprites/characters/motion_drafts/healer_lune"
	)
	if str(lune.get("dir", "")) != "res://assets/sprites/skills/frames/members/healer_lune/SK_HLR_003":
		_fail("healer_lune cast %s" % str(lune.get("dir", "")))
	else:
		_pass("healer_lune keeps member cast")


func _pass(msg: String) -> void:
	_passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: ", msg)


func _finish() -> void:
	print("=== done passed=%d failed=%d ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
