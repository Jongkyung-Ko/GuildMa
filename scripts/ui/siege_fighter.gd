extends "res://scripts/combat/party_member_actor.gd"

## Hunt actor pinned to one siege gate. Movement stays in that gate's lane.

const Zones := preload("res://scripts/ui/siege_zones.gd")
const SIEGE_VISUAL := 1.25

var gate_id: String = ""
var siege_side: String = "atk"
var field = null
var home: Vector2 = Vector2.ZERO
var _tint: Color = Color.WHITE
var _hitting_gate: bool = false


func _ready() -> void:
	super._ready()
	collision_layer = 0
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING


func mark_identity(enemy_guild: String) -> void:
	_tint = Color.WHITE
	if siege_side == "def":
		display_name = "%s · %s" % [enemy_guild, display_name]
		_tint = Color(1.0, 0.72, 0.72)
	elif siege_side == "lord":
		display_name = "군주 %s" % display_name
		_tint = Color(1.0, 0.94, 0.72)
	if _sprite:
		_sprite.modulate = _tint
	_sprite_scale *= SIEGE_VISUAL
	_apply_facing()
	if _name_label:
		_name_label.name = "Name"
		_name_label.visible = true
		_name_label.text = display_name
		_name_label.size = Vector2(200, 22)
		_name_label.position = Vector2(-100, -96)
		_name_label.add_theme_font_size_override("font_size", 16)
		_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_name_label.add_theme_constant_override("outline_size", 5)
		if siege_side == "def":
			_name_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.38))
		elif siege_side == "lord":
			_name_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
		else:
			_name_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	if _hp_bar:
		_hp_bar.position = Vector2(-28, -76)
		_hp_bar.size = Vector2(56, 5)


func _physics_process(delta: float) -> void:
	z_index = clampi(int((position.y - 900.0) / 80.0), 0, 12)
	if field != null:
		field.set_context(self)
	delta = _combat_delta(delta)
	_sync_anim_speed()
	_tick_skill_state(delta)
	_atk_timer = maxf(0.0, _atk_timer - delta)
	if _hit_lock_t > 0.0:
		_hit_lock_t -= delta
	if _hit_lock_t <= 0.0 and _anim_state == AnimState.HIT and not is_dead:
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
	_apply_lane_buffs()
	if is_dead:
		return
	if _sprite and _flash_t <= 0.0:
		_sprite.modulate = _tint
	if _flash_t > 0.0:
		_flash_t -= delta
	if _is_attacking():
		_attack_elapsed += delta
		var anim_dead := false
		if _attack_elapsed > 0.12:
			if _skill_cast_active:
				anim_dead = _skill_cast == null or not is_instance_valid(_skill_cast) or not _skill_cast.is_playing()
			else:
				anim_dead = _sprite == null or _sprite.animation != "attack" or not _sprite.is_playing()
		if anim_dead or _attack_elapsed >= _attack_timeout:
			var was_gate := _hitting_gate
			var dmg := _pending_damage
			_hitting_gate = false
			_finish_attack_cycle()
			if was_gate and field != null:
				field.damage_gate(gate_id, dmg)
			position = Zones.clamp_point(position, _allowed())
		return
	if not _combat_on():
		_hold(home, delta)
		return
	if job == "healer" and siege_side != "def" and _can_start_attack():
		var hurt = _hurt_friend()
		if hurt != null and position.distance_to(hurt.position) <= attack_range * 3.2:
			_face_pos(hurt.position)
			_perform_heal(hurt)
			return
	var foe = _pick_foe()
	if foe != null and position.distance_to(foe.position) <= attack_range:
		_face_pos(foe.position)
		_attack_or_skill(foe)
		return
	if foe != null:
		_step_toward(foe.position, delta)
		return
	if _should_break_gate():
		var door := Zones.door_point(gate_id)
		if position.distance_to(door) <= attack_range:
			_face_pos(door)
			_swing_at_gate()
			return
		_step_toward(door, delta)
		return
	_hold(home, delta)


func _combat_on() -> bool:
	if field == null:
		return false
	return bool(field.is_combat_active())


func _breached() -> bool:
	if field == null:
		return false
	return bool(field.is_breached(gate_id))


func _command() -> String:
	if field == null:
		return "방어"
	return str(field.command_of(gate_id))


func _should_break_gate() -> bool:
	if not _combat_on() or _breached() or siege_side == "def":
		return false
	var cmd := _command()
	return cmd == "공격" or cmd == "성문 돌파"


func _allowed() -> Array:
	var engaged := _combat_on()
	if siege_side == "lord":
		return Zones.allowed(gate_id, "lord", engaged)
	return Zones.allowed(gate_id, siege_side, engaged)


func _apply_lane_buffs() -> void:
	if field == null:
		return
	var mul := float(field.attack_mul_for(self))
	var taken := float(field.taken_mul_for(self))
	atk = _base_atk * mul
	matk = _base_matk * mul
	_damage_taken_mult = taken


func _pick_foe():
	if field == null or not _combat_on():
		return null
	var best = null
	var best_d := INF
	for other in field.fighters_on(gate_id):
		if other == self or other.is_dead:
			continue
		if not _is_foe(other):
			continue
		if siege_side == "def":
			var inside: Rect2 = Zones.of(gate_id).inside
			var mouth: Rect2 = Zones.of(gate_id).mouth
			if not inside.has_point(other.position) and not mouth.has_point(other.position):
				continue
		var d: float = position.distance_to(other.position)
		if d < best_d:
			best_d = d
			best = other
	return best


