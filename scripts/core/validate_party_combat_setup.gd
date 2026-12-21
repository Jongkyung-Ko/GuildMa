extends SceneTree

## Formation rows and saved combat policies apply when hunt combat starts.
## godot4 --headless --path . -s res://scripts/core/validate_party_combat_setup.gd

const CombatFieldBounds = preload("res://scripts/combat/combat_field_bounds.gd")
const SLOTS := [
	Vector2(400, 250),
	Vector2(430, 360),
	Vector2(400, 470),
	Vector2(320, 290),
	Vector2(320, 430),
]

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
	print("=== PARTY COMBAT SETUP: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== PARTY COMBAT SETUP ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	var pid := str(gs.get("expedition_party_id"))
	var ids: Array = gs.call("get_guild_party", pid)
	if ids.size() < 5:
		_fail("expedition party needs 5 members")
		_finish()
		return
	## Put the healer in the first front slot so spawn order is observable.
	var healer_id := ""
	for mid in ids:
		var m: Dictionary = gs.call("get_member_by_id", str(mid))
		if str(m.get("job", "")) == "healer":
			healer_id = str(mid)
			break
	if healer_id == "":
		_fail("no healer in expedition party")
		_finish()
		return
	var ordered: Array = [healer_id]
	for mid in ids:
		if str(mid) != healer_id:
			ordered.append(str(mid))
	if not bool(gs.call("set_guild_party", pid, ordered)):
		_fail("could not rewrite expedition order")
		_finish()
		return
	if str(gs.call("member_combat_stance", healer_id)) != "heal_focus":
		_fail("healer default stance")
	else:
		_pass("healer default stance is heal_focus")
	var lord_id := str(ordered[1])
	gs.call("set_member_combat_stance", lord_id, "defensive")
	if str(gs.call("member_combat_stance", lord_id)) != "defensive":
		_fail("saved stance did not stick")
	else:
		_pass("member stance saved")

	root.set_meta("hunt_id", "beginner_forest")
	root.set_meta("dungeon_id", "")
	root.set_meta("dungeon_floor", 0)
	root.set_meta("mission_quest_id", "")
	root.set_meta("hunt_spawn_at_start", true)
	root.set_meta("hunt_force_new", true)
	root.set_meta("combat_hunt_id", "beginner_forest")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	combat.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(combat)
	await process_frame
	await process_frame

	var allies: Array = combat.get_allies() if combat.has_method("get_allies") else combat.get("_allies")
	if allies == null or allies.size() != 5:
		_fail("expected 5 allies, got %s" % str(allies.size() if allies else 0))
		_finish()
		return
	var order_ok := true
	for i in 5:
		var actor = allies[i]
		if str(actor.get("member_id")) != str(ordered[i]):
			order_ok = false
			_fail("slot %d is %s, expected %s" % [i, str(actor.get("member_id")), str(ordered[i])])
		var expect: Vector2 = CombatFieldBounds.clamp_point(SLOTS[i], actor)
		if actor.global_position.distance_to(expect) >= 1.5:
			order_ok = false
			_fail("slot %d pos %s expected %s" % [i, str(actor.global_position), str(expect)])
		if int(actor.get("formation_slot")) != i:
			order_ok = false
			_fail("slot %d formation_slot=%s" % [i, str(actor.get("formation_slot"))])
	if order_ok:
		_pass("allies spawn in formation slot order")

	var healer_actor = allies[0]
	var lord_actor = allies[1]
	if str(combat.get_stance_for(healer_actor)) != "heal_focus":
		_fail("healer combat stance %s" % str(combat.get_stance_for(healer_actor)))
	else:
		_pass("healer enters combat on heal priority")
	if str(combat.get_stance_for(lord_actor)) != "defensive":
		_fail("saved defensive stance not applied")
	else:
		_pass("saved member stance applied at combat start")

	_finish()
