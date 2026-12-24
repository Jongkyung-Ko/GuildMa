extends SceneTree

## Functional check for skill-cast sound selection and volume.
## godot4 --headless --path . -s res://scripts/core/validate_skill_sfx.gd
## This does not listen. Audible balance is for a play session.

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	print("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	await process_frame
	var audio: Node = root.get_node_or_null("/root/AudioManager")
	if audio == null:
		_fail("AudioManager missing")
		_finish()
		return

	var paths: Dictionary = audio.get("SKILL_SFX_PATHS")
	if paths.is_empty():
		_fail("SKILL_SFX_PATHS empty")
	else:
		_pass("skill sfx table has %d clips" % paths.size())
	for id in paths.keys():
		var path := str(paths[id])
		if not ResourceLoader.exists(path):
			_fail("missing %s" % path)
			continue
		var stream: AudioStream = load(path)
		if stream == null:
			_fail("cannot load %s" % path)
		elif stream.get_length() < 0.12 or stream.get_length() > 1.6:
			_fail("%s length %.2fs outside skill range" % [id, stream.get_length()])
	if _failed == 0:
		_pass("skill clips load and stay short")

	var voice_vol := float(audio.get("SKILL_VOICE_VOLUME"))
	var hit_vol := float(audio.get("HIT_SFX_VOLUME"))
	var fx_vol := float(audio.get("SKILL_FX_VOLUME"))
	if voice_vol < 0.9 or voice_vol <= hit_vol:
		_fail("skill voice volume %.2f should clear hit %.2f so combat shouts beat the BGM" % [voice_vol, hit_vol])
	else:
		_pass("skill voice volume %.2f is louder than hit %.2f" % [voice_vol, hit_vol])
	if fx_vol < 0.65 or fx_vol >= voice_vol:
		_fail("skill fx volume %.2f should stay audible and under the shout %.2f" % [fx_vol, voice_vol])
	else:
		_pass("skill fx volume %.2f stays under shout %.2f" % [fx_vol, voice_vol])
	for bomb_id in ["bomb_burst_a", "bomb_burst_b", "bomb_burst_c"]:
		var bomb_path := str(audio.get("SFX_PATHS").get(bomb_id, ""))
		if bomb_path == "" or not ResourceLoader.exists(bomb_path):
			_fail("missing bomb burst %s" % bomb_id)
		else:
			_pass("bomb burst clip %s" % bomb_id)
	audio.set("_last_effort_msec", 0)
	audio.set("_last_effort_by_member", {})
	audio.call("play_combat_effort", "m_lord", "lord")
	var effort_id := str(audio.get("last_combat_effort_id"))
	if not effort_id.begins_with("m_"):
		_fail("lord combat effort was %s" % effort_id)
	else:
		_pass("lord combat effort played %s" % effort_id)
	audio.call("play_bomb_burst")
	var boom := str(audio.get("last_bomb_burst_id"))
	if not boom.begins_with("bomb_burst_"):
		_fail("bomb burst id was %s" % boom)
	else:
		_pass("bomb burst played %s" % boom)

	_expect_female(audio, "m_mage", "mage", true)
	_expect_female(audio, "m_healer", "healer", true)
	_expect_female(audio, "m_dps", "dps", true)
	_expect_female(audio, "m_tank", "tank", false)
	_expect_female(audio, "m_lord", "lord", false)
	_expect_female(audio, "m_hilda", "tank", true)
	_expect_female(audio, "m_theo", "healer", false)
	_expect_female(audio, "adv_unknown_mage", "mage", true)
	_expect_female(audio, "adv_unknown_tank", "tank", false)

	_expect_voice_prefix(audio, "m_healer", "healer", "SK_HLR_001", "f2_")
	var heal_ids: Array = audio.call("skill_voice_ids", "m_healer", "healer", "SK_HLR_001")
	if not heal_ids.has("f2_heal"):
		_fail("healer cure set should include f2_heal")
	else:
		_pass("healer skill includes f2_heal")
	_expect_voice_prefix(audio, "m_mage", "mage", "SK_MAG_002", "f3_fire")
	_expect_voice_prefix(audio, "m_mage", "mage", "SK_MAG_003", "f3_")
	_expect_voice_prefix(audio, "m_dps", "dps", "SK_DPS_001", "f1_attack")
	_expect_voice_prefix(audio, "m_tank", "tank", "SK_TNK_001", "m_")
	_expect_voice_prefix(audio, "m_lord", "lord", "SK_LRD_003", "m_")
	_expect_voice_prefix(audio, "m_theo", "healer", "SK_HLR_001", "m_")

	var mage_fx: Array = audio.call("skill_fx_ids", "SK_MAG_002")
	if mage_fx.is_empty() or not str(mage_fx[0]).begins_with("fx_release"):
		_fail("fireball should use a spell release")
	else:
		_pass("fireball uses spell release")
	var heal_fx: Array = audio.call("skill_fx_ids", "SK_HLR_001")
	if heal_fx.is_empty() or not str(heal_fx[0]).begins_with("fx_whoosh"):
		_fail("heal should use a wand whoosh")
	else:
		_pass("heal uses wand whoosh")
	var slash_fx: Array = audio.call("skill_fx_ids", "SK_DPS_001")
	if not slash_fx.is_empty():
		_fail("physical skill should not add a magic effect")
	else:
		_pass("physical skill has voice only")

	audio.set("_last_skill_sfx_msec", 0)
	audio.call("play_skill_cast", "m_mage", "mage", "SK_MAG_002")
	var played_voice := str(audio.get("last_skill_voice_id"))
	var played_fx := str(audio.get("last_skill_fx_id"))
	if played_voice != "f3_fire":
		_fail("mage fireball voice was %s" % played_voice)
	else:
		_pass("mage fireball played f3_fire")
	if not played_fx.begins_with("fx_release"):
		_fail("mage fireball fx was %s" % played_fx)
	else:
		_pass("mage fireball played %s" % played_fx)

	audio.set("_last_skill_sfx_msec", 0)
	audio.call("play_skill_cast", "m_tank", "tank", "SK_TNK_001")
	var tank_voice := str(audio.get("last_skill_voice_id"))
	if not tank_voice.begins_with("m_"):
		_fail("tank guard voice was %s" % tank_voice)
	else:
		_pass("tank guard played %s" % tank_voice)
	if str(audio.get("last_skill_fx_id")) != "":
		_fail("tank guard should not play a magic effect")
	else:
		_pass("tank guard plays no magic effect")

	_finish()


func _expect_female(audio: Node, member_id: String, job: String, female: bool) -> void:
	var got := bool(audio.call("skill_voice_is_female", member_id, job))
	if got != female:
		_fail("%s/%s female=%s expected %s" % [member_id, job, got, female])
	else:
		_pass("%s uses %s voice" % [member_id, "female" if female else "male"])


func _expect_voice_prefix(audio: Node, member_id: String, job: String, skill_id: String, prefix: String) -> void:
	var ids: Array = audio.call("skill_voice_ids", member_id, job, skill_id)
	if ids.is_empty():
		_fail("%s %s has no voice" % [member_id, skill_id])
		return
	for id in ids:
		if not str(id).begins_with(prefix):
			_fail("%s %s voice %s does not start with %s" % [member_id, skill_id, id, prefix])
			return
		if not audio.get("SKILL_SFX_PATHS").has(str(id)):
			_fail("voice id %s missing from skill table" % id)
			return
	_pass("%s %s -> %s" % [member_id, skill_id, ids[0]])


func _finish() -> void:
	if _failed == 0:
		print("=== SKILL SFX VALIDATE: PASS ===")
		quit(0)
	else:
		print("=== SKILL SFX VALIDATE: FAIL (%d) ===" % _failed)
		quit(1)
