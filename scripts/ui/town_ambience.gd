extends Control

## Small life over the village painting: fountain, birds, chimney smoke and the weather of the region.
## The trees, flags, water and lights inside the painting move in shaders/town_life.gdshaderinc.
## Everything is placed on the 1280×720 plate.

const PLATE := Vector2(1280, 720)
const ART_DIR := "res://assets/effects/town/"
const GLINT_DATA := "res://data/world/town_life.json"
const FountainShader = preload("res://shaders/town_fountain.gdshader")
const BirdTexture = preload("res://assets/effects/town/bird.png")
const DotTexture = preload("res://assets/effects/town/soft_dot.png")
const PetalTexture = preload("res://assets/effects/town/petal.png")
const GlintTexture = preload("res://assets/effects/town/glint.png")

const BIRD_FRAME := Vector2(96, 64)
const BIRD_SIZE := 40.0
## Wing beat, then a short glide with raised wings.
const BIRD_BEATS := [0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 1, 1, 1, 1]
const BIRD_FPS := 13.0
## Seconds until the next birds. Now and then, never on a beat.
const FIRST_FLOCK := Vector2(4.0, 25.0)
const FLOCK_GAP := Vector2(18.0, 75.0)
## Lone birds and pairs are common, a big flock is rare.
const FLOCK_SIZES := [1, 1, 1, 2, 2, 2, 3, 3, 4, 5, 7]

const CHIMNEYS := [Vector2(150, 150), Vector2(1218, 212)]

## Basin center on each plate. The others match Elderwood.
const POOL := {"abyssgate": Vector2(657, 471), "moonshadow": Vector2(644, 476), "stoneguard": Vector2(669, 439)}
const POOL_DEFAULT := Vector2(652, 434)

const WATER := {
	"demonfall": Color(1.0, 0.66, 0.22), "abyssgate": Color(0.62, 0.6, 1.0),
	"moonshadow": Color(0.62, 0.8, 1.0), "deadcrown": Color(0.6, 0.78, 0.9), "mistfall": Color(0.7, 0.84, 0.92),
}
## Night and southern birds are dimmed. White birds elsewhere.
const BIRD_TINT := {
	"gravehall": Color(0.3, 0.32, 0.42), "mistfall": Color(0.72, 0.76, 0.78), "deadcrown": Color(0.62, 0.54, 0.55),
	"demonfall": Color(0.8, 0.5, 0.42), "abyssgate": Color(0.42, 0.3, 0.62), "moonshadow": Color(0.55, 0.52, 0.78),
}
const GLINT_TINT := {
	"abyssgate": Color(0.93, 0.74, 1.0), "demonfall": Color(1.0, 0.74, 0.32),
	"deadcrown": Color(1.0, 0.62, 0.34), "moonshadow": Color(0.86, 0.88, 1.0),
}

var _art := ""
var _fit := {"scale": Vector2.ONE, "offset": Vector2.ZERO}
var _birds: Array[Dictionary] = []
var _next_flock := 0.0
var _bird_layer: Node2D
var _glint_layer: Node2D
var _glints: Array[Dictionary] = []
var _fog: Array[Dictionary] = []
var _time := 0.0


static func pool_center(art: String) -> Vector2:
	return POOL.get(art, POOL_DEFAULT)


func setup(art: String, fit: Dictionary) -> void:
	_art = art
	_fit = fit


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = PLATE
	clip_contents = true
	_add_fountain()
	_add_smoke()
	match _art:
		"frostheim", "stoneguard", "gravehall":
			_add_snow()
		"abyssgate":
			_add_motes(Color(0.8, 0.5, 1.0), 26)
		"demonfall":
			_add_motes(Color(1.0, 0.5, 0.15), 44)
		"deadcrown":
			_add_motes(Color(1.0, 0.45, 0.2), 24)
		"elderwood":
			_add_petals(Color.WHITE)
		"moonshadow":
			_add_petals(Color(0.8, 0.66, 0.95))
			_add_fireflies()
		"mistfall":
			_add_fog()
	_add_glints()
	_bird_layer = Node2D.new()
	_bird_layer.name = "Birds"
	_bird_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bird_layer.draw.connect(_draw_birds)
	add_child(_bird_layer)
	_next_flock = randf_range(FIRST_FLOCK.x, FIRST_FLOCK.y)


func _process(delta: float) -> void:
	_time += delta
	_step_birds(delta)
	if _glint_layer:
		_step_glints(delta)
		_glint_layer.queue_redraw()
	if not _fog.is_empty():
		queue_redraw()


func _on_plate(p: Vector2) -> Vector2:
	return p * _fit["scale"] + _fit["offset"]


func _add_fountain() -> void:
	var jets := ColorRect.new()
	jets.name = "Fountain"
	jets.size = Vector2(140, 100)
	jets.pivot_offset = Vector2(70, 62)
	jets.position = pool_center(_art) - jets.pivot_offset
	if _art == "stoneguard":
		jets.scale = Vector2(0.92, 0.92)
	jets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FountainShader
	mat.set_shader_parameter("water", WATER.get(_art, Color(0.82, 0.95, 1.0)))
	jets.material = mat
	add_child(jets)


