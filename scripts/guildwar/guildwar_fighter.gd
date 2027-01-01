extends "res://scripts/combat/party_member_actor.gd"

## Hunt actor used on the guild war field. The party order decides where it stands.
## Both guilds use member setup (team ALLY) so mages, archers and skills work the same way.

var siege_side: String = "atk" ## "atk" player guild, "def" opponent. Shared with base helpers.
var party: int = 0
var field = null
var spot: int = 0 ## Row inside the party, spreads the line vertically.
var _tint: Color = Color.WHITE
var died_ring: Sprite2D = null ## Party ring, hidden once the fighter falls.


func side_dir() -> float:
	return 1.0 if siege_side == "atk" else -1.0


func is_lord() -> bool:
	return job == "lord"


func setup_summon(data: Dictionary, balance: Dictionary) -> void:
	super.setup_summon(data, balance)
	party = -1 ## Summons belong to no party and always push forward.


func is_ranged() -> bool:
	return job == "mage" or job == "healer" or (job == "dps" and sub_job == "archer")


func dress() -> void:
	_tint = Color.WHITE if siege_side == "atk" else Color(1.0, 0.74, 0.72)
	if _sprite:
		_sprite.modulate = _tint
	if _hp_bar and not (is_summon and summon_monster):
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.42, 0.86, 0.48) if siege_side == "atk" else Color(0.92, 0.36, 0.32)
		fill.set_corner_radius_all(2)
		_hp_bar.add_theme_stylebox_override("fill", fill)
		_hp_bar.size = Vector2(46, 6)
		_hp_bar.position = Vector2(-23, -66)
	if _name_label:
		_name_label.visible = is_lord()
		_name_label.text = tr("COMMON_LORD") % I18n.a(display_name)
		_name_label.size = Vector2(160, 24)
		_name_label.position = Vector2(-80, -92)
		_name_label.add_theme_font_size_override("font_size", 17)
		_name_label.add_theme_constant_override("outline_size", 5)
		_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_name_label.add_theme_color_override(
			"font_color", Color(1.0, 0.9, 0.45) if siege_side == "atk" else Color(1.0, 0.55, 0.45)
		)


func _debug_protects_this_member() -> bool:
	## Guild wars must be losable in debug mode too, or the fight cannot be judged.
	return false


func _physics_process(delta: float) -> void:
	if field == null or is_dead:
		return
	field.set_context(self)
	z_index = 10 + int(position.y / 8.0)
	delta = _combat_delta(delta)
	_sync_anim_speed()
	_tick_skill_state(delta)
	_tick_move_slow(delta)
	_atk_timer = maxf(0.0, _atk_timer - delta)
	if _hit_lock_t > 0.0:
		_hit_lock_t -= delta
	if _hit_lock_t <= 0.0 and _anim_state == AnimState.HIT:
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle")
	if _stun_t > 0.0:
		_stun_t = maxf(0.0, _stun_t - delta)
		return
	if _flash_t > 0.0:
		_flash_t -= delta
	elif _sprite and _sprite.modulate != _tint:
		_sprite.modulate = _tint
	_sync_party_buff_fx()
	_tick_party_buff_fx(delta)
	if _is_attacking():
		_attack_elapsed += delta
		var ended := false
		if _attack_elapsed > 0.12:
			if _skill_cast_active:
				ended = _skill_cast == null or not is_instance_valid(_skill_cast) or not _skill_cast.is_playing()
			else:
				ended = _sprite == null or _sprite.animation != "attack" or not _sprite.is_playing()
		if ended or _attack_elapsed >= _attack_timeout:
			_finish_attack_cycle()
		return
	if not field.is_combat_active():
		_idle()
		return
	_act(delta)


