extends SceneTree

## Members who go down on an expedition stay down: next room, next trip, until a lord skill or the infirmary.
## godot4 --headless --path . -s res://scripts/core/validate_downed_members.gd

var _ok := true
var _gs: Node
var _combat: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	_ok = _ok and ok
	print("%s: %s" % ["PASS" if ok else "FAIL", msg])


func _open(metas: Dictionary) -> void:
	if is_instance_valid(_combat):
		_combat.free()
	for key in ["hunt_id", "dungeon_id", "mission_quest_id", "mission_village_id", "combat_hunt_id"]:
		root.set_meta(key, str(metas.get(key, "")))
	root.set_meta("dungeon_floor", int(metas.get("dungeon_floor", 0)))
	root.set_meta("hunt_force_new", true)
	root.set_meta("hunt_spawn_at_start", true)
	_combat = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(_combat)
	await process_frame
	await process_frame


func _ally(id: String) -> Node:
	for a in _combat.get_allies():
		if is_instance_valid(a) and str(a.member_id) == id:
			return a
	return null


func _fell(who: Node) -> void:
	who.hp = 0.0
	who._die()
	who._finalize_death_emit()


func _win() -> void:
	_combat._spawn_queue.clear()
	for e in _combat._enemies:
		if is_instance_valid(e) and not e.is_dead:
			e.is_dead = true
	_combat._check_end_conditions()


func _next_room() -> void:
	for id in _gs.get_current_hunt_room().get("connected_rooms", {}).values():
		if id != null and str(id) != "" and not bool(_gs.get_active_hunt_map().rooms[str(id)].get("cleared", false)):
			_combat.travel_hunt_room(str(id))
			return


func _hurt(id: String) -> bool:
	return bool(_gs.get_member_by_id(id).get("injured", false))


func _run() -> void:
	_gs = root.get_node("/root/GameState")
	_gs.new_game()
	var ids: Array = _gs.expedition_member_ids()
	var mates: Array = ids.filter(func(id): return str(_gs.get_member_by_id(str(id)).job) != "lord")
	var away := str(mates[0])
	var down := str(mates[1])
	var hunt := {"hunt_id": "beginner_forest", "combat_hunt_id": "beginner_forest"}

	_gs.mark_member_injured(away, true)
	await _open(hunt)
	_check(_ally(away) == null and _combat.get_allies().size() == ids.size() - 1, "an injured member does not enter the hunt")

	_fell(_ally(down))
	_check(_hurt(down), "a fallen member is injured at once")
	var exp_away := int(_gs.get_member_by_id(away).exp)
	_gs.grant_party_exp(10)
	_check(int(_gs.get_member_by_id(away).exp) == exp_away, "a member left behind earns no EXP")
	_win()
	_check(_combat.phase == 2, "the rest win the room")
	_next_room()
	await process_frame
	_check(_combat.phase == 0 and _ally(down).is_dead and _ally(down).hp <= 0.0, "the fallen member stays down in the next room")

	var back: Node = _ally(down)
	_combat.lord_revive("atk", back, 0.3)
	_check(not back.is_dead and not _hurt(down), "a lord skill brings the member back and clears the injury")
	_gs.add_item("potion_revive", 2)
	_check(not _combat.use_combat_item("potion_revive").ok and _gs.inventory_qty("potion_revive") == 2, "a revival potion is not spent when nobody is down")
	_fell(back)
	_check(not _combat._party_heal_targets().has(back), "a health potion cannot reach a fallen member")
	_check(_combat.use_combat_item("potion_revive").ok and not back.is_dead and not _hurt(down)
		and absf(back.hp - back.hp_max * 0.3) < 1.0 and _gs.inventory_qty("potion_revive") == 1, "a revival potion gets a member up with 30% HP")
	_fell(back)
	_combat._report_downed()

	await _open(hunt)
	_check(_ally(down) == null and _ally(away) == null, "both are missing from the next hunt")
	_gs.gold = 9999
	_gs.heal_member(down)
	await _open(hunt)
	_check(_ally(down) != null and _ally(away) == null, "the infirmary brings a member back")

	## Missions and dungeons follow the same rule.
	var floor_id := "elderwood"
	var dungeon := str(_gs.get_village_boss_link(floor_id).dungeon_id)
	_gs.ensure_dungeon_progress(dungeon)
	await _open({"dungeon_id": dungeon, "dungeon_floor": 1, "combat_hunt_id": "dungeon_%s_f1" % dungeon})
	_fell(_ally(down))
	_win()
	_combat.travel_dungeon_floor(1)
	await process_frame
	_check(_combat.phase == 0 and _ally(down).is_dead, "the fallen member stays down on the next dungeon floor")

	## The lord alone down: the others still go.
	_gs.heal_all_injured()
	var lord := str(ids.filter(func(id): return not mates.has(id))[0])
	_gs.mark_member_injured(lord, true)
	await _open(hunt)
	for i in 30:
		await process_frame
	_check(_ally(lord) == null and _combat.get_allies().size() == mates.size() and _combat.phase == 0, "the party fights on without an injured lord")

	## Wipe: nobody can move on or set out.
	for id in mates:
		_fell(_ally(str(id)))
	_check(_combat.phase == 3 and ids.all(func(id): return _hurt(str(id))), "a wipe injures everyone")
	var room := str(_gs.get_current_hunt_room().get("id", ""))
	_next_room()
	_check(_combat.phase == 3 and str(_gs.get_current_hunt_room().get("id", "")) == room, "a wiped party cannot move to another room")
	_check(_gs.expedition_gate_reason() != "" and not bool(_gs.plan_village_entry("elderwood", "hunt").ok)
		and _gs.expedition_block_reason(_gs.expedition_party_id) != "", "a wiped party cannot set out")
	var wiped_party := str(_gs.expedition_party_id)
	for pid in _gs.list_guild_party_ids():
		if _gs.expedition_block_reason(str(pid)) == "":
			_gs.set_expedition_party(str(pid))
			break
	_check(str(_gs.expedition_party_id) != wiped_party and _gs.expedition_gate_reason() == "", "another party can still set out")
	_gs.set_expedition_party(wiped_party)
	_gs.heal_all_injured()
	_check(_gs.expedition_gate_reason() == "", "after treatment it can")
	print("=== DOWNED MEMBERS RESULT: %s ===" % ("PASS" if _ok else "FAIL"))
	quit(0 if _ok else 1)
