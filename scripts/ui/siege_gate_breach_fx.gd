extends Node2D

## Soft smoke burst and a short flash when a siege gate collapses.
## mode "dust" is a smaller hit puff (no orange flash) reused on structure chips.

const LIFE_SEC := 1.7
## Soft discs baked by tools/build_soft_disc_atlas.py: cells 0-5 by opacity, cell 7 solid.
const DISCS := preload("res://assets/sprites/vfx/dust/soft_discs.png")
const DISC_CELL := 256.0
const DISC_RADIUS := 126.0
const SOFT_RINGS := 8.0
const SOLID_CELL := Rect2(DISC_CELL * 3.0, DISC_CELL, DISC_CELL, DISC_CELL)

var mode: String = "breach"
var _t := 0.0
var _life_sec := LIFE_SEC
var _puffs: Array = []
var _flecks: Array = []
var _dust_only := false
## When set, a finished puff returns to this list instead of being freed.
var pool = null


func _ready() -> void:
	z_as_relative = false
	z_index = 40
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	restart()


func restart() -> void:
	_t = 0.0
	_puffs.clear()
	_flecks.clear()
	_dust_only = mode == "dust"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if _dust_only:
		_life_sec = 0.78
		_spawn_dust(rng)
	else:
		_spawn_breach(rng)
	visible = true
	set_process(true)
	queue_redraw()


func _spawn_breach(rng: RandomNumberGenerator) -> void:
	for i in range(18):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(6.0, 78.0)
		_puffs.append({
			"pos": Vector2(cos(ang), sin(ang) * 0.72) * dist,
			"radius": rng.randf_range(70.0, 150.0),
			"delay": rng.randf_range(0.0, 0.18),
			"life": rng.randf_range(0.95, 1.5),
			"rise": rng.randf_range(36.0, 120.0),
			"drift": rng.randf_range(-52.0, 52.0),
			"shade": rng.randf_range(0.48, 0.82),
		})
	for i in range(14):
		var ang := rng.randf_range(-PI, 0.0)
		_flecks.append({
			"vel": Vector2(cos(ang), sin(ang)) * rng.randf_range(90.0, 240.0),
			"size": rng.randf_range(5.0, 12.0),
			"life": rng.randf_range(0.45, 0.9),
			"shade": rng.randf_range(0.28, 0.5),
		})


func _spawn_dust(rng: RandomNumberGenerator) -> void:
	_life_sec = 0.95
	for i in range(12):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(8.0, 46.0)
		_puffs.append({
			"pos": Vector2(cos(ang), sin(ang) * 0.62) * dist,
			"radius": rng.randf_range(36.0, 78.0),
			"delay": rng.randf_range(0.0, 0.1),
			"life": rng.randf_range(0.5, 0.88),
			"rise": rng.randf_range(28.0, 72.0),
			"drift": rng.randf_range(-28.0, 28.0),
			"shade": rng.randf_range(0.42, 0.7),
		})
	for i in range(8):
		var ang := rng.randf_range(-PI, 0.0)
		_flecks.append({
			"vel": Vector2(cos(ang), sin(ang)) * rng.randf_range(55.0, 140.0),
			"size": rng.randf_range(4.0, 9.0),
			"life": rng.randf_range(0.28, 0.52),
			"shade": rng.randf_range(0.3, 0.5),
		})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= _life_sec:
		if pool == null:
			queue_free()
			return
		visible = false
		set_process(false)
		(pool as Array).append(self)


func _draw() -> void:
	if not _dust_only and _t < 0.32:
		var flash := 1.0 - (_t / 0.32)
		_draw_soft(Vector2.ZERO, 78.0 + _t * 300.0, Color(1.0, 0.58, 0.18, 0.62 * flash))
		_draw_soft(Vector2(0, -10), 32.0 + _t * 150.0, Color(1.0, 0.95, 0.80, 0.85 * flash))
	if not _dust_only and _t < 1.05:
		var core := 1.0 - (_t / 1.05)
		_draw_soft(Vector2(0, -24.0 - _t * 40.0), 100.0 + _t * 80.0, Color(0.42, 0.40, 0.37, 0.72 * core))
	elif _dust_only and _t < 0.4:
		var puff := 1.0 - (_t / 0.4)
		_draw_soft(Vector2.ZERO, 34.0 + _t * 160.0, Color(0.42, 0.39, 0.35, 0.82 * puff))
		_draw_soft(Vector2(8, -12), 22.0 + _t * 90.0, Color(0.5, 0.47, 0.42, 0.55 * puff))
	for puff in _puffs:
		var local := _t - float(puff.delay)
		var life := float(puff.life)
		if local < 0.0 or local > life:
			continue
		var u := local / life
		var pos: Vector2 = puff.pos + Vector2(float(puff.drift) * u, -float(puff.rise) * u)
		var radius := float(puff.radius) * (0.42 + 1.05 * u)
		var fade := (1.0 - u) * (1.0 - u)
		var shade := float(puff.shade)
		_draw_soft(pos, radius, Color(shade * 0.55, shade * 0.53, shade * 0.49, 0.78 * fade))
		_draw_soft(
			pos + Vector2(-radius * 0.12, -radius * 0.16),
			radius * 0.55,
			Color(0.82, 0.80, 0.76, 0.48 * fade)
		)
	for fleck in _flecks:
		var life := float(fleck.life)
		if _t > life:
			continue
		var u := _t / life
		var vel: Vector2 = fleck.vel
		var pos := vel * _t + Vector2(0, 180.0 * _t * _t)
		var shade := float(fleck.shade)
		_draw_disc(pos, float(fleck.size) * (1.0 - u * 0.4), SOLID_CELL, Color(shade, shade * 0.85, shade * 0.7, 0.85 * (1.0 - u)))


func _draw_soft(pos: Vector2, radius: float, color: Color) -> void:
	## Same look as eight stacked discs of color.a / 8, drawn as one textured quad.
	var cell := clampi(roundi((color.a - 0.10) / 0.15), 0, 5)
	var region := Rect2(DISC_CELL * float(cell % 4), DISC_CELL * float(cell / 4), DISC_CELL, DISC_CELL)
	color.a = 1.0 - pow(1.0 - color.a / SOFT_RINGS, SOFT_RINGS)
	_draw_disc(pos, radius, region, color)


func _draw_disc(pos: Vector2, radius: float, region: Rect2, color: Color) -> void:
	var half := radius * DISC_CELL * 0.5 / DISC_RADIUS
	draw_texture_rect_region(DISCS, Rect2(pos.x - half, pos.y - half, half * 2.0, half * 2.0), region, color)
