class_name SkillTargetFx
extends Node2D

## Shows on a fighter that a skill reached it: a healed ally glows blue, a taunted foe sees stars.
## Battles whose manager has skill_target_rules(). CombatCharacter.show_skill_target() is the way in.
## Pictures come from tools/build_skill_target_fx.py.
##
## A burst plays once. A state mark stays for as long as the fighter really is in that state,
## so the stars leave when the taunt ends and the bubble when the shield breaks.

const ART := "res://assets/sprites/vfx/skill_target/%s.png"
const SILHOUETTE := preload("res://shaders/flat_silhouette.gdshader")
const NODE_NAME := "SkillTargetFx"
const BURST_SEC := {
	"heal": 1.15, "shield": 0.4, "attack_up": 1.1, "defense_up": 1.1, "taunt": 0.4,
	"strike": 0.34, "arcane": 0.5, "fire": 0.65, "ice": 0.5, "curse": 0.6,
}
const AURA := {
	"heal": Color(0.25, 0.62, 1.0), "attack_up": Color(1.0, 0.42, 0.16), "defense_up": Color(1.0, 0.78, 0.25),
	"ice": Color(0.55, 0.86, 1.0), "curse": Color(0.62, 0.3, 0.95),
}
const SHIELD_COLOR := Color(0.55, 0.88, 1.0)
const STATE_FADE_SEC := 0.5
const AURA_STEPS := 10
const HELP := ["heal", "shield", "attack_up", "defense_up"]
const MAX_BURSTS := 6
## With more marked fighters than this, auras turn into a plain glow.
const CROWD := 12

static var _art_cache: Dictionary = {}
static var _body_cache: Dictionary = {}

static var _shown := 0

var _who: CombatCharacter
var _light := false
## [{kind, t}]
var _bursts: Array = []
var _clock: float = 0.0
## Set when a skill starts the state; the state itself lives on the fighter.
var _bubble: bool = false
var _slow_kind: String = ""
var _behind: Node2D
var _tint: Node2D
var _front: Node2D


static func show_on(who: CombatCharacter, kind: String) -> void:
	if not BURST_SEC.has(kind):
		return
	var fx := who.get_node_or_null(NODE_NAME) as SkillTargetFx
	if fx == null or fx.is_queued_for_deletion():
		if fx != null:
			fx.name = "SkillTargetFxOld"
		fx = SkillTargetFx.new()
		fx.name = NODE_NAME
		fx._who = who
		who.add_child(fx)
	fx._start(kind)


func _ready() -> void:
	process_priority = 1 ## After HitFeel has moved the body.
	_behind = _layer(-1, true, true)
	_tint = _layer(4, true, true)
	_front = _layer(int(_who._skill_target_rules().get("z", CombatFx.HUNT_FX_Z + 30)), false, false)
	_behind.draw.connect(_draw_behind)
	_tint.draw.connect(_draw_tint)
	_front.draw.connect(_draw_front)


func _enter_tree() -> void:
	_shown += 1


func _exit_tree() -> void:
	_shown -= 1


func _layer(z: int, relative: bool, flat: bool) -> Node2D:
	var layer := Node2D.new()
	layer.z_as_relative = relative
	layer.z_index = z
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if flat:
		var mat := ShaderMaterial.new()
		mat.shader = SILHOUETTE
		layer.material = mat
	add_child(layer)
	return layer


func _start(kind: String) -> void:
	match kind:
		"shield":
			_bubble = true
		"ice", "curse":
			_slow_kind = kind
	## A repeated hit restarts its own burst instead of piling up.
	_bursts = _bursts.filter(func(b): return b.kind != kind)
	_bursts.append({"kind": kind, "t": 0.0})
	if _bursts.size() > MAX_BURSTS:
		_bursts.pop_front()
	_redraw()


func has_mark(kind: String) -> bool:
	## "taunt", "shield" and "slow" are the lasting marks; anything else is a running burst.
	match kind:
		"taunt":
			return _taunt_left() > 0.0
		"shield":
			return _shield_left() > 0.0
		"slow":
			return _slow_left() > 0.0
	return has_burst(kind)


func has_burst(kind: String) -> bool:
	return _bursts.any(func(b): return b.kind == kind)


func _taunt_left() -> float:
	return 0.0 if _who.is_dead or _who._taunt_target == null else _who._taunt_t


func _shield_left() -> float:
	return 0.0 if _who.is_dead or not _bubble or _who._barrier <= 0.0 else _who._barrier_t


