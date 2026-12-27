extends "res://scripts/combat/party_member_actor.gd"

## Hunt actor pinned to one siege gate. Movement stays in that gate's lane.

const Zones := preload("res://scripts/ui/siege_zones.gd")
const SIEGE_VISUAL := 1.25
## Center gap that keeps scaled siege bodies from covering each other.
## Kept at melee reach (fighters spawn with attack_range >= 78) so they can still swing.
const BODY_GAP := 76.0
const SEPARATION_ITERS := 6
const APPROACH_RING := 40.0
const DOOR_SPREAD := 36.0

var gate_id: String = ""
var siege_side: String = "atk"
var field = null
var home: Vector2 = Vector2.ZERO
var _tint: Color = Color.WHITE
var _hitting_gate: bool = false
var _pending_engine = null
var _last_attacker = null
var _assist_focus = null
var _assist_t: float = 0.0
var _death_fx_playing: bool = false
var _death_mat: ShaderMaterial = null
var _allow_key: String = ""
var _allow_rects: Array = []


func _ready() -> void:
	super._ready()
	collision_layer = 0
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING


func mark_identity(enemy_guild: String) -> void:
	_tint = Color.WHITE
	var is_enemy_lord := siege_side == "def" and str(job) == "lord"
	if is_enemy_lord:
		display_name = "%s 군주 %s" % [enemy_guild, display_name]
		_tint = Color(1.0, 0.5, 0.42)
	elif siege_side == "def":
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
		_name_label.size = Vector2(220, 22)
		## Give each nearby fighter its own nameplate row so labels stay readable.
		var name_lift := 20.0 * float(_crowd_index() % 5)
		_name_label.position = Vector2(-110, -96.0 - name_lift)
		_name_label.z_as_relative = false
		_name_label.z_index = 24
		_name_label.add_theme_font_size_override("font_size", 16)
		_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_name_label.add_theme_constant_override("outline_size", 5)
		if is_enemy_lord:
			_name_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.28))
		elif siege_side == "def":
			_name_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.38))
		elif siege_side == "lord":
			_name_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
		else:
			_name_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	if _hp_bar:
		var bar_lift := 20.0 * float(_crowd_index() % 5)
		_hp_bar.position = Vector2(-28, -76.0 - bar_lift)
		_hp_bar.z_as_relative = false
		_hp_bar.z_index = 24
		_hp_bar.size = Vector2(56, 5)


func _physics_process(delta: float) -> void:
	## Stay above the gate house (z 6) so the door art cannot hide the body while the name still draws.
	z_index = 8 + clampi(int((position.y - 900.0) / 80.0), 0, 12)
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
	if _assist_t > 0.0:
		_assist_t = maxf(0.0, _assist_t - delta)
		if _assist_t <= 0.0:
			_assist_focus = null
	if is_dead:
		return
	if _stun_t > 0.0:
		_stun_t = maxf(0.0, _stun_t - delta)
		velocity = Vector2.ZERO
		if _stun_t <= 0.0 and _anim_state != AnimState.HIT:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")
		return
	if _sprite and _flash_t <= 0.0 and not bomb_flicker_active():
		_sprite.modulate = _tint
	if _flash_t > 0.0:
		_flash_t -= delta
	_tick_bomb_flicker(delta)
	if _sprite and not bomb_flicker_active() and _flash_t <= 0.0:
		_sprite.modulate = _tint
	_sync_party_buff_fx()
	_tick_party_buff_fx(delta)
	_boost_party_buff_sparkles()
	if _is_attacking():
		_attack_elapsed += delta
		var anim_dead := false
		if _attack_elapsed > 0.12:
			if _skill_cast_active:
				anim_dead = _skill_cast == null or not is_instance_valid(_skill_cast) or not _skill_cast.is_playing()
			else:
				anim_dead = _sprite == null or _sprite.animation != "attack" or not _sprite.is_playing()
		if anim_dead or _attack_elapsed >= _attack_timeout:
			## Gate/engine damage is applied inside _apply_pending_damage. The attack-finished
			## signal can end the swing first and would otherwise drop _pending_damage.
			_finish_attack_cycle()
			_hitting_gate = false
			_pending_engine = null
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
	var eng = _pick_engine()
	var eng_range := _structure_range()
	if _is_ranged_unit() and eng != null and position.distance_to(eng.position) <= eng_range:
		var foe_close := foe != null and position.distance_to(foe.position) <= attack_range * 0.5
		if not foe_close:
			_face_pos(eng.position)
			_swing_at_engine(eng)
			return
	if foe != null and position.distance_to(foe.position) <= attack_range:
		_face_pos(foe.position)
		_attack_or_skill(foe)
		return
	if foe != null:
		_step_toward(_approach_goal(foe.position), delta)
		return
	if eng != null and position.distance_to(eng.position) <= eng_range:
		_face_pos(eng.position)
		_swing_at_engine(eng)
		return
	if eng != null:
		_step_toward(_approach_goal(eng.position), delta)
		return
	if _should_break_gate():
		var door := _door_approach(Zones.door_point(gate_id))
		var reach := _structure_range() if _is_ranged_unit() else attack_range
		if position.distance_to(door) <= reach:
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
	var breached := _breached()
	var side := "lord" if siege_side == "lord" else siege_side
	var key := "%s|%s|%d|%d" % [gate_id, side, 1 if engaged else 0, 1 if breached else 0]
	if key != _allow_key:
		_allow_key = key
		_allow_rects = Zones.allowed(gate_id, side, engaged, breached)
	return _allow_rects


