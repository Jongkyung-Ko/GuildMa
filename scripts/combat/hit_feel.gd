class_name HitFeel
extends Node2D

## Hunt body language: pull back and lunge, squash when hit, slide instead of jump, fall when slain,
## and a pale trail on the health bar. It only moves pictures. Positions, ranges and damage never
## read it. Tuning: data/combat/hit_feel.json.

const DOT := preload("res://assets/effects/town/soft_dot.png")
const TRAIL_COLOR := Color(1.0, 0.93, 0.72, 0.95)
const CORPSE_TINT := Color(0.55, 0.55, 0.6, 0.7)
const LYING_HALF := 24.0 ## Half a body height: it turns around its feet, so this centres it where it lands.
const LYING_LIFT := 22.0 ## About half a body width, so a laid-down picture rests on the ground line.
const LYING_DUST := Vector2(0.0, 10.0)
## How fast each motion settles, per second.
const SWING_RATE := 16.0
const SLIDE_RATE := 16.0
const SQUASH_RATE := 11.0

var actor: CombatCharacter = null
var cfg: Dictionary = {}
var _overhead: Node2D = null ## Name and health bar: they slide with the body, without squash.
var _slide := Vector2.ZERO ## Where the body still has to catch up to the actor.
var _swing := Vector2.ZERO
var _squash := 0.0
var _tilt := 0.0
var _away := Vector2.RIGHT ## Direction of the last hit taken.
var _fall_t := -1.0 ## Below zero while standing.
var _landed := false
var _trail: ColorRect = null
var _trail_ratio := 1.0
var _last_ratio := 1.0
var _hold_t := 0.0


static func attach(to: CombatCharacter, config: Dictionary) -> HitFeel:
	var feel := HitFeel.new()
	feel.name = "HitFeel"
	feel.actor = to
	feel.cfg = config
	to.add_child(feel)
	to._visual_root.reparent(feel, false)
	feel._overhead = Node2D.new()
	feel._overhead.name = "Overhead"
	to.add_child(feel._overhead)
	to._hp_bar.reparent(feel._overhead, false)
	to._name_label.reparent(feel._overhead, false)
	feel._trail = ColorRect.new()
	feel._trail.name = "HpTrail"
	feel._trail.color = TRAIL_COLOR
	feel._trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feel._trail.visible = false
	to._hp_bar.add_child(feel._trail)
	return feel


func level(key: String) -> Dictionary:
	return cfg.levels[key]


func strength() -> float:
	return float(cfg.strength)


func _body() -> float:
	## Bosses and large summons barely give way.
	var big := actor.enemy_tier.begins_with("boss") or (actor.summon_monster and actor._is_large_summon())
	return strength() * (float(cfg.boss_body) if big else 1.0)


## The actor just moved by this much at once. The body glides there instead.
func slid(step: Vector2) -> void:
	_slide -= step


func carried() -> Vector2:
	return _overhead.position


func ride(picture: Node2D, at: Vector2) -> void:
	## Carries a picture along with the body.
	_overhead.add_child(picture)
	picture.position = at - _overhead.position


func strike(toward: Vector2) -> void:
	_swing = toward.normalized() * float(cfg.attack.lunge_px) * _body()


func recoil(toward: Vector2) -> void:
	_swing = -toward.normalized() * float(cfg.attack.recoil_px) * _body()


func struck(away: Vector2, key: String) -> void:
	if away.length() > 0.1:
		_away = away.normalized()
	var row := level(key)
	_squash = maxf(_squash, float(row.squash) * _body())
	_tilt = deg_to_rad(float(row.tilt_deg)) * _body() * (1.0 if _away.x >= 0.0 else -1.0)


func _process(delta: float) -> void:
	if actor == null or actor._visual_root == null:
		return
	var dt := minf(actor._combat_delta(delta), 0.1)
	if actor.is_dead:
		_tick_fall(dt)
	else:
		if _fall_t >= 0.0:
			_stand_up()
		_tick_body(dt)
		if actor._ring_kind() != "":
			actor.queue_redraw() ## The ring turns and slides with the body.
	_tick_trail(dt)


func _tick_body(dt: float) -> void:
	var rest := Vector2.ZERO
	var target = actor._pending_target
	if actor._anim_state == CombatCharacter.AnimState.ATTACK_WINDUP and not actor._skill_cast_active \
			and not actor._pending_heal and is_instance_valid(target) and target != actor:
		rest = -actor.global_position.direction_to(target.global_position) * float(cfg.attack.pull_px) * _body()
	_swing = _swing.lerp(rest, 1.0 - exp(-SWING_RATE * dt))
	_slide = _slide.lerp(Vector2.ZERO, 1.0 - exp(-SLIDE_RATE * dt))
	var ease_back := exp(-SQUASH_RATE * dt)
	_squash *= ease_back
	_tilt *= ease_back
	position = _slide + _swing
	rotation = _tilt
	scale = Vector2(1.0 + _squash, 1.0 - _squash)
	_overhead.position = _slide


