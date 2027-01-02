extends "res://scripts/combat/enemy_base.gd"

## Data-driven boss: phases (100–70 / 70–30 / ≤30), skill cooldowns, unique kits.
## Painted idle PNGs under assets/sprites/monsters/bosses/<id>/idle.png when present.
## Elf and orc bosses use bosses/<id>/elf or /orc (SpriteFactory.boss_world_art_dir).

signal phase_changed(phase_id: String, label: String)
signal skill_used(skill_id: String, skill_name: String)

var boss_id: String = ""
var boss_def: Dictionary = {}
var phase_index: int = 0
var phase_label: String = ""
var _skill_cds: Dictionary = {}
var _aspd_buff: float = 0.0
var _aspd_buff_t: float = 0.0
var _shield: float = 0.0
var _slow_t: float = 0.0
var _base_move: float = 100.0
var _telegraph_t: float = 0.0
var _skill_in_use: String = "" ## Picks the impact picture, see data/combat/hit_feel.json.
var _pending_skill_id: String = ""
var _pending_skill: Dictionary = {}
var sprite_scale_mult: float = 1.0
var _art_fit_scale: float = 0.0
var _art_sprite_local_y: float = -30.0


func setup_from_boss(def: Dictionary, enemy_fallback: Dictionary = {}) -> void:
	boss_def = def.duplicate(true)
	boss_id = str(def.get("id", ""))
	var merged: Dictionary = enemy_fallback.duplicate(true) if not enemy_fallback.is_empty() else {}
	for k in ["hp", "atk", "matk", "def", "mdef", "move", "aspd", "aggro_range", "attack_range", "sprite", "name", "color", "texture", "placeholder_art", "painted_idle"]:
		if def.has(k):
			merged[k] = def[k]
	# Prefer explicit texture / bosses/<id> sprite for art path wiring.
	if str(merged.get("sprite", "")).is_empty() or str(merged.get("sprite", "")) in ["wolf", "goblin", "slime"]:
		if def.has("sprite"):
			merged["sprite"] = def.get("sprite")
	merged["id"] = str(def.get("enemy_id", boss_id))
	merged["tier"] = str(merged.get("tier", "boss_hunt"))
	merged["boss_id"] = boss_id
	merged["behavior"] = "boss"
	setup_from_enemy(merged)
	sprite_scale_mult = float(def.get("scale", 1.5))
	_apply_boss_art_display()
	_base_move = move_speed
	_skill_cds.clear()
	var skills: Dictionary = def.get("skills", {})
	for sid in skills.keys():
		_skill_cds[str(sid)] = 0.0
	_enter_phase(0, true)


func setup_from_enemy(data: Dictionary) -> void:
	## Set first: super builds the sprite, and the id picks the elf / orc art.
	boss_id = str(data.get("boss_id", boss_id))
	super.setup_from_enemy(data)
	_apply_boss_art_display()


func _uses_painted_idle() -> bool:
	if SpriteFactory.has_boss_idle(enemy_kind):
		return true
	if boss_id != "" and SpriteFactory.has_boss_idle(boss_id):
		return true
	if boss_id != "" and SpriteFactory.has_boss_idle("bosses/%s" % boss_id):
		return true
	return bool(boss_def.get("painted_idle", false)) and not bool(boss_def.get("placeholder_art", true))


func _apply_tint_from_data(data: Dictionary) -> void:
	## Painted idle art keeps natural colors; placeholder fallbacks may tint.
	if _uses_painted_idle():
		if _sprite:
			_sprite.modulate = Color(1, 1, 1, 1)
			if _sprite.material != null and _sprite.material == _grade_tint_mat:
				_sprite.material = _smooth_material()
		_enemy_tint = Color(1, 1, 1, 1)
		return
	var c = data.get("color", null)
	if c == null and boss_def.has("color"):
		c = boss_def.get("color")
	if typeof(c) == TYPE_ARRAY and c.size() >= 3 and _sprite:
		var a := float(c[3]) if c.size() > 3 else 1.0
		_sprite.modulate = Color(float(c[0]), float(c[1]), float(c[2]), a)


