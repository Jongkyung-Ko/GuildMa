extends SceneTree

## Full-screen party formation captures plus 1280 crops, zoom, side-by-side, and rect overlay.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_summary_readability.gd

const SIZES := [
	{"tag": "1280x720", "size": Vector2i(1280, 720)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]

const BEFORE_FULL := "res://docs/reviews/guild-party-ui/evidence/summary-vert-props/party_full_1280x720.png"

var _out_dir: String = "res://docs/reviews/guild-party-ui/evidence/summary-readability"
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	var env_out := OS.get_environment("OUT_DIR")
	if env_out != "":
		_out_dir = env_out
	DirAccess.make_dir_recursive_absolute(_resolve(_out_dir))
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("guild hall scene")
			continue
		for _i in 8:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		hall.call("_open_formation", "hunt")
		for _j in 12:
			await process_frame
		var img := await _grab()
		if img == null:
			_fail("null image %s" % tag)
			continue
		_save(img, "party_full_%s" % tag)
		_save(img, "party_formation_main_%s" % tag)
		var header_any: Node = hall.get("_formation")
		if header_any:
			var header := header_any.find_child("FormationHeader", true, false) as Control
			if header:
				_save(_crop(img, header.get_global_rect(), 2), "party_top_%s" % tag)
		if tag == "1280x720":
			var panel: Node = hall.get("_formation")
			if panel:
				_crops_and_compare(img, panel)
				panel.set("_draft_ids", [])
				panel.call("_refresh_lists_only")
				for _k in 8:
					await process_frame
				var empty := await _grab()
				if empty:
					_save(empty, "party_empty_1280x720")
				# Restore the filled party before the next size reloads the hall.
				gs.call("new_game")
	print("=== capture_party_summary_readability fails=%d ===" % _failed)
	quit(0 if _failed == 0 else 1)


func _crops_and_compare(img: Image, panel: Node) -> void:
	var header := panel.find_child("FormationHeader", true, false) as Control
	var summary := panel.find_child("PartySummaryPanel", true, false) as Control
	var left := panel.find_child("CompSummaryLeft", true, false) as Control
	var slots := panel.find_child("PartySlots", true, false) as Control
	if header:
		_save(_crop(img, header.get_global_rect(), 4), "party_top_1280x720")
	if summary:
		_save(_crop(img, summary.get_global_rect(), 6), "summary_panel_1280x720")
	if left:
		_save(_zoom(_crop(img, left.get_global_rect(), 8), 2), "summary_zoom_1280x720")
	if slots:
		_save(_zoom(_crop(img, slots.get_global_rect(), 8), 2), "cards_zoom_1280x720")
	var overlay := img.duplicate()
	_stroke(overlay, _rect_of(summary), Color(1, 0.85, 0.2))
	_stroke(overlay, _rect_of(left), Color(0.3, 0.85, 1))
	_stroke(overlay, _rect_of(slots), Color(0.4, 1, 0.45))
	if slots:
		for c in slots.get_children():
			if c is Control:
				_stroke(overlay, (c as Control).get_global_rect(), Color(0.95, 0.75, 0.2))
			var portrait := c.find_child("SlotPortrait", true, false) as Control
			var name_l := c.find_child("SlotName", true, false) as Control
			var xbtn := c.find_child("SlotRemove", true, false) as Control
			_stroke(overlay, _rect_of(portrait), Color(1, 0.35, 0.9))
			_stroke(overlay, _rect_of(name_l), Color(0.45, 0.75, 1))
			_stroke(overlay, _rect_of(xbtn), Color(1, 0.2, 0.2))
	var roster := panel.find_child("JobRoster", true, false) as Control
	if roster:
		for row in roster.get_children():
			if row is Control:
				_stroke(overlay, (row as Control).get_global_rect(), Color(1, 0.55, 0.15))
	_save(overlay, "overlay_coords_1280x720")
	_side_by_side(img, header)


func _side_by_side(after: Image, header: Control) -> void:
	var before_path := ProjectSettings.globalize_path(BEFORE_FULL)
	var before := Image.new()
	if before.load(before_path) != OK:
		_fail("before image missing")
		return
	if before.get_width() != after.get_width() or before.get_height() != after.get_height():
		before.resize(after.get_width(), after.get_height(), Image.INTERPOLATE_NEAREST)
	var gap := 8
	var canvas := Image.create(after.get_width() * 2 + gap, after.get_height(), false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.12, 0.09, 0.06))
	_blit(canvas, before, Vector2i(0, 0))
	_blit(canvas, after, Vector2i(after.get_width() + gap, 0))
	_save(canvas, "side_by_side_vs_pr55_1280x720")
	if header == null:
		return
	var r := header.get_global_rect()
	var band_h := int(clamp(r.size.y + 8.0, 80.0, float(after.get_height())))
	var band_y := int(clamp(r.position.y - 4.0, 0.0, float(after.get_height() - band_h)))
	var src := Rect2i(0, band_y, after.get_width(), band_h)
	var top := Image.create(after.get_width() * 2 + gap, band_h, false, Image.FORMAT_RGBA8)
	top.fill(Color(0.12, 0.09, 0.06))
	top.blit_rect(before, src, Vector2i(0, 0))
	top.blit_rect(after, src, Vector2i(after.get_width() + gap, 0))
	_save(top, "side_by_side_top_vs_pr55_1280x720")


