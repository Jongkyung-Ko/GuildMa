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
var _rear_following: bool = false
## Gate defenders walk to the keep while this is set.
var supporting_tower: bool = false
var _support_arrived: bool = false
var _support_inside_time: float = 0.0
var _tint: Color = Color.WHITE
var _hitting_gate: bool = false
var _pending_engine = null
var _hitting_tower: bool = false
## True while a defender walks out through the breach to strike an engine.
var _sallying: bool = false
var _last_attacker = null
var _assist_focus = null
var _assist_t: float = 0.0
var _death_fx_playing: bool = false
var _death_mat: ShaderMaterial = null
var _lane_attack: float = 1.0
var _lane_taken: float = 1.0
var _allow_flags: int = -1
var _allow_gate: String = ""
var _allow_side: String = ""
var _allow_rects: Array = []


func _ready() -> void:
	super._ready()
	if _name_label:
		_name_label.visibility_changed.connect(_enforce_overhead_display)
	if _hp_bar:
		_hp_bar.visibility_changed.connect(_enforce_overhead_display)
	collision_layer = 0
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING


func _enforce_overhead_display() -> void:
	if field == null or not is_instance_valid(field):
		return
	if _name_label != null and _name_label.visible and field.get("show_nameplates") == false:
		_name_label.visible = false
	if _hp_bar != null and _hp_bar.visible and field.get("show_hp_bars") == false:
		_hp_bar.visible = false


## Name before the guild or lord title is added.
var _plain_name := ""
var _enemy_guild := ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _plain_name != "":
		_apply_title()
		if _name_label != null:
			_name_label.text = display_name


func _apply_title() -> void:
	display_name = _plain_name
	if siege_side == "def" and str(job) == "lord":
		display_name = tr("SIEGE_LORD") % I18n.a([_enemy_guild, _plain_name])
	elif siege_side == "def":
		display_name = "%s · %s" % I18n.a([_enemy_guild, _plain_name])
	elif siege_side == "lord":
		display_name = tr("COMMON_LORD") % I18n.a(_plain_name)


