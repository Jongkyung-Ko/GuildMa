class_name CombatFieldBounds
extends RefCounted

## Shared battlefield safe rect for monsters/bosses/allies.
## Intersects (1) HUD/viewport-safe strip with (2) painted background center arena
## (dirt clearing inside forest rocks/logs on combat_bg.png).
## Top bound = viewport top + HUD + per-actor rendered headroom (pivot→head).
## When the field is tight (e.g. 844×390), NEVER relax the top — reclaim space from
## the bottom margin instead so heads stay clear of the boss HUD.

const DEFAULT_HUD_TOP_PX := 118.0
const DEFAULT_HUD_RIGHT_PX := 268.0
const DEFAULT_MARGIN_X_PX := 40.0
const DEFAULT_MARGIN_BOTTOM_PX := 48.0
const DEFAULT_SPRITE_HEADROOM_WORLD := 96.0
const MIN_FIELD_WORLD := 64.0
const DEFAULT_HALF_WIDTH_WORLD := 28.0

## combat_bg.png is 1280×720, placed at Battlefield (0,0) uncentered.
## Dirt clearing measured from art; inset so feet stay on packed earth, clear of rocks/logs/trees.
const BG_PATH := "res://assets/backgrounds/combat_bg.png"
const DUNGEON_BG_PATH := "res://assets/backgrounds/dungeon_bg.png"
const BG_SIZE := Vector2(1280, 720)
## Arena in background-local pixels (feet clamp region before per-actor extent inset).
const BG_ARENA := Rect2(250, 195, 780, 395)  # x 250–1030, y 195–590
## Crypt chamber open floor (circular stone clearing inside torch-lit walls).
const DUNGEON_BG_ARENA := Rect2(300, 220, 680, 360)  # x 300–980, y 220–580

## Open ground of each outdoor background, traced around its trees, rocks, logs and crates.
## Rows are [y, left x, right x] from top to bottom; the sides run straight between rows.
## Feet stay inside, and each side is moved in by the actor's half width.
const GROUND_ROWS := {
	"res://assets/backgrounds/combat_bg.png": [
		[230, 290, 985], [300, 275, 1020], [440, 290, 1010], [475, 292, 972], [515, 298, 925], [545, 312, 905], [580, 322, 905],
	],
	"res://assets/backgrounds/missions/mission_wolf.png": [
		[330, 330, 930], [365, 292, 1020], [445, 300, 1020], [485, 305, 966], [530, 335, 966], [555, 338, 930], [578, 340, 858],
	],
	"res://assets/backgrounds/missions/mission_herb.png": [
		[278, 405, 905], [302, 345, 945], [335, 340, 1010], [365, 295, 1025], [480, 298, 1020], [505, 332, 1000], [530, 335, 942], [560, 352, 938], [578, 388, 938],
	],
	"res://assets/backgrounds/missions/mission_escort.png": [
		[255, 420, 885], [302, 415, 890], [318, 300, 1000], [360, 293, 1010], [440, 262, 1000], [525, 285, 995], [545, 295, 932], [580, 302, 928],
	],
	"res://assets/backgrounds/missions/mission_ruins.png": [
		[250, 525, 765], [305, 430, 845], [340, 350, 945], [362, 290, 1010], [440, 272, 1015], [475, 306, 972], [580, 322, 958],
	],
	"res://assets/backgrounds/hunts/blue_meadow.png": [
		[232, 320, 1015], [275, 320, 1015], [300, 240, 1020], [430, 235, 1020], [480, 225, 1020], [500, 205, 1020], [580, 260, 1020],
	],
	"res://assets/backgrounds/hunts/twilight_ruins.png": [
		[248, 270, 1020], [300, 262, 1020], [430, 255, 1020], [480, 245, 1020], [530, 225, 1020], [545, 222, 1020], [580, 222, 1020],
	],
	"res://assets/backgrounds/hunts/cursed_marsh.png": [
		[258, 315, 920], [290, 325, 930], [325, 345, 940], [430, 345, 945], [462, 290, 1010], [530, 205, 1020], [568, 205, 1020],
	],
	"res://assets/backgrounds/hunts/abyss_border.png": [
		[262, 345, 915], [285, 345, 1020], [305, 250, 1020], [430, 235, 1020], [530, 240, 1020], [562, 240, 1020],
	],
	"res://assets/backgrounds/hunts/abyss_shrine.png": [
		[256, 395, 885], [275, 390, 890], [290, 250, 1020], [400, 250, 1020], [470, 268, 1012], [580, 268, 1012],
	],
	"res://assets/backgrounds/hunts/ancient_battlefield.png": [
		[250, 500, 765], [276, 490, 830], [290, 250, 1020], [385, 240, 1020], [420, 240, 1020], [500, 275, 1020], [560, 275, 990], [580, 275, 960],
	],
	"res://assets/backgrounds/hunts/storm_ridge.png": [
		[268, 412, 890], [290, 350, 895], [335, 285, 1020], [400, 270, 1020], [480, 240, 1020], [490, 318, 968], [580, 322, 965],
	],
	"res://assets/backgrounds/hunts/doom_void.png": [
		[268, 455, 835], [300, 362, 922], [320, 285, 1020], [440, 268, 1020], [465, 265, 1020], [488, 342, 1020], [560, 345, 1000], [578, 425, 908],
	],
}

