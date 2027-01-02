class_name CombatCharacter
extends CharacterBody2D

## Auto-combat actor: role slots, attack state machine, mage projectiles, healer heals.
## Attack: WINDUP → ACTIVE (damage / projectile / heal) → RECOVERY → IDLE.

const I18n = preload("res://scripts/core/i18n.gd")

signal hp_changed(current: float, maximum: float)
signal died(who: CombatCharacter)

enum Team { ALLY, ENEMY }

enum AnimState {
	IDLE,
	WALK,
	ATTACK_START,
	ATTACK_WINDUP,
	ATTACK_ACTIVE,
	APPLY_DAMAGE,
	ATTACK_RECOVERY,
	HIT,
	DEATH,
}

const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")
const MIN_SEPARATION := 100.0
const SEPARATION_STRENGTH := 4.5
const SLOT_ARRIVE := 22.0

var team: Team = Team.ALLY
var display_name: String = ""
var job: String = ""
## Lightweight DPS flavor only — "archer" fires arrows; "rogue"/empty stays melee.
var sub_job: String = ""
var enemy_kind: String = "wolf"
var member_id: String = ""
var sprite_dir: String = ""
var formation_slot: int = 0
var preferred_radius: float = 40.0
var preferred_angle: float = PI
var hp: float = 1.0
var hp_max: float = 1.0
var mp: float = 0.0
var mp_max: float = 0.0
var atk: float = 1.0
var defense: float = 0.0
var move_speed: float = 80.0
var attack_range: float = 36.0
var attack_interval: float = 1.0
var aggro_range: float = 2000.0
var is_dead: bool = false
var heal_power: float = 0.0
var matk: float = 0.0
var mdef: float = 0.0
var crit_chance: float = 0.05
## Crowd-control duration scale. Bosses use the design midpoint (30% of normal).
var cc_duration_mult: float = 1.0
## Item summons fight on the ally team. Monster summons keep enemy art.
var is_summon: bool = false
## Fire and run: direction of flight and time until the next look around.
var _run_dir := Vector2.ZERO
var _run_t := 0.0
var summon_item_id: String = ""
## Shared across world variants. A dragon stays one summon even if the item id differs.
var summon_kind: String = ""
var summon_monster: bool = false
## Seconds left for a timed summon. Negative means the summon lasts until HP hits 0.
var summon_time_left: float = -1.0
var _item_invulnerable: bool = false
static var _smooth_mat: ShaderMaterial = null
var _party_buff_mat: ShaderMaterial = null
var _grade_tint_mat: ShaderMaterial = null
var _party_buff_fx_t: float = 0.0
var _party_sparkles: Node2D = null
var _base_atk: float = 1.0
var _base_matk: float = 0.0
var _base_def: float = 0.0
var _base_mdef: float = 0.0
var _skill_ids: Array = []
var _core_cds: Dictionary = {}
var _buffs: Array = []
var _damage_taken_mult: float = 1.0
## Always-on lord aura reaching this fighter: {atk, def, guard, weaken} as fractions. Empty without one.
var lord_aura: Dictionary = {}
## Member data this fighter was built from.
var source_member: Dictionary = {}
var _speed_sums := Vector2.ZERO ## Move and attack speed bonus now in use.
var _barrier: float = 0.0
var _barrier_t: float = 0.0
var _taunt_target: CombatCharacter = null
var _taunt_t: float = 0.0
## Workshop gear. Applied after equipment stats are copied onto the actor.
var gear_drain_hp: float = 0.0
var gear_drain_mp: float = 0.0
var gear_bonus_crit: float = 0.0
var gear_mp_cost_mult: float = 1.0
var gear_cast_heal: float = 0.0
var gear_summon_on_hit: bool = false
var gear_charm_chance: float = 0.0
var gear_charm_sec: float = 0.0
## Demon King blade: chance on a landed attack to call a timed ally summon.
var gear_summon_attack_chance: float = 0.0
var gear_summon_attack_sec: float = 0.0
var gear_summon_attack_item: String = ""
var _stun_t: float = 0.0
var _pending_crit: bool = false

var _atk_timer: float = 0.0
var attacks_started: int = 0
var _manager: Node = null
var _visual_root: Node2D
var _sprite: AnimatedSprite2D
var _name_label: Label
var _hp_bar: ProgressBar
var _flash_t: float = 0.0
var _bomb_flicker_t: float = 0.0
var _bomb_flicker_phase: float = 0.0
var _face_right: bool = true
var _balance: Dictionary = {}
var _sprite_pivot: Vector2 = Vector2(48, 72)
## Extra shrink for hunt actors so the party and monsters sit smaller on the field.
const HUNT_ACTOR_SCALE := 0.8
## Base sheet scale × field render scale × hunt shrink (source PNGs untouched).
const BASE_SPRITE_SCALE := 0.95 * CombatFieldBounds.COMBAT_RENDER_SCALE * HUNT_ACTOR_SCALE
## BASE_SPRITE_SCALE × the bench pack's height correction (1.0 for lead sheets).
var _sprite_scale: float = BASE_SPRITE_SCALE
## Polished monsters are 2× the old 84×96 sheets. Keep their on-screen size near the
## pre-polish footprint so a wolf does not tower over the party.
const ENEMY_SHEET_SCALE := 0.62
## Dragon, bone golem, and demon king summons read oversized on the hunt field.
const LARGE_SUMMON_DRAW_SCALE := 0.7
const SMOOTH_SHADER := preload("res://shaders/smooth_sprite.gdshader")
const PARTY_BUFF_SHADER := preload("res://shaders/party_buff_rainbow.gdshader")
const GRADE_TINT_SHADER := preload("res://shaders/grade_tint.gdshader")
## Hunt skill cast overlay (full character + effect). Each manifest row carries the
## scale that maps its drawn body onto the combat sheet; bench casts are the sheet ×3.
const SKILL_CAST_DEFAULT_SCALE := 1.0 / 3.0
var _skill_cast: AnimatedSprite2D = null
var _skill_cast_active: bool = false
var _skill_cast_skip_fx: bool = false
var _skill_cast_id: String = ""
## Hunt: hits of the running skill, landed on the drawn strike frames. Empty when none wait.
## {skill, kind, target, point, foes, crit, skip_fx, frames, next}
var _skill_hits: Dictionary = {}
const ALL_SKILL_HITS := 1 << 30
## Sound family of each impact look (AudioManager.HIT_SFX_TAKES).
const HIT_SOUNDS := {
	"stab": "slash", "blade": "slash", "smash": "blunt", "claw": "claw", "pierce": "arrow",
	"fire": "magic", "arcane": "magic", "ice": "magic", "light": "magic",
}
var _shake_tween: Tween = null
var effect_notes := EffectNotes.new()
var _feel: HitFeel = null ## Hunt only: body motion and health bar trail.
var _cast_foe = null ## Target of the running melee cast, kept after its last hit landed.

var _anim_state: AnimState = AnimState.IDLE
var _pending_target: CombatCharacter = null
var _pending_damage: float = 0.0
var _pending_heal: bool = false
var _damage_applied: bool = false
var _attack_active_idx: int = 2
var _hit_lock_t: float = 0.0
var _shake_base: Vector2 = Vector2.ZERO
## Safety: if animation_finished is missed, force leave attack after this many seconds.
var _attack_elapsed: float = 0.0
var _attack_timeout: float = 1.6
## Instrumentation for automated combat AI tests.
## attacks_started: attack anim began
## attacks_landed: melee swing connected OR (legacy) release tick
## projectiles_fired: mage fireball spawned
## damage_hits: actual HP damage applied to a living target (melee or bolt impact)
var attacks_landed: int = 0
var projectiles_fired: int = 0
var damage_hits: int = 0
var heals_landed: int = 0
var _enemy_tint: Color = Color(1, 1, 1, 1)
## Ensures died signal / kill reward fires at most once (multi-frame death waits for anim).
var _died_emitted: bool = false
var _death_timeout_armed: bool = false
var _move_slow_t: float = 0.0
var _move_slow_mult: float = 1.0
var _base_move_speed: float = 100.0
var _base_attack_interval: float = 1.0
var _aspd_slow_t: float = 0.0
var _aspd_slow_mult: float = 1.0
var _atk_debuff_t: float = 0.0
var _atk_debuff_frac: float = 0.0
var _socket_dot_t: float = 0.0
var _socket_dot_dps: float = 0.0
var _socket_dot_acc: float = 0.0
var _socket_regen_t: float = 0.0
var _socket_regen_rate: float = 0.0
var _socket_regen_acc: float = 0.0
var _socket_cds: Dictionary = {}
var enemy_tier: String = "normal"


func _ready() -> void:
	_build_visuals()
	_attach_feel()


func bind_manager(manager: Node) -> void:
	_manager = manager
	_attach_feel()


func _attach_feel() -> void:
	if _feel == null and _visual_root != null and _uses_hunt_feel():
		_feel = HitFeel.attach(self, _manager.hit_feel)


func assign_formation(slot: int) -> void:
	formation_slot = slot
	_apply_role_offsets()
	_layout_overhead_ui()


func setup_from_member(member: Dictionary, balance: Dictionary) -> void:
	_balance = balance
	source_member = member
	team = Team.ALLY
	member_id = str(member.get("id", ""))
	display_name = str(member.get("name", tr("COMMON_MEMBER")))
	job = str(member.get("job", "dps"))
	sub_job = str(member.get("sub_job", ""))
	sprite_dir = str(member.get("sprite_dir", ""))
	var drawn := LookCatalogScript.draw_dir(member)
	if drawn != "":
		sprite_dir = drawn
	# Older saves may lack sub_job — infer bow users from motion folder.
	if sub_job == "" and job == "dps" and sprite_dir.contains("dps_soren"):
		sub_job = "archer"
	## Design v1.2 job/lord tables (+ grade). Equipment applied by combat manager / CP layer.
	var calc := load("res://scripts/combat/member_stat_calculator.gd")
	var raw: Dictionary = calc.compute_member(member) if calc else {}
	var units: Dictionary = calc.to_combat_units(raw) if calc and not raw.is_empty() else {}
	if raw.is_empty():
		# Fallback only if design data missing.
		var level: int = int(member.get("level", 1))
		var stats: Dictionary = member.get("stats", {})
		var vit: float = float(stats.get("vit", 5))
		var stre: float = float(stats.get("str", 5))
		var agi: float = float(stats.get("agi", 5))
		hp_max = float(balance.get("hp_base", 80)) + vit * float(balance.get("hp_vit", 12)) + level * float(balance.get("hp_level", 8))
		atk = float(balance.get("atk_base", 5)) + stre * float(balance.get("atk_str", 2)) + level * float(balance.get("atk_level", 1))
		defense = float(balance.get("def_base", 2)) + vit * float(balance.get("def_vit", 1)) + level / float(balance.get("def_level_div", 2))
		move_speed = minf(float(balance.get("move_cap", 220)), float(balance.get("move_base", 115)) + agi * float(balance.get("move_agi", 2.5)))
		attack_interval = _job_interval(job, balance)
		attack_range = float(balance.get("ally_attack_range", 36))
	else:
		hp_max = float(raw.get("hp", 100))
		mp_max = float(raw.get("mp", 0))
		atk = float(raw.get("atk", 10))
		matk = float(raw.get("matk", 0))
		defense = float(raw.get("def", 0))
		mdef = float(raw.get("mdef", 0))
		crit_chance = float(raw.get("crit", 0.05))
		move_speed = float(units.get("move_px", 120))
		attack_interval = float(units.get("attack_interval", 1.0))
		attack_range = float(units.get("range_px", 60))
	hp = hp_max
	mp = mp_max
	_base_move_speed = move_speed
	heal_power = atk * float(balance.get("heal_atk_mult", 1.35))
	if job == "healer" and not raw.is_empty():
		heal_power = matk * float(balance.get("heal_atk_mult", 1.35))
	aggro_range = 2000.0
	if job == "dps" and sub_job == "archer":
		# Bow users keep the dps job kit but stand off and shoot.
		attack_range = maxf(attack_range * 1.85, 110.0)
	_load_skill_kit(member)
	commit_base_stats()
	_apply_role_offsets()
	if is_inside_tree():
		_refresh_visuals()


func setup_summon(data: Dictionary, balance: Dictionary) -> void:
	## Ally-side summon spawned by a combat item. Stats are already scaled by the caller.
	_balance = balance
	team = Team.ALLY
	is_summon = true
	summon_item_id = str(data.get("summon_item_id", data.get("id", "")))
	summon_kind = str(data.get("summon_kind", summon_item_id))
	if summon_kind == "":
		summon_kind = summon_item_id
	member_id = "summon_%s" % summon_item_id
	display_name = str(data.get("name", "소환"))
	job = str(data.get("job", "dps"))
	sub_job = str(data.get("sub_job", ""))
	sprite_dir = str(data.get("sprite_dir", ""))
	enemy_kind = str(data.get("sprite", ""))
	summon_monster = enemy_kind != ""
	summon_time_left = float(data.get("summon_sec", -1.0))
	hp_max = float(data.get("hp", 80))
	hp = hp_max
	mp_max = float(data.get("mp", 0))
	mp = mp_max
	atk = float(data.get("atk", 10))
	matk = float(data.get("matk", 0))
	defense = float(data.get("def", 2))
	mdef = float(data.get("mdef", defense))
	move_speed = float(data.get("move", 110))
	_base_move_speed = move_speed
	attack_interval = float(data.get("attack_interval", _job_interval(job, balance)))
	attack_range = float(data.get("attack_range", balance.get("ally_attack_range", 36)))
	if job == "dps" and sub_job == "archer":
		attack_range = maxf(attack_range, 110.0)
	if job == "mage":
		attack_range = maxf(attack_range, 140.0)
	heal_power = (matk if job == "healer" and matk > 0.0 else atk) * float(balance.get("heal_atk_mult", 1.35))
	aggro_range = 2000.0
	commit_base_stats()
	_apply_role_offsets()
	if is_inside_tree():
		_refresh_visuals()


func setup_from_enemy(data: Dictionary) -> void:
	team = Team.ENEMY
	member_id = str(data.get("id", "enemy"))
	display_name = str(data.get("name", tr("COMMON_ENEMY")))
	job = str(data.get("job", "enemy"))
	if job == "":
		job = "enemy"
	sub_job = str(data.get("sub_job", ""))
	sprite_dir = str(data.get("sprite_dir", ""))
	enemy_kind = str(data.get("sprite", data.get("id", "wolf")))
	enemy_tier = str(data.get("tier", "normal"))
	hp_max = float(data.get("hp", 60))
	hp = hp_max
	atk = float(data.get("atk", 8))
	matk = float(data.get("matk", 0))
	defense = float(data.get("def", 2))
	mdef = float(data.get("mdef", data.get("def", 2)))
	if data.has("cc_duration_mult"):
		cc_duration_mult = float(data.get("cc_duration_mult", 1.0))
	elif str(data.get("boss_id", "")) != "" or str(data.get("tier", "")).begins_with("boss"):
		cc_duration_mult = SkillCatalog.boss_cc_mult()
	else:
		cc_duration_mult = 1.0
	move_speed = float(data.get("move", 100)) * 1.35
	_base_move_speed = move_speed
	var aspd: float = float(data.get("aspd", 1.0))
	attack_interval = clampf(1.15 / maxf(0.5, aspd), 0.7, 1.6)
	# Floor attack_range so chase slot (preferred_radius) can sit inside swing reach.
	attack_range = maxf(40.0, float(data.get("attack_range", 36)))
	aggro_range = float(data.get("aggro_range", 900))
	preferred_radius = attack_range * 0.72
	preferred_angle = 0.0
	_enemy_tint = _grade_tint(data)
	heal_power = atk
	if job == "healer":
		var heal_src := matk if matk > 0.0 else atk
		heal_power = heal_src * float(_balance.get("heal_atk_mult", 1.35))
	commit_base_stats()
	_apply_role_offsets()
	if is_inside_tree():
		_refresh_visuals()