func mark_identity(enemy_guild: String) -> void:
	_plain_name = display_name
	_enemy_guild = enemy_guild
	_apply_title()
	_tint = Color.WHITE
	var is_enemy_lord := siege_side == "def" and str(job) == "lord"
	if is_enemy_lord:
		_tint = Color(1.0, 0.5, 0.42)
	elif siege_side == "def":
		_tint = Color(1.0, 0.72, 0.72)
	elif siege_side == "lord":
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
	var depth := 8 + clampi(int((position.y - 900.0) / 80.0), 0, 12)
	if z_index != depth:
		z_index = depth
	if field != null:
		field.set_context(self)
		if _offscreen_visuals or (field.has_view and not field.live_rect.has_point(position)):
			update_offscreen_visuals()
	## A siege always runs at 1x (get_combat_speed), so there is no speed to apply here.
	_tick_skill_state(delta)
	_atk_timer = maxf(0.0, _atk_timer - delta)
	if _hit_lock_t > 0.0:
		_hit_lock_t -= delta
	if _hit_lock_t <= 0.0 and _anim_state == AnimState.HIT and not is_dead:
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
	_apply_lane_buffs()
	_foe_timer = maxf(0.0, _foe_timer - delta)
	_heal_search_timer = maxf(0.0, _heal_search_timer - delta)
	_skill_search_timer = maxf(0.0, _skill_search_timer - delta)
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
	if _flash_t > 0.0:
		_flash_t -= delta
	_tick_bomb_flicker(delta)
	if _sprite and _flash_t <= 0.0 and not bomb_flicker_active() and _sprite.modulate != _tint:
		_sprite.modulate = _tint
	if _party_buff_mat != null or not _buffs.is_empty() or is_summon or team != Team.ALLY:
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
			_hitting_tower = false
		return
	if not _combat_on():
		if is_rear_lord():
			_follow_allies_from_rear(delta)
		else:
			_hold(home, delta)
		return
	## Supporting defenders spread into their assigned places before joining the fight.
	if not supporting_tower:
		_support_arrived = false
		_support_inside_time = 0.0
	elif not _support_arrived:
		if Zones.in_tower(position) and position.distance_to(home) <= 60.0:
			_support_arrived = true
		else:
			if Zones.in_tower(position):
				_support_inside_time += delta
			if _support_inside_time >= 3.0:
				_support_arrived = true
			else:
				_step_toward(home, delta)
				return
	if siege_side == "lord" and field != null:
		if str(field.lord_policy) == "rear":
			_follow_allies_from_rear(delta)
			return
		var enemy = _pick_foe()
		if enemy != null:
			if position.distance_to(enemy.position) <= attack_range:
				_face_pos(enemy.position)
				_attack_or_skill(enemy)
			else:
				_step_toward(_approach_goal(enemy.position), delta)
			return
		if not _breached():
			var closed_door := _door_approach(Zones.door_front(gate_id))
			if position.distance_to(closed_door) <= attack_range:
				_face_pos(Zones.gate_center(gate_id))
				_swing_at_gate()
			else:
				_step_toward(closed_door, delta)
			return
		if _can_enter_tower() and float(field.tower_hp()) > 0.0:
			var keep_center: Vector2 = Zones.TOWER_CENTER
			if _in_keep_strike_range():
				_face_pos(keep_center)
				_swing_at_tower()
			else:
				_step_toward(keep_center, delta)
			return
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
	_sallying = foe == null and eng != null and not _is_ranged_unit()
	## Keep shots beat distant garrison fights so archers/mages still fire at the statue.
	if _is_ranged_unit() and _should_break_tower() and _in_keep_strike_range():
		var foe_on_keep := foe != null and position.distance_to(foe.position) <= attack_range * 0.5
		if not foe_on_keep:
			_face_pos(Zones.TOWER_CENTER)
			_swing_at_tower()
			return
	## People at the gate beat siege engines. Closed-gate mages/archers use over-wall range.
	if _in_foe_range(foe):
		_face_pos(foe.position)
		_attack_or_skill(foe)
		return
	if _is_ranged_unit() and _in_engine_range(eng):
		_face_pos(eng.position)
		_swing_at_engine(eng)
		return
	if foe != null:
		if siege_side == "def" and not _breached() and not Zones.is_tower(gate_id):
			_step_toward(_over_wall_post(), delta)
			return
		_step_toward(_approach_goal(foe.position), delta)
		return
	if _in_engine_range(eng):
		_face_pos(eng.position)
		_swing_at_engine(eng)
		return
	if eng != null:
		_step_toward(_engine_side(eng) if _sallying else _approach_goal(eng.position), delta)
		return
	if _should_break_gate():
		var door := _door_approach(Zones.door_front(gate_id))
		var reach := _structure_range() if _is_ranged_unit() else attack_range
		if position.distance_to(door) <= reach:
			_face_pos(Zones.gate_center(gate_id))
			_swing_at_gate()
			return
		_step_toward(door, delta)
		return
	if _should_break_tower():
		var keep := Zones.TOWER_CENTER
		if _in_keep_strike_range():
			_face_pos(keep)
			_swing_at_tower()
			return
		_step_toward(keep, delta)
		return
	_hold(home, delta)


func _combat_on() -> bool:
	if field == null:
		return false
	return field.is_combat_active()


func _breached() -> bool:
	if field == null:
		return false
	return field.is_breached(gate_id)


func _can_enter_tower() -> bool:
	if field == null:
		return false
	if Zones.is_tower(gate_id) or supporting_tower:
		return true
	if siege_side == "def":
		return false
	return bool(field.is_breached(gate_id))


