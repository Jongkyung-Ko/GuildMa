extends SceneTree

## Functional check: castle mine, mana stones, workshop crafts, and gear effects.
## godot4 --headless --path . -s res://scripts/core/validate_castle_mine.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== validate_castle_mine: %d pass / %d fail ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


## A recalled party must stay home, also after a save and load. Leaves both parties mining.
func _check_recall(gs: Node, p1: String, p2: String) -> void:
	gs.call("toggle_mine_party", p2, "eldria")
	if gs.call("is_mine_party", p2) or not gs.call("is_mine_party", p1):
		_fail("recall should free only the recalled party")
	else:
		_pass("recalled party leaves the mine")
	gs.call("save_game")
	gs.call("load_game", gs.get("current_slot"))
	if gs.call("mine_parties_at", "eldria") != [p1]:
		_fail("mining parties changed after loading: %s" % str(gs.call("mine_parties_at", "eldria")))
	else:
		_pass("recall survives save and load")
	## Old saves carry the member list only.
	gs.set("castle_mine", {})
	gs.call("_migrate_mine_workers")
	if gs.call("mine_parties_at", "eldria") != [p1]:
		_fail("old save lost its mining party")
	else:
		_pass("old save keeps its mining party")
	gs.call("_ensure_castle_mine", "eldria")["remaining"] = int(gs.call("castle_mine_max")) - 3
	gs.call("toggle_mine_party", p2, "eldria")