## Global render scale for combatants (visual only; not source PNGs).
const COMBAT_RENDER_SCALE := 0.8

static var debug_draw_enabled: bool = false
## When non-zero, forces viewport size (capture/QA scripts for 844/1366/1280).
static var debug_force_vp_size: Vector2 = Vector2.ZERO
## Optional override of background arena (tests). Empty = use BG_ARENA / dungeon arena.
static var debug_arena_override: Rect2 = Rect2()
## Set by CombatManager when dungeon combat uses dungeon_bg.png.
static var use_dungeon_arena: bool = false
## Rows of GROUND_ROWS for the background on screen. Empty = the plain rectangle.
static var ground_rows: Array = []


static func background_arena_world() -> Rect2:
	if debug_arena_override.size.x >= 32.0 and debug_arena_override.size.y >= 32.0:
		return debug_arena_override
	if use_dungeon_arena:
		return DUNGEON_BG_ARENA
	if not ground_rows.is_empty():
		var box := Rect2(ground_rows[0][1], ground_rows[0][0], 0, 0)
		for row in ground_rows:
			box = box.expand(Vector2(row[1], row[0])).expand(Vector2(row[2], row[0]))
		return box
	return BG_ARENA


## Call when a battle draws its background. Pass "" when the battle ends.
static func use_background(path: String) -> void:
	ground_rows = GROUND_ROWS.get(path, [])


## Left and right end of the open ground at this height.
static func ground_span(y: float) -> Vector2:
	var above: Array = ground_rows[0]
	for row in ground_rows:
		if y <= row[0]:
			var t := clampf(inverse_lerp(above[0], row[0], y), 0.0, 1.0) if row[0] > above[0] else 0.0
			return Vector2(lerpf(above[1], row[1], t), lerpf(above[2], row[2], t))
		above = row
	return Vector2(above[1], above[2])


static func safe_rect(actor: Node2D = null, sprite_headroom: float = -1.0) -> Rect2:
	var view := _view_params(actor)
	var vp_size: Vector2 = view["vp_size"]
	if debug_force_vp_size.x >= 64.0 and debug_force_vp_size.y >= 64.0:
		vp_size = debug_force_vp_size
	return safe_rect_for_view(
		vp_size,
		view["cam_center"],
		view["zoom"],
		actor,
		sprite_headroom
	)


