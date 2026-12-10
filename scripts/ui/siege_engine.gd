extends Node2D

## Placed siege weapon. Ticks gate and/or defender damage for its duration.

signal finished(engine)

var field = null
var gate_id: String = ""
var item_id: String = ""
var display_name: String = ""
var ttl: float = 1.0
var tick_every: float = 1.0
var tick_left: float = 0.0
var shots_left: int = -1
var atk: float = 0.0
var gate_mult: float = 1.0
var hit_gate: bool = false
var hit_foes: bool = false
var aoe: bool = false
var pellet_count: int = 1
var ally_mit: float = 1.0
var _sprite: Sprite2D = null
var _label: Label = null


func setup(p_field, p_gate: String, item: Dictionary) -> void:
	field = p_field
	gate_id = p_gate
	item_id = str(item.get("id", ""))
	display_name = str(item.get("name", item_id))
	atk = float(item.get("atk", 0))
	gate_mult = float(item.get("gate_atk_mult", 1.0))
	ttl = maxf(0.5, float(item.get("duration_sec", 8)))
	tick_every = maxf(0.4, float(item.get("tick_sec", item.get("reload_sec", 2.5))))
	tick_left = 0.15
	aoe = bool(item.get("aoe", false))
	pellet_count = maxi(1, int(item.get("pellet_count", item.get("burst_count", 1))))
	ally_mit = float(item.get("ally_damage_taken_mult", 1.0))
	var role := str(item.get("siege_role", "GATE"))
	var contexts: Array = item.get("siege_contexts", [])
	var can_gate := contexts.has("siege_gate") or role == "GATE" or role == "DUAL"
	var can_foe := contexts.has("boss_zone") or role == "ASSAULT" or role == "DUAL"
	hit_gate = can_gate and atk > 0.0
	hit_foes = can_foe and atk > 0.0
	## Gate-only engines still chip the door; assault-only engines hit defenders.
	if not hit_gate and not hit_foes:
		hit_gate = atk > 0.0
	if item.has("shots"):
		shots_left = maxi(1, int(item.get("shots", 1)))
	_build_visual(item)
	z_index = 8


func _build_visual(item: Dictionary) -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.scale = Vector2(0.55, 0.55)
	var tex: Texture2D = null
	var move_path := str(item.get("sprite_move", ""))
	var icon_path := str(item.get("icon", ""))
	if move_path != "" and ResourceLoader.exists(move_path):
		tex = load(move_path) as Texture2D
	elif icon_path != "" and ResourceLoader.exists(icon_path):
		tex = load(icon_path) as Texture2D
	if tex:
		_sprite.texture = tex
	else:
		var stub := ColorRect.new()
		stub.size = Vector2(64, 64)
		stub.position = Vector2(-32, -32)
		stub.color = Color(0.85, 0.55, 0.2, 0.95)
		add_child(stub)
	add_child(_sprite)
	_label = Label.new()
	_label.position = Vector2(-70, -78)
	_label.size = Vector2(140, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 4)
	_label.text = display_name
	add_child(_label)


func _process(delta: float) -> void:
	if field == null:
		return
	ttl -= delta
	tick_left -= delta
	if _label:
		_label.text = "%s %.0fs" % [display_name, maxf(0.0, ttl)]
	if tick_left <= 0.0 and (shots_left != 0):
		tick_left = tick_every
		_fire()
		if shots_left > 0:
			shots_left -= 1
	if ttl <= 0.0 or shots_left == 0:
		finished.emit(self)
		queue_free()


func _fire() -> void:
	if field == null:
		return
	if hit_gate and not bool(field.is_breached(gate_id)):
		var dmg := atk * gate_mult
		field.apply_engine_gate_damage(gate_id, dmg)
	if hit_foes:
		field.apply_engine_foe_damage(gate_id, atk, aoe, pellet_count)