func _run() -> void:
	print("=== validate_castle_mine ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if gs == null or sr == null:
		_fail("autoloads missing")
		_finish()
		return
	gs.call("new_game")
	gs.call("capture_castle", "eldria")

	for iid in ["mana_stone", "potion_grade_up", "sword_heaven", "staff_red", "shield_summon", "cloak_charm", "ring_berserk"]:
		var item: Dictionary = gs.call("get_item", iid)
		if item.is_empty():
			_fail("missing item %s" % iid)
		elif bool(gs.call("item_available_in_shop", item)):
			_fail("%s must not be sold in the shop" % iid)
		else:
			_pass("%s crafted only" % iid)

	var sword: Dictionary = gs.call("get_item", "sword_heaven")
	var shop_best := 0
	for it in gs.get("catalog_items"):
		if typeof(it) != TYPE_DICTIONARY:
			continue
		if str(it.get("slot", "")) != "weapon" or it.get("shop", true) == false:
			continue
		if it.get("price", null) == null:
			continue
		shop_best = maxi(shop_best, int(it.get("atk", 0)))
	if int(sword.get("atk", 0)) <= shop_best:
		_fail("heaven sword atk %d is not above shop best %d" % [int(sword.get("atk", 0)), shop_best])
	else:
		_pass("heaven sword beats shop weapons (%d > %d)" % [int(sword.get("atk", 0)), shop_best])

	var mid := str(gs.get("members")[0].get("id", ""))
	var pids: Array = gs.call("list_guild_party_ids")
	if pids.size() < 2:
		_fail("need at least two parties to test mine yield")
		_finish()
		return
	var p1 := str(pids[0])
	var p2 := str(pids[1])
	if not bool(gs.call("toggle_mine_party", p1, "eldria")):
		_fail("could not assign mining party")
	else:
		_pass("mining party assigned")
	var expedition: Array = gs.call("expedition_members")
	var miner_still_out := false
	for row in expedition:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("id", "")) == mid:
			miner_still_out = true
	if miner_still_out and bool(gs.call("is_mine_worker", mid)):
		_fail("mining party member still listed for expedition")
	else:
		_pass("mining party stays out of the expedition")
	var before := int(gs.get("mana_stones"))
	gs.call("advance_game_minutes", 60)
	if int(gs.get("mana_stones")) != before + 1:
		_fail("one mining party should yield 1 mana stone per hour, got %d" % int(gs.get("mana_stones")))
	else:
		_pass("mine yields one stone per party each game hour")
	if not bool(gs.call("toggle_mine_party", p2, "eldria")):
		_fail("could not assign second mining party")
	else:
		_pass("second mining party assigned")
	var before_two := int(gs.get("mana_stones"))
	gs.call("advance_game_minutes", 60)
	if int(gs.get("mana_stones")) != before_two + 2:
		_fail("two parties should yield 2, got +%d" % (int(gs.get("mana_stones")) - before_two))
	else:
		_pass("more parties increase hourly yield")
	if int(gs.call("castle_mine_remaining", "eldria")) != gs.call("castle_mine_max") - 3:
		_fail("eldria remaining should drop by 3, got %d" % int(gs.call("castle_mine_remaining", "eldria")))
	else:
		_pass("castle remaining drops with party extraction")
	_check_recall(gs, p1, p2)
	gs.call("capture_castle", "lunasil")
	if int(gs.call("castle_mine_remaining", "lunasil")) != gs.call("castle_mine_max"):
		_fail("other castle remaining should stay at cap, got %d" % int(gs.call("castle_mine_remaining", "lunasil")))
	else:
		_pass("each castle has its own 100 cap")
	var eldria_row: Dictionary = gs.call("_ensure_castle_mine", "eldria")
	eldria_row["remaining"] = 0
	var before_empty := int(gs.get("mana_stones"))
	gs.call("advance_game_minutes", 60)
	if int(gs.get("mana_stones")) != before_empty:
		_fail("depleted mine still yielded, mana %d -> %d" % [before_empty, int(gs.get("mana_stones"))])
	elif int(gs.call("castle_mine_remaining", "eldria")) != 0:
		_fail("depleted remaining changed")
	else:
		_pass("depleted mine yields nothing")
	if gs.call("is_mine_party", p1) or gs.call("is_mine_party", p2):
		_fail("parties stayed at an empty mine")
	else:
		_pass("empty mine sends its parties home")
	eldria_row = gs.call("_ensure_castle_mine", "eldria")
	eldria_row["remaining"] = 2
	gs.call("toggle_mine_party", p1, "eldria")
	gs.call("toggle_mine_party", p2, "eldria")
	var before_cap := int(gs.get("mana_stones"))
	gs.call("advance_game_minutes", 60)
	var after_cap := int(gs.get("mana_stones"))
	var left_cap := int(gs.call("castle_mine_remaining", "eldria"))
	if after_cap - before_cap != 2 or left_cap != 0:
		_fail("cap should clip yield to remaining 2, got +%d remaining %d" % [after_cap - before_cap, left_cap])
	else:
		_pass("hourly yield cannot exceed remaining")
	if not (gs.call("mine_parties_at", "eldria") as Array).is_empty() or not (gs.get("mine_workers") as Array).is_empty():
		_fail("parties stayed after digging the last stone")
	elif not bool(gs.call("set_party_duty", p2, "train", "training")):
		_fail("returned party cannot take a duty")
	else:
		_pass("last stone sends the parties home, free for other duties")
		gs.call("stop_party_duty", p2)

	gs.set("mana_stones", 120)
	if not bool(gs.call("craft_workshop_item", "potion_grade_up")):
		_fail("grade potion craft failed")
	elif int(gs.call("inventory_qty", "potion_grade_up")) < 1:
		_fail("grade potion missing after craft")
	else:
		_pass("grade potion crafted")
	var grade0 := str(gs.call("get_member_by_id", mid).get("grade", "C"))
	if not bool(gs.call("drink_grade_potion", mid)):
		_fail("grade potion drink failed")
	elif str(gs.call("get_member_by_id", mid).get("grade", "")) == grade0:
		_fail("grade did not rise from %s" % grade0)
	else:
		_pass("grade potion raises grade")

	for iid2 in ["sword_heaven", "staff_red", "shield_summon", "cloak_charm", "ring_berserk"]:
		if not bool(gs.call("craft_workshop_item", iid2)):
			_fail("craft %s failed" % iid2)
		else:
			_pass("crafted %s" % iid2)

	var member: Dictionary = gs.call("get_member_by_id", mid)
	member["equipment"] = {
		"weapon": {"id": "sword_heaven", "enhance": 0},
		"armor": {"id": "shield_summon", "enhance": 0},
		"accessory": {"id": "ring_berserk", "enhance": 0},
	}
	var effects: Dictionary = gs.call("equipment_effects", member)
	if float(effects.get("drain_hp", 0)) <= 0.0 or float(effects.get("bonus_crit", 0)) <= 0.0:
		_fail("heaven sword effects missing")
	elif not bool(effects.get("summon_on_hit", false)):
		_fail("summon shield effect missing")
	elif float(effects.get("hp_mp_mult", 1.0)) < 1.49:
		_fail("berserk ring multiplier missing")
	else:
		_pass("equipped workshop effects resolve")
	var bonus: Dictionary = gs.call("get_equipment_bonuses", member)
	if float(bonus.get("hp_mp_mult", 1.0)) < 1.49:
		_fail("combat power bonus missing ring multiplier")
	else:
		_pass("ring multiplier reaches combat power")

	sr.call("go_castle_town", "eldria")
	await process_frame
	await process_frame
	var town := current_scene
	if town == null or town.find_child("Hotspot_mine", true, false) == null:
		_fail("mine hotspot missing")
	else:
		_pass("mine hotspot present")
	if town == null or town.find_child("Hotspot_workshop", true, false) == null:
		_fail("workshop hotspot missing")
	else:
		_pass("workshop hotspot present")
	if town == null or town.find_child("Hotspot_warehouse", true, false) == null:
		_fail("warehouse hotspot missing")
	else:
		_pass("warehouse hotspot present")

	sr.call("go_facility", "mine")
	await process_frame
	await process_frame
	if str(root.get_meta("facility_id", "")) != "mine":
		_fail("mine facility did not open")
	else:
		_pass("mine facility opens")
	var mine_scene := current_scene
	var remain_node := mine_scene.find_child("MineRemainingLabel", true, false) if mine_scene else null
	if remain_node == null:
		_fail("mine remaining label missing")
	elif not ("잔여량" in str(remain_node.get("text")) and "/" in str(remain_node.get("text"))):
		_fail("mine remaining label missing cap text: %s" % str(remain_node.get("text")))
	else:
		_pass("mine page shows remaining mana at the top")
	var yield_node := mine_scene.find_child("MineYieldLabel", true, false) if mine_scene else null
	if yield_node == null or not ("채취량" in str(yield_node.get("text"))):
		_fail("mine yield label missing")
	else:
		_pass("mine page shows hourly yield next to the stone")
	var stone_icon := mine_scene.find_child("MineStoneIcon", true, false) if mine_scene else null
	if stone_icon == null or stone_icon.get("texture") == null:
		_fail("mana stone icon missing on mine page")
	else:
		_pass("mine page shows mana stone item image")
	var interior := mine_scene.find_child("MineInterior", true, false) if mine_scene else null
	if interior == null or interior.get("texture") == null:
		_fail("mana mine interior image missing")
	else:
		_pass("mine page shows mana mine image")
	if mine_scene == null or mine_scene.find_child("MinePartyToggle_%s" % p1, true, false) == null:
		_fail("mine party toggle missing")
	else:
		_pass("mine page lists parties not individuals")
	sr.call("go_facility", "workshop")
	await process_frame
	await process_frame
	if str(root.get_meta("facility_id", "")) != "workshop":
		_fail("workshop facility did not open")
	else:
		_pass("workshop facility opens")
	var workshop_scene := current_scene
	if workshop_scene == null or workshop_scene.find_child("WorkshopCraftButton", true, false) == null:
		_fail("workshop craft button missing")
	elif workshop_scene.find_child("WorkshopItemCard_sword_heaven", true, false) == null:
		_fail("workshop recipe cards missing")
	else:
		_pass("workshop shows recipe cards and a craft button")

	if not bool(gs.call("equip_item", mid, "sword_heaven", 0)):
		_fail("warehouse equip failed")
	else:
		var worn = gs.call("get_member_by_id", mid).get("equipment", {}).get("weapon", {})
		var worn_id := str(worn.get("id", "")) if typeof(worn) == TYPE_DICTIONARY else str(worn)
		if worn_id != "sword_heaven":
			_fail("equipped heaven sword missing from weapon slot")
		elif not bool(gs.call("unequip_item", mid, "weapon")):
			_fail("warehouse unequip failed")
		else:
			var cleared = gs.call("get_member_by_id", mid).get("equipment", {}).get("weapon", "")
			var cleared_id := str(cleared.get("id", "")) if typeof(cleared) == TYPE_DICTIONARY else str(cleared)
			if cleared_id != "":
				_fail("weapon slot stayed filled after unequip")
			else:
				_pass("equip and unequip work for warehouse actions")

	gs.call("add_item", "potion_grade_up", 1)
	var grade1 := str(gs.call("get_member_by_id", mid).get("grade", "C"))
	if not bool(gs.call("use_warehouse_item", mid, "potion_grade_up")):
		_fail("warehouse use of grade potion failed")
	elif str(gs.call("get_member_by_id", mid).get("grade", "")) == grade1:
		_fail("warehouse use did not raise grade from %s" % grade1)
	else:
		_pass("warehouse use raises grade")

	sr.call("go_facility", "warehouse")
	await process_frame
	await process_frame
	if str(root.get_meta("facility_id", "")) != "warehouse":
		_fail("warehouse facility did not open")
	else:
		_pass("warehouse facility opens")
	var warehouse_scene := current_scene
	if warehouse_scene == null or warehouse_scene.find_child("WarehouseEquipButton", true, false) == null:
		_fail("warehouse equip button missing")
	elif warehouse_scene.find_child("WarehouseUnequipButton", true, false) == null:
		_fail("warehouse unequip button missing")
	elif warehouse_scene.find_child("WarehouseUseButton", true, false) == null:
		_fail("warehouse use button missing")
	else:
		_pass("warehouse shows equip, unequip, and use")

	_finish()