func _should_break_tower() -> bool:
	if not _combat_on() or siege_side == "def":
		return false
	if field == null or not bool(field.any_gate_breached()) or not bool(field.is_breached(gate_id)):
		return false
	if float(field.tower_hp()) <= 0.0:
		return false
	var cmd := _command()
	return cmd == "공격" or cmd == "성문 돌파"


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
	var side := siege_side
	## Same rule as _can_enter_tower, without asking for the breach again.
	var can_tower := field != null and (supporting_tower or gate_id == Zones.TOWER or (side != "def" and breached))
	## A defender sent out against an engine may cross the attackers' camp, and walks back.
	var sally := side == "def" and breached and not Zones.is_tower(gate_id) and (
		_sallying or Zones.chamber(gate_id, position) == "out"
	)
	var flags := (1 if engaged else 0) | (2 if breached else 0) | (4 if can_tower else 0) | (8 if sally else 0)
	if flags != _allow_flags or gate_id != _allow_gate or side != _allow_side:
		_allow_flags = flags
		_allow_gate = gate_id
		_allow_side = side
		_allow_rects = Zones.allowed(gate_id, side, engaged, breached, can_tower)
		if sally:
			_allow_rects.append(Zones.of(gate_id).outside)
	return _allow_rects


var _offscreen_visuals: bool = false
var _offscreen_anim_paused: bool = false


func update_offscreen_visuals() -> void:
	if is_dead:
		return
	var offscreen := false
	if field != null and is_instance_valid(field):
		offscreen = field.has_view and not field.live_rect.has_point(position)
	if offscreen == _offscreen_visuals:
		if offscreen and _sprite != null and not _is_attacking():
			_pause_offscreen_loop()
		return
	_offscreen_visuals = offscreen
	if offscreen:
		if _party_sparkles != null and is_instance_valid(_party_sparkles):
			_party_sparkles.visible = false
		_pause_offscreen_loop()
	else:
		if _offscreen_anim_paused:
			_offscreen_anim_paused = false
			if _sprite != null and not _is_attacking() and str(_sprite.animation) in ["idle", "walk"]:
				_sprite.play()
		_foe_timer = minf(_foe_timer, 0.15)
		_sync_party_buff_fx()
		_tick_party_buff_fx(0.0)


func _pause_offscreen_loop() -> void:
	## Attack and hit animations continue because their signals drive combat.
	if _sprite == null or _is_attacking():
		return
	if str(_sprite.animation) in ["idle", "walk"] and _sprite.is_playing():
		_sprite.pause()
		_offscreen_anim_paused = true


func _play_anim(anim: String, force: bool = false) -> void:
	if _offscreen_visuals and not is_dead and anim in ["idle", "walk"]:
		if _sprite == null or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(anim):
			return
		if str(_sprite.animation) != anim:
			_sprite.animation = anim
			_sprite.frame = 0
			_apply_sprite_pivot()
		if _sprite.is_playing():
			_sprite.pause()
		_offscreen_anim_paused = true
		return
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(anim):
		if _offscreen_anim_paused:
			_offscreen_anim_paused = false
			super._play_anim(anim, true)
			return
	super._play_anim(anim, force)


func _sync_party_buff_fx() -> void:
	## Most siege fighters have no item buff; avoid resetting their materials every tick.
	if (
		_party_buff_mat == null
		and (_party_sparkles == null or not is_instance_valid(_party_sparkles))
		and not _has_party_item_buff()
		and not (_sprite != null and _sprite.material == null and _uses_grade_shader())
	):
		return
	super._sync_party_buff_fx()
	if (_offscreen_visuals or _reduced_siege_effects()) and _party_sparkles != null and is_instance_valid(_party_sparkles):
		_party_sparkles.visible = false


func _tick_party_buff_fx(delta: float) -> void:
	if _offscreen_visuals or _reduced_siege_effects():
		return
	super._tick_party_buff_fx(delta)


func _boost_party_buff_sparkles() -> void:
	## Map zoom shrinks the shared 7px motes until the rainbow buff disappears in the crowd.
	if _offscreen_visuals or _reduced_siege_effects():
		return
	if _party_sparkles == null or not is_instance_valid(_party_sparkles):
		return
	if _party_sparkles.scale != Vector2(2.6, 2.6):
		_party_sparkles.scale = Vector2(2.6, 2.6)
		_party_sparkles.z_as_relative = false
		_party_sparkles.z_index = 32


func _apply_lane_buffs() -> void:
	if field == null:
		return
	field.apply_lane_multipliers(self)
	var mul := _lane_attack
	var taken := _lane_taken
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