func _slow_left() -> float:
	return 0.0 if _who.is_dead or _slow_kind == "" else _who._move_slow_t


func _process(delta: float) -> void:
	## Same clock as the fight: stops in a pause, runs faster at 2x and 4x.
	if _who._manager != null and is_instance_valid(_who._manager):
		if _who._manager.has_method("get_phase_name") and _who._manager.get_phase_name() == "paused":
			return
		delta = _who._combat_delta(delta)
	_clock += delta
	for b in _bursts:
		b.t += delta
	## A fallen fighter keeps only the hit that felled it.
	_bursts = _bursts.filter(func(b): return b.t < BURST_SEC[b.kind] and not (_who.is_dead and b.kind in HELP))
	if _shield_left() <= 0.0:
		_bubble = false
	if _slow_left() <= 0.0:
		_slow_kind = ""
	if _bursts.is_empty() and not _bubble and _slow_kind == "" and _taunt_left() <= 0.0:
		queue_free()
		return
	var field = _who._manager
	visible = field == null or not is_instance_valid(field) or not field.has_method("sees_fighter") or field.sees_fighter(_who)
	if visible:
		_redraw()


func _redraw() -> void:
	_light = _shown > CROWD or bool(_who._skill_target_rules().get("light", false))
	if _who._feel != null:
		position = _who._feel.carried()
	for layer in [_behind, _tint, _front]:
		if layer != null:
			layer.queue_redraw()


# --- Where the body is --------------------------------------------------------

func _body() -> Rect2:
	## The standing body in the fighter's own space, feet near zero.
	var sprite := _who._sprite
	var frames := sprite.sprite_frames
	var anim := &"idle" if frames != null and frames.has_animation("idle") else sprite.animation
	var tex: Texture2D = frames.get_frame_texture(anim, 0) if frames != null and frames.has_animation(anim) else null
	if tex == null:
		return Rect2(-18, -46, 36, 48)
	var used := _used(tex)
	var at := _who._shake_base
	if sprite.centered:
		at -= tex.get_size() * 0.5
	var k := _who._visual_root.scale.abs()
	return Rect2(_who._visual_root.position + (at + used.position) * k, used.size * k)


static func _used(tex: Texture2D) -> Rect2:
	if not _body_cache.has(tex):
		_body_cache[tex] = Rect2(tex.get_image().get_used_rect())
	return _body_cache[tex]


static func warm(frames: SpriteFrames) -> void:
	## Reading a picture back takes a moment; the guild war does it before the fight.
	if frames != null and frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
		_used(frames.get_frame_texture("idle", 0))


func _middle(body: Rect2) -> Vector2:
	return Vector2(0.0, body.get_center().y)


func _reach(body: Rect2) -> float:
	## Half the width of an effect around the body. Weapons stick out, so height counts too.
	return clampf(maxf(body.size.x * 0.42, body.size.y * 0.5), 20.0, 90.0)


func _icon_size(body: Rect2) -> float:
	return clampf(body.size.y * 0.3, 14.0, 26.0)


func _head(body: Rect2, size: float) -> Vector2:
	## Top of the head, kept under the health bar.
	var y := body.position.y + size * 0.15
	var bar := _who._hp_bar
	if bar != null and bar.visible and bar.position.y > body.position.y - 40.0 and bar.position.y < body.get_center().y:
		y = maxf(y, bar.position.y + bar.size.y + size * 0.3)
	return Vector2(0.0, y)


# --- Drawing ------------------------------------------------------------------

static func _art(id: String) -> Texture2D:
	if not _art_cache.has(id):
		_art_cache[id] = load(ART % id)
	return _art_cache[id]


static func _noise(i: int, salt: int = 0) -> float:
	return fposmod(sin(float(i * 127 + salt * 311) + 0.5) * 43758.5453, 1.0)


static func _pop(p: float, rise: float = 0.15, fall: float = 0.45) -> float:
	## 0 -> 1 quickly, hold, then back to 0.
	return minf(smoothstep(0.0, rise, p), 1.0 - smoothstep(1.0 - fall, 1.0, p))


func _stamp(layer: Node2D, id: String, at: Vector2, size: Vector2, tint: Color, turn: float = 0.0) -> void:
	layer.draw_set_transform(at, turn)
	layer.draw_texture_rect(_art(id), Rect2(-size * 0.5, size), false, tint)
	layer.draw_set_transform(Vector2.ZERO)