func _uses_character_art() -> bool:
	return sprite_dir != "" and ResourceLoader.exists(sprite_dir + "/combat_00.png")


func _uses_ally_sheet() -> bool:
	## Monster summons stay on the centered enemy sheet even though they fight as allies.
	if summon_monster:
		return false
	return team == Team.ALLY or _uses_character_art()


func apply_move_slow(mult: float, duration: float) -> void:
	for b in _buffs:
		if bool(b.get("slow_immune", false)):
			return
	_move_slow_mult = clampf(mult, 0.2, 1.0)
	_move_slow_t = maxf(_move_slow_t, duration)
	_refresh_move_speed()
	note_effect("slow", -int(round((1.0 - _move_slow_mult) * 100.0)), _move_slow_t)


func _refresh_move_speed() -> void:
	move_speed = _base_move_speed * (1.0 + _speed_sums.x)
	if _move_slow_t > 0.0:
		move_speed = maxf(40.0, move_speed * _move_slow_mult)


func _tick_move_slow(delta: float) -> void:
	if _move_slow_t > 0.0:
		_move_slow_t -= delta
		if _move_slow_t <= 0.0:
			clear_move_slow()


func clear_move_slow() -> void:
	_move_slow_t = 0.0
	_move_slow_mult = 1.0
	_refresh_move_speed()


func apply_aspd_slow(mult: float, duration: float) -> void:
	## mult < 1 slows attacks by raising attack_interval.
	_aspd_slow_mult = clampf(mult, 0.4, 1.0)
	_aspd_slow_t = maxf(_aspd_slow_t, duration)
	_refresh_aspd_from_slow()


func apply_atk_debuff(frac: float, duration: float) -> void:
	_atk_debuff_frac = clampf(frac, 0.0, 0.5)
	_atk_debuff_t = maxf(_atk_debuff_t, duration)
	_recompute_buffs()


func apply_socket_dot(tick_damage: float, duration: float, _kind: String = "") -> void:
	## tick_damage is damage per second contribution from one application.
	_socket_dot_dps = maxf(_socket_dot_dps, tick_damage)
	_socket_dot_t = maxf(_socket_dot_t, duration)


func apply_socket_regen(rate: float, duration: float) -> void:
	_socket_regen_rate = maxf(_socket_regen_rate, rate)
	_socket_regen_t = maxf(_socket_regen_t, duration)


func socket_cooldown_ready(key: String, cd: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var until := float(_socket_cds.get(key, 0.0))
	if now < until:
		return false
	_socket_cds[key] = now + maxf(0.05, cd)
	return true


func _refresh_aspd_from_slow() -> void:
	var base_iv := _base_attack_interval if _base_attack_interval > 0.05 else attack_interval
	attack_interval = base_iv / (maxf(0.4, _aspd_slow_mult) * (1.0 + _speed_sums.y))


func _job_interval(j: String, balance: Dictionary) -> float:
	var table: Dictionary = balance.get("job_attack_interval", {})
	if table.has(j):
		return float(table[j])
	match j:
		"tank":
			return 1.15
		"lord":
			return 0.95
		"dps":
			return 0.65
		"mage":
			return 1.30
		"healer":
			return 1.50
		_:
			return 1.0


func _apply_role_offsets() -> void:
	## Formation spacing only — combat numbers come from design tables (no extra atk mult).
	match job:
		"tank":
			preferred_radius = maxf(48.0, attack_range * 0.9)
			preferred_angle = PI + 0.08
		"lord":
			preferred_radius = maxf(48.0, attack_range * 0.9)
			preferred_angle = PI - 0.65
		"dps":
			if sub_job == "archer":
				preferred_radius = maxf(96.0, attack_range * 0.78)
			else:
				preferred_radius = maxf(48.0, attack_range * 0.85)
			preferred_angle = PI + 0.8
		"healer":
			preferred_radius = maxf(100.0, attack_range * 0.75)
			preferred_angle = PI - 1.15
		"mage":
			preferred_radius = maxf(110.0, attack_range * 0.75)
			preferred_angle = PI + 1.2
		"enemy":
			# Must stay INSIDE attack_range or chase AI never swings.
			preferred_radius = maxf(12.0, attack_range * 0.72)
			preferred_angle = 0.15 + float(formation_slot) * 0.55
		_:
			preferred_radius = 60.0
			preferred_angle = PI


func _build_visuals() -> void:
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	add_child(shape)

	# Foot pivot parent — sprite frames are foot-aligned; do not rely on centered alone.
	_visual_root = Node2D.new()
	_visual_root.name = "VisualPivot"
	_visual_root.scale = Vector2(_sprite_scale, _sprite_scale)
	add_child(_visual_root)

	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.material = _smooth_material()
	_sprite.centered = false
	_sprite.position = Vector2.ZERO
	_shake_base = Vector2.ZERO
	_sprite.animation_finished.connect(_on_anim_finished)
	_sprite.frame_changed.connect(_on_frame_changed)
	_visual_root.add_child(_sprite)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	var rs := CombatFieldBounds.COMBAT_RENDER_SCALE * HUNT_ACTOR_SCALE
	_hp_bar.size = Vector2(36.0 * rs, 4.0)
	# Keep bar above the smaller hunt sprites.
	_hp_bar.position = Vector2(-18.0 * rs, -58.0 * rs)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.z_index = 5
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.08, 0.09, 0.12, 0.75)
	hp_bg.set_corner_radius_all(2)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.42, 0.86, 0.48, 0.95) if team == Team.ALLY else Color(0.9, 0.4, 0.35, 0.95)
	hp_fill.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	add_child(_hp_bar)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.size = Vector2(100, 16)
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.z_index = 5
	_name_label.visible = false
	var ui: Node = null
	var ml := Engine.get_main_loop()
	if ml:
		ui = ml.root.get_node_or_null("/root/UIStyle")
	if ui and ui.has_method("apply_font"):
		ui.apply_font(_name_label, 11)
	add_child(_name_label)
	_layout_overhead_ui()
	_refresh_visuals()


func _layout_overhead_ui() -> void:
	## Track HUNT_ACTOR_SCALE so bars stay just above the smaller heads.
	var rs := CombatFieldBounds.COMBAT_RENDER_SCALE * HUNT_ACTOR_SCALE
	var x_bias := float(formation_slot - 2) * 10.0 * rs
	var y_bias := (-96.0 - absf(float(formation_slot - 2)) * 6.0) * rs
	if _hp_bar:
		_hp_bar.position = Vector2(-22.0 * rs + x_bias * 0.35, y_bias + 16.0 * rs)
	if _name_label:
		if team == Team.ENEMY and _uses_character_art():
			# Sit under the feet so speech bubbles and damage numbers stay off the role name.
			_name_label.size = Vector2(110.0 * rs, 16)
			var side := float((formation_slot % 3) - 1) * 18.0 * rs
			_name_label.position = Vector2(-55.0 * rs + side, 10.0 * rs)
		elif team == Team.ENEMY and not is_summon:
			_name_label.size = Vector2(132.0, 16)
			var bar_y := _hp_bar.position.y if _hp_bar else -58.0 * rs
			var stagger := float(formation_slot % 3) * 11.0
			var side := float((formation_slot % 3) - 1) * 16.0
			_name_label.position = Vector2(-66.0 + side, bar_y - 18.0 - stagger)
		else:
			_name_label.position = Vector2(-50.0 * rs + x_bias, y_bias)


func _refresh_visuals() -> void:
	if _name_label:
		_name_label.text = display_name
		if team == Team.ENEMY:
			_name_label.add_theme_color_override("font_color", _grade_name_color())
			_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
			_name_label.add_theme_constant_override("outline_size", 4)
			if not is_summon:
				_name_label.visible = true
				_layout_overhead_ui()
		else:
			_name_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	if _hp_bar:
		_hp_bar.max_value = hp_max
		_hp_bar.value = hp
		var hp_fill := StyleBoxFlat.new()
		hp_fill.bg_color = Color(0.42, 0.86, 0.48, 0.95) if team == Team.ALLY else Color(0.9, 0.4, 0.35, 0.95)
		hp_fill.set_corner_radius_all(2)
		_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	if _sprite == null:
		return
	if summon_monster:
		_sprite.sprite_frames = SpriteFactory.enemy_frames(enemy_kind)
		_attack_active_idx = SpriteFactory.attack_active_frame_for_enemy(enemy_kind)
		_sprite_pivot = _enemy_center_pivot()
		_sprite_scale = _summon_monster_draw_scale()
		_face_right = true
		_sprite.modulate = Color(1, 1, 1, 1)
		_apply_grade_material()
	elif team == Team.ALLY or _uses_character_art():
		var j := job if job != "" and job != "enemy" else "dps"
		_sprite.sprite_frames = SpriteFactory.ally_frames(j, sprite_dir)
		_attack_active_idx = SpriteFactory.attack_active_frame(j)
		_sprite_pivot = SpriteFactory.ally_pivot(j, sprite_dir)
		_sprite_scale = BASE_SPRITE_SCALE * SpriteFactory.ally_scale(sprite_dir)
		_face_right = team == Team.ALLY
		if team == Team.ENEMY:
			_restore_sprite_tint()
			if _name_label:
				_name_label.visible = true
				_name_label.size = Vector2(148, 16)
				_name_label.position = Vector2(-74, _name_label.position.y)
	else:
		_sprite.sprite_frames = SpriteFactory.enemy_frames(enemy_kind)
		_attack_active_idx = SpriteFactory.attack_active_frame_for_enemy(enemy_kind)
		# Monsters keep centered art; foot sits near the bottom of the sheet.
		_sprite_pivot = _enemy_center_pivot()
		_sprite_scale = BASE_SPRITE_SCALE
		if not SpriteFactory.has_mob_pack(enemy_kind):
			_sprite_scale *= ENEMY_SHEET_SCALE
		_face_right = false
		_restore_sprite_tint()
	_apply_sprite_pivot()
	_apply_facing()
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle", true)
	if summon_monster and _is_large_summon():
		_layout_large_summon_overhead()
	_sync_party_buff_fx()


func _is_large_summon() -> bool:
	var kind := summon_kind if summon_kind != "" else summon_item_id
	return kind in ["summon_dragon", "summon_golem", "summon_demon_king"]


func _grade_tint(data: Dictionary) -> Color:
	## Hunt trash has no catalog color, and level rebuild drops color. Tint by grade.
	var tier := str(data.get("tier", enemy_tier))
	var boss := tier.begins_with("boss") or str(data.get("boss_id", "")) != "" or str(data.get("behavior", "")) == "boss"
	var painted := _color_from_data(data)
	if boss:
		return painted if painted.a > 0.0 else Color(1.15, 0.48, 0.42, 1.0)
	if tier == "enhanced":
		return Color(1.15, 0.72, 0.28, 1.0)
	if tier == "elite" or str(data.get("id", "")).begins_with("elite_"):
		return Color(0.58, 0.48, 1.20, 1.0)
	return painted if painted.a > 0.0 else Color(1, 1, 1, 1)


## Shared by every fighter: even shrinking, soft edges and a thin dark rim.
static func _smooth_material() -> ShaderMaterial:
	if _smooth_mat == null:
		_smooth_mat = ShaderMaterial.new()
		_smooth_mat.shader = SMOOTH_SHADER
	return _smooth_mat


func _uses_grade_shader() -> bool:
	## Multiply modulate crushes green hunt sprites. Colorize enhanced and elite instead.
	if team != Team.ENEMY or is_summon or summon_monster or is_dead:
		return false
	if enemy_tier.begins_with("boss"):
		return false
	return enemy_tier == "enhanced" or enemy_tier == "elite" or member_id.begins_with("elite_")


func _restore_sprite_tint() -> void:
	if _sprite == null:
		return
	if _uses_grade_shader():
		_sprite.modulate = Color(1, 1, 1, 1)
	elif team == Team.ENEMY:
		_sprite.modulate = _enemy_tint
	else:
		_sprite.modulate = Color(1, 1, 1, 1)
	_apply_grade_material()


func _apply_grade_material() -> void:
	if _sprite == null:
		return
	if _party_buff_mat != null and _sprite.material == _party_buff_mat:
		return
	if not _uses_grade_shader():
		if _grade_tint_mat != null and _sprite.material == _grade_tint_mat:
			_sprite.material = _smooth_material()
		return
	if _grade_tint_mat == null:
		_grade_tint_mat = ShaderMaterial.new()
		_grade_tint_mat.shader = GRADE_TINT_SHADER
	var rgb := Vector3(1.0, 0.62, 0.22) if enemy_tier == "enhanced" else Vector3(0.52, 0.38, 1.05)
	_grade_tint_mat.set_shader_parameter("grade_rgb", rgb)
	_grade_tint_mat.set_shader_parameter("grade_mix", 0.62 if enemy_tier == "enhanced" else 0.70)
	_sprite.material = _grade_tint_mat


func _color_from_data(data: Dictionary) -> Color:
	var c = data.get("color", null)
	if typeof(c) != TYPE_ARRAY or c.size() < 3:
		return Color(0, 0, 0, 0)
	var a := float(c[3]) if c.size() > 3 else 1.0
	return Color(float(c[0]), float(c[1]), float(c[2]), a)


func _grade_name_color() -> Color:
	if enemy_tier.begins_with("boss"):
		return Color(1.0, 0.55, 0.42)
	if enemy_tier == "enhanced":
		return Color(1.0, 0.78, 0.38)
	if enemy_tier == "elite":
		return Color(0.72, 0.68, 1.0)
	return Color(1.0, 0.72, 0.62)


func _summon_monster_draw_scale() -> float:
	var scale := BASE_SPRITE_SCALE * ENEMY_SHEET_SCALE
	if _is_large_summon():
		scale *= LARGE_SUMMON_DRAW_SCALE
	return scale


func combat_draw_scale() -> float:
	return _sprite_scale


func _layout_large_summon_overhead() -> void:
	## Keep the name and HP bar just above the resized summon body.
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation("idle"):
		return
	var tex := _sprite.sprite_frames.get_frame_texture("idle", 0)
	if tex == null:
		return
	var top := (-_sprite_pivot.y - float(tex.get_height()) * 0.5) * _sprite_scale
	if _hp_bar:
		_hp_bar.position.y = top - 8.0
	if _name_label:
		_name_label.position.y = top - 24.0


func _enemy_center_pivot() -> Vector2:
	## Half-width / ~42% height — places the centered sprite's feet on the actor origin.
	if _sprite == null or _sprite.sprite_frames == null:
		return Vector2(48, 72)
	if not _sprite.sprite_frames.has_animation("idle"):
		return Vector2(48, 72)
	var tex := _sprite.sprite_frames.get_frame_texture("idle", 0)
	if tex == null:
		return Vector2(48, 72)
	return Vector2(float(tex.get_width()) * 0.5, float(tex.get_height()) * 0.42)


