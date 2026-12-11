extends SceneTree

## Headless check: siege fighters stacked on one point separate after resolve.
## godot4 --headless --path . -s res://scripts/core/validate_siege_separation.gd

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
	var host := Node2D.new()
	root.add_child(host)

	var field := MockField.new()
	host.add_child(field)

	var a: Node = FighterScript.new()
	var b: Node = FighterScript.new()
	host.add_child(a)
	host.add_child(b)
	a.gate_id = "west"
	b.gate_id = "west"
	a.siege_side = "atk"
	b.siege_side = "atk"
	a.field = field
	b.field = field
	a.member_id = "sep_a"
	b.member_id = "sep_b"
	a.formation_slot = 1
	b.formation_slot = 2
	a.is_dead = false
	b.is_dead = false
	## Stack both on the same outside-lane point.
	var stack := Zones.slot(Zones.of("west").outside, 0)
	a.position = stack
	b.position = stack
	field.fighters = [a, b]

	a._resolve_overlap()
	b._resolve_overlap()
	## Second pass — mutual push should settle further apart.
	a._resolve_overlap()
	b._resolve_overlap()

	var dist: float = a.position.distance_to(b.position)
	if dist < 28.0:
		_fail("stacked fighters stayed too close (dist=%.1f)" % dist)
	else:
		_pass("stacked fighters separated (dist=%.1f)" % dist)

	## Exact-zero pair should not NaN / stay glued after hard nudge.
	a.position = stack
	b.position = stack
	for _i in 4:
		a._resolve_overlap()
		b._resolve_overlap()
	dist = a.position.distance_to(b.position)
	if dist < 24.0 or not is_finite(dist):
		_fail("exact-overlap resolve failed (dist=%.1f)" % dist)
	else:
		_pass("exact-overlap resolve (dist=%.1f)" % dist)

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