func _foe_range() -> float:
	## Closed-gate defenders shoot over the wall at the same reach as structure shots.
	if _is_ranged_unit() and siege_side == "def" and not _breached() and not Zones.is_tower(gate_id):
		return _structure_range()
	return attack_range


func _in_foe_range(foe) -> bool:
	if foe == null or not is_instance_valid(foe) or bool(foe.is_dead):
		return false
	return position.distance_to(foe.position) <= _foe_range()


func _over_wall_post() -> Vector2:
	return Zones.clamp_point(Zones.door_front(gate_id), _allowed())


func _tower_aim() -> Vector2:
	return Zones.TOWER_CENTER + Vector2(0, -48)


func _in_keep_strike_range() -> bool:
	var keep := Zones.TOWER_CENTER
	if _is_ranged_unit():
		return position.distance_to(keep) <= _structure_range() or Zones.in_tower(position)
	return position.distance_to(keep) <= maxf(attack_range, 120.0) or (
		Zones.in_tower(position) and Zones.statue_clear_distance(position) <= 1.12
	)


func _in_engine_range(eng) -> bool:
	if eng == null:
		return false
	if _is_ranged_unit():
		## Reach is measured to the road in front of the gate, so parking an engine
		## deeper in the camp does not protect it.
		var d := minf(position.distance_to(eng.position), position.distance_to(Zones.engine_front(gate_id)))
		return d <= _structure_range()
	return position.distance_to(_engine_side(eng)) <= 24.0


func _engine_side(eng) -> Vector2:
	## Nearest place to stand beside an engine.
	var block := Zones.engine_block(eng.position).grow(2.0)
	var side := position.clamp(block.position, block.end)
	return field.clear_of_engines(side, _allowed()) if field.has_method("clear_of_engines") else side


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


var _cached_foe = null
var _foe_searched: bool = false
var _foe_timer: float = 0.0
var _foe_breach: int = -1
var _foe_gate: String = ""
var _foe_support: bool = false
var _foe_target_gate: String = ""
var _foe_cycle: int = 0
var _previous_assist = null


func _pick_foe():
	if field == null or not _combat_on():
		return null
	## Attackers cannot reach anyone behind a closed gate, so no assist call applies to them.
	var assist = _resolve_assist_target() if siege_side == "def" or _breached() else null
	if _previous_assist != null:
		if not is_instance_valid(_previous_assist) or _previous_assist.is_dead:
			_foe_timer = 0.0
		_previous_assist = null
	if assist != null:
		_previous_assist = assist
		return assist
	var breach := 0
	if field.has_method("breach_mask"):
		breach = int(field.breach_mask())
	else:
		breach = 1 if _breached() else 0
	if (
		_foe_searched and _foe_timer > 0.0
		and breach == _foe_breach
		and gate_id == _foe_gate
		and supporting_tower == _foe_support
	):
		if _cached_foe == null:
			return null
		if (
			is_instance_valid(_cached_foe)
			and not _cached_foe.is_dead
			and not _cached_foe.is_queued_for_deletion()
			and str(_cached_foe.gate_id) == _foe_target_gate
			and _is_foe(_cached_foe)
			and _can_target_foe(_cached_foe)
		):
			return _cached_foe
	var found = _search_foe()
	_cached_foe = found
	_foe_searched = true
	_foe_breach = breach
	_foe_gate = gate_id
	_foe_support = supporting_tower
	_foe_target_gate = str(found.gate_id) if found != null else ""
	## Spread searches across ticks without consuming the combat random sequence.
	_foe_cycle += 1
	var phase := posmod(get_instance_id() * 7 + _foe_cycle * 3, 11)
	_foe_timer = 0.15 + 0.01 * float(phase)
	if _offscreen_visuals:
		_foe_timer = 0.20 + 0.01 * float(phase)
	return found


func _search_foe():
	var best = null
	var best_score := -INF
	var gate_under_attack: bool = field != null and bool(field.is_gate_under_attack(gate_id))
	## A closed gate leaves attackers no one to fight, so skip the whole search.
	if siege_side != "def" and not _breached():
		return null
	for other in field.combat_peers(self):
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


