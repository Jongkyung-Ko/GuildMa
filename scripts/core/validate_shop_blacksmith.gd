extends SceneTree

## Functional validate for shop buy/sell + blacksmith enhance.
## Run: godot4 --headless --path . -s res://scripts/core/validate_shop_blacksmith.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)


func _run() -> void:
	print("=== validate_shop_blacksmith ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		quit(1)
		return

	gs.new_game()
	gs.get_member_by_id("m_lord")["level"] = 100 ## Gear now has a level gate.
	var catalog: Array = gs.catalog_items
	if catalog.size() < 20:
		_fail("item catalog size %d < 20" % catalog.size())
	else:
		_pass("item catalog count=%d" % catalog.size())

	var cats := {}
	var missing_icons := 0
	for it in catalog:
		cats[str(it.get("category", ""))] = true
		var icon := str(it.get("icon", ""))
		if icon == "" or not ResourceLoader.exists(icon):
			missing_icons += 1
			printerr("  missing icon for ", it.get("id"), " -> ", icon)
	for need in ["weapon", "armor", "accessory", "consumable", "material"]:
		if not cats.has(need):
			_fail("missing category %s" % need)
	if missing_icons > 0:
		_fail("%d items missing icon assets" % missing_icons)
	else:
		_pass("all item icons resolve")

	var gold0: int = gs.gold
	if not gs.buy_item("sword_basic", 1):
		_fail("buy sword_basic")
	elif gs.inventory_qty("sword_basic") < 1:
		_fail("inventory missing purchased sword")
	elif gs.gold != gold0 - 800:
		_fail("gold not deducted correctly (%d)" % gs.gold)
	else:
		_pass("buy sword + gold deduct")

	# Regional shop filter: north/south exclusives hidden in central elderwood
	var central_weapons: Array = gs.shop_items_by_category("weapon")
	var central_ids := {}
	for w in central_weapons:
		central_ids[str(w.get("id", ""))] = true
	if central_ids.has("sword_frost") or central_ids.has("blade_abyss"):
		_fail("central shop should hide north/south exclusive weapons")
	else:
		_pass("central shop hides regional exclusives")
	if not central_ids.has("sword_basic"):
		_fail("central shop missing baseline sword_basic")
	else:
		_pass("central shop keeps baseline weapons")

	# North frostheim should list north gear, not south
	root.set_meta("village_town_id", "frostheim")
	var north_ids := {}
	for w2 in gs.shop_items_by_category("weapon"):
		north_ids[str(w2.get("id", ""))] = true
	if not north_ids.has("sword_frost") or not north_ids.has("bow_northwind"):
		_fail("frostheim missing north weapons")
	elif north_ids.has("blade_abyss") or north_ids.has("staff_nether"):
		_fail("frostheim should not sell south weapons")
	elif north_ids.has("axe_glacier"):
		_fail("frostheim should not yet sell stoneguard+ axe_glacier")
	else:
		_pass("frostheim north shop filter")

	root.set_meta("village_town_id", "stoneguard")
	var sg_ids := {}
	for w3 in gs.shop_items_by_category("weapon"):
		sg_ids[str(w3.get("id", ""))] = true
	if not sg_ids.has("axe_glacier"):
		_fail("stoneguard missing axe_glacier")
	else:
		_pass("stoneguard unlocks axe_glacier")

	root.set_meta("village_town_id", "demonfall")
	var south_ids := {}
	for w4 in gs.shop_items_by_category("weapon"):
		south_ids[str(w4.get("id", ""))] = true
	if not south_ids.has("blade_abyss") or not south_ids.has("bow_doomstring"):
		_fail("demonfall missing south weapons")
	elif south_ids.has("sword_frost"):
		_fail("demonfall should not sell north weapons")
	elif south_ids.has("staff_nether"):
		_fail("demonfall should not yet sell abyssgate staff_nether")
	else:
		_pass("demonfall south shop filter")

	# Buy + equip a regional weapon
	root.set_meta("village_town_id", "frostheim")
	gs.gold = maxi(int(gs.gold), 10000)
	if not gs.buy_item("sword_frost", 1):
		_fail("buy sword_frost in frostheim")
	elif not gs.equip_item("m_lord", "sword_frost", 0):
		_fail("equip sword_frost on lord")
	else:
		_pass("buy+equip regional weapon")
	root.set_meta("village_town_id", "elderwood")

	# Insufficient gold block
	gs.gold = 10
	if gs.buy_item("sword_steel", 1):
		_fail("buy should fail when gold insufficient")
	else:
		_pass("insufficient gold blocked")

	gs.gold = 5000
	var before_sell_gold: int = gs.gold
	var before_sell_qty: int = gs.inventory_qty("sword_basic")
	var sell_price: int = gs.sell_price_of("sword_basic")
	if before_sell_qty <= 0:
		_fail("no sword_basic to sell")
	elif not gs.sell_item("sword_basic", 1, 0):
		_fail("sell sword")
	elif gs.gold != before_sell_gold + sell_price:
		_fail("sell gold mismatch")
	elif gs.inventory_qty("sword_basic") != before_sell_qty - 1:
		_fail("sold item qty did not decrease")
	else:
		_pass("sell sword + gold credit")

	# Re-buy for enhance path
	gs.buy_item("sword_basic", 1)
	var rate0: int = gs.enhance_success_rate(0)
	if rate0 <= 0:
		_fail("enhance success rate +0 invalid")
	else:
		_pass("enhance rate +0 = %d%%" % rate0)

	# Force success by temporarily setting rate path: call many times or patch.
	# Deterministic: set failure_rule keep and retry until success or 40 tries.
	var enhanced := false
	for i in 40:
		if gs.inventory_qty("sword_basic", 0) <= 0 and gs.inventory_qty("sword_basic", 1) > 0:
			enhanced = true
			break
		if gs.inventory_qty("sword_basic", 0) <= 0:
			gs.add_item("sword_basic", 1, 0)
		gs.add_item("enhance_stone", 2, 0)
		gs.gold = maxi(gs.gold, 500)
		var r: Dictionary = gs.enhance_item("sword_basic", 0)
		if bool(r.get("success", false)):
			enhanced = true
			break
	if not enhanced:
		_fail("could not enhance sword to +1 within retries")
	elif gs.inventory_qty("sword_basic", 1) < 1:
		_fail("enhanced sword +1 missing from inventory")
	else:
		_pass("enhance reached +1")

	# Max level gate
	gs.add_item("blade_rune", 1, 10)
	var blocked: Dictionary = gs.enhance_item("blade_rune", 10)
	if bool(blocked.get("ok", false)):
		_fail("max enhance should be blocked")
	else:
		_pass("max +10 enhance blocked")

	# Equip with enhance
	if not gs.equip_item("m_lord", "sword_basic", 1):
		_fail("equip enhanced sword")
	else:
		_pass("equip enhanced gear")

	# Socket gem path (uncommon+ gear has slots)
	gs.gold = maxi(gs.gold, 2000)
	gs.add_item("sword_steel", 1, 0)
	gs.add_item("crystal_shadow", 2, 0)
	gs.add_item("crystal_ice", 2, 0)
	if gs.socket_gem_catalog.is_empty():
		_fail("socket gem catalog empty")
	else:
		_pass("socket gem catalog size=%d" % gs.socket_gem_catalog.size())
	var sock_slots: int = gs.socket_slot_count("sword_steel", 0)
	if sock_slots < 1:
		_fail("sword_steel should have >=1 socket slot")
	else:
		_pass("sword_steel socket slots=%d" % sock_slots)
	var sock_res: Dictionary = gs.socket_gem_into_item("sword_steel", 0, [], "crystal_shadow", 0)
	if not bool(sock_res.get("ok", false)):
		_fail("socket gem into sword_steel: %s" % sock_res.get("message", ""))
	elif not gs.sockets_equal(sock_res.get("sockets", []), ["crystal_shadow"]):
		_fail("socket result mismatch %s" % str(sock_res.get("sockets", [])))
	else:
		_pass("socket crystal_shadow into sword_steel")
	if not gs.equip_item("m_lord", "sword_steel", 0, ["crystal_shadow"]):
		_fail("equip socketed sword")
	else:
		_pass("equip socketed gear")
	# Common gear has no slots
	var blocked_sock: Dictionary = gs.socket_gem_into_item("sword_basic", 1, [], "crystal_ice", 0)
	if bool(blocked_sock.get("ok", false)):
		_fail("common gear should not accept sockets")
	else:
		_pass("common gear socket blocked")

	# Scene loads
	for fid in ["shop", "blacksmith", "warehouse", "guild", "gate"]:
		root.set_meta("facility_id", fid)
		var err := change_scene_to_file("res://scenes/facilities/facility.tscn")
		await process_frame
		await process_frame
		if err != OK:
			_fail("load facility %s err=%s" % [fid, err])
		else:
			_pass("facility scene %s loads" % fid)

	var town_err := change_scene_to_file("res://scenes/town/town.tscn")
	await process_frame
	if town_err != OK:
		_fail("town load")
	else:
		_pass("town loads")

	print("=== RESULT: %s (%d fails) ===" % ["PASS" if _failed == 0 else "FAIL", _failed])
	quit(0 if _failed == 0 else 1)