func _apply_boss_art_display() -> void:
	## Art display only: centered, aspect preserved, larger than normals, avoid clip.
	if _sprite == null or _visual_root == null:
		return
	_apply_tint_from_data(boss_def if not boss_def.is_empty() else {})
	var rs := CombatFieldBounds.COMBAT_RENDER_SCALE
	if not _uses_painted_idle():
		_art_fit_scale = 0.0
		if sprite_scale_mult > 0.0:
			var s := sprite_scale_mult * rs
			_visual_root.scale = Vector2(s, s)
		return
	# 512 idle → ~150px tall (normals ~90) × render scale; keeps head inside 844×390.
	var tex: Texture2D = null
	if _sprite.sprite_frames and _sprite.sprite_frames.get_frame_count("idle") > 0:
		tex = _sprite.sprite_frames.get_frame_texture("idle", 0)
	var tex_h := 512.0
	if tex:
		tex_h = maxf(1.0, float(tex.get_height()))
	var target_h := 150.0 * rs
	var rel := clampf(sprite_scale_mult / 1.5, 0.85, 1.25)
	_art_fit_scale = (target_h / tex_h) * rel * SpriteFactory.boss_display_scale(boss_id)
	_visual_root.scale = Vector2(_art_fit_scale, _art_fit_scale)
	_sprite.centered = true
	# Local Y (pre-scale): place feet near actor origin.
	_art_sprite_local_y = -tex_h * 0.45
	_sprite.position = Vector2(0, _art_sprite_local_y)
	_shake_base = _sprite.position


func _apply_facing() -> void:
	## Preserve painted idle fit scale — base enemy path resets visual_root to sheet scale.
	if _uses_painted_idle() and _art_fit_scale > 0.0 and _visual_root != null and _sprite != null:
		_visual_root.scale = Vector2(_art_fit_scale, _art_fit_scale)
		_sprite.flip_h = not _face_right
		_sprite.centered = true
		_sprite.position = Vector2(0, _art_sprite_local_y)
		_shake_base = _sprite.position
		return
	super._apply_facing()


func _ready() -> void:
	super._ready()
	call_deferred("_clamp_boss_on_screen")


func _clamp_boss_on_screen() -> void:
	## Keep painted boss inside the shared dynamic safe rect (viewport + HUD + sprite headroom).
	if not is_inside_tree():
		return
	global_position = CombatFieldBounds.clamp_point(global_position, self)
	_apply_boss_art_display()


func _clamp_to_field() -> void:
	global_position = CombatFieldBounds.clamp_point(global_position, self)
	if CombatFieldBounds.debug_draw_enabled:
		queue_redraw()


func _refresh_visuals() -> void:
	# Ensure enemy_kind resolves to bosses/<id> when painted idle exists.
	if boss_id != "" and SpriteFactory.has_boss_idle(boss_id):
		enemy_kind = "bosses/%s" % boss_id
	elif boss_id != "" and SpriteFactory.has_boss_idle("bosses/%s" % boss_id):
		enemy_kind = "bosses/%s" % boss_id
	super._refresh_visuals()
	_apply_boss_art_display()
	# Boss uses larger overhead HP; dedicated BossHud owns the main bar.
	if _hp_bar:
		_hp_bar.visible = false
	if _name_label:
		_name_label.visible = true
		_name_label.text = display_name
		_place_demon_king_nameplate()


func _layout_overhead_ui() -> void:
	super._layout_overhead_ui()
	_place_demon_king_nameplate()


func _place_demon_king_nameplate() -> void:
	## Keep the name under the boots so the walk stride stays visible.
	if boss_id != "demon_king" or _name_label == null:
		return
	var rs := CombatFieldBounds.COMBAT_RENDER_SCALE
	_name_label.size = Vector2(120.0 * rs, 16)
	_name_label.position = Vector2(-60.0 * rs, 16.0 * rs)
	_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	_name_label.add_theme_constant_override("outline_size", 4)


func current_phase() -> Dictionary:
	var phases: Array = boss_def.get("phases", [])
	if phase_index < 0 or phase_index >= phases.size():
		return {}
	return phases[phase_index]


func hp_ratio() -> float:
	return 0.0 if hp_max <= 0.0 else clampf(hp / hp_max, 0.0, 1.0)