func is_rear_lord() -> bool:
	return siege_side == "lord" and field != null and str(field.lord_policy) == "rear"


## Find a support position behind the tanks and damage dealers at this gate.
func rear_support_position() -> Dictionary:
	if field == null:
		return {}
	var front: Array = []
	var others: Array = []
	var summoned: Array = []
	for f in field.fighters_on(gate_id):
		if f == null or not is_instance_valid(f) or f.is_queued_for_deletion():
			continue
		if f == self or bool(f.is_dead) or str(f.siege_side) != "atk" or str(f.gate_id) != gate_id:
			continue
		var summon_id = f.get("summon_item_id")
		if summon_id != null and str(summon_id) != "":
			summoned.append(f)
		elif str(f.job) == "tank" or str(f.job) == "dps":
			front.append(f)
		else:
			others.append(f)
	var group: Array = front if not front.is_empty() else others
	if group.is_empty():
		group = summoned
	if group.is_empty():
		return {}

	var center := Vector2.ZERO
	var in_keep := 0
	var fastest := 0.0
	for f in group:
		center += f.position
		fastest = maxf(fastest, float(f.move_speed))
		if Zones.in_tower(f.position):
			in_keep += 1
	center /= float(group.size())

	var forward := Vector2.UP
	match gate_id:
		"서문":
			forward = Vector2.RIGHT
		"동문":
			forward = Vector2.LEFT
		"중문":
			forward = Vector2.UP
	var keep_group := in_keep * 2 > group.size()
	if keep_group or Zones.is_tower(gate_id):
		var to_keep: Vector2 = Zones.TOWER_CENTER - center
		if to_keep.length() > 1.0:
			forward = to_keep.normalized()

	## Use the back half of the group so the lord stays behind most front-line allies,
	## while one newly deployed ally does not pull him all the way back.
	var depths: Array[float] = []
	for f in group:
		depths.append((f.position as Vector2).dot(forward))
	depths.sort()
	var rear_depth := minf(center.dot(forward), depths[int((depths.size() - 1) / 3)])
	var anchor := center + forward * (rear_depth - center.dot(forward))
	var spot := anchor - forward * 110.0
	if keep_group:
		spot = Zones.clamp_point(spot, [Zones.TOWER_RECT])
	elif not Zones.is_tower(gate_id) and _breached():
		## Follow the gateway passage near the wall so the lord is not hidden by it.
		var gate_center := Zones.gate_center(gate_id)
		var center_depth := (center - gate_center).dot(forward)
		var spot_depth := (spot - gate_center).dot(forward)
		if center_depth > 100.0 and spot_depth < 300.0:
			spot_depth = maxf(spot_depth, minf(300.0, center_depth - 80.0))
		var lateral := Vector2(-forward.y, forward.x)
		var side_offset := (spot - gate_center).dot(lateral)
		var passage_weight := 1.0 - clampf((absf(spot_depth) - 180.0) / 220.0, 0.0, 1.0)
		var passage_offset := clampf(side_offset, -65.0, 65.0)
		side_offset = lerpf(side_offset, passage_offset, passage_weight)
		spot = gate_center + forward * spot_depth + lateral * side_offset
	spot = Zones.clamp_point(spot, _allowed())
	return {"position": spot, "center": center, "speed": fastest}


func _follow_allies_from_rear(delta: float) -> void:
	var support := rear_support_position()
	if support.is_empty():
		## With no allies, retreat if the lord was fighting at the front.
		_hold(home, delta)
		return
	var spot: Vector2 = support["position"]
	var dist := position.distance_to(spot)
	if not _rear_following and dist <= 36.0:
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
		_face_pos(support["center"])
		return
	if dist <= 16.0:
		_rear_following = false
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
		_face_pos(support["center"])
		return
	_rear_following = true
	var base_speed := move_speed
	## Catch up when the group has moved ahead or the lord changes gates.
	if dist > 80.0:
		move_speed = maxf(base_speed, float(support["speed"])) * 1.25
	_step_toward(spot, delta)
	move_speed = base_speed