func _icon(id: String, at: Vector2, size: float, alpha: float = 1.0, turn: float = 0.0) -> void:
	_stamp(_front, id, at, Vector2(size, size), Color(1, 1, 1, alpha), turn)


func _silhouette(layer: Node2D, spread: float, tint: Color) -> void:
	## The picture being drawn right now: the cast picture while it plays, the sprite otherwise.
	var pic: AnimatedSprite2D = _who._skill_cast if is_instance_valid(_who._skill_cast) else _who._sprite
	if pic == null or pic.sprite_frames == null or not pic.sprite_frames.has_animation(pic.animation):
		return
	var tex := pic.sprite_frames.get_frame_texture(pic.animation, pic.frame)
	if tex == null:
		return
	var size := tex.get_size()
	var box := Rect2(-size * 0.5 if pic.centered else Vector2.ZERO, size)
	if pic.flip_h:
		box.size.x = -box.size.x
	## Includes the squash, slide and lunge of the hit feel, so the outline stays on the body.
	var place := global_transform.affine_inverse() * pic.global_transform
	if spread <= 0.0:
		layer.draw_set_transform_matrix(place)
		layer.draw_texture_rect(tex, box, false, tint)
	else:
		for i in AURA_STEPS:
			layer.draw_set_transform_matrix(Transform2D(0.0, Vector2.from_angle(TAU * i / AURA_STEPS) * spread) * place)
			layer.draw_texture_rect(tex, box, false, tint)
	layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _aura(color: Color, strength: float) -> void:
	var beat := 0.5 + 0.5 * sin(_clock * 9.0)
	if _light or is_instance_valid(_who._skill_cast):
		## Cast pictures hold sparks and cut edges, so an outline would trace those. Glow instead.
		var body := _body()
		var size := Vector2(_reach(body) * 3.4, body.size.y * 2.1) * (1.0 + 0.05 * beat)
		for i in 2:
			_stamp(_behind, "glow", _middle(body), size, Color(color.lightened(0.15), 0.9 * strength))
		return
	_silhouette(_behind, 5.0 + beat * 1.5, Color(color, 0.16 * strength))
	_silhouette(_behind, 2.6 + beat * 0.6, Color(color.lightened(0.35), 0.4 * strength))


func _foot_ring(body: Rect2, color: Color, grow: float, alpha: float) -> void:
	var w := _reach(body) * 2.1 * grow
	_stamp(_behind, "ring", Vector2(0, body.end.y - 3.0), Vector2(w, w * 0.4), Color(color.lightened(0.2), alpha))
	_stamp(_behind, "glow", Vector2(0, body.end.y - 3.0), Vector2(w, w * 0.4) * 1.1, Color(color, alpha * 0.6))


func _draw_behind() -> void:
	var body := _body()
	for b in _bursts:
		var p: float = b.t / BURST_SEC[b.kind]
		match b.kind:
			"heal", "attack_up", "defense_up":
				_foot_ring(body, AURA[b.kind], 0.6 + 0.4 * ease(p, 0.25), _pop(p))
				_aura(AURA[b.kind], _pop(p))
			"curse":
				_aura(AURA.curse, _pop(p))
	var slow := clampf(_slow_left() / STATE_FADE_SEC, 0.0, 1.0)
	if slow > 0.0:
		_aura(AURA[_slow_kind], slow * 0.7)


func _draw_tint() -> void:
	for b in _bursts:
		var p: float = b.t / BURST_SEC[b.kind]
		if b.kind == "heal":
			_silhouette(_tint, 0.0, Color(0.45, 0.78, 1.0, 0.38 * (1.0 - smoothstep(0.0, 0.7, p))))
	if _slow_kind == "ice":
		_silhouette(_tint, 0.0, Color(0.55, 0.85, 1.0, 0.42 * clampf(_slow_left() / STATE_FADE_SEC, 0.0, 1.0)))


func _draw_front() -> void:
	var body := _body()
	_draw_states(body)
	for b in _bursts:
		var p: float = b.t / BURST_SEC[b.kind]
		match b.kind:
			"heal":
				_rising("plus", body, p, 7)
			"attack_up":
				_rising("arrow_up", body, p, 6)
			"defense_up":
				_draw_guard(body, p)
			"shield":
				var w := _bubble_size(body) * (1.0 + 0.35 * ease(p, 0.3))
				_stamp(_front, "ring", _middle(body), w, Color(SHIELD_COLOR.lightened(0.3), 1.0 - p))
			"taunt":
				_draw_taunt_start(body, p)
			"strike":
				_draw_strike(body, p)
			"arcane":
				_draw_scatter(body, p, "rune", 6, Color(0.66, 0.35, 1.0))
			"ice":
				_draw_scatter(body, p, "flake", 7, Color(0.6, 0.88, 1.0))
			"fire":
				_draw_fire(body, p)
			"curse":
				_falling(body, p, 4, 1.0)


