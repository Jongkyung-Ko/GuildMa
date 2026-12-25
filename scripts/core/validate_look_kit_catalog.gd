extends SceneTree

## Look-kit matching: every roster source resolves, and current sheets stay unchanged
## until a planned kit actually has combat art.
## godot4 --headless --path . -s res://scripts/core/validate_look_kit_catalog.gd

const LookCatalogScript := preload("res://scripts/combat/look_catalog.gd")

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
		if drawn != "":
			_fail("adventurer drew early %s %s" % [str(adv.get("id", "")), drawn])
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
			if drawn != "":
				_fail("%s occupying drew %s" % [str(m.get("id", "")), drawn])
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

	_finish()


func _pass(msg: String) -> void:
	_passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: ", msg)


func _finish() -> void:
	print("=== done passed=%d failed=%d ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