func _enter_phase(idx: int, silent: bool = false) -> void:
	var phases: Array = boss_def.get("phases", [])
	if phases.is_empty():
		phase_index = 0
		phase_label = ""
		return
	var prev := phase_index
	phase_index = clampi(idx, 0, phases.size() - 1)
	var ph: Dictionary = phases[phase_index]
	phase_label = str(ph.get("label", "phase_%d" % phase_index))
	## Design v1.2 phase 3 (HP ≤40%): ATK +20%. Applied once when entering final phase.
	if phase_index == phases.size() - 1 and prev != phase_index and phases.size() >= 3:
		_base_atk *= 1.2
		_recompute_buffs()
	if not silent:
		phase_changed.emit(str(ph.get("id", "p%d" % phase_index)), phase_label)
		if _manager != null and _manager.has_method("log_combat"):
			_manager.log_combat(tr("COMBAT_PHASE") % I18n.a([display_name, phase_label]))


func _update_phase_from_hp() -> void:
	var phases: Array = boss_def.get("phases", [])
	if phases.is_empty():
		return
	var ratio := hp_ratio()
	var want := phases.size() - 1
	for i in range(phases.size()):
		var ph: Dictionary = phases[i]
		if ratio > float(ph.get("hp_ratio_min", 0.0)):
			want = i
			break
	if want != phase_index:
		_enter_phase(want)


func take_damage(amount: float, source: CombatCharacter = null, opts: Dictionary = {}) -> void:
	var dmg := amount
	if _shield > 0.0:
		var absorb := minf(_shield, dmg)
		_shield -= absorb
		dmg -= absorb
	super.take_damage(dmg, source, opts)
	if not is_dead:
		_update_phase_from_hp()


func _physics_process(delta: float) -> void:
	# Scale timers with combat speed; super also scales (pass raw so it re-applies once).
	var d := _combat_delta(delta)
	for sid in _skill_cds.keys():
		_skill_cds[sid] = maxf(0.0, float(_skill_cds[sid]) - d)
	if _aspd_buff_t > 0.0:
		_aspd_buff_t -= d
		if _aspd_buff_t <= 0.0:
			_aspd_buff = 0.0
	if _slow_t > 0.0:
		_slow_t -= d
		if _slow_t <= 0.0:
			move_speed = _base_move

	if _telegraph_t > 0.0:
		# Hold telegraph while HIT so skill attack anim cannot override hit reaction.
		if _is_hit_locked():
			velocity = Vector2.ZERO
			_apply_separation(d)
			_clamp_to_field()
			return
		_telegraph_t -= d
		velocity = Vector2.ZERO
		if _telegraph_t <= 0.0 and _pending_skill_id != "":
			_resolve_skill(_pending_skill_id, _pending_skill)
			_pending_skill_id = ""
			_pending_skill = {}
		_apply_separation(d)
		_clamp_to_field()
		return

	# Prefer boss skill when ready; otherwise fall through to chase-melee.
	if not is_dead and _manager != null and _manager.has_method("is_combat_active") and _manager.is_combat_active():
		if _try_start_skill():
			return

	super._physics_process(delta)


func _can_start_attack() -> bool:
	# Boss basic swing still uses interval; skills are separate.
	# HIT lock blocks basic + skill starts without changing ASPD timers.
	var interval := attack_interval
	if _aspd_buff > 0.0:
		interval = maxf(0.45, interval / (1.0 + _aspd_buff))
	return (
		_atk_timer <= 0.0
		and not _is_attacking()
		and not _is_hit_locked()
		and _telegraph_t <= 0.0
	)