func _boost_party_buff_sparkles() -> void:
	## Map zoom shrinks the shared 7px motes until the rainbow buff disappears in the crowd.
	if _party_sparkles == null or not is_instance_valid(_party_sparkles):
		return
	_party_sparkles.scale = Vector2(2.6, 2.6)
	_party_sparkles.z_as_relative = false
	_party_sparkles.z_index = 32


func _apply_lane_buffs() -> void:
	if field == null:
		return
	var mul := float(field.attack_mul_for(self))
	var taken := float(field.taken_mul_for(self))
	var atk_b := 0.0
	var matk_b := 0.0
	var def_b := 0.0
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		atk_b += float(b.get("atk_bonus", 0.0))
		matk_b += float(b.get("matk_bonus", 0.0))
		def_b += float(b.get("def_bonus", 0.0))
	atk = _base_atk * mul * (1.0 + atk_b)
	matk = _base_matk * mul * (1.0 + matk_b)
	_damage_taken_mult = taken / (1.0 + def_b)


func _is_ranged_unit() -> bool:
	if job == "mage":
		return true
	return job == "dps" and sub_job == "archer"


func _structure_shot_kind() -> String:
	if job == "mage":
		return "magic"
	if job == "dps" and sub_job == "archer":
		return "arrow"
	return ""


func _structure_range() -> float:
	if _is_ranged_unit():
		return maxf(attack_range * 1.85, 380.0)
	return attack_range


func _pick_engine():
	if field == null or not _combat_on():
		return null
	if siege_side != "def":
		return null
	if not _is_ranged_unit() and not _breached():
		return null
	if not field.has_method("engines_on"):
		return null
	var best = null
	var best_score := -INF
	for eng in field.engines_on(gate_id):
		if eng == null or not is_instance_valid(eng):
			continue
		if bool(eng.get("is_dead")):
			continue
		var d: float = position.distance_to(eng.position)
		var score := 1400.0 - d
		if str(eng.get("item_id")) == "siege_tower":
			score += 500.0
		if score > best_score:
			best_score = score
			best = eng
	return best


func _pick_foe():
	if field == null or not _combat_on():
		return null
	var assist = _resolve_assist_target()
	if assist != null:
		return assist
	var best = null
	var best_score := -INF
	var gate_under_attack: bool = field != null and bool(field.is_gate_under_attack(gate_id))
	for other in field.fighters_on(gate_id):
		if other == self or other.is_dead:
			continue
		if not _is_foe(other):
			continue
		if not _can_target_foe(other):
			continue
		var d: float = position.distance_to(other.position)
		var score := 1000.0 - d
		# Defenders focus the guild that is hitting their gate / allies.
		if siege_side == "def":
			if gate_under_attack and (other.siege_side == "atk" or other.siege_side == "lord"):
				score += 400.0
			if other._hitting_gate:
				score += 600.0
			if _is_ranged_unit() and Zones.chamber(gate_id, other.position) == "out":
				score += 250.0
		if score > best_score:
			best_score = score
			best = other
	return best


func _resolve_assist_target():
	if _assist_focus != null and is_instance_valid(_assist_focus) and not _assist_focus.is_dead:
		if _is_foe(_assist_focus) and _can_target_foe(_assist_focus):
			return _assist_focus
	if _last_attacker != null and is_instance_valid(_last_attacker) and not _last_attacker.is_dead:
		if _is_foe(_last_attacker) and _can_target_foe(_last_attacker):
			return _last_attacker
	if field != null:
		var threat = field.threat_for(gate_id, self)
		if threat != null and is_instance_valid(threat) and not threat.is_dead:
			if _is_foe(threat) and _can_target_foe(threat):
				return threat
	return null


