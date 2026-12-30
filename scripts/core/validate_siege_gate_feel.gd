extends SceneTree

## Closed-gate melee stand on the painted door; defenders shoot people over the wall.
## godot4 --headless --path . -s res://scripts/core/validate_siege_gate_feel.gd

const FighterScript := preload("res://scripts/ui/siege_fighter.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)


func _run() -> void:
	print("=== validate_siege_gate_feel ===")
	_check_zones()
	_check_door_approach()
	_check_shot_scale()
	_check_defender_targets_people()
	print("=== validate_siege_gate_feel done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _check_zones() -> void:
	for gate in ["서문", "중문", "동문"]:
		var allowed: Array = Zones.allowed(gate, "atk", true, false)
		var front: Vector2 = Zones.door_front(gate)
		var center: Vector2 = Zones.gate_center(gate)
		if not Zones.contains(allowed, front):
			_fail("%s door_front %s not in closed-gate attacker lane" % [gate, str(front)])
		else:
			_pass("%s door_front is walkable" % gate)
		if front.distance_to(center) > 80.0:
			_fail("%s door_front too far from painted door (%.1f)" % [gate, front.distance_to(center)])
		else:
			_pass("%s door_front is on the painted door (%.1f)" % [gate, front.distance_to(center)])
		var mouth_c: Vector2 = Zones.of(gate).mouth.get_center()
		if Zones.contains(allowed, mouth_c):
			_fail("%s closed gate still lets attackers through the door" % gate)
		else:
			_pass("%s closed gate still blocks mouth center" % gate)
		var def_allowed: Array = Zones.allowed(gate, "def", true, false)
		if Zones.contains(def_allowed, front) or Zones.contains(def_allowed, Zones.of(gate).outside.get_center()):
			_fail("%s defenders can leave the inside while the door holds" % gate)
		else:
			_pass("%s defenders stay inside while the door holds" % gate)


func _check_door_approach() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var field := MockField.new()
	host.add_child(field)
	for gate in ["서문", "중문", "동문"]:
		var f: Node = FighterScript.new()
		host.add_child(f)
		f.gate_id = gate
		f.siege_side = "atk"
		f.field = field
		f.member_id = "melee_%s" % gate
		f.formation_slot = 1
		f.attack_range = 78.0
		var spot: Vector2 = f._door_approach(Zones.door_front(gate))
		var allowed: Array = Zones.allowed(gate, "atk", true, false)
		if not Zones.contains(allowed, spot):
			_fail("%s melee approach left the closed-gate lane %s" % [gate, str(spot)])
		elif spot.distance_to(Zones.gate_center(gate)) > 140.0:
			_fail("%s melee approach still far from the door (%.1f at %s)" % [gate, spot.distance_to(Zones.gate_center(gate)), str(spot)])
		else:
			_pass("%s melee approach on the door (%.1f)" % [gate, spot.distance_to(Zones.gate_center(gate))])
		f.queue_free()
	host.queue_free()


func _check_shot_scale() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var field := MockField.new()
	host.add_child(field)
	var mage: Node = FighterScript.new()
	host.add_child(mage)
	mage.gate_id = "서문"
	mage.siege_side = "atk"
	mage.field = field
	mage.job = "mage"
	mage.matk = 40.0
	mage._hitting_gate = true
	mage._pending_damage = 12.0
	mage._damage_applied = false
	mage._apply_pending_damage()
	var bolt = null
	for c in host.get_children():
		if c is CombatProjectile:
			bolt = c
			break
	if bolt == null:
		_fail("structure shot did not spawn")
	elif float(bolt._visual_scale) > 1.05:
		_fail("structure shot scale %.2f (want 1.0 like character bolts)" % float(bolt._visual_scale))
	else:
		_pass("structure shot scale %.2f" % float(bolt._visual_scale))
	host.queue_free()


func _check_defender_targets_people() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var field := MockField.new()
	host.add_child(field)

	var mage: Node = FighterScript.new()
	host.add_child(mage)
	mage.gate_id = "서문"
	mage.siege_side = "def"
	mage.field = field
	mage.job = "mage"
	mage.sub_job = ""
	mage.atk = 20.0
	mage.matk = 40.0
	mage.attack_range = 180.0
	mage.attack_interval = 1.0
	mage._atk_timer = 0.0
	mage.position = Zones.defender_slot("서문", 0)
	mage.home = mage.position

	var tank: Node = FighterScript.new()
	host.add_child(tank)
	tank.gate_id = "서문"
	tank.siege_side = "atk"
	tank.field = field
	tank.job = "tank"
	tank.attack_range = 78.0
	tank.position = Zones.door_front("서문")
	tank._hitting_gate = true

	var eng := MockEngine.new()
	eng.position = tank.position + Vector2(-40, 80)
	field.fighters = [mage, tank]
	field.engines = [eng]

	if not mage._in_foe_range(tank):
		_fail("closed-gate mage cannot reach the tank at the door (d=%.1f range=%.1f)" % [mage.position.distance_to(tank.position), mage._foe_range()])
	else:
		_pass("closed-gate mage over-wall range reaches the tank")

	mage._physics_process(0.05)
	if mage._pending_engine != null:
		_fail("closed-gate mage shot the siege engine instead of the tank")
	elif mage._pending_target != tank:
		_fail("closed-gate mage did not attack the tank (target=%s engine=%s)" % [str(mage._pending_target), str(mage._pending_engine)])
	else:
		_pass("closed-gate mage attacks the tank at the door")

	host.queue_free()


class MockEngine extends Node2D:
	var is_dead: bool = false
	var item_id: String = "siege_tower"

	func is_attackable() -> bool:
		return true

	func take_damage(_n: float, _a = null, _o: Dictionary = {}) -> void:
		pass


class MockField extends Node:
	var fighters: Array = []
	var engines: Array = []
	var reduced_effects: bool = true
	var show_nameplates: bool = false
	var show_hp_bars: bool = false
	var view_rect := Rect2(0, 0, 4000, 3000)
	var live_rect := view_rect
	var has_view: bool = true

	func fighters_on(_gate: String) -> Array:
		return fighters

	func combat_peers(_fighter) -> Array:
		return fighters

	func engines_on(_gate: String) -> Array:
		return engines

	func is_combat_active() -> bool:
		return true

	func is_breached(_gate: String) -> bool:
		return false

	func any_gate_breached() -> bool:
		return false

	func command_of(_gate: String) -> String:
		return "공격"

	func is_gate_under_attack(_gate: String) -> bool:
		return true

	func threat_for(_gate: String, _asker) -> Variant:
		return null

	func set_context(_f) -> void:
		pass

	func apply_lane_multipliers(f) -> void:
		f._lane_attack = 1.0
		f._lane_taken = 1.0

	func attack_mul_for(_f) -> float:
		return 1.0

	func taken_mul_for(_f) -> float:
		return 1.0

	func get_combat_speed() -> float:
		return 1.0