func _apply_sprite_pivot() -> void:
	if _sprite == null:
		return
	if _uses_ally_sheet():
		# Texture top-left so foot pixel lands on VisualPivot origin (actor feet).
		_sprite.centered = false
		_sprite.flip_h = false
		_sprite.position = Vector2(-_sprite_pivot.x, -_sprite_pivot.y)
		_shake_base = _sprite.position
	else:
		_sprite.centered = true
		_sprite.position = Vector2(0, -_sprite_pivot.y)
		_shake_base = _sprite.position


func _apply_facing() -> void:
	## Mirror around foot pivot via visual_root scale — flip_h would shift uncentered art.
	if _visual_root == null or _sprite == null:
		return
	if _uses_ally_sheet():
		var sx := _sprite_scale if _face_right else -_sprite_scale
		_visual_root.scale = Vector2(sx, _sprite_scale)
		_sprite.flip_h = false
	else:
		_visual_root.scale = Vector2(_sprite_scale, _sprite_scale)
		_sprite.flip_h = not _face_right


func _attack_sheet_frame() -> int:
	## Current attack SpriteFrames index → sheet combat_XX index, or -1.
	if _sprite == null or _sprite.animation != "attack":
		return -1
	var idxs: Array = SpriteFactory.attack_sheet_indices(job if _uses_ally_sheet() else "enemy")
	var fr := _sprite.frame
	if fr < 0 or fr >= idxs.size():
		return -1
	return int(idxs[fr])


func muzzle_global() -> Vector2:
	## World-space cast / staff tip. Snapshot at call time — bolt ignores later caster motion.
	if (team == Team.ALLY or _uses_character_art()) and job != "":
		var sheet := _attack_sheet_frame()
		# Idle / non-attack: use sheet 0 tip when per-frame data exists (mage).
		if sheet < 0 and job == "mage":
			sheet = 0
		var local := SpriteFactory.ally_muzzle_offset(job, sprite_dir, _face_right, sheet) * _sprite_scale
		return global_position + local
	return global_position + Vector2(18 if _face_right else -18, -28)


func _is_attacking() -> bool:
	return _anim_state in [
		AnimState.ATTACK_START,
		AnimState.ATTACK_WINDUP,
		AnimState.ATTACK_ACTIVE,
		AnimState.APPLY_DAMAGE,
		AnimState.ATTACK_RECOVERY,
	]


func _set_anim_state(s: AnimState) -> void:
	_anim_state = s


func _play_anim(anim: String, force: bool = false) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim):
		return
	if not force and _sprite.animation == anim and _sprite.is_playing():
		return
	_sprite.play(anim)


func _on_frame_changed() -> void:
	if is_dead or _sprite == null:
		return
	# Re-pin foot pivot every frame so shake / texture swaps never teleport the actor.
	if _uses_ally_sheet():
		_apply_sprite_pivot()
	if not _is_attacking():
		return
	if _sprite.animation != "attack":
		return
	var fr := _sprite.frame
	if not _skill_hits.is_empty():
		## Stay in the swing until the last hit lands, so a flinch cannot drop the rest.
		_land_skill_hits(fr)
		if not is_dead:
			_set_anim_state(AnimState.ATTACK_RECOVERY if _skill_hits.is_empty() else AnimState.ATTACK_WINDUP)
		return
	if fr < _attack_active_idx:
		_set_anim_state(AnimState.ATTACK_WINDUP)
		return
	if fr == _attack_active_idx or (fr > _attack_active_idx and not _damage_applied):
		_set_anim_state(AnimState.ATTACK_ACTIVE)
		_apply_pending_damage()
		_set_anim_state(AnimState.ATTACK_RECOVERY)
		return
	_set_anim_state(AnimState.ATTACK_RECOVERY)


func _on_anim_finished() -> void:
	if is_dead:
		if _anim_state == AnimState.DEATH:
			_finalize_death_emit()
		return
	if _is_attacking():
		_finish_attack_cycle()
		return
	if _anim_state == AnimState.HIT:
		_hit_lock_t = 0.0
		_set_anim_state(AnimState.IDLE)
		_play_anim("idle", true)


func _finish_attack_cycle() -> void:
	## Always leave attack states so the next swing can start (missed signals OK).
	_land_skill_hits(ALL_SKILL_HITS)
	if is_dead:
		return
	_end_skill_cast()
	_apply_pending_damage()
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_set_anim_state(AnimState.IDLE)
	_play_anim("idle", true)


func _apply_pending_damage() -> void:
	if _damage_applied:
		return
	_damage_applied = true
	_set_anim_state(AnimState.APPLY_DAMAGE)
	var target := _pending_target
	if target == null or not is_instance_valid(target) or target.is_dead:
		return

	if _pending_heal:
		_apply_heal(target)
		return

	if job == "mage" and team == Team.ALLY:
		_launch_fireball(target, _pending_damage)
		# attacks_landed = release/spawn tick; damage_hits increments on bolt impact.
		attacks_landed += 1
		projectiles_fired += 1
		_after_magic_cast()
		return

	if job == "dps" and sub_job == "archer" and team == Team.ALLY:
		_launch_arrow(target, _pending_damage)
		attacks_landed += 1
		projectiles_fired += 1
		return

	# Melee / monster hit
	_spawn_melee_vfx(target)
	var toward := target.global_position - global_position
	if toward.length() > 1.0:
		var nudge := toward.normalized() * (8.0 if job == "tank" else 5.0)
		global_position += nudge
		if _feel != null:
			_feel.slid(nudge)
			_feel.strike(toward)
	var heavy := job in ["tank", "lord"]
	target.take_damage(_pending_damage, self, {"heavy": heavy or _pending_crit, "crit": _pending_crit})
	attacks_landed += 1
	damage_hits += 1
	_after_gear_hit(target, _pending_damage)
	if team == Team.ALLY and not target.is_dead:
		SocketEffects.apply_on_hit(self, target, _pending_damage)
	if heavy and _feel == null and _manager != null and _manager.has_method("shake_camera"):
		_manager.shake_camera(2.8 if job == "tank" else 1.8, 0.1)
		CombatFx.hit_stop(_manager, 0.045 if job == "tank" else 0.03)
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat("%s → %s  %d" % I18n.a([display_name, target.display_name, int(round(_pending_damage))]))


func _apply_heal(ally: CombatCharacter) -> void:
	var amount := maxf(8.0, heal_power)
	var before := ally.hp
	ally.receive_heal(amount, self)
	ally._note_hp(before)
	heals_landed += 1
	_spawn_heal_vfx(ally)
	ally.show_skill_target("heal")
	var audio_h := get_node_or_null("/root/AudioManager")
	if audio_h and audio_h.has_method("play_magic"):
		audio_h.play_magic()
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat("%s ♥ %s  +%d" % I18n.a([display_name, ally.display_name, int(round(amount))]))


func _launch_fireball(target: CombatCharacter, dmg: float) -> void:
	if _feel != null:
		_feel.recoil(target.global_position - global_position)
	var audio_m := get_node_or_null("/root/AudioManager")
	if audio_m and audio_m.has_method("play_magic"):
		audio_m.play_magic()
	var bolt := CombatProjectile.new()
	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(bolt)
	else:
		add_child(bolt)
	# Snapshot staff tip now — bolt keeps its own start and ignores caster motion after.
	var origin := muzzle_global()
	var travel: float = 0.35
	if not _balance.is_empty():
		travel = float(_balance.get("projectile_travel", 0.35))
	bolt.setup(origin, target, dmg, self, _manager, travel, "magic")
	bolt.crit = _pending_crit


func _launch_arrow(target: CombatCharacter, dmg: float) -> void:
	if _feel != null:
		_feel.recoil(target.global_position - global_position)
	var audio_m := get_node_or_null("/root/AudioManager")
	if audio_m and _feel != null:
		audio_m.play_hunt_shot()
	elif audio_m and audio_m.has_method("play_ui_click"):
		audio_m.play_ui_click()
	var bolt := CombatProjectile.new()
	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(bolt)
	else:
		add_child(bolt)
	var origin := muzzle_global()
	var travel: float = 0.28
	if not _balance.is_empty():
		travel = float(_balance.get("arrow_travel", _balance.get("projectile_travel", 0.28)))
	bolt.setup(origin, target, dmg, self, _manager, travel, "arrow")
	bolt.crit = _pending_crit


func _combat_delta(delta: float) -> float:
	## 1x/2x/4x combat speed without Engine.time_scale (hit-stop owns that).
	if _manager != null and _manager.has_method("get_combat_speed"):
		return delta * float(_manager.get_combat_speed())
	return delta


func _sync_anim_speed() -> void:
	var spd := 1.0
	if _manager != null and _manager.has_method("get_combat_speed"):
		spd = float(_manager.get_combat_speed())
	## A paused hunt must not go on landing the hits of a running skill.
	if not _skill_hits.is_empty() and _manager.get_phase_name() == "paused":
		spd = 0.0
	if _sprite != null:
		_sprite.speed_scale = spd
	if _skill_cast != null and is_instance_valid(_skill_cast):
		_skill_cast.speed_scale = spd


func _physics_process(delta: float) -> void:
	z_index = int(global_position.y)
	if CombatFieldBounds.debug_draw_enabled:
		queue_redraw()
	delta = _combat_delta(delta)
	_sync_anim_speed()
	_lift_cast_over_target()
	_tick_skill_state(delta)
	_sync_party_buff_fx()
	_tick_party_buff_fx(delta)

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
		if _sprite and _flash_t <= 0.0 and _anim_state != AnimState.HIT:
			_restore_sprite_tint()
	_tick_bomb_flicker(delta)
	_tick_move_slow(delta)
	if _aspd_slow_t > 0.0:
		_aspd_slow_t -= delta
		if _aspd_slow_t <= 0.0:
			_aspd_slow_mult = 1.0
			_refresh_aspd_from_slow()
	if _atk_debuff_t > 0.0:
		_atk_debuff_t -= delta
		if _atk_debuff_t <= 0.0:
			_atk_debuff_frac = 0.0
			_recompute_buffs()
	if _socket_dot_t > 0.0:
		_socket_dot_t -= delta
		_socket_dot_acc += _socket_dot_dps * delta
		if _socket_dot_acc >= 1.0:
			var chunk := floorf(_socket_dot_acc)
			_socket_dot_acc -= chunk
			take_damage(chunk, null, {"socket_dot": true, "heavy": false})
		if _socket_dot_t <= 0.0:
			_socket_dot_dps = 0.0
			_socket_dot_acc = 0.0
	if _socket_regen_t > 0.0:
		_socket_regen_t -= delta
		_socket_regen_acc += hp_max * _socket_regen_rate * delta
		if _socket_regen_acc >= 1.0:
			var heal_chunk := floorf(_socket_regen_acc)
			_socket_regen_acc -= heal_chunk
			receive_heal(heal_chunk, self)
		if _socket_regen_t <= 0.0:
			_socket_regen_rate = 0.0
			_socket_regen_acc = 0.0
	if _hit_lock_t > 0.0:
		_hit_lock_t -= delta

	if _manager != null and _manager.has_method("is_combat_active") and not _manager.is_combat_active():
		velocity = Vector2.ZERO
		_apply_separation(delta)
		_clamp_to_field()
		if not _is_attacking() and _anim_state != AnimState.HIT:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")
		return

	_atk_timer = maxf(0.0, _atk_timer - delta)

	if _is_attacking():
		_attack_elapsed += delta
		velocity = Vector2.ZERO
		_apply_separation(delta)
		_clamp_to_field()
		# Missed animation_finished / interrupted attack → never soft-lock.
		# Grace window so play() can start before we treat "not playing" as finished.
		var anim_dead := false
		if _attack_elapsed > 0.12:
			if _skill_cast_active:
				anim_dead = (
					_skill_cast == null
					or not is_instance_valid(_skill_cast)
					or not _skill_cast.is_playing()
				)
			else:
				anim_dead = (
					_sprite == null
					or (_sprite.animation != "attack" and _sprite.animation != "skill")
					or not _sprite.is_playing()
				)
		if anim_dead or _attack_elapsed >= _attack_timeout:
			_finish_attack_cycle()
		return

	# Party retreat: disengage toward exit flank — no new attacks.
	if team == Team.ALLY and _party_stance() == "retreat":
		_tick_retreat_move(delta)
		return

	# Healer: a ready core skill, then the basic heal.
	if job == "healer" and _can_start_attack():
		if _try_cast_ready_skill(_find_target()):
			return
		var hurt := _find_heal_target()
		if hurt != null:
			_face_toward(hurt)
			_perform_heal(hurt)
			return

	var target := _find_target()
	if target == null:
		velocity = Vector2.ZERO
		_apply_separation(delta)
		if _anim_state != AnimState.HIT:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")
		return

	if _tick_tactic_move(target, delta):
		return

	var desired := _desired_slot_position(target)
	var to_slot := desired - global_position
	var slot_dist := to_slot.length()
	var dist_to_target := global_position.distance_to(target.global_position)
	_face_toward(target)

	var in_attack_range := dist_to_target <= attack_range
	var prefer_r := _effective_preferred_radius()
	# Backline: keep preferred distance; never rush into melee.
	if job in ["mage", "healer"] and (team == Team.ALLY or _uses_character_art()):
		if dist_to_target < prefer_r * 0.72:
			var kite := (global_position - target.global_position).normalized()
			var before := global_position
			velocity = kite * move_speed
			_apply_separation(delta)
			move_and_slide()
			_clamp_to_field()
			# Against arena/HUD edge: kiting cannot open space — cast if in range.
			if global_position.distance_to(before) < 1.25 and in_attack_range:
				velocity = Vector2.ZERO
				if _anim_state != AnimState.HIT:
					_set_anim_state(AnimState.IDLE)
					_play_anim("idle")
				if _can_start_attack():
					_attack_or_skill(target)
				return
			_set_anim_state(AnimState.WALK)
			_play_anim("walk")
			return
		# In good range — stop and cast/attack
		if in_attack_range:
			velocity = Vector2.ZERO
			if slot_dist > SLOT_ARRIVE:
				global_position = global_position.lerp(desired, clampf(4.0 * delta, 0.0, 0.25))
			_apply_separation(delta)
			_clamp_to_field()
			if _anim_state != AnimState.HIT:
				_set_anim_state(AnimState.IDLE)
				_play_anim("idle")
			if _can_start_attack():
				_attack_or_skill(target)
			return

	# Melee / monsters: attack as soon as in range — do not wait for perfect slot.
	if in_attack_range:
		velocity = Vector2.ZERO
		# Soft settle toward slot without circling
		if slot_dist > SLOT_ARRIVE:
			global_position = global_position.lerp(desired, clampf(5.0 * delta, 0.0, 0.3))
		# Only nudge out of body-overlap — never push past attack_range.
		var crowd := maxf(14.0, attack_range * 0.4)
		if dist_to_target < crowd:
			var away := global_position - target.global_position
			if away.length() > 0.1:
				global_position += away.normalized() * minf(3.0, crowd - dist_to_target)
		_apply_separation(delta)
		_clamp_to_field()
		if _anim_state != AnimState.HIT:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")
		if _can_start_attack():
			_attack_or_skill(target)
		return

	# Out of range — move to slot / close distance
	var dir := Vector2.ZERO
	if slot_dist > 1.0:
		dir = to_slot.normalized()
	else:
		dir = (target.global_position - global_position).normalized()
	velocity = dir * move_speed
	_apply_separation(delta)
	move_and_slide()
	_clamp_to_field()
	if _anim_state != AnimState.HIT:
		if velocity.length() > 8.0:
			_set_anim_state(AnimState.WALK)
			_play_anim("walk")
		else:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")


