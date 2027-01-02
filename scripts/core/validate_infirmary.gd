extends SceneTree

## Headless validation for infirmary injury + paid heal.
## Run: godot4 --headless --path . -s res://scripts/core/validate_infirmary.gd

var _ok := true
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_ok = false
	print("FAIL: ", msg)


func _run() -> void:
	print("=== Infirmary validation ===")
	gs = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		quit(1)
		return
	_pass("GameState present")

	gs.new_game()
	var cost: int = int(gs.call("heal_gold_cost"))
	if cost < 1:
		_fail("heal_gold_cost invalid: %d" % cost)
	else:
		_pass("heal_gold_cost=%d" % cost)

	## Pick two non-lord members.
	var ids: Array[String] = []
	for m in gs.members:
		if str(m.get("job", "")) == "lord":
			continue
		ids.append(str(m.get("id", "")))
		if ids.size() >= 2:
			break
	if ids.size() < 2:
		_fail("need ≥2 non-lord members")
		quit(1)
		return

	var n: int = int(gs.call("mark_members_injured", ids, "검증 전멸"))
	if n != 2:
		_fail("mark_members_injured expected 2 got %d" % n)
	else:
		_pass("mark_members_injured marks 2")
	if int(gs.call("injured_count")) != 2:
		_fail("injured_count expected 2")
	else:
		_pass("injured_count=2")

	## Re-mark is a no-op.
	var n2: int = int(gs.call("mark_members_injured", ids, "중복"))
	if n2 != 0:
		_fail("duplicate mark should be 0 got %d" % n2)
	else:
		_pass("duplicate mark is no-op")

	var listed: Array = gs.call("list_injured_members")
	if listed.size() != 2:
		_fail("list_injured_members size")
	else:
		_pass("list_injured_members")

	## Individual heal.
	gs.gold = cost
	if not bool(gs.call("heal_member", ids[0])):
		_fail("heal_member should succeed")
	elif bool(gs.get_member_by_id(ids[0]).get("injured", true)):
		_fail("member still injured after heal")
	elif gs.gold != 0:
		_fail("gold not spent on heal")
	else:
		_pass("individual heal spends gold")

	## Short of gold, treatment still works and leaves a debt. Nothing else can be bought then.
	gs.call("mark_member_injured", ids[0], true)
	gs.state_changed.emit()
	var need: int = int(gs.call("heal_all_gold_cost"))
	gs.gold = need - 1
	if not bool(gs.call("heal_all_injured")) or gs.gold != -1:
		_fail("heal_all should leave a debt of 1, gold %d" % gs.gold)
	else:
		_pass("heal_all goes into debt")
	gs.call("mark_member_injured", ids[0], true)
	if not bool(gs.call("heal_member", ids[0])) or gs.gold != -1 - cost:
		_fail("heal_member should work in debt, gold %d" % gs.gold)
	else:
		_pass("heal_member works in debt")
	var debt: int = gs.gold
	if bool(gs.call("buy_item", "potion_hp_s", 1)) or bool(gs.call("start_party_training", str(gs.expedition_party_id))) or gs.gold != debt:
		_fail("nothing else should be paid for in debt")
	else:
		_pass("shop and training refuse a guild in debt")
	gs.save_game()
	gs.gold = 0
	gs.load_game()
	if gs.gold != debt:
		_fail("debt should survive save and load")
	else:
		_pass("debt survives save and load")

	## Revival potion from storage.
	gs.gold = 600
	if not bool(gs.call("buy_item", "potion_revive", 1)) or gs.gold != 0:
		_fail("the revival potion costs 600 G")
	elif bool(gs.call("use_warehouse_item", ids[0], "potion_revive")) or int(gs.call("inventory_qty", "potion_revive")) != 1:
		_fail("a healthy member should not drink it")
	else:
		gs.call("mark_member_injured", ids[0], true)
		if not bool(gs.call("use_warehouse_item", ids[0], "potion_revive")) or int(gs.call("injured_count")) != 0 \
				or int(gs.call("inventory_qty", "potion_revive")) != 0:
			_fail("the revival potion should heal an injured member")
		else:
			_pass("revival potion heals from storage")
	gs.call("mark_member_injured", ids[0], true)
	need = int(gs.call("heal_all_gold_cost"))
	gs.gold = need
	if not bool(gs.call("heal_all_injured")):
		_fail("heal_all should succeed")
	elif int(gs.call("injured_count")) != 0:
		_fail("injured remain after heal_all")
	elif gs.gold != 0:
		_fail("heal_all gold leftover %d" % gs.gold)
	else:
		_pass("heal_all heals everyone")

	## Lord can be marked (siege defeat).
	var lord_id := ""
	for m2 in gs.members:
		if str(m2.get("job", "")) == "lord":
			lord_id = str(m2.get("id", ""))
			break
	if lord_id == "":
		_fail("no lord member")
	else:
		gs.call("mark_members_injured", [lord_id], "공성전 패배")
		if not bool(gs.get_member_by_id(lord_id).get("injured", false)):
			_fail("lord not injured")
		else:
			_pass("lord can be injured for infirmary")
		gs.gold = cost
		gs.call("heal_member", lord_id)

	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
