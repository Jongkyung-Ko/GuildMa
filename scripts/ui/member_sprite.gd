class_name MemberSprite
extends RefCounted

## Still picture of a guild member, shared by the facility lists and the credits.

const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")


static func _portrait_for(job: String) -> Texture2D:
	var path := "res://assets/sprites/characters/portrait_%s.png" % job
	if ResourceLoader.exists(path):
		return load(path)
	return load("res://assets/sprites/characters/portrait_lord.png")


static func _idle_frame_for(member: Dictionary) -> Texture2D:
	## Prefer combat idle sheet (hunt visual) over low-res portrait thumbs.
	var job := str(member.get("job", "dps"))
	var sprite_dir := LookCatalogScript.draw_dir(member)
	var sheet := sprite_dir + "/combat_00.png" if sprite_dir != "" else "res://assets/sprites/characters/%s/combat_00.png" % job
	if ResourceLoader.exists(sheet):
		return load(sheet) as Texture2D
	var custom := str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom) as Texture2D
	return _portrait_for(job)


static func make(member: Dictionary, size: float = 72.0) -> Control:
	## Static hunt-sheet frame at NEAREST — matches combat art quality without anim cost.
	var host := Control.new()
	host.custom_minimum_size = Vector2(size, size)
	host.clip_contents = true
	var tr := TextureRect.new()
	tr.texture = _idle_frame_for(member)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(tr)
	return host