func _can_target_foe(other) -> bool:
	if other == null or not is_instance_valid(other):
		return false
	if siege_side != "def":
		# Closed gate: attackers cannot fight defenders — only the door.
		if not _breached():
			return false
		return true
	# Defenders: hold the keep. Closed gate → only ranged/magic may fire outside.
	var chamber := Zones.chamber(gate_id, other.position)
	if chamber == "in" or chamber == "mouth":
		return true
	if chamber == "out":
		if _breached():
			return true
		return _is_ranged_unit()
	return false


func _is_foe(other) -> bool:
	if siege_side == "def":
		return other.siege_side == "atk" or other.siege_side == "lord"
	return other.siege_side == "def"


func call_assist(attacker) -> void:
	if attacker == null or not is_instance_valid(attacker) or attacker.is_dead:
		return
	_assist_focus = attacker
	_assist_t = 4.0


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
	position = Zones.clamp_point(nxt, allowed)
	_face_pos(position)
	_set_anim_state(AnimState.WALK)
	_play_anim("walk")


func _hold(spot: Vector2, delta: float) -> void:
	if position.distance_to(spot) > 18.0:
		_step_toward(spot, delta)
		return
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")


func _crowd_index() -> int:
	if formation_slot != 0:
		return abs(formation_slot)
	if member_id != "":
		return abs(hash(member_id)) % 97
	return abs(get_instance_id()) % 97


func _approach_goal(goal: Vector2) -> Vector2:
	## Ring offset so several melee units do not chase the exact same pixel.
	var idx := _crowd_index()
	var ang := TAU * float(idx % 8) / 8.0 + float(idx) * 0.31
	return goal + Vector2(cos(ang), sin(ang)) * APPROACH_RING


func _door_approach(door: Vector2) -> Vector2:
	## Stagger across the mouth so gate-breakers do not stack on door_point.
	var idx := _crowd_index()
	var along := Vector2(0.0, 1.0) if Zones.horizontal(gate_id) else Vector2(1.0, 0.0)
	var depth := Vector2(1.0, 0.0) if Zones.horizontal(gate_id) else Vector2(0.0, 1.0)
	var col := float((idx % 5) - 2)
	var row := float(idx % 3)
	return door + along * (DOOR_SPREAD * col) + depth * (BODY_GAP * 0.55 * row)


var _name_shift: float = 0.0


func set_name_lane(row: int) -> void:
	## Place this fighter's name and HP bar on a dedicated row above the body.
	## Keep each name close to its own body. A tall stack reads as a detached label.
	var lift := 16.0 * float(posmod(row, 4))
	if _name_label:
		_name_label.position = Vector2(-110.0 + _name_shift, -96.0 - lift)
	if _hp_bar:
		_hp_bar.position = Vector2(-28.0 + _name_shift, -76.0 - lift)


func set_name_shift(shift: float) -> void:
	_name_shift = shift
	if _name_label:
		_name_label.position.x = -110.0 + _name_shift
	if _hp_bar:
		_hp_bar.position.x = -28.0 + _name_shift


func _resolve_overlap() -> void:
	## Push living fighters on this gate apart, then keep each body inside its lane.
	if is_dead or field == null:
		return
	for _i in SEPARATION_ITERS:
		_separate_once()
		position = Zones.clamp_point(position, _allowed())


func _separate_once() -> void:
	if field == null:
		return
	for other in field.fighters_on(gate_id):
		if other == self or other.is_dead:
			continue
		var away: Vector2 = position - other.position
		var dist := away.length()
		if dist < 0.05:
			## Stable split when two bodies share the exact same point.
			var sign := 1.0 if _crowd_index() >= other._crowd_index() else -1.0
			away = Vector2(sign, sign * 0.65)
			dist = away.length()
		if dist >= BODY_GAP:
			continue
		var dir := away / dist
		var need := BODY_GAP - dist
		## Each side takes half; the lane clamp may hand the rest to the next pass.
		var self_before := position
		position = Zones.clamp_point(position + dir * (need * 0.5), _allowed())
		var moved := position.distance_to(self_before)
		var rest := maxf(0.0, need * 0.5 + (need * 0.5 - moved))
		if other.has_method("_allowed"):
			other.position = Zones.clamp_point(other.position - dir * rest, other._allowed())
		else:
			other.position = other.position - dir * rest