func _face_toward(who: CombatCharacter) -> void:
	if who == null or _sprite == null:
		return
	if absf(who.global_position.x - global_position.x) > 0.05:
		_face_right = who.global_position.x > global_position.x
		_apply_facing()


func _desired_slot_position(target: CombatCharacter) -> Vector2:
	var ang := preferred_angle
	match _tactic():
		PartyTactics.TANK_PUSH:
			if job != "tank":
				ang = _push_angle(target)
		PartyTactics.FOCUS_LOW:
			if not is_ranged_member():
				ang = _ring_angle(target)
	if team == Team.ENEMY:
		ang = preferred_angle + formation_slot * 0.55
	var pos := target.global_position + Vector2(cos(ang), sin(ang)) * _effective_preferred_radius()
	# Clamp the chase/attack *target* into the dynamic safe rect (not only post-move).
	return CombatFieldBounds.clamp_point(pos, self)


## Archers, mages and healers.
func is_ranged_member() -> bool:
	return job in ["mage", "healer"] or sub_job == "archer"


## Party tactic for this actor. Empty for enemies, summons and battles without tactics.
func _tactic() -> String:
	if team != Team.ALLY or is_summon or _manager == null or not _manager.has_method("get_party_tactic"):
		return ""
	return str(_manager.get_party_tactic())


## Tank push: melee stand beside the tank, the others behind him, as seen from the enemy.
func _push_angle(target: CombatCharacter) -> float:
	var tank: CombatCharacter = _manager.tactic_tank()
	if tank == null:
		return preferred_angle
	var order := 0
	for a in _manager.get_allies():
		if a == self:
			break
		if a.job != "tank" and not a.is_summon and a.is_ranged_member() == is_ranged_member():
			order += 1
	var cfg: Dictionary = _tactics_cfg().get("tank_push", {})
	var spread := float(cfg.get("rear_angle" if is_ranged_member() else "flank_angle", 0.0))
	var side := 1.0 if order % 2 == 0 else -1.0
	return (tank.global_position - target.global_position).angle() + side * spread * (1.0 + float(order / 2))


## Focus down: melee stand evenly around the one enemy, or they would push each other out of reach.
func _ring_angle(target: CombatCharacter) -> float:
	var ring: Array = _manager.get_allies().filter(func(a): return not a.is_dead and not a.is_summon and not a.is_ranged_member())
	return (ring[0].global_position - target.global_position).angle() + TAU * ring.find(self) / ring.size()


## Movement that the party tactic decides. True when this frame is done.
func _tick_tactic_move(target: CombatCharacter, delta: float) -> bool:
	match _tactic():
		PartyTactics.TANK_PUSH:
			return job != "tank" and _wait_behind_tank(target, delta)
		PartyTactics.FIRE_RUN:
			return is_ranged_member() and _fire_and_run(target, delta)
	return false


## Nobody passes the tank before he first meets the enemy. Enemies in reach are still fought.
func _wait_behind_tank(target: CombatCharacter, delta: float) -> bool:
	var tank: CombatCharacter = _manager.tactic_tank()
	if _manager.tank_met_enemy or tank == null or global_position.distance_to(target.global_position) <= attack_range:
		return false
	var front: CombatCharacter = _manager.nearest_foe(tank.global_position)
	if front == null:
		return false
	var to_front := front.global_position - tank.global_position
	var cfg: Dictionary = _tactics_cfg().get("tank_push", {})
	if to_front.length() <= tank.attack_range * float(cfg.get("met_range_mult", 1.0)):
		_manager.tank_met_enemy = true
		return false
	var back := float(cfg.get("rear_gap" if is_ranged_member() else "flank_gap", 0.0))
	var side := to_front.normalized().orthogonal() * (1.0 if formation_slot % 2 == 0 else -1.0) * MIN_SEPARATION * 0.5
	_walk_to(CombatFieldBounds.clamp_point(tank.global_position - to_front.normalized() * back + side, self), delta)
	return true


## Shoots whenever ready, and spends the time between shots keeping away from the nearest enemy.
func _fire_and_run(target: CombatCharacter, delta: float) -> bool:
	var dist := global_position.distance_to(target.global_position)
	if _can_start_attack():
		if dist > attack_range:
			return false
		velocity = Vector2.ZERO
		_face_toward(target)
		_attack_or_skill(target)
		return true
	var cfg: Dictionary = _tactics_cfg().get("fire_run", {})
	var safe := attack_range * float(cfg.get("safe_range_mult", 0.0))
	var threat: CombatCharacter = _manager.nearest_foe(global_position)
	if threat == null or global_position.distance_to(threat.global_position) >= safe:
		_run_t = 0.0
		_walk_to(global_position, delta)
		return true
	_run_t -= delta
	if _run_t <= 0.0:
		_run_t = float(cfg.get("rethink_sec", 0.2))
		_run_dir = _escape_dir(safe, float(cfg.get("step", 80.0)))
	_walk_to(CombatFieldBounds.clamp_point(global_position + _run_dir * 40.0, self), delta)
	return true


func _is_chased() -> bool:
	var foe: CombatCharacter = _manager.nearest_foe(global_position)
	var near := attack_range * float(_tactics_cfg().get("fire_run", {}).get("chased_range_mult", 0.0))
	return foe != null and foe._move_slow_t <= 0.0 and global_position.distance_to(foe.global_position) <= near


## Looks one and two steps ahead in every direction, so a wall or corner is left in time.
func _escape_dir(safe: float, step: float) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -INF
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		var near := CombatFieldBounds.clamp_point(global_position + dir * step, self)
		var far := CombatFieldBounds.clamp_point(global_position + dir * step * 2.0, self)
		var score := dir.dot(_run_dir) * step * 0.25
		for spot: Vector2 in [near, far]:
			var foe: CombatCharacter = _manager.nearest_foe(spot)
			score += minf(spot.distance_to(foe.global_position), safe) if foe != null else safe
		## Ground lost to the edge counts against a direction.
		score -= (step * 2.0 - global_position.distance_to(far)) * 0.5
		if score > best_score:
			best_score = score
			best = dir
	return best


func _walk_to(spot: Vector2, delta: float) -> void:
	var to := spot - global_position
	velocity = to.normalized() * move_speed if to.length() > SLOT_ARRIVE else Vector2.ZERO
	_apply_separation(delta)
	move_and_slide()
	_clamp_to_field()
	if _anim_state == AnimState.HIT:
		return
	var walking := to.length() > SLOT_ARRIVE
	if walking and absf(to.x) > 1.0:
		_face_right = to.x > 0.0
		_apply_facing()
	_set_anim_state(AnimState.WALK if walking else AnimState.IDLE)
	_play_anim("walk" if walking else "idle")


func _party_stance() -> String:
	## Effective stance for this actor (personal override, else party).
	if _manager != null and _manager.has_method("get_stance_for"):
		return str(_manager.get_stance_for(self))
	if _manager != null and _manager.has_method("get_party_stance"):
		return str(_manager.get_party_stance())
	return "aggressive"


func _tactics_cfg() -> Dictionary:
	if _manager != null and _manager.has_method("get_tactics_config"):
		return _manager.get_tactics_config()
	return {}


func _effective_preferred_radius() -> float:
	var r := preferred_radius
	if team != Team.ALLY:
		return r
	var cfg := _tactics_cfg()
	match _party_stance():
		"aggressive":
			if job in ["dps", "mage", "lord"]:
				r *= float(cfg.get("radius_mult_aggressive", 0.90))
		"defensive":
			if job in ["dps", "mage"]:
				r *= float(cfg.get("radius_mult_defensive", 1.28))
			elif job == "tank":
				r *= 0.92
		"heal_focus":
			if job in ["mage", "healer"]:
				r *= float(cfg.get("radius_mult_defensive", 1.28))
		"retreat":
			r *= 1.4
	return r


func _tick_retreat_move(delta: float) -> void:
	var dest := global_position
	if _manager != null and _manager.has_method("get_retreat_point"):
		dest = _manager.get_retreat_point(self)
	var to := dest - global_position
	var dist := to.length()
	var cfg := _tactics_cfg()
	var spd := move_speed * float(cfg.get("retreat_move_mult", 1.25))
	if dist > 6.0:
		velocity = to.normalized() * spd
		_set_anim_state(AnimState.WALK)
		_play_anim("walk")
		if absf(to.x) > 0.05:
			_face_right = to.x > 0.0
			_apply_facing()
	else:
		velocity = Vector2.ZERO
		if _anim_state != AnimState.HIT:
			_set_anim_state(AnimState.IDLE)
			_play_anim("idle")
	_apply_separation(delta)
	move_and_slide()
	_clamp_to_field()


func _apply_separation(_delta: float) -> void:
	if _manager == null:
		return
	var mates: Array = []
	if team == Team.ALLY and _manager.has_method("get_allies"):
		mates = _manager.get_allies()
	elif team == Team.ENEMY and _manager.has_method("get_enemies"):
		mates = _manager.get_enemies()
	var push := Vector2.ZERO
	## Tactics that send several melee members at one enemy let them stand closer, or they hold each other out of reach.
	var close_gap := MIN_SEPARATION
	if not is_ranged_member() and _tactic() in [PartyTactics.TANK_PUSH, PartyTactics.FOCUS_LOW]:
		close_gap = float(_tactics_cfg().get("melee_gap", MIN_SEPARATION))
	for m in mates:
		var other := m as CombatCharacter
		if other == null or other == self or other.is_dead:
			continue
		var delta_pos := global_position - other.global_position
		var d := delta_pos.length()
		if d < 0.001:
			delta_pos = Vector2(0, 1 if formation_slot >= other.formation_slot else -1)
			d = 1.0
		var gap := MIN_SEPARATION if close_gap == MIN_SEPARATION or other.is_ranged_member() else close_gap
		if d >= gap:
			continue
		var strength := ((gap - d) / gap)
		push += delta_pos.normalized() * strength * move_speed * SEPARATION_STRENGTH
		if d < gap * 0.8:
			global_position += delta_pos.normalized() * minf(5.0, (gap - d) * 0.3)
	if push.length() > 0.0:
		velocity += push


func _clamp_to_field() -> void:
	global_position = CombatFieldBounds.clamp_point(global_position, self)


func _ring_kind() -> String:
	if _manager == null or not is_instance_valid(_manager):
		return ""
	if _manager.has_method("is_focus_target") and _manager.is_focus_target(self):
		return "focus"
	if team == Team.ALLY and _manager.has_method("is_selected_ally") and _manager.is_selected_ally(self):
		return "selected"
	if team == Team.ALLY and _manager.has_method("has_ally_stance_override") and _manager.has_ally_stance_override(self):
		return "override"
	return ""


func _draw() -> void:
	if is_dead and _feel != null:
		return ## The body lies elsewhere, so no ring is left on the ground.
	match _ring_kind():
		"focus": ## Gold: the enemy everyone attacks.
			GroundRing.draw(self, Color(1.0, 0.84, 0.36, 0.95), 2.4)
		"selected": ## Cyan: the ally whose orders are being edited.
			GroundRing.draw(self, Color(0.45, 0.85, 1.0, 0.95), 2.4)
		"override": ## Faint: an ally with orders of its own.
			GroundRing.draw(self, Color(0.55, 0.8, 1.0, 0.45), 1.6)
	## Dev-only top safe-zone line (off in shipping unless CombatFieldBounds.debug_draw_enabled).
	if not CombatFieldBounds.debug_draw_enabled:
		return
	var r := CombatFieldBounds.safe_rect(self)
	var a := to_local(Vector2(r.position.x, r.position.y))
	var b := to_local(Vector2(r.end.x, r.position.y))
	draw_line(a, b, Color(1.0, 0.35, 0.2, 0.9), 2.0)


func _find_target() -> CombatCharacter:
	if _taunt_t > 0.0 and _taunt_target != null and is_instance_valid(_taunt_target) and not _taunt_target.is_dead:
		return _taunt_target
	# Focus fire (attack roles). Healers keep default targeting unless aggressive.
	if team == Team.ALLY and _should_honor_focus() and _manager != null and _manager.has_method("get_focus_enemy"):
		var focus := _manager.get_focus_enemy() as CombatCharacter
		if focus != null and is_instance_valid(focus) and not focus.is_dead:
			if global_position.distance_to(focus.global_position) <= aggro_range:
				return focus
	if _manager == null or not _manager.has_method("get_opponents"):
		return null
	var foes: Array = _manager.get_opponents(team)
	var alive: Array = []
	for f in foes:
		var c := f as CombatCharacter
		if c == null or c.is_dead:
			continue
		if global_position.distance_to(c.global_position) > aggro_range:
			continue
		alive.append(c)
	if alive.is_empty():
		return null
	if _tactic() != "":
		var ordered: CombatCharacter = _manager.tactic_target(self, alive)
		if ordered != null:
			return ordered
	# Nearest living foe (stable; avoids slot-forced far targets delaying attacks)
	var best: CombatCharacter = null
	var best_d := INF
	for c in alive:
		var d := global_position.distance_to(c.global_position)
		# Slight slot bias so allies don't all pile the same target
		if team == Team.ALLY and alive.size() > 1:
			d += float((formation_slot + c.formation_slot) % alive.size()) * 8.0
		if d < best_d:
			best_d = d
			best = c
	return best


func _should_honor_focus() -> bool:
	if _party_stance() == "retreat":
		return false
	if job == "healer":
		return _party_stance() == "aggressive"
	# lord / tank / dps / mage (and unknown ally jobs) honor focus.
	return true


func _find_heal_target() -> CombatCharacter:
	if _manager == null:
		return null
	var pool: Array = []
	if team == Team.ENEMY and _manager.has_method("get_enemies"):
		pool = _manager.get_enemies()
	elif _manager.has_method("get_allies"):
		pool = _manager.get_allies()
	else:
		return null
	var thresh := _heal_threshold_for_stance()
	var best: CombatCharacter = null
	var best_ratio := 2.0
	for a in pool:
		var c := a as CombatCharacter
		if c == null or c.is_dead:
			continue
		# Enemy healers may mend themselves; ally healers keep the old skip.
		if c == self and team != Team.ENEMY:
			continue
		var r := c.hp_ratio()
		if r <= thresh and r < best_ratio:
			best_ratio = r
			best = c
	return best


func _heal_threshold_for_stance() -> float:
	var base := 0.75
	if not _balance.is_empty():
		base = float(_balance.get("heal_threshold", 0.75))
	var cfg := _tactics_cfg()
	match _party_stance():
		"aggressive":
			return float(cfg.get("heal_threshold_aggressive", 0.55))
		"defensive":
			return float(cfg.get("heal_threshold_defensive", 0.70))
		"heal_focus":
			return float(cfg.get("heal_threshold_heal_focus", 0.90))
		"retreat":
			return float(cfg.get("heal_threshold_retreat", 0.95))
		_:
			return base