func _is_foe(other) -> bool:
	if siege_side == "def":
		return other.siege_side == "atk" or other.siege_side == "lord"
	return other.siege_side == "def"


func _hurt_friend():
	if field == null:
		return null
	var best = null
	var worst := 0.85
	for other in field.fighters_on(gate_id):
		if other == self or other.is_dead or _is_foe(other):
			continue
		var ratio: float = other.hp_ratio()
		if ratio < worst:
			worst = ratio
			best = other
	return best


func _step_toward(goal: Vector2, delta: float) -> void:
	var dest := goal
	if Zones.needs_mouth(gate_id, position, goal):
		dest = Zones.mouth_center(gate_id)
	var allowed: Array = _allowed()
	var delta_pos := dest - position
	if delta_pos.length() <= 8.0:
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
		return
	var nxt: Vector2 = position + delta_pos.normalized() * move_speed * delta
	nxt = _separate(nxt)
	nxt = Zones.clamp_point(nxt, allowed)
	_face_pos(nxt)
	position = nxt
	_set_anim_state(AnimState.WALK)
	_play_anim("walk")


func _hold(spot: Vector2, delta: float) -> void:
	if position.distance_to(spot) > 18.0:
		_step_toward(spot, delta)
		return
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")


func _separate(nxt: Vector2) -> Vector2:
	if field == null:
		return nxt
	var push := Vector2.ZERO
	for other in field.fighters_on(gate_id):
		if other == self or other.is_dead:
			continue
		var away: Vector2 = nxt - other.position
		var dist := away.length()
		if dist < 0.1:
			away = Vector2(1, 0)
			dist = 1.0
		if dist < 42.0:
			push += away.normalized() * (42.0 - dist)
	return nxt + push * 0.35


func _face_pos(where: Vector2) -> void:
	var dx := where.x - position.x
	if absf(dx) > 1.0:
		_face_right = dx > 0.0
		_apply_facing()


func _swing_at_gate() -> void:
	if not _can_start_attack():
		return
	_hitting_gate = true
	_arm_attack_cooldown()
	_pending_target = null
	_pending_damage = maxf(6.0, atk * 0.1)
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_attack_timeout = maxf(1.2, attack_interval * 1.25)
	_set_anim_state(AnimState.ATTACK_START)
	_play_anim("attack", true)
	_set_anim_state(AnimState.ATTACK_WINDUP)


func _clamp_to_field() -> void:
	position = Zones.clamp_point(position, _allowed())


func appear_at(spot: Vector2) -> void:
	home = spot
	position = spot
	velocity = Vector2.ZERO
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_atk_timer = 0.15
	_hit_lock_t = 0.0
	_hitting_gate = false
	_end_skill_cast()
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")
	_flash_t = 0.2
	if _sprite:
		_sprite.modulate = Color(1.6, 1.45, 0.7, 1.0)


func take_damage(amount: float, attacker: CombatCharacter = null, opts: Dictionary = {}) -> void:
	if is_dead:
		return
	# Siege exchanges run long: every incoming hit is halved.
	amount *= 0.5
	amount *= _damage_taken_mult
	if _barrier > 0.0 and amount > 0.0:
		var absorb := minf(_barrier, amount)
		_barrier -= absorb
		amount -= absorb
	if amount <= 0.01:
		return
	hp = maxf(0.0, hp - amount)
	if _hp_bar:
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)
	var heavy: bool = bool(opts.get("heavy", false))
	var magic: bool = bool(opts.get("magic", false))
	var kind := "heavy" if heavy or magic else "damage"
	if amount >= atk * 1.4:
		kind = "crit"
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_hit"):
		audio.play_hit()
	var parent_node: Node = get_parent()
	CombatFx.spawn_number(parent_node if parent_node else self, global_position, int(round(amount)), kind)
	_flash_t = 0.12
	if _sprite:
		_sprite.modulate = Color(2.2, 2.2, 2.2, 1.0)
	if attacker != null and is_instance_valid(attacker):
		var away := position - attacker.position
		if away.length() > 0.1:
			var kb := 14.0 if heavy else 8.0
			position = Zones.clamp_point(position + away.normalized() * kb, _allowed())
	if hp <= 0.0:
		_die()
		return
	if not _attack_blocks_hit_reaction():
		_begin_hit_reaction()


func receive_heal(amount: float, _healer: CombatCharacter = null) -> void:
	# Same siege rule as damage: heals land at half strength.
	super.receive_heal(amount * 0.5, _healer)


func friends() -> Array:
	var out: Array = []
	if field == null:
		return out
	for other in field.fighters_on(gate_id):
		if other.is_dead:
			continue
		if siege_side == "def":
			if other.siege_side == "def":
				out.append(other)
		elif other.siege_side != "def":
			out.append(other)
	return out


func foes() -> Array:
	var out: Array = []
	if field == null:
		return out
	for other in field.fighters_on(gate_id):
		if other.is_dead or not _is_foe(other):
			continue
		out.append(other)
	return out