func _face_pos(where: Vector2) -> void:
	var dx := where.x - position.x
	if absf(dx) > 1.0:
		_face_right = dx > 0.0
		_apply_facing()


func _apply_pending_damage() -> void:
	## Gate / engine swings have no CombatCharacter target, so the base apply would no-op.
	if (_hitting_gate or _pending_engine != null) and not _damage_applied:
		var dmg := _pending_damage
		var eng = _pending_engine
		var hitting_gate := _hitting_gate
		var kind := _structure_shot_kind()
		_hitting_gate = false
		_pending_engine = null
		_damage_applied = true
		_pending_damage = 0.0
		_pending_target = null
		if kind != "":
			var aim := _gate_aim()
			var hit := Callable(self, "_on_gate_shot_hit").bind(dmg)
			if eng != null and is_instance_valid(eng):
				aim = eng.position + Vector2(0, -42)
				hit = Callable(self, "_on_engine_shot_hit").bind(eng, dmg)
			_launch_structure_shot(aim, dmg, kind, hit)
			return
		if eng != null and is_instance_valid(eng) and eng.has_method("take_damage"):
			eng.take_damage(dmg, self, {"ranged": false})
		elif hitting_gate and field != null and dmg > 0.0:
			field.damage_gate(gate_id, dmg)
		return
	super._apply_pending_damage()


func _gate_aim() -> Vector2:
	return Zones.gate_center(gate_id) + Vector2(0, -18)


func _on_gate_shot_hit(dmg: float) -> void:
	if field != null and dmg > 0.0:
		field.damage_gate(gate_id, dmg)


func _on_engine_shot_hit(eng, dmg: float) -> void:
	if eng != null and is_instance_valid(eng) and eng.has_method("take_damage") and dmg > 0.0:
		eng.take_damage(dmg, self, {"ranged": true, "magic": job == "mage"})


func _launch_structure_shot(aim: Vector2, dmg: float, kind: String, on_hit: Callable) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if kind == "magic":
		if audio and audio.has_method("play_magic"):
			audio.play_magic()
	elif audio and audio.has_method("play_ui_click"):
		audio.play_ui_click()
	var bolt := CombatProjectile.new()
	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(bolt)
	else:
		add_child(bolt)
	var origin := position + (muzzle_global() - global_position)
	var dist := origin.distance_to(aim)
	var travel := clampf(dist / 380.0, 0.55, 0.92)
	bolt.setup_point(origin, aim, dmg, self, field, travel, kind, on_hit, 4.4)
	attacks_landed += 1
	projectiles_fired += 1
	if kind == "magic" and has_method("_after_magic_cast"):
		_after_magic_cast()


func _swing_at_gate() -> void:
	if not _can_start_attack():
		return
	_hitting_gate = true
	_pending_engine = null
	_arm_attack_cooldown()
	_pending_target = null
	## Physical chip only; gate DEF is applied in field.damage_gate.
	_pending_damage = maxf(1.0, atk * 0.1)
	if job == "mage":
		_pending_damage = maxf(1.0, matk * 0.12)
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_attack_timeout = maxf(1.2, attack_interval * 1.25)
	_set_anim_state(AnimState.ATTACK_START)
	_play_anim("attack", true)
	_set_anim_state(AnimState.ATTACK_WINDUP)


func _swing_at_engine(eng) -> void:
	if not _can_start_attack() or eng == null or not is_instance_valid(eng):
		return
	_hitting_gate = false
	_pending_engine = eng
	_arm_attack_cooldown()
	_pending_target = null
	_pending_damage = maxf(6.0, atk * 0.28)
	if job == "mage":
		_pending_damage = maxf(8.0, matk * 0.32)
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
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_atk_timer = 0.15
	_hit_lock_t = 0.0
	_hitting_gate = false
	_pending_engine = null
	_end_skill_cast()
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")
	_flash_t = 0.2
	if _sprite:
		_sprite.modulate = Color(1.6, 1.45, 0.7, 1.0)


