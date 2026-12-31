extends SceneTree

## Hunting ground boss grows with clears, and drop materials can only be sold.
## godot4 --headless --path . -s res://scripts/core/validate_hunt_boss_level.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs := root.get_node("/root/GameState")
	gs.call("new_game")
	var sell_only: Array = gs.catalog_items.filter(func(it): return it.get("shop", true) == false and int(it.get("price", 0)) > 0 and str(it.get("category", "")) == "material").map(func(it): return str(it.id))
	_expect(sell_only.size() == 16, "16 sell-only materials (%d)" % sell_only.size())
	_check_every_drop_is_known(gs)
	for id in sell_only:
		var item: Dictionary = gs.call("get_item", id)
		_expect(not item.is_empty(), "%s is in the catalog" % id)
		_expect(not gs.call("item_available_in_shop", item, "elderwood"), "%s cannot be bought" % id)
		_expect(ResourceLoader.exists(str(item.get("icon", ""))), "%s has an icon" % id)
		gs.call("add_item", id, 1)
		var gold: int = gs.gold
		_expect(gs.call("sell_item", id) and gs.gold == gold + int(gs.call("sell_price_of", id)), "%s sells for %d G" % [id, gs.call("sell_price_of", id)])

	root.set_meta("village_town_id", "elderwood")
	root.get_node("/root/SceneRouter").call("go_village_hunt", "elderwood", true)
	for i in 60:
		await process_frame
	var combat := current_scene
	if combat == null or not combat.has_method("_spawn_one_enemy"):
		combat = root.find_children("*", "", true, false).filter(func(n): return n.has_method("_spawn_one_enemy"))[0]
	var data: Dictionary = combat.call("_enemy_def_by_id", "boss_fenrir")
	var base: Dictionary = gs.call("get_boss_def", "fenrir")
	for clears in [0, 1, 3]:
		gs.hunt_progress["beginner_forest"].merge({"clear_count": clears, "level_bonus": clears}, true)
		_expect(combat.call("is_hunt_combat"), "%d clears: in a hunt" % clears)
		var boss: Node = combat.call("_spawn_one_enemy", data, 0)
		var want: float = float(base.hp) * (1.0 + 0.22 * clears)
		_expect(absf(float(boss.hp_max) - want) < 1.5, "%d clears: boss HP %.0f (want %.0f)" % [clears, boss.hp_max, want])
		_expect(absf(float(boss.atk) - float(base.atk) * (1.0 + 0.12 * clears)) < 1.0, "%d clears: boss ATK %.1f" % [clears, boss.atk])
	print("=== HUNT BOSS LEVEL RESULT: %s ===" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


## A drop outside the catalog has no name or icon, and a boss does not hand it out at all.
func _check_every_drop_is_known(gs: Node) -> void:
	var missing := {}
	for link in gs.call("list_village_boss_links"):
		var ids: Array = gs.call("get_hunt_def", link.hunt_id).get("reward_table", {}).get("materials", []).duplicate()
		var rewards: Dictionary = gs.call("get_boss_def", link.boss_id).get("rewards", {})
		for entry in rewards.get("materials", []) + rewards.get("items", []):
			ids.append(entry.id)
		for id in ids:
			if gs.call("get_item", id).is_empty():
				missing[id] = true
	_expect(missing.is_empty(), "every hunt and boss drop is in the catalog %s" % str(missing.keys()))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
