extends SceneTree

## One owned copy cannot be worn by two members. Warehouse keeps equip/use controls.
## godot4 --headless --path . -s res://scripts/core/validate_warehouse_equip.gd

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
	print("=== WAREHOUSE EQUIP RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _weapon_id(gs: Node, member_id: String) -> String:
	var member: Dictionary = gs.call("get_member_by_id", member_id)
	var eq = member.get("equipment", {})
	if typeof(eq) != TYPE_DICTIONARY:
		return ""
	var worn = eq.get("weapon", "")
	if typeof(worn) == TYPE_DICTIONARY:
		return str(worn.get("id", ""))
	return str(worn)


func _run() -> void:
	print("=== WAREHOUSE EQUIP VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	var worn := 0
	for m in gs.get("members"):
		if _weapon_id(gs, str(m.get("id", ""))) == "sword_basic":
			worn += 1
	var owned: int = int(gs.call("inventory_qty", "sword_basic", 0))
	if worn > owned:
		_fail("starter sword_basic worn %d > owned %d" % [worn, owned])
	else:
		_pass("starter sword_basic worn %d <= owned %d" % [worn, owned])

	gs.set("gold", 99999)
	if not bool(gs.call("buy_item", "sword_steel", 1)):
		_fail("buy sword_steel")
		_finish()
		return
	if bool(gs.call("equip_item", "m_lord", "sword_steel", 0)):
		_fail("level 1 lord equipped a level 5 sword")
	else:
		_pass("gear above the member's level is refused")
	for id in ["m_lord", "m_tank"]:
		(gs.call("get_member_by_id", id) as Dictionary)["level"] = 5
	if bool(gs.call("buy_item", "blade_demonking", 1)):
		_fail("shop sold the demon king's sword")
	else:
		_pass("demon king's sword is not for sale")
	if not bool(gs.call("equip_item", "m_lord", "sword_steel", 0)):
		_fail("first equip of the only steel sword failed")
	elif _weapon_id(gs, "m_lord") != "sword_steel":
		_fail("lord did not receive steel sword")
	else:
		_pass("lord equipped the only steel sword")
	if bool(gs.call("equip_item", "m_tank", "sword_steel", 0)):
		_fail("second member equipped the same single steel sword")
	elif _weapon_id(gs, "m_tank") == "sword_steel":
		_fail("tank is wearing the lord's steel sword")
	else:
		_pass("second member cannot equip the same single copy")
	if int(gs.call("available_equip_qty", "sword_steel", 0)) != 0:
		_fail("steel sword should have 0 free copies")
	else:
		_pass("steel sword free copies = 0")
	if not bool(gs.call("unequip_item", "m_lord", "weapon")):
		_fail("unequip lord steel sword")
	elif not bool(gs.call("equip_item", "m_tank", "sword_steel", 0)):
		_fail("tank could not equip the freed steel sword")
	else:
		_pass("freed copy can be equipped by another member")

	_finish()