static func safe_rect_for_view(
	vp_size: Vector2,
	cam_center: Vector2,
	zoom: Vector2,
	actor: Node2D = null,
	sprite_headroom: float = -1.0
) -> Rect2:
	var zx := maxf(zoom.x, 0.01)
	var zy := maxf(zoom.y, 0.01)
	var half := Vector2(vp_size.x / zx, vp_size.y / zy) * 0.5
	var world_tl := cam_center - half
	var world_br := cam_center + half

	# HUD strip in screen px → world. Do not shrink on short landscape.
	var hud_world := DEFAULT_HUD_TOP_PX / zy
	# sprite_headroom arg is screen-px override when >= 0; else measure actor.
	var head_world := 0.0
	if sprite_headroom >= 0.0:
		head_world = sprite_headroom / zy
	else:
		head_world = estimate_headroom_world(actor)

	# Top bound is sacred — never move it toward the screen top to invent field height.
	var top := world_tl.y + hud_world + head_world
	var margin_bottom := DEFAULT_MARGIN_BOTTOM_PX / zy
	var bottom := world_br.y - margin_bottom

	# Tight viewport: eat bottom margin first; never decrease `top`.
	if bottom - top < MIN_FIELD_WORLD:
		bottom = world_br.y - minf(margin_bottom, 8.0 / zy)
	if bottom - top < MIN_FIELD_WORLD:
		bottom = maxf(top + MIN_FIELD_WORLD, world_br.y - 4.0 / zy)
	if bottom < top + 8.0:
		bottom = top + 8.0

	var margin_x := DEFAULT_MARGIN_X_PX / zx
	var hud_right := (DEFAULT_HUD_RIGHT_PX * 0.35) / zx
	var left := world_tl.x + margin_x
	var right := world_br.x - margin_x - hud_right
	if right - left < 160.0:
		right = left + 160.0
	left = maxf(left, world_tl.x + margin_x * 0.25)
	right = minf(right, world_br.x - margin_x * 0.25)

	var view_rect := Rect2(left, top, maxf(8.0, right - left), maxf(8.0, bottom - top))
	# Intersect with painted center arena so units stay on dirt, not trees/rocks.
	var arena := background_arena_world()
	var merged := _intersect_rects(view_rect, arena)
	if merged.size.x < 32.0 or merged.size.y < 32.0:
		# Degenerate (camera elsewhere): prefer arena, then view.
		merged = arena if arena.size.x >= 32.0 else view_rect
	return merged


static func clamp_point(pos: Vector2, actor: Node2D = null, sprite_headroom: float = -1.0) -> Vector2:
	var r := safe_rect(actor, sprite_headroom)
	var half_w := estimate_half_width_world(actor)
	var foot_pad := 6.0
	var x0 := r.position.x + half_w
	var x1 := r.end.x - half_w
	var y0 := r.position.y
	var y1 := r.end.y - foot_pad
	if y1 < y0:
		y1 = y0
	var y := clampf(pos.y, y0, y1)
	if not ground_rows.is_empty() and not use_dungeon_arena and debug_arena_override.size.x < 32.0:
		var span := ground_span(y)
		x0 = maxf(x0, span.x + half_w)
		x1 = minf(x1, span.y - half_w)
	if x1 < x0:
		var mid := (r.position.x + r.end.x) * 0.5
		x0 = mid
		x1 = mid
	return Vector2(clampf(pos.x, x0, x1), y)


static func top_y(actor: Node2D = null, sprite_headroom: float = -1.0) -> float:
	return safe_rect(actor, sprite_headroom).position.y