func take_damage(amount: float, attacker: CombatCharacter = null, opts: Dictionary = {}) -> void:
	if is_dead:
		return
	if _item_invulnerable:
		return
	if _blocked_by_closed_gate(attacker, opts):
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
		_last_attacker = attacker
		_assist_focus = attacker
		_assist_t = 4.0
		if field != null:
			field.report_hit(self, attacker)
		var away := position - attacker.position
		if away.length() > 0.1:
			var kb := 14.0 if heavy else 8.0
			position = Zones.clamp_point(position + away.normalized() * kb, _allowed())
			## Field separation runs once after every fighter has moved this tick.
		_on_gear_struck(attacker)
	if hp <= 0.0:
		if _try_debug_revive():
			_death_fx_playing = false
			if _sprite:
				_sprite.material = null
				_sprite.modulate = _tint
			return
		_die()
		return
	if not _attack_blocks_hit_reaction():
		_begin_hit_reaction()


func _die() -> void:
	## Siege death: bleach → white flash → vanish (no lingering corpse).
	if is_dead:
		return
	is_dead = true
	_death_fx_playing = true
	velocity = Vector2.ZERO
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = true
	_hitting_gate = false
	_pending_engine = null
	_assist_focus = null
	_assist_t = 0.0
	_flash_t = 0.0
	_end_skill_cast()
	_set_anim_state(AnimState.DEATH)
	if _sprite:
		if _sprite.sprite_frames and _sprite.sprite_frames.has_animation("death"):
			_play_anim("death", true)
		_sprite.pause()
	if _hp_bar:
		_hp_bar.visible = false
	var cs := _collision_shape()
	if cs:
		cs.disabled = true
	set_physics_process(false)
	_play_siege_death_fx()


func _play_siege_death_fx() -> void:
	## Gradual bleach → one hard white flash → fade out and free.
	if _sprite:
		_sprite.modulate = Color(1, 1, 1, 1)
		var sh: Shader = load("res://shaders/siege_death_bleach.gdshader") as Shader
		if sh != null:
			_death_mat = ShaderMaterial.new()
			_death_mat.shader = sh
			_death_mat.set_shader_parameter("bleach", 0.0)
			_death_mat.set_shader_parameter("flash", 0.0)
			_sprite.material = _death_mat
	if _name_label:
		_name_label.modulate = Color(1, 1, 1, 1)
	modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.set_parallel(true)
	if _death_mat != null:
		tw.tween_method(_set_death_bleach, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		tw.tween_property(self, "modulate", Color(2.6, 2.6, 2.6, 1.0), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _name_label:
		tw.tween_property(_name_label, "modulate", Color(2.2, 2.2, 2.2, 1.0), 0.5)
	tw.set_parallel(false)
	tw.tween_callback(_siege_death_flash)
	tw.tween_interval(0.1)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate", Color(1, 1, 1, 0.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _name_label:
		tw.tween_property(_name_label, "modulate", Color(1, 1, 1, 0.0), 0.32)
	tw.set_parallel(false)
	tw.tween_callback(_finish_siege_death)


func _set_death_bleach(amount: float) -> void:
	if _death_mat != null:
		_death_mat.set_shader_parameter("bleach", amount)


func _siege_death_flash() -> void:
	if _death_mat != null:
		_death_mat.set_shader_parameter("bleach", 1.0)
		_death_mat.set_shader_parameter("flash", 1.0)
	modulate = Color(1.8, 1.8, 1.8, 1.0)
	if _name_label:
		_name_label.modulate = Color(3.0, 3.0, 3.0, 1.0)


func _finish_siege_death() -> void:
	_death_fx_playing = false
	if not _died_emitted:
		_died_emitted = true
		died.emit(self)
	if field != null and field.has_method("retire_fighter"):
		field.retire_fighter(self)
		return
	if is_instance_valid(self):
		queue_free()


func _blocked_by_closed_gate(attacker: CombatCharacter, opts: Dictionary) -> bool:
	## Closed gate:
	## - Attackers cannot damage defenders at all (door swings use damage_gate).
	## - Defenders may only land magic / ranged hits across the wall.
	if _breached() or attacker == null or not is_instance_valid(attacker):
		return false
	if not ("siege_side" in attacker):
		return false
	var from_side := str(attacker.siege_side)
	var ranged := bool(opts.get("magic", false)) or bool(opts.get("ranged", false))
	if attacker.has_method("_is_ranged_unit") and bool(attacker._is_ranged_unit()):
		ranged = true
	elif str(attacker.job) == "mage":
		ranged = true
	elif str(attacker.job) == "dps" and str(attacker.sub_job) == "archer":
		ranged = true
	if from_side == "atk" or from_side == "lord":
		return siege_side == "def"
	if from_side == "def" and (siege_side == "atk" or siege_side == "lord"):
		return not ranged
	return false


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