func _act(delta: float) -> void:
	## A rear lord only gives orders.
	if is_lord() and field.lord_policy(siege_side) == "rear":
		_walk(field.post_for(self), delta)
		return
	var order: String = "front" if is_lord() else field.order_of(siege_side, party)
	if job == "healer" and _can_start_attack():
		var hurt = field.most_hurt_friend(self)
		if hurt != null:
			if position.distance_to(hurt.position) <= attack_range * 1.6:
				_face_toward(hurt)
				if not _try_cast_ready_skill(hurt):
					_perform_heal(hurt)
				return
			if order != "rear":
				_walk(hurt.position, delta)
				return
	var foe = field.pick_foe(self)
	if foe == null:
		_walk(field.post_for(self), delta)
		return
	var gap: float = position.distance_to(foe.position)
	if gap <= attack_range:
		_face_toward(foe)
		_attack_or_skill(foe)
		if not _is_attacking():
			_idle()
		return
	if job == "healer":
		_walk(field.post_for(self), delta)
		return
	match order:
		"front":
			_walk(foe.position, delta)
		"support":
			## Step in when a foe comes close to the line, otherwise hold behind the front.
			var post: Vector2 = field.post_for(self)
			_walk(foe.position if foe.position.distance_to(post) <= field.support_leash() else post, delta)
		_:
			_walk(field.post_for(self), delta)


func _walk(goal: Vector2, delta: float) -> void:
	var to := goal - position
	if to.length() <= 6.0:
		_idle()
		return
	var step := to.normalized() * minf(move_speed * delta, to.length())
	position = field.clamp_point(position + step)
	if absf(step.x) > 0.05 and _visual_root:
		_face_right = step.x > 0.0
		_apply_facing()
	if _hit_lock_t <= 0.0:
		if _anim_state != AnimState.WALK:
			_set_anim_state(AnimState.WALK)
		_play_anim("walk")


func receive_heal(amount: float, healer: CombatCharacter = null) -> void:
	## Same half-strength rule as sieges, otherwise two healer lines never break.
	super.receive_heal(amount * (field.heal_mult() if field != null else 1.0), healer)


## Potions restore the listed amount, without the half-heal rule.
func drink(amount: float) -> void:
	super.receive_heal(amount, null)


func revive(frac: float) -> void:
	super.revive(frac)
	if _sprite:
		_sprite.modulate = _tint
	if died_ring != null:
		died_ring.visible = true


func _idle() -> void:
	if _hit_lock_t > 0.0 or _is_attacking():
		return
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle")


func _cast_strike(skill: Dictionary, target: CombatCharacter) -> void:
	if target == null or not is_instance_valid(target) or target.is_dead:
		return
	if str(skill.get("kind", "")) == "dash":
		var toward := target.position - position
		if toward.length() > attack_range * 0.45:
			position = field.clamp_point(position + toward.normalized() * minf(140.0, toward.length() * 0.65))
	var before := target.hp
	var before_barrier := target._barrier
	_deal_skill_hits(target, skill, _strike_amounts(skill, target))
	_spawn_skill_fx(target, str(skill.get("fx", "slash")))
	_show_skill_hit(target, skill, before, before_barrier)


func take_damage(amount: float, attacker: CombatCharacter = null, opts: Dictionary = {}) -> void:
	if is_dead or _item_invulnerable or (field != null and not field.is_combat_active()):
		return
	amount *= field.damage_mult() if field != null else 1.0
	if not bool(opts.get("fixed", false)):
		amount *= _damage_taken_mult
	if _barrier > 0.0:
		var absorb := minf(_barrier, amount)
		_barrier -= absorb
		amount -= absorb
	if amount <= 0.01:
		return
	hp = maxf(0.0, hp - amount)
	if _hp_bar:
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)
	var heavy := bool(opts.get("heavy", false)) or bool(opts.get("magic", false))
	var kind := "crit" if bool(opts.get("crit", false)) else ("heavy" if heavy else "damage")
	var audio := get_node_or_null("/root/AudioManager")
	if audio:
		audio.play_hit()
	CombatFx.spawn_number(get_parent(), global_position, maxi(1, int(round(amount))), kind)
	_flash_t = 0.12
	if _sprite:
		_sprite.modulate = Color(2.0, 2.0, 2.0, 1.0)
	if attacker != null and is_instance_valid(attacker):
		_on_gear_struck(attacker)
	if hp <= 0.0:
		_die()
		if died_ring != null:
			died_ring.visible = false
		if field != null:
			field.on_fallen(self)
		return
	if field != null:
		field.on_hurt(self)
	if not _attack_blocks_hit_reaction():
		_begin_hit_reaction()