func cancel_lord_attack() -> void:
	if is_dead:
		return
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = true
	_attack_elapsed = 0.0
	_hitting_gate = false
	_hitting_tower = false
	_foe_searched = false
	_cached_foe = null
	_assist_focus = null
	_last_attacker = null
	velocity = Vector2.ZERO
	_end_skill_cast()
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")


func _can_target_foe(other) -> bool:
	if other == null or not is_instance_valid(other):
		return false
	if siege_side != "def":
		# Closed gate: attackers cannot fight defenders — only the door.
		if not _breached():
			return false
		return true
	# Tower garrison fights anyone who has entered the keep or its roads.
	if Zones.is_tower(gate_id) or supporting_tower or Zones.in_interior_link(position):
		return Zones.in_interior_link(other.position) or Zones.chamber(str(other.gate_id), other.position) in ["in", "mouth", "keep", "road"]
	# Defenders: hold the keep. Closed gate → only ranged/magic may fire outside.
	var chamber := Zones.chamber(gate_id, other.position)
	if chamber == "in" or chamber == "mouth" or chamber == "keep" or chamber == "road":
		return true
	if chamber == "out":
		if _breached():
			return true
		return _is_ranged_unit()
	return false


func _is_foe(other) -> bool:
	if siege_side == "def":
		if other.siege_side == "lord":
			return field == null or str(field.lord_policy) != "rear"
		return other.siege_side == "atk"
	return other.siege_side == "def"


func call_assist(attacker) -> void:
	if attacker == null or not is_instance_valid(attacker) or attacker.is_dead:
		return
	_assist_focus = attacker
	_assist_t = 4.0


var _heal_search_timer: float = 0.0
var _heal_cached = null
var _heal_searched: bool = false
var _skill_search_timer: float = 0.0
var _skill_order: Array = []
var _skill_order_source: Array = []
var _skill_order_stance: String = ""


func _hurt_friend():
	if field == null:
		return null
	if _offscreen_visuals and _heal_searched and _heal_search_timer > 0.0:
		if _heal_cached == null:
			return null
		if (
			is_instance_valid(_heal_cached) and not _heal_cached.is_dead
			and not _heal_cached.is_queued_for_deletion()
			and _heal_cached.hp_ratio() < 0.85
			and position.distance_to(_heal_cached.position) <= attack_range * 3.2
		):
			return _heal_cached
	var best = null
	var worst := 0.85
	for other in field.combat_peers(self):
		if other == self or other.is_dead or _is_foe(other):
			continue
		var ratio: float = other.hp_ratio()
		if ratio < worst:
			worst = ratio
			best = other
	_heal_cached = best
	_heal_searched = true
	_heal_search_timer = 0.20 + 0.01 * float(posmod(get_instance_id(), 11))
	return best


func _skill_ids_for_stance() -> Array:
	var stance := _party_stance()
	if _skill_order != [] and stance == _skill_order_stance and _skill_order_source == _skill_ids:
		return _skill_order
	_skill_order = super._skill_ids_for_stance()
	_skill_order_source = _skill_ids.duplicate()
	_skill_order_stance = stance
	return _skill_order


func _try_cast_ready_skill(target: CombatCharacter) -> bool:
	if _skill_ids.is_empty():
		return false
	if _offscreen_visuals and _skill_search_timer > 0.0:
		return false
	var cast := super._try_cast_ready_skill(target)
	if _offscreen_visuals and not cast:
		## Retry unavailable skills shortly; successful casts never delay the next check.
		_skill_search_timer = 0.20 + 0.01 * float(posmod(get_instance_id(), 6))
	else:
		_skill_search_timer = 0.0
	return cast


func _siege_fx():
	if field != null and is_instance_valid(field):
		return field.get("effects")
	return null


func _reduced_siege_effects() -> bool:
	return field != null and is_instance_valid(field) and field.get("reduced_effects") == true