func _is_hit_locked() -> bool:
	## HIT anim / lock blocks starting a new attack without freezing movement AI.
	return _anim_state == AnimState.HIT or _hit_lock_t > 0.0


func _attack_blocks_hit_reaction() -> bool:
	## Keep the swing readable through windup/active; recovery may flinch into HIT.
	return _anim_state in [
		AnimState.ATTACK_START,
		AnimState.ATTACK_WINDUP,
		AnimState.ATTACK_ACTIVE,
		AnimState.APPLY_DAMAGE,
	]


func _can_start_attack() -> bool:
	return (not _is_attacking()) and (not _is_hit_locked()) and _atk_timer <= 0.0


func _arm_attack_cooldown() -> void:
	_atk_timer = attack_interval
	attacks_started += 1


func _begin_hit_reaction() -> void:
	## Enter/refresh HIT; lock duration matches hit anim (capped) so ASPD can resume.
	if is_dead or _anim_state == AnimState.DEATH:
		return
	if _sprite == null:
		return
	_skill_hits = {}
	_end_skill_cast()
	_set_anim_state(AnimState.HIT)
	var lock := 0.15
	if _sprite.sprite_frames and _sprite.sprite_frames.has_animation("hit"):
		var n := _sprite.sprite_frames.get_frame_count("hit")
		var fps := _sprite.sprite_frames.get_animation_speed("hit")
		if n > 0 and fps > 0.0:
			# Cap so multi-hit refresh stays responsive and ASPD isn't stalled.
			lock = clampf(float(n) / fps, 0.12, 0.40)
	_hit_lock_t = lock
	_play_anim("hit", true)


func _perform_attack(target: CombatCharacter) -> void:
	_land_skill_hits(ALL_SKILL_HITS)
	if target == null or target.is_dead:
		return
	if not _can_start_attack():
		return
	_arm_attack_cooldown()
	if team == Team.ALLY:
		var effort := get_node_or_null("/root/AudioManager")
		if effort != null and effort.has_method("play_combat_effort"):
			effort.play_combat_effort(member_id, job)
	var mit: float = 0.5
	if _manager != null and _manager.has_method("get_def_mitigation"):
		mit = float(_manager.get_def_mitigation())
	var magic := _basic_is_magic()
	var raw := matk if magic and matk > 0.0 else atk
	var resist := target.mdef if magic else target.defense
	var dmg := SkillCatalog.mitigate(raw, resist, mit)
	var geared := _roll_gear_crit(dmg)
	_pending_target = target
	_pending_damage = float(geared.get("damage", dmg))
	_pending_crit = bool(geared.get("crit", false))
	_pending_heal = false
	_damage_applied = false
	_attack_elapsed = 0.0
	_attack_timeout = maxf(1.2, attack_interval * 1.25)
	_set_anim_state(AnimState.ATTACK_START)
	_play_anim("attack", true)
	_set_anim_state(AnimState.ATTACK_WINDUP)


func _perform_heal(ally: CombatCharacter) -> void:
	_land_skill_hits(ALL_SKILL_HITS)
	if ally == null or ally.is_dead:
		return
	if not _can_start_attack():
		return
	_arm_attack_cooldown()
	_pending_target = ally
	_pending_damage = 0.0
	_pending_heal = true
	_damage_applied = false
	_attack_elapsed = 0.0
	_attack_timeout = maxf(1.2, attack_interval * 1.25)
	_set_anim_state(AnimState.ATTACK_START)
	_play_anim("attack", true)
	_set_anim_state(AnimState.ATTACK_WINDUP)


func _debug_protects_this_member() -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("is_debug_mode") or not bool(gs.is_debug_mode()):
		return false
	## Siege defenders also use member setup (team ALLY), so side decides protection.
	if "siege_side" in self:
		return str(get("siege_side")) != "def"
	return team == Team.ALLY


func _try_debug_revive() -> bool:
	if not _debug_protects_this_member():
		return false
	is_dead = false
	_died_emitted = false
	_death_timeout_armed = false
	hp = hp_max
	if mp_max > 0.0:
		mp = mp_max
	if _hp_bar:
		_hp_bar.visible = true
		_hp_bar.max_value = hp_max
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = false
	_hit_lock_t = 0.0
	_flash_t = 0.18
	_set_anim_state(AnimState.IDLE)
	if _sprite:
		_sprite.modulate = Color(0.75, 1.25, 0.85, 1)
		_play_anim("idle", true)
	if _name_label:
		_name_label.modulate = Color(1, 1, 1, 1)
	var cs := _collision_shape()
	if cs:
		cs.disabled = false
	set_physics_process(true)
	visible = true
	modulate = Color(1, 1, 1, 1)
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat(tr("COMBAT_REVIVED_DEBUG") % I18n.a(display_name))
	return true


func reset_for_next_encounter() -> void:
	## Used after hunt room travel — revive + clear attack soft-locks.
	is_dead = false
	effect_notes.clear()
	_died_emitted = false
	_death_timeout_armed = false
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_skill_hits = {}
	_damage_applied = false
	_attack_elapsed = 0.0
	_atk_timer = 0.15
	_hit_lock_t = 0.0
	_flash_t = 0.0
	_set_anim_state(AnimState.IDLE)
	if _sprite:
		_restore_sprite_tint()
		_play_anim("idle", true)
	if _name_label:
		_name_label.modulate = Color(1, 1, 1, 1)
	var cs := _collision_shape()
	if cs:
		cs.disabled = false
	set_physics_process(true)
	queue_redraw()
	visible = true


func _collision_shape() -> CollisionShape2D:
	var named := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if named:
		return named
	for c in get_children():
		if c is CollisionShape2D:
			return c as CollisionShape2D
	return null


func _siege_fx():
	return null


func _uses_hunt_feel() -> bool:
	## Hunts, dungeons and missions. Sieges and guild wars keep their own hit effects.
	return _manager != null and is_instance_valid(_manager) and _manager.has_method("uses_hunt_hit_feel")


func show_skill_target(kind: String) -> void:
	## A skill reached this fighter: mark and sound on the fighter itself (`target_fx` in the skill data).
	var rules := _skill_target_rules()
	if kind == "" or rules.is_empty():
		return
	SkillTargetFx.show_on(self, kind)
	if _manager.has_method("sees_fighter") and not _manager.sees_fighter(self):
		return
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_skill_target"):
		audio.play_skill_target(kind, int(rules.sound_gap), float(rules.volume))


func _skill_target_rules() -> Dictionary:
	if _manager != null and is_instance_valid(_manager) and _manager.has_method("skill_target_rules"):
		return _manager.skill_target_rules()
	return {}


func _show_skill_hit(foe: CombatCharacter, skill: Dictionary, before: float, before_barrier: float) -> void:
	## Sieges and guild wars deal the damage with the cast. A blocked hit leaves no mark.
	if foe.hp < before or foe._barrier < before_barrier:
		foe.show_skill_target(str(skill.get("target_fx", "")))


func note_effect(kind: String, amount: int, sec: float = 0.0) -> void:
	## Shown for a moment on this fighter's entry in the member list.
	if not is_dead and not _skill_target_rules().is_empty():
		effect_notes.add(kind, amount, sec)


func _note_hp(before: float) -> void:
	var change := int(round(hp - before))
	if change != 0:
		note_effect("heal" if change > 0 else "damage", change)


func _note_buff(spec: Dictionary, sec: float) -> void:
	if bool(spec.get("invuln", false)):
		note_effect("invuln", 0, sec)
	for row in [["attack", "atk_bonus", 100.0], ["defense", "def_bonus", 100.0], ["guard", "dr", -100.0]]:
		var amount := int(round(float(spec.get(row[1], 0.0)) * float(row[2])))
		if amount != 0:
			note_effect(row[0], amount, sec)


func _fx_z(base: int) -> int:
	## Hunt actors sort by their y position, so an effect has to sit above all of them.
	return base + (CombatFx.HUNT_FX_Z if _uses_hunt_feel() else 0)


func _number_anchor() -> Vector2:
	## Just above the health bar and the name, so a number never covers them.
	var top := -52.0
	if _hp_bar != null and _hp_bar.visible:
		top = minf(top, _hp_bar.position.y)
	if _name_label != null and _name_label.visible and _name_label.text != "" and _name_label.position.y < 0.0:
		top = minf(top, _name_label.position.y)
	return global_position + Vector2(0.0, top - 2.0)


func _label_rects() -> Array[Rect2]:
	## Name (its drawn width) and health bar, in field space.
	var out: Array[Rect2] = []
	if _hp_bar != null and _hp_bar.visible:
		out.append(Rect2(global_position + _hp_bar.position, _hp_bar.size))
	if _name_label != null and _name_label.visible and _name_label.text != "":
		var width := minf(_name_label.get_minimum_size().x, _name_label.size.x) if not _name_label.clip_text else _name_label.size.x
		out.append(Rect2(global_position + _name_label.position + Vector2((_name_label.size.x - width) * 0.5, 0.0), Vector2(width, _name_label.size.y)))
	return out


func _lift_cast_over_target() -> void:
	## The slash is part of the cast picture, so a foe standing lower on the field used to hide it.
	if not _skill_hits.is_empty():
		_cast_foe = null if _skill_is_magic(_skill_hits.skill) or _skill_hits.kind == "taunt" else _skill_hits.target
	if _skill_cast != null and is_instance_valid(_cast_foe):
		_skill_cast.z_index = maxi(2, _cast_foe.z_index - z_index + 3)


func _show_number(amount: int, kind: String) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		parent_node = self
	if _uses_hunt_feel():
		var others: Array = []
		for who in _manager.get_allies() + _manager.get_enemies():
			if who != null and is_instance_valid(who) and not who.is_dead:
				others.append(who)
		CombatFx.pop_number(parent_node, self, _number_anchor(), amount, kind, others)
	else:
		CombatFx.spawn_number(parent_node, global_position, amount, kind)


func body_position() -> Vector2:
	## Where the body is drawn: it can lag behind the actor or lie where it was thrown.
	return global_position + (_feel.carried() if _feel != null else Vector2.ZERO)


func _hit_look(attacker: CombatCharacter, opts: Dictionary) -> String:
	## Effect drawn on the struck body (assets/sprites/vfx/hunt_*), by what hit it.
	var given := str(opts.get("impact", ""))
	if given != "":
		return given
	if bool(opts.get("magic", false)):
		return "fire"
	if bool(opts.get("ranged", false)) or attacker.sub_job == "archer":
		return "pierce"
	if not attacker._uses_ally_sheet():
		return "claw"
	match attacker.job:
		"tank":
			return "smash"
		"lord":
			return "blade"
		"healer":
			return "light"
		"mage":
			return "fire"
	return "stab"


func _spawn_impact(attacker: CombatCharacter, look: String, key: String, crit: bool, drawn: bool) -> void:
	## drawn: the cast picture already shows the blow, so only a critical glint is added.
	## The picture rides on the body, so it follows a knockback or the throw of a kill.
	var big := _body_size()
	var size: float = {"light": 0.42, "heavy": 0.5, "crit": 0.56, "kill": 0.58}[key] * big
	if attacker.enemy_tier.begins_with("boss"):
		size *= 1.4
	var toward := global_position - attacker.global_position
	var at := Vector2(0.0, -24.0 * big) - toward.normalized() * 6.0
	if not drawn:
		_add_impact("hunt_" + look, at, size, toward)
	if crit:
		_add_impact("hunt_crit", at, size, Vector2.RIGHT)


func _body_size() -> float:
	return 1.6 if enemy_tier.begins_with("boss") or (summon_monster and _is_large_summon()) else 1.0


func _add_impact(kind: String, at: Vector2, size: float, toward: Vector2) -> void:
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = SpriteFactory.vfx_frames(kind)
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fx.z_as_relative = false
	fx.z_index = _fx_z(40)
	fx.rotation = toward.angle()
	## Pointing left the picture would stand on its head.
	fx.scale = Vector2(size, -size if toward.x < 0.0 else size)
	fx.speed_scale = _manager.get_combat_speed()
	if size > 0.7 and kind in ["hunt_fire", "hunt_arcane"]:
		fx.modulate.a = 0.72 ## Blown up on a boss, a solid burst would hide it.
	_feel.ride(fx, at)
	fx.animation_finished.connect(fx.queue_free)
	fx.play("play")


func _hunt_impact(attacker: CombatCharacter, heavy: bool, opts: Dictionary) -> void:
	## One scale for every hit: light, heavy, critical, kill. Light hits on the party stay off the camera.
	var crit := bool(opts.get("crit", false))
	var key := "kill" if hp <= 0.0 else ("crit" if crit else ("heavy" if heavy else "light"))
	_feel.struck(global_position - attacker.global_position, key)
	var look := _hit_look(attacker, opts)
	_spawn_impact(attacker, look, key, crit, bool(opts.get("drawn", false)))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_hunt_hit("" if bool(opts.get("voiced", false)) else HIT_SOUNDS[look], key)
	if key == "light" and attacker.team != Team.ALLY:
		return
	var row := _feel.level(key)
	_manager.shake_camera(float(row.shake) * _feel.strength(), float(_feel.cfg.shake_sec))
	CombatFx.hit_stop(_manager, float(row.stop) * _feel.strength())


func _shake_hit(strength: float) -> void:
	## Every shake starts from and returns to the rest position. A second hit used to take the
	## shaken position as its base and leave the sprite off its spot.
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
		_sprite.position = _shake_base
	_shake_tween = CombatFx.shake_sprite(_sprite, strength, 3)


func _spawn_melee_vfx(target: CombatCharacter) -> void:
	if _feel != null:
		return ## The struck body shows the hit, see _spawn_impact.
	var kind := "slash"
	var scale := 1.0
	var lift := Vector2(0, -14)
	if team == Team.ALLY:
		match job:
			"tank":
				kind = "hit"
				scale = 1.25
				lift = Vector2(0, -8)
			"lord":
				kind = "slash"
				scale = 1.1
			"dps":
				kind = "slash"
				scale = 0.95
			_:
				kind = "slash"
	else:
		kind = "hit"
		scale = 0.9
	var siege_fx = _siege_fx()
	if siege_fx != null and is_instance_valid(siege_fx):
		siege_fx.show_effect(kind, global_position.lerp(target.global_position, 0.65) + lift, scale, 40, 0.4)
		return
	var vfx := AnimatedSprite2D.new()
	vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx.sprite_frames = SpriteFactory.vfx_frames(kind)
	vfx.z_index = _fx_z(40)
	vfx.centered = true
	vfx.scale = Vector2(scale, scale)
	var mid := global_position.lerp(target.global_position, 0.65) + lift
	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(vfx)
	else:
		add_child(vfx)
	vfx.global_position = mid
	vfx.play("play")
	vfx.animation_finished.connect(vfx.queue_free)
	var life := Timer.new()
	life.wait_time = 0.4
	life.one_shot = true
	vfx.add_child(life)
	life.timeout.connect(vfx.queue_free)
	life.start()


