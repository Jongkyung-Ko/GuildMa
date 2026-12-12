extends SceneTree

## Headless check: siege fighters stacked on one point separate after resolve.
## godot4 --headless --path . -s res://scripts/core/validate_siege_separation.gd

const FighterScript := preload("res://scripts/ui/siege_fighter.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")
const GAP := 76.0

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)


func _make_fighter(host: Node, field: Node, slot: int, side: String) -> Node:
	var f: Node = FighterScript.new()
	host.add_child(f)
	f.gate_id = "서문"
	f.siege_side = side
	f.field = field
	f.member_id = "sep_%s_%d" % [side, slot]
	f.formation_slot = slot
	f.is_dead = false
	return f


func _min_pair_dist(units: Array) -> float:
	var best := INF
	for i in units.size():
		for j in range(i + 1, units.size()):
			best = minf(best, units[i].position.distance_to(units[j].position))
	return best


func _settle(units: Array, passes: int) -> void:
	for _p in passes:
		for f in units:
			f._resolve_overlap()


func _run() -> void:
	var host := Node2D.new()
	root.add_child(host)

	var field := MockField.new()
	host.add_child(field)

	var a := _make_fighter(host, field, 1, "atk")
	var b := _make_fighter(host, field, 2, "atk")
	var stack: Vector2 = Zones.slot(Zones.of("서문").outside, 0)
	a.position = stack
	b.position = stack
	field.fighters = [a, b]

	_settle([a, b], 2)
	var dist: float = a.position.distance_to(b.position)
	if dist + 0.5 < GAP or not is_finite(dist):
		_fail("stacked allies stayed too close (dist=%.1f need>=%.0f)" % [dist, GAP])
	else:
		_pass("stacked allies separated (dist=%.1f)" % dist)

	a.position = stack
	b.position = stack
	_settle([a, b], 4)
	dist = a.position.distance_to(b.position)
	if dist + 0.5 < GAP or not is_finite(dist):
		_fail("exact-overlap resolve failed (dist=%.1f)" % dist)
	else:
		_pass("exact-overlap resolve (dist=%.1f)" % dist)

	## Eight attackers piled on the west door must open a body gap inside the lane.
	var crowd: Array = []
	var door: Vector2 = Zones.door_point("서문")
	for i in 8:
		var f := _make_fighter(host, field, i + 1, "atk")
		f.position = door
		crowd.append(f)
	field.fighters = crowd
	_settle(crowd, 8)
	var crowd_min := _min_pair_dist(crowd)
	if crowd_min + 1.0 < GAP:
		_fail("door crowd stayed overlapped (min=%.1f)" % crowd_min)
	else:
		_pass("door crowd separated (min=%.1f)" % crowd_min)
	var allowed: Array = Zones.allowed("서문", "atk", true, false)
	var outside := 0
	for f in crowd:
		if not Zones.contains(allowed, f.position):
			outside += 1
	if outside > 0:
		_fail("separated attackers left the closed-gate lane (%d)" % outside)
	else:
		_pass("separated attackers stayed in the closed-gate lane")

	## Approach goals for different slots must not be identical.
	var g1: Vector2 = a._approach_goal(stack)
	var g2: Vector2 = b._approach_goal(stack)
	if g1.distance_to(g2) < 8.0:
		_fail("approach goals collapsed")
	else:
		_pass("approach goals diverge (%.1f)" % g1.distance_to(g2))

	print("=== validate_siege_separation done fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


class MockField extends Node:
	var fighters: Array = []

	func fighters_on(_gate: String) -> Array:
		return fighters

	func is_combat_active() -> bool:
		return true

	func is_breached(_gate: String) -> bool:
		return false

	func command_of(_gate: String) -> String:
		return "공격"

	func set_context(_f) -> void:
		pass

	func attack_mul_for(_f) -> float:
		return 1.0

	func taken_mul_for(_f) -> float:
		return 1.0