func _draw_states(body: Rect2) -> void:
	var shield := _shield_left()
	if shield > 0.0:
		var fade := clampf(shield / STATE_FADE_SEC, 0.0, 1.0)
		for b in _bursts:
			if b.kind == "shield":
				fade *= ease(b.t / BURST_SEC.shield, 0.4)
		var size := _bubble_size(body) * (1.0 + 0.02 * sin(_clock * 4.0))
		_stamp(_front, "bubble", _middle(body), size, Color(SHIELD_COLOR, 0.85 * fade))
	var slow := _slow_left()
	if slow > 0.0:
		var fade := clampf(slow / STATE_FADE_SEC, 0.0, 1.0)
		if _slow_kind == "ice":
			var s := _icon_size(body) * 0.72
			for i in 3:
				_icon("flake", Vector2((i - 1) * _reach(body) * 0.8, body.end.y - 4.0 - (i % 2) * 5.0), s, fade, _clock * 0.6 + i)
		else:
			_falling(body, fposmod(_clock / 1.1, 1.0), 2, fade)
	var taunt := _taunt_left()
	if taunt > 0.0:
		_draw_stars(body, clampf(taunt / STATE_FADE_SEC, 0.0, 1.0))


func _bubble_size(body: Rect2) -> Vector2:
	var w := maxf(body.size.y * 1.25, _reach(body) * 2.2)
	return Vector2(w, maxf(w, body.size.y * 1.3))


func _draw_stars(body: Rect2, fade: float) -> void:
	## Three stars circle the head. The far side of the circle is smaller and dimmer.
	var size := _icon_size(body)
	var head := _head(body, size)
	var wide := clampf(body.size.x * 0.3, 15.0, 48.0)
	for near in [false, true]:
		for i in 3:
			var turn := _clock * 4.2 + TAU * i / 3.0
			var depth := sin(turn)
			if (depth > 0.0) != near:
				continue
			var at := head + Vector2(cos(turn) * wide, depth * wide * 0.26)
			_icon("star", at, size * (0.92 + 0.2 * depth), fade * (0.85 + 0.15 * depth), cos(turn) * 0.35)


func _draw_taunt_start(body: Rect2, p: float) -> void:
	var head := _head(body, _icon_size(body))
	var w := _reach(body) * (0.8 + 1.8 * ease(p, 0.3))
	if _who._skill_target_rules().get("crowded", false):
		w *= 0.6
		_stamp(_front, "ring", head, Vector2(w, w), Color(1.0, 0.72, 0.2, 0.5 * (1.0 - p)))
		return
	_stamp(_front, "ring", head, Vector2(w, w), Color(1.0, 0.72, 0.2, 0.9 * (1.0 - p)))
	for i in 5:
		var away := Vector2.from_angle(-PI * (0.1 + 0.2 * i)) * w * 0.55
		_icon("star", head + away, _icon_size(body) * 0.6 * (1.0 - 0.5 * p), 1.0 - p * p, p * 3.0)


func _rising(id: String, body: Rect2, p: float, count: int) -> void:
	var size := _icon_size(body) * 0.85
	var side := _reach(body)
	for i in count:
		## Each one starts a little later than the one before.
		var q := clampf((p - 0.45 * i / count) / 0.55, 0.0, 1.0)
		if q <= 0.0 or q >= 1.0:
			continue
		var x := ((i * 3 % count) + 0.5) / count * 2.0 - 1.0
		var at := Vector2(x * side, body.end.y - 6.0 - ease(q, 0.6) * (body.size.y * 0.95))
		at.x += sin(q * 5.0 + i) * 2.0
		_icon(id, at, size * (0.75 + 0.35 * _noise(i)) * smoothstep(0.0, 0.2, q), 1.0 - smoothstep(0.6, 1.0, q))


func _falling(body: Rect2, p: float, count: int, alpha: float) -> void:
	var size := _icon_size(body) * 0.75
	for i in count:
		var q := fposmod(p + float(i) / count, 1.0)
		var x := ((i * 3 % count) + 0.5) / count * 2.0 - 1.0
		_icon("arrow_down", Vector2(x * _reach(body) * 0.9, lerpf(body.position.y + 6.0, body.end.y - 6.0, q)), size, alpha * sin(PI * q))