# --- Birds ---

func launch_flock() -> void:
	var to_right := randf() < 0.5
	var from := Vector2(-40.0, randf_range(70.0, 330.0))
	var to := Vector2(PLATE.x + 40.0, randf_range(70.0, 300.0))
	match randi() % 4:
		0: # Climbs away over the walls.
			to = Vector2(randf_range(700.0, 1250.0), -40.0)
		1: # Comes down from the sky and passes on.
			from = Vector2(randf_range(30.0, 560.0), -40.0)
	if not to_right:
		from.x = PLATE.x - from.x
		to.x = PLATE.x - to.x
	var heading := (to - from).normalized()
	var across := heading.orthogonal()
	var speed := randf_range(75.0, 140.0)
	var in_line := randf() < 0.3
	for i in int(FLOCK_SIZES.pick_random()):
		# A loose V behind the leader, or a straggling line.
		var row := i if in_line else (i + 1) / 2
		var side := 0.0 if in_line else (1.0 if i % 2 == 0 else -1.0)
		var place := from - heading * row * randf_range(34.0, 54.0)
		place += across * (side * row * randf_range(15.0, 27.0) + randf_range(-6.0, 6.0))
		_birds.append({
			"pos": place, "velocity": heading * speed,
			"beat": randf() * BIRD_BEATS.size(), "rate": BIRD_FPS * randf_range(0.85, 1.15),
			"scale": randf_range(0.82, 1.1), "phase": randf() * TAU,
			"left": (from.distance_to(to) + from.distance_to(place) + 60.0) / speed,
		})


func _step_birds(delta: float) -> void:
	_next_flock -= delta
	if _next_flock <= 0.0:
		launch_flock()
		_next_flock = randf_range(FLOCK_GAP.x, FLOCK_GAP.y)
	if _birds.is_empty():
		return
	for b in _birds:
		b["pos"] += (b["velocity"] + Vector2(0, sin(_time * 1.3 + b["phase"]) * 5.0)) * delta
		b["beat"] += b["rate"] * delta
		b["left"] -= delta
	_birds = _birds.filter(func(b: Dictionary) -> bool: return b["left"] > 0.0)
	_bird_layer.queue_redraw()


func _draw_birds() -> void:
	var tint: Color = BIRD_TINT.get(_art, Color.WHITE)
	for b in _birds:
		var frame: int = BIRD_BEATS[int(b["beat"]) % BIRD_BEATS.size()]
		var s: float = BIRD_SIZE * b["scale"] / BIRD_FRAME.x
		var velocity: Vector2 = b["velocity"]
		var facing := signf(velocity.x)
		# The body leans into a climb or a descent, but never stands on its tail.
		var lean := clampf(atan2(velocity.y, absf(velocity.x)), -0.6, 0.6) * facing
		_bird_layer.draw_set_transform(b["pos"], lean, Vector2(s * facing, s))
		_bird_layer.draw_texture_rect_region(BirdTexture, Rect2(-BIRD_FRAME * 0.5, BIRD_FRAME),
			Rect2(Vector2(frame * BIRD_FRAME.x, 0), BIRD_FRAME), tint)


# --- Ore, lava and stars that glint now and then ---

func _add_glints() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(GLINT_DATA))
	var points: Array = data["glints"].get(_art, []) if data is Dictionary else []
	if points.is_empty():
		return
	for p in points:
		_glints.append({"pos": Vector2(p[0], p[1]), "wait": randf_range(0.0, 3.5), "age": -1.0, "life": 1.0, "size": 1.0})
	_glint_layer = Node2D.new()
	_glint_layer.name = "Glints"
	_glint_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glint_layer.material = _additive()
	_glint_layer.draw.connect(_draw_glints)
	add_child(_glint_layer)


func _step_glints(delta: float) -> void:
	for g in _glints:
		if g["age"] < 0.0:
			g["wait"] -= delta
			if g["wait"] <= 0.0:
				g["age"] = 0.0
				g["life"] = randf_range(0.8, 1.6)
				g["size"] = randf_range(16.0, 36.0) * (0.5 if _art == "moonshadow" else 1.0)
		else:
			g["age"] += delta
			if g["age"] > g["life"]:
				g["age"] = -1.0
				g["wait"] = randf_range(0.6, 3.8)


func _draw_glints() -> void:
	var tint: Color = GLINT_TINT.get(_art, Color.WHITE)
	for g in _glints:
		if g["age"] < 0.0:
			continue
		var k: float = sin(PI * g["age"] / g["life"])
		var half: float = g["size"] * (0.4 + 0.6 * k)
		_glint_layer.draw_set_transform(g["pos"], g["age"] * 0.5)
		_glint_layer.draw_texture_rect(GlintTexture, Rect2(-half, -half, half * 2.0, half * 2.0), false, Color(tint, k))


# --- Particles ---

func _add_snow() -> void:
	# Far, middle and near flakes. The near ones are few, large and quick.
	_add_snow_layer(150, 0.20, 20.0, 0.85)
	_add_snow_layer(90, 0.30, 30.0, 0.95)
	_add_snow_layer(26, 0.52, 44.0, 0.9)