static func estimate_half_width_world(actor: Node2D) -> float:
	if actor == null or not is_instance_valid(actor):
		return DEFAULT_HALF_WIDTH_WORLD * COMBAT_RENDER_SCALE
	var sprite: AnimatedSprite2D = null
	if actor.get("_sprite") != null:
		sprite = actor.get("_sprite") as AnimatedSprite2D
	if sprite == null:
		sprite = actor.get_node_or_null("VisualPivot/AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		if actor.get("boss_id") != null and str(actor.get("boss_id")) != "":
			return 48.0 * COMBAT_RENDER_SCALE
		return DEFAULT_HALF_WIDTH_WORLD * COMBAT_RENDER_SCALE
	var anim := "idle"
	if not sprite.sprite_frames.has_animation(anim):
		var names := sprite.sprite_frames.get_animation_names()
		if names.is_empty():
			return DEFAULT_HALF_WIDTH_WORLD * COMBAT_RENDER_SCALE
		anim = str(names[0])
	if sprite.sprite_frames.get_frame_count(anim) <= 0:
		return DEFAULT_HALF_WIDTH_WORLD * COMBAT_RENDER_SCALE
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(anim, 0)
	if tex == null:
		return DEFAULT_HALF_WIDTH_WORLD * COMBAT_RENDER_SCALE
	var sx := absf(sprite.global_scale.x)
	return maxf(12.0, float(tex.get_width()) * 0.5 * sx * 0.55)


static func estimate_headroom_world(actor: Node2D) -> float:
	## World-space distance from actor feet (origin) to the top of the rendered sprite.
	if actor == null or not is_instance_valid(actor):
		return DEFAULT_SPRITE_HEADROOM_WORLD * COMBAT_RENDER_SCALE
	var sprite: AnimatedSprite2D = null
	if actor.get("_sprite") != null:
		sprite = actor.get("_sprite") as AnimatedSprite2D
	if sprite == null:
		sprite = actor.get_node_or_null("VisualPivot/AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return _fallback_headroom_world(actor)

	var anim := "idle"
	if not sprite.sprite_frames.has_animation(anim):
		var names := sprite.sprite_frames.get_animation_names()
		if names.is_empty():
			return _fallback_headroom_world(actor)
		anim = str(names[0])
	if sprite.sprite_frames.get_frame_count(anim) <= 0:
		return _fallback_headroom_world(actor)
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(anim, 0)
	if tex == null:
		return _fallback_headroom_world(actor)

	var tex_h := float(tex.get_height())
	var sy := absf(sprite.global_scale.y)
	var half_h_world := tex_h * 0.5 * sy
	var center_y: float
	if sprite.centered:
		center_y = actor.to_local(sprite.global_position).y
	else:
		# Uncentered: global_position is texture top-left; center is half-height down.
		center_y = actor.to_local(sprite.global_position).y + half_h_world
	var top_local := center_y - half_h_world
	return maxf(24.0, -top_local)


static func _fallback_headroom_world(actor: Node2D) -> float:
	var base := DEFAULT_SPRITE_HEADROOM_WORLD * COMBAT_RENDER_SCALE
	if actor != null and actor.get("boss_id") != null and str(actor.get("boss_id")) != "":
		return 140.0 * COMBAT_RENDER_SCALE
	if actor != null and actor.get("_art_fit_scale") != null and float(actor.get("_art_fit_scale")) > 0.0:
		return 140.0 * COMBAT_RENDER_SCALE
	return base


static func _intersect_rects(a: Rect2, b: Rect2) -> Rect2:
	var x0 := maxf(a.position.x, b.position.x)
	var y0 := maxf(a.position.y, b.position.y)
	var x1 := minf(a.end.x, b.end.x)
	var y1 := minf(a.end.y, b.end.y)
	if x1 <= x0 or y1 <= y0:
		return Rect2()
	return Rect2(x0, y0, x1 - x0, y1 - y0)


static func _view_params(actor: Node2D) -> Dictionary:
	var vp_size := Vector2(1280, 720)
	var cam_center := Vector2(640, 360)
	var zoom := Vector2.ONE
	var win: Window = null
	var vp: Viewport = null
	if actor != null and is_instance_valid(actor) and actor.is_inside_tree():
		vp = actor.get_viewport()
		win = actor.get_window()
	elif Engine.get_main_loop():
		var tree := Engine.get_main_loop() as SceneTree
		if tree and tree.root:
			vp = tree.root.get_viewport()
			win = tree.root as Window
	var cam: Camera2D = null
	if vp:
		vp_size = vp.get_visible_rect().size
		cam = vp.get_camera_2d()
		if cam:
			cam_center = cam.get_screen_center_position()
			zoom = cam.zoom
	# Capture / landscape QA often disables content scale so window == logical size.
	# Prefer that window size over a stale stretch visible_rect (e.g. stuck at 1280×720).
	if win != null and win.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED:
		var ws := Vector2(win.size)
		if ws.x >= 64.0 and ws.y >= 64.0:
			vp_size = ws
	# Headless / pre-camera scripts: use combat background design space so HUD+headroom
	# math is not crushed by a square default viewport (e.g. 1280×1280).
	if cam == null:
		vp_size = BG_SIZE
		cam_center = BG_SIZE * 0.5
		zoom = Vector2.ONE
	return {"vp_size": vp_size, "cam_center": cam_center, "zoom": zoom}


static func maybe_debug_draw(canvas: CanvasItem, actor: Node2D = null) -> void:
	if not debug_draw_enabled or canvas == null:
		return
	var r := safe_rect(actor)
	canvas.draw_line(Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Color(1, 0.3, 0.2, 0.85), 2.0)
	canvas.draw_rect(r, Color(1, 0.4, 0.2, 0.12), false, 1.0)
	var arena := background_arena_world()
	canvas.draw_rect(arena, Color(0.2, 0.85, 0.4, 0.18), false, 1.0)