func _try_start_skill() -> bool:
	if _is_attacking() or _is_hit_locked() or not _can_start_attack():
		return false
	var ph := current_phase()
	var skill_ids: Array = ph.get("skills", [])
	if skill_ids.is_empty():
		return false
	var skills: Dictionary = boss_def.get("skills", {})
	# Prefer an off-cooldown non-basic skill; fall back to first ready.
	var ready: Array = []
	for sid_v in skill_ids:
		var sid := str(sid_v)
		if float(_skill_cds.get(sid, 0.0)) > 0.0:
			continue
		if not skills.has(sid):
			continue
		ready.append(sid)
	if ready.is_empty():
		return false
	# Avoid always picking index 0: rotate by phase + hp.
	var pick := str(ready[int(Time.get_ticks_msec() / 500) % ready.size()])
	var skill: Dictionary = skills[pick]
	var kind := str(skill.get("kind", "melee"))
	# Let plain melee fall through to normal attack loop sometimes.
	if kind == "melee" and ready.size() == 1 and randf() < 0.55:
		return false
	_pending_skill_id = pick
	_pending_skill = skill
	_telegraph_t = float(skill.get("telegraph", 0.4))
	_atk_timer = 0.2
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat(tr("COMBAT_READIES") % I18n.a([display_name, str(skill.get("name", pick))]))
	if _sprite:
		_sprite.modulate = Color(1.35, 1.15, 0.7, 1.0)
	# Wind up the skill pose during the telegraph so the cast reads before the hit.
	_play_skill_action(false)
	return true


func _resolve_skill(skill_id: String, skill: Dictionary) -> void:
	# Never stomp an active HIT reaction with a skill attack anim.
	if _is_hit_locked() or is_dead:
		return
	if _sprite and not boss_def.is_empty():
		_apply_tint_from_data(boss_def)
	var cd := float(skill.get("cooldown", 5.0))
	## Design v1.2 phase 3: skill cooldown −15%.
	var phases: Array = boss_def.get("phases", [])
	if phases.size() >= 3 and phase_index >= phases.size() - 1:
		cd *= 0.85
	_skill_cds[skill_id] = cd
	skill_used.emit(skill_id, str(skill.get("name", skill_id)))
	_skill_in_use = skill_id
	var kind := str(skill.get("kind", "melee"))
	var mult := float(skill.get("damage_mult", 1.0))
	var power := atk
	if str(skill.get("stat", "atk")) == "matk":
		power = float(boss_def.get("matk", atk))
		## Phase 3 ATK buff also mirrors onto MATK-based skills via current atk ratio is not applied;
		## keep matk from design table (fixed). Optional matk_mult adds mixed damage.
	var dmg := maxf(1.0, power * mult)
	if skill.has("matk_mult"):
		dmg += float(boss_def.get("matk", 0)) * float(skill.get("matk_mult", 0.0))
	var target := _find_target()

	match kind:
		"self_buff":
			_aspd_buff = float(skill.get("self_buff_aspd", 0.0))
			_aspd_buff_t = float(skill.get("duration", 4.0))
			var shield_frac := float(skill.get("shield_frac", 0.0))
			if shield_frac > 0.0:
				_shield = maxf(_shield, hp_max * shield_frac)
			if _manager != null and _manager.has_method("log_combat"):
				_manager.log_combat(tr("COMMON_USES") % I18n.a([display_name, str(skill.get("name", skill_id))]))
			_atk_timer = 0.4
			_play_skill_action(true)
			return
		"rally":
			_rally_escorts(skill)
			if _manager != null and _manager.has_method("log_combat"):
				_manager.log_combat(tr("COMMON_USES") % I18n.a([display_name, str(skill.get("name", skill_id))]))
			_atk_timer = 0.45
			_play_skill_action(true)
			return
		"aoe_near":
			var radius := float(skill.get("radius", 150))
			_hit_allies_in_radius(dmg, radius, skill)
		"ranged", "dash", "melee":
			if kind == "dash" and target != null and is_instance_valid(target):
				var toward := target.global_position - global_position
				if toward.length() > 1.0:
					# Clamp dash *destination* into safe rect (not only post-move).
					var dest := global_position + toward.normalized() * minf(140.0, toward.length() * 0.65)
					global_position = CombatFieldBounds.clamp_point(dest, self)
			if target != null and is_instance_valid(target) and not target.is_dead:
				_apply_boss_hit(target, dmg, skill)
		_:
			if target != null and is_instance_valid(target) and not target.is_dead:
				_apply_boss_hit(target, dmg, skill)

	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat(tr("COMMON_USES") % I18n.a([display_name, str(skill.get("name", skill_id))]))
	_atk_timer = 0.55
	_pending_target = target
	_pending_damage = 0.0  # damage already applied for skills
	_play_skill_action(true)