func _spawn_heal_vfx(ally: CombatCharacter) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		parent_node = self
	var origin := muzzle_global()
	var dest := ally.global_position + Vector2(0, -24)
	var siege_fx = _siege_fx()
	if siege_fx != null and is_instance_valid(siege_fx):
		siege_fx.show_heal(origin, dest)
		return

	# Cast spark at staff tip
	var spark := AnimatedSprite2D.new()
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark.sprite_frames = SpriteFactory.vfx_frames("heal")
	spark.z_index = _fx_z(42)
	spark.centered = true
	spark.scale = Vector2(0.85, 0.85)
	parent_node.add_child(spark)
	spark.global_position = origin
	spark.play("play")
	spark.animation_finished.connect(spark.queue_free)

	# Traveling heal mote from staff → ally
	var mote := Node2D.new()
	parent_node.add_child(mote)
	mote.global_position = origin
	mote.z_index = _fx_z(43)
	var mote_spr := AnimatedSprite2D.new()
	mote_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mote_spr.sprite_frames = SpriteFactory.vfx_frames("heal")
	mote_spr.centered = true
	mote_spr.scale = Vector2(0.7, 0.7)
	mote.add_child(mote_spr)
	mote_spr.play("play")
	var land_z := _fx_z(42)
	var tw := mote.create_tween()
	tw.tween_property(mote, "global_position", dest, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		var land := AnimatedSprite2D.new()
		land.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		land.sprite_frames = SpriteFactory.vfx_frames("heal")
		land.z_index = land_z
		land.centered = true
		land.scale = Vector2(1.25, 1.25)
		parent_node.add_child(land)
		land.global_position = dest
		land.play("play")
		land.animation_finished.connect(land.queue_free)
		var life := Timer.new()
		life.wait_time = 0.5
		life.one_shot = true
		land.add_child(life)
		life.timeout.connect(land.queue_free)
		life.start()
		mote.queue_free()
	)


func take_damage(amount: float, attacker: CombatCharacter = null, opts: Dictionary = {}) -> void:
	if is_dead:
		return
	if _item_invulnerable:
		return
	if not bool(opts.get("fixed", false)): ## A share of max HP ignores every reduction.
		amount *= _damage_taken_mult
	# Tactical withdrawal softens incoming hits so the retreat timer can finish.
	if team == Team.ALLY and _party_stance() == "retreat":
		amount *= float(_tactics_cfg().get("retreat_damage_taken_mult", 0.35))
	var skip_socket := bool(opts.get("socket_reflect", false)) or bool(opts.get("socket_echo", false)) \
		or bool(opts.get("socket_bonus", false)) or bool(opts.get("socket_dot", false))
	if not skip_socket and team == Team.ALLY and attacker != null and is_instance_valid(attacker):
		var sock: Dictionary = SocketEffects.apply_on_struck(self, attacker, amount)
		amount *= float(sock.get("damage_mult", 1.0))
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
	if bool(opts.get("crit", false)):
		kind = "crit"

	var audio := get_node_or_null("/root/AudioManager")
	## On a hunt a struck body sounds by what hit it, see _hunt_impact.
	if audio and audio.has_method("play_hit") and (_feel == null or attacker == null or not is_instance_valid(attacker)):
		audio.play_hit()

	_show_number(int(round(amount)), kind)
	# White flash for readable hit feedback
	_flash_t = 0.12
	if _sprite:
		CombatFx.white_flash(_sprite, 0.12)
		_shake_hit(5.0 if heavy else 3.2)

	if attacker != null and is_instance_valid(attacker):
		var away := global_position - attacker.global_position
		if away.length() > 0.1:
			var kb := 10.0 if heavy else 5.0
			if magic:
				kb = 7.0
			# Clamp knockback *target* into safe rect so heads stay under HUD.
			var stood := global_position
			global_position = CombatFieldBounds.clamp_point(
				global_position + away.normalized() * kb, self
			)
			if _feel != null:
				_feel.slid(global_position - stood)

	if attacker != null and is_instance_valid(attacker):
		if _feel != null:
			_hunt_impact(attacker, heavy or magic, opts)
		_on_gear_struck(attacker)
	if hp <= 0.0:
		if _try_debug_revive():
			return
		_die()
		return
	# No hit while dying. Committed swing (windup/active) keeps attack; recovery may flinch.
	# Refresh HIT on multi-hit so a new attack cannot override the reaction.
	if not _attack_blocks_hit_reaction():
		_begin_hit_reaction()


## Lord charge and lightning: a share of this fighter's max HP, whatever its defense.
func take_percent_damage(frac: float, attacker: CombatCharacter, magic: bool) -> void:
	var before := hp
	take_damage(hp_max * frac, attacker, {"heavy": true, "magic": magic, "fixed": true})
	_note_hp(before)


## Lord stats and level help are added on top of what setup gave.
func raise_stats(add: Dictionary) -> void:
	var full_hp := hp >= hp_max - 0.5
	var was_mp := mp_max
	hp_max += float(add.get("hp", 0.0))
	hp = hp_max if full_hp else hp
	mp_max += float(add.get("mp", 0.0))
	if job == "lord":
		mp_max = maxf(mp_max, hp_max)
	if mp >= was_mp - 0.5:
		## Saved MP was cut to the smaller bar during setup, so read it again.
		var saved := float(source_member.get("mp", was_mp))
		mp = mp_max if is_equal_approx(saved, was_mp) else clampf(saved, 0.0, mp_max)
	_base_atk += float(add.get("atk", 0.0))
	_base_matk += float(add.get("matk", 0.0))
	_base_def += float(add.get("def", 0.0))
	_base_mdef += float(add.get("mdef", 0.0))
	_recompute_buffs() ## Buffs already running stay.
	if _hp_bar:
		_hp_bar.max_value = hp_max
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)


func set_lord_aura(aura: Dictionary) -> void:
	if aura == lord_aura:
		return
	lord_aura = aura
	_recompute_buffs()


## Back on its feet in the middle of a battle.
func revive(frac: float) -> void:
	reset_for_next_encounter()
	_stun_t = 0.0
	_barrier = 0.0
	hp = maxf(1.0, hp_max * frac)
	mp = maxf(mp, mp_max * frac)
	if _hp_bar:
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)
	_recompute_buffs()


func receive_heal(amount: float, _healer: CombatCharacter = null) -> void:
	if is_dead:
		return
	var before := hp
	hp = minf(hp_max, hp + amount)
	var gained := hp - before
	if _hp_bar:
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)
	if gained > 0.0:
		var siege_fx = _siege_fx()
		if siege_fx != null and is_instance_valid(siege_fx):
			siege_fx.show_number(self, global_position, int(round(gained)), "heal", job == "lord")
		else:
			_show_number(int(round(gained)), "heal")
		if _sprite:
			_sprite.modulate = Color(0.75, 1.25, 0.85, 1)
			_flash_t = 0.14


## A trickle of HP without a number or a flash.
func recover_quietly(amount: float) -> void:
	if is_dead or amount <= 0.0 or hp >= hp_max:
		return
	hp = minf(hp_max, hp + amount)
	if _hp_bar:
		_hp_bar.value = hp
	hp_changed.emit(hp, hp_max)


func receive_mp(amount: float) -> void:
	if is_dead or mp_max <= 0.0:
		return
	mp = minf(mp_max, mp + amount)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	set_meta("fell_at", Time.get_ticks_usec())
	_bomb_flicker_t = 0.0
	if _sprite:
		_sprite.visible = true
	velocity = Vector2.ZERO
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = true
	_skill_hits = {}
	_end_skill_cast()
	_set_anim_state(AnimState.DEATH)
	var death_frames := 1
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("death"):
		death_frames = _sprite.sprite_frames.get_frame_count("death")
	_sync_party_buff_fx()
	if _sprite:
		## On a hunt the body keeps its grade color and hit flash in the air, and dims when it lands.
		if _feel == null:
			if _grade_tint_mat != null and _sprite.material == _grade_tint_mat:
				_sprite.material = _smooth_material()
			_sprite.modulate = Color(0.55, 0.55, 0.6, 0.7)
		_play_anim("death", true)
		# Single-frame death (legacy): freeze pose. Multi-frame packs play out fully.
		if death_frames <= 1:
			_sprite.pause()
	if _hp_bar:
		_hp_bar.value = 0
	if _name_label:
		_name_label.modulate = Color(1, 1, 1, 0.55)
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat(tr("COMBAT_IS_DOWN") % I18n.a(display_name))
	var cs := _collision_shape()
	if cs:
		cs.disabled = true
	set_physics_process(false)
	queue_redraw()
	if death_frames <= 1:
		_finalize_death_emit()
	else:
		# Reward / died once after anim completes, or safe timeout (~4 frames @ 6fps + margin).
		_arm_death_timeout(1.2)


func _arm_death_timeout(sec: float) -> void:
	if _death_timeout_armed or _died_emitted:
		return
	_death_timeout_armed = true
	var tree := get_tree()
	if tree == null:
		_finalize_death_emit()
		return
	tree.create_timer(sec).timeout.connect(_finalize_death_emit)


func _finalize_death_emit() -> void:
	if _died_emitted or not is_dead: ## Revived before the fall was over.
		return
	_died_emitted = true
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("death"):
		var n := _sprite.sprite_frames.get_frame_count("death")
		if n > 1:
			_sprite.frame = n - 1
			_sprite.pause()
	died.emit(self)


func hp_ratio() -> float:
	if hp_max <= 0.0:
		return 0.0
	return hp / hp_max


func get_anim_state_name() -> String:
	return String(AnimState.find_key(_anim_state))


func apply_gear_effects(effects: Dictionary) -> void:
	gear_drain_hp = float(effects.get("drain_hp", 0.0))
	gear_drain_mp = float(effects.get("drain_mp", 0.0))
	gear_bonus_crit = float(effects.get("bonus_crit", 0.0))
	gear_mp_cost_mult = float(effects.get("mp_cost_mult", 1.0))
	gear_cast_heal = float(effects.get("cast_heal", 0.0))
	gear_summon_on_hit = bool(effects.get("summon_on_hit", false))
	gear_charm_chance = float(effects.get("charm_chance", 0.0))
	gear_charm_sec = float(effects.get("charm_sec", 0.0))
	gear_summon_attack_chance = float(effects.get("summon_attack_chance", 0.0))
	gear_summon_attack_sec = float(effects.get("summon_attack_sec", 0.0))
	gear_summon_attack_item = str(effects.get("summon_attack_item", ""))
	var mult := float(effects.get("hp_mp_mult", 1.0))
	if mult > 1.0:
		hp_max *= mult
		hp = hp_max
		mp_max *= mult
		mp = mp_max


func apply_stun(duration: float) -> void:
	if is_dead or duration <= 0.0:
		return
	_stun_t = maxf(_stun_t, duration * cc_duration_mult)


func _gear_mp_cost(base: float) -> float:
	return maxf(0.0, base * gear_mp_cost_mult)


func _roll_gear_crit(damage: float) -> Dictionary:
	if gear_bonus_crit > 0.0 and randf() < gear_bonus_crit:
		return {"damage": damage * SkillCatalog.crit_mult(), "crit": true}
	return {"damage": damage, "crit": false}


func _after_magic_cast() -> void:
	if gear_cast_heal > 0.0 and not is_dead:
		receive_heal(gear_cast_heal, self)


