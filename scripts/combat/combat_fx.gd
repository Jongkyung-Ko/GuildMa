class_name CombatFx
extends RefCounted

## Floating numbers, white-flash helpers, camera shake, brief hit-stop.


## Effects draw above every hunt actor (they sort by y, up to the field height).
## Numbers also draw above speech bubbles (2000).
const HUNT_FX_Z := 1000
const HUNT_NUMBER_Z := 2100


static func spawn_number(parent: Node, world_pos: Vector2, amount: int, kind: String = "damage") -> void:
	if parent == null:
		return
	var look := _number_look(amount, kind)
	var ft := FloatingText.new()
	parent.add_child(ft)
	ft.global_position = world_pos + Vector2(randf_range(-6, 6), -52)
	ft.setup(look.text, look.color, look.size)


static func pop_number(parent: Node, anchor: Vector2, amount: int, kind: String = "damage", labels: Array[Rect2] = []) -> void:
	## Hunt number: jumps to a free spot above the actor and stays there, so hits stay readable.
	## labels: names and health bars on the field, left uncovered when there is room nearby.
	if parent == null or not parent.is_inside_tree():
		return
	var look := _number_look(amount, kind)
	var ft := FloatingText.new()
	parent.add_child(ft)
	ft.setup(look.text, look.color, look.size)
	ft.z_index = HUNT_NUMBER_Z
	ft.pop_to(anchor, kind == "crit", labels)


static func _number_look(amount: int, kind: String) -> Dictionary:
	var color := Color(1.0, 0.96, 0.92, 1)
	var size := 16
	var text := str(amount)
	match kind:
		"heal":
			color = Color(0.35, 0.95, 0.45, 1)
			text = "+%d" % amount
			size = 17
		"crit":
			color = Color(1.0, 0.88, 0.25, 1)
			size = 22
		"heavy":
			color = Color(1.0, 0.55, 0.2, 1)
			size = 19
		_:
			pass
	return {"text": text, "color": color, "size": size}


static func white_flash(sprite: CanvasItem, duration: float = 0.1) -> void:
	if sprite == null:
		return
	sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	var tw := sprite.create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 1, 1, 1), duration)


static func shake_sprite(node: Node2D, strength: float = 4.0, pulses: int = 3) -> Tween:
	if node == null:
		return null
	var base := node.position
	var tw := node.create_tween()
	for i in range(pulses):
		var off := Vector2(randf_range(-strength, strength), randf_range(-strength * 0.6, strength * 0.6))
		tw.tween_property(node, "position", base + off, 0.03)
	tw.tween_property(node, "position", base, 0.04)
	return tw


static func hit_stop(manager: Node, duration: float = 0.05) -> void:
	if manager == null or duration <= 0.0:
		return
	if manager.has_method("request_hit_stop"):
		manager.request_hit_stop(duration)