func _has_skill_anim() -> bool:
	return (
		_sprite != null
		and _sprite.sprite_frames != null
		and _sprite.sprite_frames.has_animation("skill")
		and _sprite.sprite_frames.get_frame_count("skill") > 1
	)


func _play_skill_action(begin_attack: bool) -> void:
	## Skill frames when the boss pack has them; otherwise the strike animation.
	var anim := "skill" if _has_skill_anim() else "attack"
	if begin_attack:
		_set_anim_state(AnimState.ATTACK_START)
		_attack_elapsed = 0.0
		_damage_applied = true
	_play_anim(anim, true)


func _rally_escorts(skill: Dictionary) -> void:
	## Mend living escorts and the king. Does not touch the player party.
	if _manager == null or not _manager.has_method("get_enemies"):
		return
	var heal_amt := float(skill.get("heal", 0.0))
	if heal_amt <= 0.0:
		heal_amt = maxf(20.0, float(boss_def.get("matk", atk)) * float(skill.get("heal_mult", 0.35)))
	var radius := float(skill.get("radius", 260.0))
	for e in _manager.get_enemies():
		if e == null or not is_instance_valid(e) or e.is_dead:
			continue
		if global_position.distance_to(e.global_position) > radius:
			continue
		if e.has_method("receive_heal"):
			var before: float = e.hp
			e.receive_heal(heal_amt, self)
			e._note_hp(before)
			if e.has_method("show_skill_target"):
				e.show_skill_target("heal")


func _hit_allies_in_radius(dmg: float, radius: float, skill: Dictionary) -> void:
	if _manager == null or not _manager.has_method("get_allies"):
		return
	for a in _manager.get_allies():
		if a == null or not is_instance_valid(a) or a.is_dead:
			continue
		if global_position.distance_to(a.global_position) <= radius:
			_apply_boss_hit(a, dmg, skill)


static func impact_look(skill_id: String, kind: String, table: Dictionary) -> String:
	## SK_BOS_V01_03, SK_BOS_ELF_V01_03 and SK_BOS_ORC_V01_03 are one skill in three worlds.
	var key := skill_id.trim_prefix("SK_BOS_").trim_prefix("ELF_").trim_prefix("ORC_")
	return str(table.get(key, "claw" if kind in ["melee", "dash"] else "arcane"))


func _apply_boss_hit(target: CombatCharacter, dmg: float, skill: Dictionary) -> void:
	var opts := {"heavy": true}
	var mark := _target_fx(skill)
	if _feel != null:
		var look := impact_look(_skill_in_use, str(skill.get("kind", "melee")), _feel.cfg.boss_skills)
		## A frost skill slows as frost, not as a curse; a fire skill burns.
		if not skill.has("target_fx") and (look == "ice" or (look == "fire" and mark != "curse")):
			mark = look
		opts["impact"] = look
		opts["voiced"] = mark in ["arcane", "fire", "ice", "curse"]
	var before := target.hp
	target.take_damage(dmg, self, opts)
	target._note_hp(before)
	damage_hits += 1
	attacks_landed += 1
	var slow_mult := float(skill.get("slow_mult", 1.0))
	var slow_dur := float(skill.get("slow_duration", 0.0))
	if slow_dur > 0.0 and slow_mult < 1.0 and target.has_method("apply_move_slow"):
		target.apply_move_slow(slow_mult, slow_dur)
	target.show_skill_target(mark)
	var steal := float(skill.get("lifesteal", 0.0))
	if steal > 0.0:
		var heal_amt := dmg * steal
		hp = minf(hp_max, hp + heal_amt)
		hp_changed.emit(hp, hp_max)
	if _manager != null and _manager.has_method("shake_camera"):
		_manager.shake_camera(3.2, 0.12)


func _target_fx(skill: Dictionary) -> String:
	## A boss skill may name its own mark. Otherwise a slow shows as a curse, a shot as magic.
	var named := str(skill.get("target_fx", ""))
	if named != "":
		return named
	if float(skill.get("slow_duration", 0.0)) > 0.0 and float(skill.get("slow_mult", 1.0)) < 1.0:
		return "curse"
	return "arcane" if str(skill.get("kind", "")) == "ranged" else "strike"