func _step_toward(goal: Vector2, delta: float) -> void:
	var dest := goal
	if _can_enter_tower() and (Zones.in_tower(goal) or goal.distance_to(Zones.TOWER_CENTER) < 8.0):
		if not Zones.in_tower(position) and not Zones.in_road(gate_id, position):
			var here := Zones.chamber(gate_id, position)
			var inside_camp: Rect2 = Zones.of(gate_id).get("inside", Rect2())
			if (here == "out" or here == "mouth") and not inside_camp.has_point(position):
				## Cross the breached gate before following its inner road.
				var inside: Rect2 = inside_camp
				var entry := Zones.mouth_center(gate_id)
				match gate_id:
					"서문":
						entry.x = inside.position.x + 24.0
					"동문":
						entry.x = inside.end.x - 24.0
					"중문":
						entry.y = inside.end.y - 24.0
				dest = entry
			else:
				dest = Zones.tower_approach(gate_id, position)
	elif Zones.needs_mouth(gate_id, position, goal):
		dest = Zones.mouth_center(gate_id)
	if Zones.in_tower(position) and Zones.in_tower(dest):
		dest = _around_statue(dest)
	var allowed: Array = _allowed()
	if field != null and field.has_method("around_engines"):
		dest = field.around_engines(position, dest, allowed)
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


func _around_statue(dest: Vector2) -> Vector2:
	## Walk around the statue and its plinth when the straight path crosses them.
	var target_point := dest
	if Zones.statue_clear_distance(dest) < 1.0:
		target_point = Zones.clamp_point(dest, [Zones.TOWER_RECT])
		if dest.distance_to(Zones.TOWER_CENTER) < 8.0:
			var direction := (position - Zones.STATUE_CLEAR_CENTER) / Zones.STATUE_CLEAR_RADII
			if direction.length() < 0.001:
				direction = Vector2.DOWN
			target_point = Zones.STATUE_CLEAR_CENTER + direction.normalized() * 1.02 * Zones.STATUE_CLEAR_RADII
			target_point = Zones.clamp_point(target_point, [Zones.TOWER_RECT])
	for shape in [
		[Zones.STATUE_CLEAR_CENTER, Zones.STATUE_CLEAR_RADII],
		[Zones.STATUE_HEAD_CENTER, Zones.STATUE_HEAD_RADII],
	]:
		var c: Vector2 = shape[0]
		var radii: Vector2 = shape[1]
		var from := (position - c) / radii
		if from.length() < 0.001:
			from = Vector2.DOWN
		var target := (target_point - c) / radii
		var nearest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, target)
		if nearest.length() >= 1.0:
			continue
		var a := from.angle()
		var b := target.angle()
		var diff := wrapf(b - a, -PI, PI)
		var turn := 1.0 if diff >= 0.0 else -1.0
		var step := turn * minf(absf(diff), deg_to_rad(35.0))
		var radius := maxf(1.15, minf(from.length(), 1.35))
		var waypoint := c + Vector2(cos(a + step), sin(a + step)) * radius * radii
		return Zones.clamp_point(waypoint, [Zones.TOWER_RECT])
	return target_point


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
	## Stagger along the painted door. Extra rows stack back toward camp, not through the gate.
	var inward := Vector2.UP
	match gate_id:
		"서문":
			inward = Vector2.RIGHT
		"동문":
			inward = Vector2.LEFT
		"중문":
			inward = Vector2.UP
	var along := Vector2(-inward.y, inward.x)
	var idx := _crowd_index()
	var col := float((idx % 5) - 2)
	var row := float(idx % 3)
	var spot := door + along * (DOOR_SPREAD * col) - inward * (BODY_GAP * 0.42 * row)
	return Zones.clamp_point(spot, _allowed())


var _name_shift: float = 0.0
var _cached_name_width: float = -1.0
var _cached_name_text: String = ""
var _cached_name_lang: String = ""
var _previous_name_offset := Vector2.ZERO
var _has_previous_name_offset: bool = false


