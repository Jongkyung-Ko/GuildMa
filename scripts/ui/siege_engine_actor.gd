extends Node2D

## Deployable siege engine: sits near the lord and damages that gate on a timer.

const Zones := preload("res://scripts/ui/siege_zones.gd")

## Match siege_field archer scaling, then ×2 as requested.
static func archer_siege_range() -> float:
	var base := 36.0
	var archer := maxf(base * 1.85, 110.0)
	return maxf(archer * 2.2, 220.0)


static func engine_range() -> float:
	return archer_siege_range() * 2.0


var field = null
var item_id: String = ""
var item_name: String = ""
var gate_id: String = ""
var atk: float = 40.0
var duration_sec: float = 15.0
var tick_sec: float = 2.5
var projectile_kind: String = "stone"
var move_path: String = ""
var attack_path: String = ""
var projectile_path: String = ""

var _sprite: Sprite2D
var _label: Label
var _remain: float = 0.0
var _tick: float = 0.0
var _phase: String = "move" ## move | attack | done
var _phase_t: float = 0.0
var _shots: int = -1
var _fired: int = 0


func setup(p_field, item: Dictionary, p_gate: String, at_pos: Vector2) -> void:
	field = p_field
	item_id = str(item.get("id", ""))
	item_name = str(item.get("name", item_id))
	gate_id = p_gate
	atk = float(item.get("atk", 40))
	duration_sec = maxf(1.0, float(item.get("duration_sec", 15)))
	tick_sec = maxf(0.8, float(item.get("tick_sec", item.get("reload_sec", 2.5))))
	if item.has("shots"):
		_shots = int(item.get("shots", 1))
	elif item.has("burst_count"):
		_shots = int(item.get("burst_count", 12))
		tick_sec = maxf(0.35, tick_sec / 3.0)
	projectile_kind = str(item.get("projectile_kind", "stone"))
	move_path = str(item.get("sprite_move", ""))
	attack_path = str(item.get("sprite_attack", ""))
	projectile_path = str(item.get("sprite_projectile", ""))
	position = at_pos
	_remain = duration_sec
	_tick = 0.35
	_phase = "move"
	_phase_t = 0.55
	_build_visual()


func _build_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.scale = Vector2(0.42, 0.42)
	add_child(_sprite)
	_set_tex(move_path if move_path != "" else attack_path)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-70, -78)
	_label.size = Vector2(140, 22)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 4)
	_label.text = item_name
	add_child(_label)
	z_index = 8


func _set_tex(path: String) -> void:
	if _sprite == null or path == "" or not ResourceLoader.exists(path):
		return
	_sprite.texture = load(path) as Texture2D


func _process(delta: float) -> void:
	if _phase == "done":
		return
	_remain -= delta
	_phase_t = maxf(0.0, _phase_t - delta)
	if _phase == "move" and _phase_t <= 0.0:
		_phase = "attack"
		_set_tex(attack_path if attack_path != "" else move_path)
	_tick -= delta
	if _label:
		_label.text = "%s %.0fs" % [item_name, maxf(0.0, _remain)]
	if _remain <= 0.0 or (_shots >= 0 and _fired >= _shots and _tick <= 0.0):
		_finish()
		return
	if _tick > 0.0:
		return
	_tick = tick_sec
	_try_fire()


func _try_fire() -> void:
	if field == null or not is_instance_valid(field):
		return
	if not bool(field.is_combat_active()):
		return
	if bool(field.is_breached(gate_id)):
		_finish()
		return
	var door: Vector2 = Zones.door_point(gate_id)
	var dist := position.distance_to(door)
	if dist > engine_range():
		if field.has_method("log_line"):
			pass
		return
	_phase = "attack"
	_set_tex(attack_path if attack_path != "" else move_path)
	_fired += 1
	_spawn_projectile(door)
	var dmg := maxf(8.0, atk * 0.35)
	if projectile_kind == "pellets":
		dmg = maxf(6.0, atk * 0.55)
	elif projectile_kind == "impact":
		dmg = maxf(10.0, atk * 0.45)
	elif projectile_kind == "explosion":
		dmg = maxf(12.0, atk * 0.8)
	if field.has_method("damage_gate_engine"):
		field.damage_gate_engine(gate_id, dmg)
	elif field.has_method("damage_gate"):
		field.damage_gate(gate_id, dmg)


func _spawn_projectile(target: Vector2) -> void:
	if projectile_path == "" or not ResourceLoader.exists(projectile_path):
		return
	var bolt := Sprite2D.new()
	bolt.texture = load(projectile_path) as Texture2D
	bolt.centered = true
	bolt.scale = Vector2(0.28, 0.28)
	bolt.z_index = 9
	bolt.global_position = global_position + Vector2(0, -20)
	var parent_n: Node = get_parent()
	if parent_n == null:
		return
	parent_n.add_child(bolt)
	var dir := target - bolt.global_position
	if dir.length() > 0.01:
		bolt.rotation = dir.angle()
	var tw := create_tween()
	tw.tween_property(bolt, "global_position", target, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(bolt):
			bolt.queue_free()
	)


func _finish() -> void:
	_phase = "done"
	if field != null and field.has_method("on_siege_engine_finished"):
		field.on_siege_engine_finished(self)
	queue_free()