func _after_gear_hit(target: CombatCharacter, _damage: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if gear_drain_hp > 0.0:
		receive_heal(gear_drain_hp, self)
	if gear_drain_mp > 0.0:
		if target.mp_max > 0.0:
			target.mp = maxf(0.0, target.mp - gear_drain_mp)
		receive_mp(gear_drain_mp)
	if gear_summon_attack_chance > 0.0 and gear_summon_attack_item != "" and team == Team.ALLY and not is_summon and not is_dead:
		if randf() < gear_summon_attack_chance and _manager != null and _manager.has_method("proc_gear_summon"):
			_manager.proc_gear_summon(self, gear_summon_attack_item, gear_summon_attack_sec)


func _on_gear_struck(attacker: CombatCharacter) -> void:
	if team != Team.ALLY or attacker == null or not is_instance_valid(attacker):
		return
	if gear_summon_on_hit and _manager != null and _manager.has_method("spawn_shield_goblin"):
		_manager.spawn_shield_goblin(self)
	if gear_charm_chance > 0.0 and gear_charm_sec > 0.0 and randf() < gear_charm_chance:
		if attacker.has_method("apply_stun"):
			attacker.apply_stun(gear_charm_sec)


func commit_base_stats() -> void:
	_base_atk = atk
	_base_matk = matk
	_base_def = defense
	_base_mdef = mdef
	_base_attack_interval = attack_interval
	_buffs.clear()
	_recompute_buffs()


func apply_saved_mp(member: Dictionary) -> void:
	if member.has("mp"):
		mp = clampf(float(member.get("mp", mp_max)), 0.0, mp_max)
	else:
		mp = mp_max


func clear_skill_cooldowns() -> void:
	for sid in _core_cds.keys():
		_core_cds[sid] = 0.0


func start_bomb_flicker(sec: float = 0.95) -> void:
	## Bomb hit feedback: the body blinks until the bursts finish.
	if is_dead:
		return
	_bomb_flicker_t = maxf(_bomb_flicker_t, sec)
	_bomb_flicker_phase = 0.0
	if _sprite:
		_sprite.visible = false


func bomb_flicker_active() -> bool:
	return _bomb_flicker_t > 0.0


func _tick_bomb_flicker(delta: float) -> void:
	if _bomb_flicker_t <= 0.0 or _sprite == null:
		return
	_bomb_flicker_t -= delta
	_bomb_flicker_phase += delta
	if _bomb_flicker_t <= 0.0:
		_bomb_flicker_t = 0.0
		_sprite.visible = true
		_restore_sprite_tint()
		return
	_sprite.visible = int(_bomb_flicker_phase / 0.07) % 2 == 0


func apply_item_buff(buff_id: String, duration: float, spec: Dictionary) -> void:
	## Party combat items. atk_bonus/def_bonus are fractions: 1.0 doubles the stat.
	if is_dead:
		return
	var kept: Array = []
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY or str(b.get("id", "")) != buff_id:
			kept.append(b)
	kept.append({
		"id": buff_id,
		"t": duration,
		"atk_bonus": float(spec.get("atk_bonus", 0.0)),
		"matk_bonus": float(spec.get("matk_bonus", 0.0)),
		"def_bonus": float(spec.get("def_bonus", 0.0)),
		"mdef_bonus": float(spec.get("mdef_bonus", 0.0)),
		"dr": float(spec.get("dr", 0.0)),
		"invuln": bool(spec.get("invuln", false)),
	})
	_buffs = kept
	_recompute_buffs()
	_note_buff(spec, duration)
	_sync_party_buff_fx()


func apply_taunt(source: CombatCharacter, duration: float) -> void:
	if source == null or not is_instance_valid(source):
		return
	_taunt_target = source
	_taunt_t = maxf(_taunt_t, duration * cc_duration_mult)
	note_effect("taunt", 0, _taunt_t)


func cast_skill_now(skill_id: String, target: CombatCharacter = null) -> bool:
	var skill := SkillCatalog.get_skill(skill_id)
	if skill.is_empty():
		return false
	if not _skill_can_payoff(skill, target):
		return false
	return _resolve_core_skill(str(skill.get("id", skill_id)), skill, target)


func _basic_is_magic() -> bool:
	return team == Team.ALLY and job in ["mage", "healer"]


func _attack_or_skill(target: CombatCharacter) -> void:
	if not _can_start_attack():
		return
	if _try_cast_ready_skill(target):
		return
	_perform_attack(target)


func _load_skill_kit(member: Dictionary) -> void:
	_skill_ids.clear()
	_core_cds.clear()
	var raw: Array = member.get("skills", [])
	for entry in raw:
		var skill := SkillCatalog.get_skill(str(entry))
		if skill.is_empty():
			continue
		var sid := str(skill.get("id", ""))
		_skill_ids.append(sid)
		_core_cds[sid] = 0.0


func _tick_skill_state(delta: float) -> void:
	for sid in _core_cds:
		_core_cds[sid] = maxf(0.0, float(_core_cds[sid]) - delta)
	var changed := false
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY:
			changed = true
			continue
		b["t"] = float(b.get("t", 0.0)) - delta
		if float(b["t"]) <= 0.0:
			changed = true
	if changed:
		var kept: Array = []
		for b in _buffs:
			if typeof(b) == TYPE_DICTIONARY and float(b["t"]) > 0.0:
				kept.append(b)
		_buffs = kept
		_recompute_buffs()
	if _barrier_t > 0.0:
		_barrier_t -= delta
		if _barrier_t <= 0.0:
			_barrier = 0.0
			_barrier_t = 0.0
	if _taunt_t > 0.0:
		_taunt_t -= delta
		if _taunt_t <= 0.0:
			_taunt_target = null
			_taunt_t = 0.0


const LORD_COMMANDS := ["SK_LRD_001", "SK_LRD_002"]


## All bonuses in use. A lord command and the lord aura never add up: the higher one counts.
func _buff_sums() -> Dictionary:
	var out := {"atk": 0.0, "matk": 0.0, "def": 0.0, "mdef": 0.0, "dr": 0.0, "move": 0.0, "aspd": 0.0, "invuln": false}
	var order := {"atk": 0.0, "def": 0.0, "dr": 0.0}
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		if LORD_COMMANDS.has(str(b.get("id", ""))):
			order.atk = maxf(order.atk, float(b.get("atk_bonus", 0.0)))
			order.def = maxf(order.def, float(b.get("def_bonus", 0.0)))
			order.dr = maxf(order.dr, float(b.get("dr", 0.0)))
		else:
			out.atk += float(b.get("atk_bonus", 0.0))
			out.matk += float(b.get("matk_bonus", 0.0))
			out.def += float(b.get("def_bonus", 0.0))
			out.mdef += float(b.get("mdef_bonus", 0.0))
			out.dr = maxf(out.dr, float(b.get("dr", 0.0)))
		out.move += float(b.get("move_bonus", 0.0))
		out.aspd += float(b.get("aspd_bonus", 0.0))
		out.invuln = out.invuln or bool(b.get("invuln", false))
	var lord_atk := maxf(order.atk, float(lord_aura.get("atk", 0.0)))
	var lord_def := maxf(order.def, float(lord_aura.get("def", 0.0)))
	out.atk += lord_atk
	out.matk += lord_atk
	out.def += lord_def
	out.mdef += lord_def
	out["lord_dr"] = maxf(order.dr, float(lord_aura.get("guard", 0.0)))
	out["weak"] = 1.0 - float(lord_aura.get("weaken", 0.0))
	return out


func _recompute_buffs() -> void:
	var sums := _buff_sums()
	_item_invulnerable = bool(sums.invuln)
	atk = maxf(1.0, _base_atk * (1.0 + sums.atk) * sums.weak * (1.0 - _atk_debuff_frac))
	matk = _base_matk * (1.0 + sums.matk) * sums.weak
	defense = _base_def * (1.0 + sums.def)
	mdef = _base_mdef * (1.0 + sums.mdef)
	_damage_taken_mult = maxf(0.05, (1.0 - sums.dr) * (1.0 - sums.lord_dr))
	var speeds := Vector2(sums.move, sums.aspd)
	if speeds != _speed_sums:
		_speed_sums = speeds
		_refresh_move_speed()
		_refresh_aspd_from_slow()
	if job == "healer":
		var mult := 1.35
		if not _balance.is_empty():
			mult = float(_balance.get("heal_atk_mult", 1.35))
		heal_power = matk * mult
	_sync_party_buff_fx()


func party_item_buff_sparkle_active() -> bool:
	return _sprite != null and _party_buff_mat != null and _sprite.material == _party_buff_mat


func _has_party_item_buff() -> bool:
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var bid := str(b.get("id", ""))
		if bid == "item_invuln" or bid == "item_atk_x2" or bid == "item_def_x2" or bid == "lord_invuln":
			if float(b.get("t", 0.0)) > 0.0:
				return true
	return false


func _sync_party_buff_fx() -> void:
	if _sprite == null:
		return
	var want := (not is_dead) and _has_party_item_buff()
	if want:
		if _party_buff_mat == null:
			_party_buff_mat = ShaderMaterial.new()
			_party_buff_mat.shader = PARTY_BUFF_SHADER
		_sprite.material = _party_buff_mat
		_ensure_party_sparkles()
		if _party_sparkles:
			_party_sparkles.visible = true
	else:
		if _sprite.material == _party_buff_mat:
			_sprite.material = _smooth_material()
			_apply_grade_material()
		if _party_sparkles:
			_party_sparkles.visible = false


func _tick_party_buff_fx(delta: float) -> void:
	if _party_buff_mat == null or _sprite == null or _sprite.material != _party_buff_mat:
		return
	_party_buff_fx_t += delta
	_party_buff_mat.set_shader_parameter("sparkle_time", _party_buff_fx_t)
	if _party_sparkles == null:
		return
	var i := 0
	for child in _party_sparkles.get_children():
		var mote := child as Sprite2D
		if mote == null:
			continue
		var ang := _party_buff_fx_t * 2.4 + float(i) * 1.15
		var radius := 18.0 + float(i % 3) * 7.0
		mote.position = Vector2(cos(ang) * radius, -28.0 + sin(ang * 1.3) * 16.0)
		var hue := fmod(_party_buff_fx_t * 0.35 + float(i) * 0.16, 1.0)
		mote.modulate = Color.from_hsv(hue, 0.85, 1.0, 0.55 + 0.45 * absf(sin(_party_buff_fx_t * 8.0 + float(i))))
		i += 1


func _ensure_party_sparkles() -> void:
	if _party_sparkles != null and is_instance_valid(_party_sparkles):
		return
	_party_sparkles = Node2D.new()
	_party_sparkles.name = "PartyBuffSparkles"
	_party_sparkles.z_index = 6
	add_child(_party_sparkles)
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(7):
		for x in range(7):
			var dx := absi(x - 3)
			var dy := absi(y - 3)
			if dx + dy <= 3:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	var tex := ImageTexture.create_from_image(img)
	for _i in 6:
		var mote := Sprite2D.new()
		mote.texture = tex
		mote.centered = true
		mote.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_party_sparkles.add_child(mote)


func _upsert_buff(skill_id: String, skill: Dictionary) -> void:
	var kept: Array = []
	for b in _buffs:
		if typeof(b) != TYPE_DICTIONARY or str(b.get("id", "")) != skill_id:
			kept.append(b)
	kept.append({
		"id": skill_id,
		"t": float(skill.get("duration", 4.0)),
		"atk_bonus": float(skill.get("atk_bonus", 0.0)),
		"matk_bonus": float(skill.get("matk_bonus", 0.0)),
		"def_bonus": float(skill.get("def_bonus", 0.0)),
		"mdef_bonus": float(skill.get("mdef_bonus", 0.0)),
		"dr": float(skill.get("dr", 0.0)),
		"invuln": bool(skill.get("invuln", false)),
		"move_bonus": float(skill.get("move_bonus", 0.0)),
		"aspd_bonus": float(skill.get("aspd_bonus", 0.0)),
		"slow_immune": bool(skill.get("slow_immune", false)),
	})
	_buffs = kept
	_recompute_buffs()
	_note_buff(skill, float(skill.get("duration", 4.0)))


func _try_cast_ready_skill(target: CombatCharacter) -> bool:
	## The player (or the opponent lord's command) fires every lord skill. See lord_command.gd.
	if team != Team.ALLY or _skill_ids.is_empty() or job == "lord":
		return false
	if not _can_start_attack():
		return false
	if _party_stance() == "retreat":
		return false
	var ordered: Array = _skill_ids_for_stance()
	for raw in ordered:
		var sid := str(raw)
		if float(_core_cds.get(sid, 0.0)) > 0.0:
			continue
		var skill := SkillCatalog.get_skill(sid)
		if skill.is_empty():
			continue
		if not _skill_allowed_for_stance(skill):
			continue
		if mp + 0.001 < _gear_mp_cost(float(skill.get("mp", 0.0))):
			continue
		if not _skill_can_payoff(skill, target):
			continue
		return _resolve_core_skill(sid, skill, target)
	return false


func _skill_ids_for_stance() -> Array:
	## Reorder kit by stance — defensive tanks lead with taunt/guard; aggressive prefers damage.
	var out: Array = _skill_ids.duplicate()
	var stance := _party_stance()
	out.sort_custom(func(a, b) -> bool:
		return _skill_stance_score(str(a), stance) > _skill_stance_score(str(b), stance)
	)
	return out


func _skill_stance_score(skill_id: String, stance: String) -> int:
	var skill := SkillCatalog.get_skill(skill_id)
	var kind := str(skill.get("kind", ""))
	match _tactic():
		PartyTactics.TANK_PUSH:
			if job == "tank" and kind == "taunt":
				return 100
		PartyTactics.FIRE_RUN:
			## Slow the one who gives chase.
			if skill.has("slow_mult") and job == "mage" and _is_chased():
				return 100
	match stance:
		"defensive":
			if kind in ["taunt", "guard", "shield", "buff_party"]:
				return 30
			if kind == "heal":
				return 20
			return 5
		"heal_focus":
			if kind in ["heal", "shield"]:
				return 40
			if kind in ["buff_party", "guard"]:
				return 15
			return 0
		"aggressive":
			if kind in ["heal", "shield", "buff_party", "guard", "taunt"]:
				return 5
			# Damage / unknown strike kinds prefer to fire first.
			return 25
		_:
			return 10


func _skill_allowed_for_stance(skill: Dictionary) -> bool:
	var kind := str(skill.get("kind", ""))
	match _party_stance():
		"heal_focus":
			# Healers stay on recovery; others may still use utility, not big damage openers.
			if job == "healer":
				return kind in ["heal", "shield", "buff_party", "guard"]
			return true
		"defensive":
			return true
		_:
			return true


func _skill_can_payoff(skill: Dictionary, target: CombatCharacter) -> bool:
	var kind := str(skill.get("kind", ""))
	match kind:
		"buff_party", "guard":
			return true
		"heal":
			if bool(skill.get("party", false)):
				return _any_hurt_ally()
			return _skill_heal_target(skill) != null
		"shield":
			var ally := _lowest_living_ally()
			if ally == null:
				return false
			var amount := matk * float(skill.get("coeff", 0.0))
			return ally._barrier + 0.5 < amount
		"taunt":
			return not _enemies_in_radius(global_position, float(skill.get("radius", 160.0))).is_empty()
		_:
			if target == null or not is_instance_valid(target) or target.is_dead:
				return false
			return global_position.distance_to(target.global_position) <= attack_range + 8.0


func _resolve_core_skill(skill_id: String, skill: Dictionary, target: CombatCharacter) -> bool:
	var cost := _gear_mp_cost(float(skill.get("mp", 0.0)))
	if mp + 0.001 < cost:
		return false
	mp = maxf(0.0, mp - cost)
	_after_magic_cast()
	_core_cds[skill_id] = float(skill.get("cooldown", 5.0))
	## Cast frames already draw the effect — skip the shared slash/hit/heal spark.
	_skill_cast_skip_fx = not SkillCatalog.cast_meta(skill_id, sprite_dir).is_empty()
	var kind := str(skill.get("kind", ""))
	match kind:
		"buff_party":
			for ally in _living_allies():
				ally._upsert_buff(skill_id, skill)
				ally.show_skill_target(str(skill.get("target_fx", "")))
		"guard":
			_upsert_buff(skill_id, skill)
			var frac := float(skill.get("shield_frac", 0.0))
			if frac > 0.0:
				_barrier = maxf(_barrier, hp_max * frac)
				_barrier_t = maxf(_barrier_t, float(skill.get("duration", 4.0)))
				note_effect("shield", int(round(_barrier)), _barrier_t)
		"heal":
			_cast_heal(skill)
		"shield":
			var ally := _lowest_living_ally()
			if ally != null:
				var amount := matk * float(skill.get("coeff", 0.0))
				if ally._barrier < amount:
					ally._barrier = amount
					ally._barrier_t = float(skill.get("duration", 6.0))
					ally.note_effect("shield", int(round(amount)), ally._barrier_t)
				_spawn_skill_fx(ally, str(skill.get("fx", "heal")))
				ally.show_skill_target(str(skill.get("target_fx", "")))
		_ when _uses_hunt_feel():
			_queue_skill_hits(skill, kind, target)
		"taunt":
			_cast_taunt(skill)
		"aoe":
			_cast_aoe(skill, target)
		_:
			_cast_strike(skill, target)
	if _manager != null and _manager.has_method("log_combat"):
		_manager.log_combat(tr("COMMON_USES") % I18n.a([display_name, str(skill.get("name", skill_id))]))
	if team == Team.ALLY and _manager != null and _manager.has_method("get_bark_director"):
		var director: Node = _manager.get_bark_director()
		if director != null and director.has_method("notify_skill_used"):
			director.notify_skill_used(self, skill_id)
	if team == Team.ALLY:
		var skill_audio := get_node_or_null("/root/AudioManager")
		if skill_audio != null and skill_audio.has_method("play_skill_cast"):
			skill_audio.play_skill_cast(member_id, job, skill_id)
	if not _begin_skill_cast(skill_id):
		_begin_skill_swing()
	_skill_cast_skip_fx = false
	return true


func _cast_heal(skill: Dictionary) -> void:
	var amount := maxf(1.0, matk * float(skill.get("coeff", 1.0)))
	var targets: Array = []
	if bool(skill.get("party", false)):
		for ally in _living_allies():
			if ally.hp < ally.hp_max - 0.5:
				targets.append(ally)
	else:
		var one := _skill_heal_target(skill)
		if one != null:
			targets.append(one)
	for ally in targets:
		var who := ally as CombatCharacter
		if who == null:
			continue
		var before := who.hp
		who.receive_heal(amount, self)
		who._note_hp(before)
		heals_landed += 1
		_spawn_skill_fx(who, str(skill.get("fx", "heal")))
		who.show_skill_target(str(skill.get("target_fx", "")))


func _cast_taunt(skill: Dictionary) -> void:
	var radius := float(skill.get("radius", 160.0))
	var duration := float(skill.get("duration", 5.0))
	for foe in _enemies_in_radius(global_position, radius):
		var amounts := _strike_amounts(skill, foe)
		_deal_skill_hits(foe, skill, amounts)
		foe.apply_taunt(self, duration)
		_spawn_skill_fx(foe, str(skill.get("fx", "hit")))
		foe.show_skill_target("strike" if foe.is_dead else str(skill.get("target_fx", "")))


func _cast_aoe(skill: Dictionary, target: CombatCharacter) -> void:
	if target == null or not is_instance_valid(target):
		return
	var radius := float(skill.get("radius", 120.0))
	for foe in _enemies_in_radius(target.global_position, radius):
		var amounts := _strike_amounts(skill, foe)
		var before: float = foe.hp
		var before_barrier: float = foe._barrier
		_deal_skill_hits(foe, skill, amounts)
		_spawn_skill_fx(foe, str(skill.get("fx", "magic")))
		_show_skill_hit(foe, skill, before, before_barrier)


func _cast_strike(skill: Dictionary, target: CombatCharacter) -> void:
	if target == null or not is_instance_valid(target) or target.is_dead:
		return
	if str(skill.get("kind", "")) == "dash":
		_dash_toward(target)
	var amounts := _strike_amounts(skill, target)
	var before := target.hp
	var before_barrier := target._barrier
	_deal_skill_hits(target, skill, amounts)
	_spawn_skill_fx(target, str(skill.get("fx", "slash")))
	_show_skill_hit(target, skill, before, before_barrier)


func _strike_amounts(skill: Dictionary, target: CombatCharacter) -> Array:
	var mit := 0.5
	if _manager != null and _manager.has_method("get_def_mitigation"):
		mit = float(_manager.get_def_mitigation())
	return SkillCatalog.strike_amounts(skill, atk, matk, target.defense, target.mdef, target.hp_ratio(), mit)


func _deal_skill_hits(target: CombatCharacter, skill: Dictionary, amounts: Array) -> void:
	if target == null or not is_instance_valid(target):
		return
	_apply_skill_hits(target, skill, amounts, _roll_skill_crit(skill))
	_apply_skill_slow(target, skill)


func _skill_is_magic(skill: Dictionary) -> bool:
	return str(skill.get("stat", "atk")) == "matk" and float(skill.get("atk_coeff", 0.0)) <= 0.0


func _roll_skill_crit(skill: Dictionary) -> bool:
	var bonus := float(skill.get("crit_bonus", 0.0))
	if bonus > 0.0 and randf() < clampf(crit_chance + bonus, 0.0, 0.95):
		return true
	return gear_bonus_crit > 0.0 and randf() < gear_bonus_crit


func _apply_skill_hits(target: CombatCharacter, skill: Dictionary, amounts: Array, crit: bool, look: Dictionary = {}) -> void:
	var magic := _skill_is_magic(skill)
	var mult := SkillCatalog.crit_mult() if crit else 1.0
	var before := target.hp
	for raw in amounts:
		if target.is_dead:
			break
		var dealt := float(raw) * mult
		target.take_damage(dealt, self, {"heavy": true, "magic": magic, "crit": crit}.merged(look))
		_after_gear_hit(target, dealt)
		damage_hits += 1
		attacks_landed += 1
	target._note_hp(before)


func _apply_skill_slow(target: CombatCharacter, skill: Dictionary) -> void:
	var slow := float(skill.get("slow_mult", 1.0))
	var dur := float(skill.get("duration", 0.0))
	if slow < 1.0 and dur > 0.0 and not target.is_dead:
		target.apply_move_slow(slow, dur * target.cc_duration_mult)


func _queue_skill_hits(skill: Dictionary, kind: String, target: CombatCharacter) -> void:
	## Hunt: the dash and the taunt start with the cast. Damage waits for the drawn strike.
	_land_skill_hits(ALL_SKILL_HITS)
	var foes: Array = []
	if kind == "taunt":
		foes = _enemies_in_radius(global_position, float(skill.get("radius", 160.0)))
		for foe in foes:
			foe.apply_taunt(self, float(skill.get("duration", 5.0)))
			foe.show_skill_target(str(skill.get("target_fx", "")))
	elif target == null or not is_instance_valid(target) or target.is_dead:
		return
	elif kind == "dash":
		_dash_toward(target)
	_skill_hits = {
		"skill": skill, "kind": kind, "target": target, "foes": foes,
		"point": target.global_position if target != null and is_instance_valid(target) else global_position,
		"crit": _roll_skill_crit(skill), "skip_fx": _skill_cast_skip_fx, "frames": [], "next": 0,
	}


func _dash_toward(target: CombatCharacter) -> void:
	var toward := target.global_position - global_position
	if toward.length() > attack_range * 0.45:
		var dest := global_position + toward.normalized() * minf(140.0, toward.length() * 0.65)
		var stood := global_position
		global_position = CombatFieldBounds.clamp_point(dest, self)
		if _feel != null:
			_feel.slid(global_position - stood)


func _schedule_skill_hits(drawn: Array, first: int, last: int) -> void:
	## One animation frame per hit: the drawn ones when they match, else from `first` onward.
	if _skill_hits.is_empty():
		return
	var hits := maxi(1, int(_skill_hits.skill.get("hits", 1)))
	var frames: Array = []
	for i in hits:
		frames.append(clampi(int(drawn[i]) if drawn.size() == hits else first + i, 0, last))
	_skill_hits.frames = frames


func _land_skill_hits(frame: int) -> void:
	## Lands every hit due by this frame. A reflected hit can kill the caster and empty the queue.
	while not _skill_hits.is_empty() and not is_dead:
		var frames: Array = _skill_hits.frames
		var i := int(_skill_hits.next)
		if i >= maxi(1, int(_skill_hits.skill.get("hits", 1))):
			_skill_hits = {}
			return
		if frame != ALL_SKILL_HITS and (i >= frames.size() or int(frames[i]) > frame):
			return
		_skill_hits.next = i + 1
		_land_skill_hit(_skill_hits, i)


func _land_skill_hit(queued: Dictionary, index: int) -> void:
	var skill: Dictionary = queued.skill
	var foes := _skill_hit_foes(queued)
	if foes.is_empty():
		return
	var single: bool = not (str(queued.kind) in ["aoe", "taunt"])
	var last := index == maxi(1, int(skill.get("hits", 1))) - 1
	## The combo cast already draws every cut across the foe. Any other skill shows its blow on the body.
	var combo: bool = int(skill.get("hits", 1)) > 1 and sub_job != "archer"
	## A spell mark names its element, and brings its own sound (SkillTargetFx).
	var mark := str(skill.get("target_fx", ""))
	var spell := mark in ["arcane", "fire", "ice"]
	var look := {"impact": mark if spell else "", "drawn": bool(queued.skip_fx) and combo, "voiced": spell}
	for foe in foes:
		var amounts := _strike_amounts(skill, foe)
		_apply_skill_hits(foe, skill, [amounts[index]], bool(queued.crit) if single else _roll_skill_crit(skill), look)
		if last:
			_apply_skill_slow(foe, skill)
		## The taunt already showed its stars with the cast; this is its shield slam.
		foe.show_skill_target("strike" if str(queued.kind) == "taunt" else mark)
	if _feel != null and is_instance_valid(queued.target):
		var toward: Vector2 = queued.target.global_position - global_position
		if _skill_is_magic(skill):
			_feel.recoil(toward)
		else:
			_feel.strike(toward)


func _skill_hit_foes(queued: Dictionary) -> Array:
	## Living foes this hit reaches. When the target fell first, the nearest foe in reach takes it.
	var kind := str(queued.kind)
	if kind == "taunt":
		return queued.foes.filter(func(f): return is_instance_valid(f) and not f.is_dead)
	var raw: Variant = queued.target
	var alive: bool = is_instance_valid(raw) and not raw.is_dead
	if alive:
		queued.point = raw.global_position
	var radius := float(queued.skill.get("radius", 120.0))
	if kind == "aoe":
		var caught := _enemies_in_radius(queued.point, radius)
		if not caught.is_empty():
			return caught
	elif alive:
		return [raw]
	var next: CombatCharacter = null
	for foe in _enemies_in_radius(global_position, attack_range):
		if next == null or global_position.distance_to(foe.global_position) < global_position.distance_to(next.global_position):
			next = foe
	if next == null:
		return []
	queued.target = next
	queued.point = next.global_position
	_face_toward(next)
	return _enemies_in_radius(queued.point, radius) if kind == "aoe" else [next]


func _begin_skill_swing() -> void:
	_arm_attack_cooldown()
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = true
	_attack_elapsed = 0.0
	_attack_timeout = maxf(1.2, attack_interval * 1.25)
	if _sprite != null and _sprite.sprite_frames != null:
		_schedule_skill_hits([], _attack_active_idx, _sprite.sprite_frames.get_frame_count("attack") - 1)
	_set_anim_state(AnimState.ATTACK_START)
	_play_anim("attack", true)
	_set_anim_state(AnimState.ATTACK_WINDUP)


func _begin_skill_cast(skill_id: String) -> bool:
	## Play the dedicated cast sequence in place of the generic attack anim.
	var meta := SkillCatalog.cast_meta(skill_id, sprite_dir)
	var cast := SkillCatalog.combat_cast(skill_id, sprite_dir)
	var frames: SpriteFrames = cast.get("frames")
	if frames == null or not frames.has_animation("play"):
		return false
	var count := frames.get_frame_count("play")
	if count < 2:
		return false
	_end_skill_cast()
	_arm_attack_cooldown()
	_pending_target = null
	_pending_damage = 0.0
	_pending_heal = false
	_damage_applied = true
	_attack_elapsed = 0.0
	var fps := maxf(frames.get_animation_speed("play"), 1.0)
	_attack_timeout = maxf(1.2, float(count) / fps + 0.35)
	_skill_cast_id = skill_id
	_skill_cast_active = true
	_set_anim_state(AnimState.ATTACK_START)
	## Clear any hit/heal tint so the cast body does not render washed-out.
	modulate = Color(1, 1, 1, 1)
	if _visual_root != null:
		_visual_root.modulate = Color(1, 1, 1, 1)
	if _sprite != null:
		_sprite.visible = false
		_sprite.pause()
		_sprite.modulate = Color(1, 1, 1, 1)
	_skill_cast = AnimatedSprite2D.new()
	_skill_cast.name = "SkillCast"
	_skill_cast.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var smooth := _smooth_material().duplicate() as ShaderMaterial
	smooth.set_shader_parameter("sheet_cell", cast.cell)
	smooth.set_shader_parameter("rim_alpha", 0.55) ## Sparks and slashes look dirty with the full rim.
	_skill_cast.material = smooth
	_skill_cast.sprite_frames = frames
	_skill_cast.animation = &"play"
	_skill_cast.centered = false
	_skill_cast.z_index = 2
	## Cast body must stay fully opaque — never inherit a faded modulate.
	_skill_cast.modulate = Color(1, 1, 1, 1)
	_skill_cast.self_modulate = Color(1, 1, 1, 1)
	var full: Vector2 = cast.size
	var shift: Vector2 = cast.offset
	var anchor: Variant = meta.get("anchor", [0.5, 0.95])
	var ax := 0.5
	var ay := 0.95
	if typeof(anchor) == TYPE_ARRAY and (anchor as Array).size() >= 2:
		ax = float(anchor[0])
		ay = float(anchor[1])
	var sc := float(meta.get("scale", SKILL_CAST_DEFAULT_SCALE))
	if sc <= 0.0:
		sc = SKILL_CAST_DEFAULT_SCALE
	_skill_cast.scale = Vector2(sc, sc) * float(cast.shrink)
	## Foot pixel lands on VisualPivot origin (same contract as combat sheets).
	_skill_cast.position = Vector2(shift.x - ax * full.x, shift.y - ay * full.y) * sc
	if _visual_root != null:
		_visual_root.add_child(_skill_cast)
	else:
		add_child(_skill_cast)
	_skill_cast.animation_finished.connect(_on_skill_cast_finished)
	## Frame numbers count from the full cast; the hunt may skip its intro.
	var skipped := int(meta.get("combat_from", 0))
	var drawn: Array = meta.get("hit_frames", []).map(func(f): return int(f) - skipped)
	_schedule_skill_hits(drawn, int(meta.get("impact_frame", 7)) - skipped, count - 1)
	_skill_cast.frame_changed.connect(_on_skill_cast_frame)
	_lift_cast_over_target()
	_sync_anim_speed()
	_skill_cast.play()
	_set_anim_state(AnimState.ATTACK_WINDUP)
	return true


func _on_skill_cast_frame() -> void:
	if _skill_cast_active and _skill_cast != null:
		_land_skill_hits(_skill_cast.frame)


func _on_skill_cast_finished() -> void:
	if not _skill_cast_active:
		return
	_finish_attack_cycle()


func _end_skill_cast() -> void:
	_skill_cast_active = false
	_cast_foe = null
	_skill_cast_id = ""
	if _skill_cast != null and is_instance_valid(_skill_cast):
		if _skill_cast.animation_finished.is_connected(_on_skill_cast_finished):
			_skill_cast.animation_finished.disconnect(_on_skill_cast_finished)
		_skill_cast.queue_free()
	_skill_cast = null
	if _sprite != null:
		_sprite.visible = true


func _skill_heal_target(_skill: Dictionary) -> CombatCharacter:
	return _lowest_hurt_ally()


func _any_hurt_ally() -> bool:
	for raw in _living_allies():
		var ally := raw as CombatCharacter
		if ally != null and ally.hp < ally.hp_max - 0.5:
			return true
	return false


func _lowest_hurt_ally() -> CombatCharacter:
	var best: CombatCharacter = null
	var best_r := 2.0
	for raw in _living_allies():
		var ally := raw as CombatCharacter
		if ally == null:
			continue
		var r := ally.hp_ratio()
		if r < 0.999 and r < best_r:
			best = ally
			best_r = r
	return best


func _lowest_living_ally() -> CombatCharacter:
	var best: CombatCharacter = null
	var best_r := 2.0
	for raw in _living_allies():
		var ally := raw as CombatCharacter
		if ally == null:
			continue
		var r := ally.hp_ratio()
		if r < best_r:
			best = ally
			best_r = r
	return best


func _living_allies() -> Array:
	var out: Array = []
	if _manager != null and _manager.has_method("get_allies"):
		for a in _manager.get_allies():
			var who := a as CombatCharacter
			if who != null and is_instance_valid(who) and not who.is_dead:
				out.append(who)
	if out.is_empty():
		out.append(self)
	return out


func _enemies_in_radius(origin: Vector2, radius: float) -> Array:
	var out: Array = []
	if _manager == null or not _manager.has_method("get_opponents"):
		return out
	for foe in _manager.get_opponents(team):
		var who := foe as CombatCharacter
		if who == null or not is_instance_valid(who) or who.is_dead:
			continue
		if origin.distance_to(who.global_position) <= radius:
			out.append(who)
	return out


func _spawn_skill_fx(target: CombatCharacter, kind: String) -> void:
	if _skill_cast_skip_fx:
		return
	if target == null or not is_instance_valid(target) or kind == "":
		return
	if kind == "heal":
		_spawn_heal_vfx(target)
		return
	var siege_fx = _siege_fx()
	if siege_fx != null and is_instance_valid(siege_fx):
		siege_fx.show_effect(kind, target.global_position + Vector2(0, -16), 1.0, 40, 10.0, true)
		return
	var frames := SpriteFactory.vfx_frames(kind)
	if frames == null or not frames.has_animation("play"):
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = frames
	fx.animation = &"play"
	fx.centered = true
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = _fx_z(40)
	parent_node.add_child(fx)
	fx.global_position = target.global_position + Vector2(0, -16)
	fx.play()
	fx.animation_finished.connect(fx.queue_free)
