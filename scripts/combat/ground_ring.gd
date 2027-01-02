class_name GroundRing
extends RefCounted

## The flat ring under a selected ally or a focused enemy. It is measured from the picture itself,
## so it lies under the feet, in the middle of the body, and is as wide as the body.

const FLAT := 0.36 ## Height against width, as the ground is seen in the hunt.
const STEPS := 48
const MIN_HALF := 22.0
const MAX_HALF := 130.0

## Texture -> [opaque box, x of the middle of the body's mass], in picture pixels.
static var _cache: Dictionary = {}


static func _measure(tex: Texture2D) -> Array:
	if _cache.has(tex):
		return _cache[tex]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var box := img.get_used_rect()
	var sum := 0.0
	var n := 0
	## Every second pixel is enough to find the middle. A thin spear or tail hardly moves it.
	for y in range(box.position.y, box.end.y, 2):
		for x in range(box.position.x, box.end.x, 2):
			if img.get_pixel(x, y).a > 0.5:
				sum += x
				n += 1
	_cache[tex] = [Rect2(box), sum / n if n > 0 else box.get_center().x]
	return _cache[tex]


static func shape(who: CombatCharacter) -> Rect2:
	## The ring as a box in the fighter's own space.
	var sprite := who._sprite
	var frames: SpriteFrames = sprite.sprite_frames if sprite != null else null
	var tex: Texture2D = null
	if frames != null and frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
		tex = frames.get_frame_texture("idle", 0)
	if tex == null:
		return Rect2(-MIN_HALF, -MIN_HALF * FLAT, MIN_HALF * 2.0, MIN_HALF * 2.0 * FLAT)
	var m := _measure(tex)
	var box: Rect2 = m[0]
	var at := who._shake_base
	if sprite.centered:
		at -= tex.get_size() * 0.5
	var mid: float = tex.get_size().x - m[1] if sprite.flip_h else m[1]
	var k := who._visual_root.scale
	var feet := who._visual_root.position + Vector2((at.x + mid) * k.x, (at.y + box.end.y) * k.y)
	var half := maxf(box.size.x * 0.42, box.size.y * 0.4) * absf(k.x)
	var big := clampf((half - 40.0) / 8.0, 0.0, 1.0) ## 1 for a boss.
	half = clampf(half * (1.0 + 0.16 * big), MIN_HALF, MAX_HALF)
	## The soles are a little below the middle of the ring; more for a boss, whose feet stand further apart.
	feet.y -= half * FLAT * lerpf(0.3, 0.65, big)
	return Rect2(feet - Vector2(half, half * FLAT), Vector2(half, half * FLAT) * 2.0)


static func draw(who: CombatCharacter, color: Color, width: float, grow: float = 1.0) -> void:
	var box := shape(who)
	var middle := box.get_center()
	if who._feel != null:
		middle += who._feel.position
	var half := box.size * 0.5 * grow
	var points := PackedVector2Array()
	for i in STEPS + 1:
		var a := TAU * i / STEPS
		points.append(middle + Vector2(cos(a), sin(a)) * half)
	who.draw_colored_polygon(points.slice(0, STEPS), Color(color, color.a * 0.2))
	who.draw_polyline(points, Color(0.04, 0.04, 0.08, color.a * 0.5), width + 2.0, true)
	who.draw_polyline(points, color, width, true)