func _draw_guard(body: Rect2, p: float) -> void:
	## One big shield closes over the chest, small ones rise around it.
	_rising("shield", body, p, 4)
	var size := _icon_size(body) * 1.45 * lerpf(1.6, 1.0, ease(minf(p / 0.3, 1.0), 0.3))
	_icon("shield", _middle(body) + Vector2(0, body.size.y * 0.12), size, _pop(p, 0.12, 0.5) * 0.9)


func _draw_strike(body: Rect2, p: float) -> void:
	if not _who._uses_hunt_feel():
		_draw_strike_star(body, p)
		return
	## A round flash and short streaks. No star: in the hunt that shape belongs to criticals (hunt_crit).
	var at := _middle(body)
	var size := minf(_reach(body), 34.0) * 2.0
	var out := ease(p, 0.25)
	_stamp(_front, "glow", at, Vector2(size, size) * (0.9 + 0.3 * out), Color(1.0, 0.9, 0.62, 0.85 * (1.0 - p)))
	for i in 8:
		var dir := Vector2.from_angle(TAU * i / 8.0 + 0.3 + _noise(i) * 0.5)
		_front.draw_line(at + dir * size * (0.2 + 0.4 * out), at + dir * size * (0.34 + 0.42 * out), Color(1.0, 0.95, 0.78, 1.0 - p), 2.6 * (1.0 - p) + 0.4, true)


func _draw_strike_star(body: Rect2, p: float) -> void:
	## Sieges and guild wars have no critical glint to confuse this with.
	var at := _middle(body)
	var size := _reach(body) * 2.0
	var out := ease(p, 0.25)
	_stamp(_front, "glow", at, Vector2(size, size) * 1.1, Color(1.0, 0.86, 0.5, 0.7 * (1.0 - p)))
	_icon("spark", at, size * (0.5 + 0.7 * out), 1.0 - p * p, 0.4)
	for i in 6:
		var dir := Vector2.from_angle(TAU * i / 6.0 + 0.3 + _noise(i) * 0.5)
		_front.draw_line(at + dir * size * (0.18 + 0.4 * out), at + dir * size * (0.3 + 0.42 * out), Color(1.0, 0.93, 0.7, 1.0 - p), 2.2 * (1.0 - p) + 0.4, true)


func _draw_scatter(body: Rect2, p: float, id: String, count: int, color: Color) -> void:
	var at := _middle(body)
	var reach := _reach(body)
	var out := ease(p, 0.3)
	_stamp(_front, "glow", at, Vector2.ONE * reach * 2.6, Color(color.lightened(0.3), 0.85 * (1.0 - p)))
	_stamp(_front, "ring", at, Vector2.ONE * reach * (0.8 + 1.7 * out), Color(color.lightened(0.25), 1.0 - p))
	for i in count:
		var dir := Vector2.from_angle(TAU * i / count + _noise(i) * 0.6)
		_icon(id, at + dir * reach * (0.3 + 0.9 * out), _icon_size(body) * (0.7 + 0.5 * _noise(i, 1)), 1.0 - p * p, p * 2.0 + i)


func _draw_fire(body: Rect2, p: float) -> void:
	var at := _middle(body)
	var reach := _reach(body)
	_stamp(_front, "glow", at, Vector2.ONE * reach * 3.0, Color(1.0, 0.5, 0.15, 0.85 * (1.0 - p)))
	_stamp(_front, "ring", at, Vector2.ONE * reach * (0.8 + 2.0 * ease(p, 0.3)), Color(1.0, 0.66, 0.25, 0.9 * (1.0 - p)))
	for i in 8:
		var x := (i * 3 % 8 + 0.5) / 4.0 - 1.0
		var q := clampf((p - 0.3 * _noise(i)) / 0.7, 0.0, 1.0)
		var rise := ease(q, 0.5) * body.size.y * (i * 5 % 8) / 8.0 * 0.9
		var size := _icon_size(body) * (0.8 + 0.6 * _noise(i, 3)) * sin(PI * clampf(q + 0.12, 0.0, 1.0))
		_icon("flame", Vector2(x * reach * 0.95, body.end.y - 4.0 - rise), size, 1.0 - smoothstep(0.7, 1.0, q), sin(q * 9.0 + i) * 0.15)