func _blit(dst: Image, src: Image, at: Vector2i) -> void:
	var copy := src.duplicate()
	if copy.get_format() != Image.FORMAT_RGBA8:
		copy.convert(Image.FORMAT_RGBA8)
	dst.blit_rect(copy, Rect2i(0, 0, copy.get_width(), copy.get_height()), at)


func _rect_of(c: Control) -> Rect2:
	if c == null:
		return Rect2()
	return c.get_global_rect()


func _crop(img: Image, rect: Rect2, pad: int) -> Image:
	var x := int(clamp(rect.position.x - pad, 0, img.get_width() - 1))
	var y := int(clamp(rect.position.y - pad, 0, img.get_height() - 1))
	var w := int(clamp(rect.size.x + pad * 2, 1, img.get_width() - x))
	var h := int(clamp(rect.size.y + pad * 2, 1, img.get_height() - y))
	return img.get_region(Rect2i(x, y, w, h))


func _zoom(img: Image, factor: int) -> Image:
	var copy := img.duplicate()
	copy.resize(maxi(1, copy.get_width() * factor), maxi(1, copy.get_height() * factor), Image.INTERPOLATE_NEAREST)
	return copy


func _stroke(img: Image, rect: Rect2, color: Color) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var x0 := int(clamp(rect.position.x, 0, img.get_width() - 1))
	var y0 := int(clamp(rect.position.y, 0, img.get_height() - 1))
	var x1 := int(clamp(rect.position.x + rect.size.x - 1, 0, img.get_width() - 1))
	var y1 := int(clamp(rect.position.y + rect.size.y - 1, 0, img.get_height() - 1))
	for x in range(x0, x1 + 1):
		img.set_pixel(x, y0, color)
		if y0 + 1 <= y1:
			img.set_pixel(x, y0 + 1, color)
		img.set_pixel(x, y1, color)
	for y in range(y0, y1 + 1):
		img.set_pixel(x0, y, color)
		if x0 + 1 <= x1:
			img.set_pixel(x0 + 1, y, color)
		img.set_pixel(x1, y, color)


func _grab() -> Image:
	await process_frame
	var tex := root.get_texture()
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.get_width() < 2:
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _save(img: Image, name: String) -> void:
	if img == null:
		_fail("null save %s" % name)
		return
	var path := _resolve(_out_dir).path_join("%s.png" % name)
	var err := img.save_png(path)
	if err != OK:
		_fail("save %s" % path)
		return
	print("WROTE ", path)


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _resolve(p: String) -> String:
	if p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	return p