func set_name_offset(offset: Vector2) -> void:
	## offset.x is the horizontal center; offset.y is the top of the name.
	_name_shift = offset.x
	if _name_label:
		_name_label.position = Vector2(-110.0 + offset.x, offset.y)
	if _hp_bar:
		var hp_y := offset.y + 24.0
		if field != null and field.get("show_nameplates") == false:
			hp_y = offset.y
		_hp_bar.position = Vector2(-28.0 + offset.x, hp_y)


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
	for other in field.combat_peers(self):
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
	## Gate / engine / keep swings have no CombatCharacter target, so the base apply would no-op.
	if (_hitting_gate or _pending_engine != null or _hitting_tower) and not _damage_applied:
		var dmg := _pending_damage
		var eng = _pending_engine
		var hitting_gate := _hitting_gate
		var hitting_tower := _hitting_tower
		var kind := _structure_shot_kind()
		_hitting_gate = false
		_pending_engine = null
		_hitting_tower = false
		_damage_applied = true
		_pending_damage = 0.0
		_pending_target = null
		if kind != "":
			var aim := _gate_aim()
			var hit := Callable(self, "_on_gate_shot_hit").bind(dmg)
			if hitting_tower:
				aim = _tower_aim()
				hit = Callable(self, "_on_tower_shot_hit").bind(dmg)
			elif eng != null and is_instance_valid(eng):
				aim = eng.position + Vector2(0, -42)
				hit = Callable(self, "_on_engine_shot_hit").bind(eng, dmg)
			_launch_structure_shot(aim, dmg, kind, hit)
			return
		if hitting_tower:
			if field != null and dmg > 0.0:
				field.damage_tower(dmg)
			return
		if eng != null and is_instance_valid(eng) and eng.has_method("take_damage"):
			eng.take_damage(dmg, self, {"ranged": false})
		elif hitting_gate and field != null and dmg > 0.0:
			field.damage_gate(gate_id, dmg, siege_side == "lord" and str(field.lord_policy) == "attack")
		return
	super._apply_pending_damage()


func _gate_aim() -> Vector2:
	return Zones.gate_center(gate_id) + Vector2(0, -18)


func _on_gate_shot_hit(dmg: float) -> void:
	if field != null and dmg > 0.0:
		field.damage_gate(gate_id, dmg, siege_side == "lord" and str(field.lord_policy) == "attack")


func _on_engine_shot_hit(eng, dmg: float) -> void:
	if eng != null and is_instance_valid(eng) and eng.has_method("take_damage") and dmg > 0.0:
		eng.take_damage(dmg, self, {"ranged": true, "magic": job == "mage"})


func _on_tower_shot_hit(dmg: float) -> void:
	if field != null and dmg > 0.0:
		field.damage_tower(dmg)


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
	bolt.setup_point(origin, aim, dmg, self, field, travel, kind, on_hit, 1.0)
	attacks_landed += 1
	projectiles_fired += 1
	if kind == "magic" and has_method("_after_magic_cast"):
		_after_magic_cast()


func _swing_at_tower() -> void:
	if not _can_start_attack():
		return
	_hitting_tower = true
	_pending_engine = null
	_hitting_gate = false
	_arm_attack_cooldown()
	_pending_target = null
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
	_foe_searched = false
	_heal_searched = false
	_skill_search_timer = 0.0
	_cached_foe = null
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
	_hitting_tower = false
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
	## The lord commanding from the rear stays out of direct combat.
	if is_rear_lord() and attacker != null:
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
	var parent_fx := parent_node if parent_node else self
	var fx = _siege_fx()
	if fx != null and is_instance_valid(fx):
		fx.show_number(self, global_position, int(round(amount)), kind, siege_side == "lord" or job == "lord")
	else:
		CombatFx.spawn_number(parent_fx, global_position, int(round(amount)), kind)
		if field != null and parent_fx.get_child_count() > 0:
			var number = parent_fx.get_child(parent_fx.get_child_count() - 1)
			if number is FloatingText:
				number.siege_field = field
				field.place_damage_number(number, str(int(round(amount))), number._font_size)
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
	if field != null and is_instance_valid(field):
		field.death_revision += 1
		if field.speech != null:
			field.speech.notify_death(self)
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
	## Interior fights after a breach are not stopped by a closed door.
	if Zones.is_tower(gate_id) or Zones.in_interior_link(position):
		return false
	if attacker is Object and "position" in attacker and Zones.in_interior_link(attacker.position):
		return false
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
	for other in field.combat_peers(self):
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
	for other in field.combat_peers(self):
		if other.is_dead or not _is_foe(other):
			continue
		out.append(other)
	return out