func _tick_fall(dt: float) -> void:
	if _fall_t < 0.0:
		_fall_t = 0.0
		_landed = false
		_swing = Vector2.ZERO
		_squash = 0.0
	if _landed:
		return
	var fall: Dictionary = cfg.fall
	## Painted death sequences already show the fall.
	var painted := actor._sprite.sprite_frames.get_frame_count("death") > 1
	_fall_t += dt
	var t := clampf(_fall_t / float(fall.sec), 0.0, 1.0)
	var out := 1.0 - pow(1.0 - t, 2.0)
	var power := 0.0 if painted else _body()
	_slide = _slide.lerp(Vector2.ZERO, 1.0 - exp(-SLIDE_RATE * dt))
	var ground := _away * float(fall.distance_px) * power * out
	position = _slide + ground + Vector2(0.0, -sin(t * PI) * float(fall.height_px) * power)
	_overhead.position = _slide + ground
	scale = Vector2.ONE
	var side := 1.0 if _away.x >= 0.0 else -1.0
	if painted:
		rotation = 0.0
	elif actor._uses_ally_sheet():
		## These sheets have no lying picture, so the standing one is laid down.
		rotation = deg_to_rad(float(fall.lie_deg)) * side * t * t
		position -= Vector2(LYING_HALF * side, LYING_LIFT) * t * t
	else:
		rotation = sin(t * PI) * 0.35 * side
	## A painted death ends with its own last picture, and already sits on the ground: no dust.
	if t >= 1.0 and not (painted and actor._sprite.is_playing()):
		_landed = true
		if actor._sprite != null:
			actor._sprite.modulate = CORPSE_TINT
		if not painted:
			var audio := get_node_or_null("/root/AudioManager")
			if audio != null:
				audio.play_hunt_fall()
			_puff(ground + (LYING_DUST if actor._uses_ally_sheet() else Vector2.ZERO))


func _stand_up() -> void:
	_fall_t = -1.0
	_landed = false
	_slide = Vector2.ZERO
	_swing = Vector2.ZERO
	_squash = 0.0
	_tilt = 0.0


func _puff(at: Vector2) -> void:
	var host := actor.get_parent()
	if host == null:
		return
	var dust := Dust.new()
	dust.z_index = int(actor.global_position.y) + 1
	host.add_child(dust)
	dust.global_position = actor.global_position + at


func _tick_trail(dt: float) -> void:
	var bar: ProgressBar = actor._hp_bar
	var ratio := clampf(actor.hp / maxf(actor.hp_max, 1.0), 0.0, 1.0)
	if ratio < _last_ratio - 0.0001:
		_hold_t = float(cfg.hp_trail.hold_sec)
	_last_ratio = ratio
	if ratio >= _trail_ratio:
		_trail_ratio = ratio
	elif _hold_t > 0.0:
		_hold_t -= dt
	else:
		_trail_ratio = maxf(ratio, _trail_ratio - float(cfg.hp_trail.drop_per_sec) * dt)
	_trail.visible = _trail_ratio > ratio + 0.002
	if _trail.visible:
		_trail.position = Vector2(bar.size.x * ratio, 0.0)
		_trail.size = Vector2(bar.size.x * (_trail_ratio - ratio), bar.size.y)


class Dust extends Node2D:
	const SEC := 0.45
	var _t := 0.0
	var _puffs: Array = []

	func _ready() -> void:
		for i in 7:
			var side := lerpf(-1.0, 1.0, i / 6.0)
			_puffs.append([Vector2(side * randf_range(10.0, 30.0), randf_range(-7.0, 1.0)), side * randf_range(10.0, 22.0), randf_range(24.0, 40.0)])

	func _process(delta: float) -> void:
		_t += delta
		if _t >= SEC:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_t / SEC, 0.0, 1.0)
		for p in _puffs:
			var size: float = p[2] * (0.7 + 0.7 * t)
			var at: Vector2 = p[0] + Vector2(p[1] * t, -9.0 * t)
			draw_texture_rect(DOT, Rect2(at - Vector2(size, size * 0.7) * 0.5, Vector2(size, size * 0.7)), false, Color(0.93, 0.85, 0.7, 0.9 * (1.0 - t)))