func _add_snow_layer(count: int, flake: float, fall: float, alpha: float) -> void:
	var p := _particles("Snow", count, DotTexture, (PLATE.y + 40.0) / fall)
	p.position = Vector2(PLATE.x * 0.5 - 60.0, -15.0)
	p.emission_rect_extents = Vector2(PLATE.x * 0.5 + 130.0, 4.0)
	p.direction = Vector2(0.18, 1.0)
	p.spread = 9.0
	p.initial_velocity_min = fall * 0.95
	p.initial_velocity_max = fall * 1.3
	p.scale_amount_min = flake * 0.7
	p.scale_amount_max = flake * 1.3
	p.color = Color(1, 1, 1, alpha)


func _add_motes(tint: Color, count: int) -> void:
	var p := _particles("Motes", count, DotTexture, 9.0)
	p.position = Vector2(PLATE.x * 0.5, PLATE.y * 0.62)
	p.emission_rect_extents = Vector2(PLATE.x * 0.5, PLATE.y * 0.4)
	p.direction = Vector2(0.25, -1.0)
	p.spread = 35.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = 0.14
	p.scale_amount_max = 0.32
	p.color_ramp = _fade(tint, 0.95)
	p.material = _additive()


func _add_fireflies() -> void:
	var p := _particles("Fireflies", 30, DotTexture, 6.0)
	p.position = Vector2(PLATE.x * 0.5, PLATE.y * 0.6)
	p.emission_rect_extents = Vector2(PLATE.x * 0.48, PLATE.y * 0.3)
	p.spread = 180.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 13.0
	p.tangential_accel_min = -5.0
	p.tangential_accel_max = 5.0
	p.scale_amount_min = 0.16
	p.scale_amount_max = 0.3
	var blink := Gradient.new()
	var glow := Color(0.86, 1.0, 0.45)
	blink.offsets = PackedFloat32Array([0.0, 0.18, 0.36, 0.5, 0.7, 1.0])
	blink.colors = PackedColorArray([Color(glow, 0), Color(glow, 1), Color(glow, 0.15), Color(glow, 0.95), Color(glow, 0.5), Color(glow, 0)])
	p.color_ramp = blink
	p.material = _additive()


func _add_petals(tint: Color) -> void:
	# From the cherry tree behind the smithy, carried across the square.
	var p := _particles("Petals", 30, PetalTexture, 13.0)
	p.position = _on_plate(Vector2(262, 165))
	p.emission_rect_extents = Vector2(72, 42)
	p.direction = Vector2(1.0, 0.55)
	p.spread = 16.0
	p.initial_velocity_min = 22.0
	p.initial_velocity_max = 48.0
	p.angular_velocity_min = -70.0
	p.angular_velocity_max = 70.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.52
	p.color_ramp = _fade(tint, 1.0)


func _add_smoke() -> void:
	var tone := Color(0.84, 0.86, 0.9)
	if _art in ["abyssgate", "moonshadow", "deadcrown", "demonfall"]:
		tone = Color(0.55, 0.5, 0.6)
	for spot: Vector2 in CHIMNEYS:
		if _art == "abyssgate" and spot == CHIMNEYS[1]:
			spot.x += 19.0 ## This house is painted a little further right.
		var p := _particles("Smoke", 12, DotTexture, 6.0)
		p.position = _on_plate(spot)
		p.emission_rect_extents = Vector2(2, 1)
		p.direction = Vector2(0.3, -1.0)
		p.spread = 10.0
		p.initial_velocity_min = 9.0
		p.initial_velocity_max = 15.0
		p.gravity = Vector2(1.6, 0)
		p.scale_amount_min = 0.9
		p.scale_amount_max = 1.5
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1))
		p.scale_amount_curve = grow
		p.color_ramp = _fade(tone, 0.6)
		p.color_ramp.set_offset(1, 0.04)


func _particles(node_name: String, count: int, tex: Texture2D, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = node_name
	p.texture = tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.amount = count
	p.lifetime = lifetime
	p.preprocess = lifetime ## The town opens with the air already filled.
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.gravity = Vector2.ZERO
	add_child(p, true)
	return p


func _fade(tint: Color, alpha: float) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(tint, 0), Color(tint, alpha), Color(tint, alpha * 0.8), Color(tint, 0)])
	return ramp


func _additive() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


# --- Drifting fog (Mistfall) ---

func _add_fog() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in 7:
		_fog.append({"x": randf() * 1900.0, "y": 130.0 + i * 82.0, "speed": randf_range(7.0, 15.0),
			"size": Vector2(randf_range(620, 900), randf_range(130, 210)), "alpha": randf_range(0.16, 0.26)})


func _draw() -> void:
	for f in _fog:
		var at := Vector2(fposmod(f["x"] + _time * f["speed"], 2200.0) - 900.0, f["y"] + sin(_time * 0.2 + f["x"]) * 8.0)
		draw_texture_rect(DotTexture, Rect2(at, f["size"]), false, Color(0.8, 0.85, 0.84, f["alpha"]))
