extends SceneTree

## Elderwood inn: top and scrolled-bottom captures at landscape sizes.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_inn_scroll.gd

const ART := "/opt/cursor/artifacts/inn-scroll"
const SIZES := [
	["844x390", Vector2i(844, 390)],
	["1366x768", Vector2i(1366, 768)],
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var win := root.get_window()
	var failed := 0
	for entry in SIZES:
		var tag: String = entry[0]
		var sz: Vector2i = entry[1]
		gs.call("new_game")
		root.set_meta("village_town_id", "elderwood")
		root.set_meta("facility_id", "inn")
		if win:
			win.size = sz
			DisplayServer.window_set_size(sz)
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/facility.tscn")
		if err != OK:
			printerr("FAIL scene ", tag, " ", err)
			failed += 1
			continue
		await process_frame
		await process_frame
		await process_frame
		var scroll := _find_scroll(root)
		if scroll == null:
			printerr("FAIL missing InnScroll ", tag)
			failed += 1
			continue
		var bar := scroll.get_v_scroll_bar()
		var max_scroll := int(bar.max_value - bar.page) if bar else 0
		print("NOTE ", tag, " scroll_max=", max_scroll, " size=", scroll.size)
		if max_scroll <= 0:
			printerr("FAIL inn list does not scroll ", tag)
			failed += 1
		await _shot("%s_inn_top" % tag)
		scroll.scroll_vertical = max_scroll
		await process_frame
		await process_frame
		scroll = _find_scroll(root)
		if scroll:
			var bar2 := scroll.get_v_scroll_bar()
			max_scroll = int(bar2.max_value - bar2.page) if bar2 else max_scroll
			scroll.scroll_vertical = max_scroll
			await process_frame
			await process_frame
			scroll = _find_scroll(root)
		if scroll == null:
			printerr("FAIL InnScroll freed after scroll ", tag)
			failed += 1
			continue
		var last_btn := _last_recruit_button(scroll)
		if last_btn == null:
			printerr("FAIL no recruit button ", tag)
			failed += 1
		else:
			var rect := last_btn.get_global_rect()
			var view := scroll.get_global_rect()
			print("NOTE ", tag, " last_btn=", last_btn.text, " rect=", rect, " scroll=", view, " scroll_v=", scroll.scroll_vertical)
			if not view.grow(1.0).encloses(rect):
				printerr("FAIL last recruit button outside scroll view ", tag, " ", rect)
				failed += 1
			else:
				print("PASS last recruit button visible ", tag)
		await _shot("%s_inn_bottom" % tag)
	if failed > 0:
		printerr("FAIL inn scroll checks ", failed)
		quit(1)
		return
	print("PASS inn scroll captures")
	quit(0)


func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer and node.name == "InnScroll":
		return node
	for child in node.get_children():
		var found := _find_scroll(child)
		if found:
			return found
	return null


func _last_recruit_button(node: Node) -> Button:
	var last: Button = null
	if node is Button:
		var text := str((node as Button).text)
		if text.begins_with("영입") or text.begins_with("명성 부족") or text.begins_with("이미 영입"):
			last = node
	for child in node.get_children():
		var found := _last_recruit_button(child)
		if found:
			last = found
	return last


func _shot(name: String) -> void:
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("FAIL null image ", name)
		return
	var path := "%s/%s.png" % [ART, name]
	img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height())
