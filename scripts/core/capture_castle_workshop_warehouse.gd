extends SceneTree

## Full-screen workshop and castle warehouse evidence (X11 display required).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_castle_workshop_warehouse.gd

const ART := "/opt/cursor/artifacts/castle-workshop-warehouse"
const OUT_DIR := "docs/reviews/castle-workshop-warehouse/captures"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== CASTLE WORKSHOP WAREHOUSE CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))

	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.capture_castle("eldria")
	gs.mana_stones = 40
	gs.add_item("sword_heaven", 1)

	for spec in SIZES:
		gs.add_item("potion_grade_up", 1)
		await _resize(spec["size"])
		sr.go_castle_town("eldria")
		await _settle()
		await _shot("castle_town_%s.png" % spec["tag"])

		sr.go_facility("workshop")
		await _settle()
		await _select_card("WorkshopItemCard_sword_heaven")
		await _settle()
		await _shot("workshop_%s.png" % spec["tag"])
		await _select_card("WorkshopItemCard_ring_berserk")
		await _settle()
		await _shot("workshop_scrolled_%s.png" % spec["tag"])
		await _select_card("WorkshopItemCard_sword_heaven")
		await _settle()

		var craft := _find_named(current_scene, "WorkshopCraftButton")
		if craft is Button:
			(craft as Button).emit_signal("pressed")
		await _wait_named("CraftRevealIcon", 3.0)
		await create_timer(0.45).timeout
		await _shot("workshop_crafted_%s.png" % spec["tag"])
		await create_timer(1.0).timeout

		sr.go_facility("warehouse")
		await _settle()
		await _shot("warehouse_%s.png" % spec["tag"])
		await _select_card("WarehouseItemCard_sword_heaven_0")
		await _settle()
		var sword_card := _find_named(current_scene, "WarehouseItemCard_sword_heaven_0")
		if sword_card == null:
			printerr("warehouse sword card missing at ", spec["tag"])
		await _shot("warehouse_selected_%s.png" % spec["tag"])

		var equip := _find_named(current_scene, "WarehouseEquipButton")
		if equip is Button:
			(equip as Button).emit_signal("pressed")
		await _settle()
		await _select_card("WarehouseItemCard_sword_heaven_0")
		await _settle()
		await _shot("warehouse_equipped_%s.png" % spec["tag"])

		var unequip := _find_named(current_scene, "WarehouseUnequipButton")
		if unequip is Button:
			(unequip as Button).emit_signal("pressed")
		await _settle()
		await _shot("warehouse_unequipped_%s.png" % spec["tag"])

		await _select_card("WarehouseItemCard_potion_grade_up_0")
		await _settle()
		await _shot("warehouse_use_%s.png" % spec["tag"])
		var use_btn := _find_named(current_scene, "WarehouseUseButton")
		if use_btn is Button:
			(use_btn as Button).emit_signal("pressed")
		await _settle()
		await _shot("warehouse_used_%s.png" % spec["tag"])

	gs.capture_castle("lunasil")
	await _resize(Vector2i(1366, 768))
	sr.go_castle_town("lunasil")
	await _settle()
	await _shot("castle_town_elf_1366x768.png")
	gs.capture_castle("kargash")
	sr.go_castle_town("kargash")
	await _settle()
	await _shot("castle_town_orc_1366x768.png")

	print("=== CASTLE WORKSHOP WAREHOUSE CAPTURE DONE ===")
	quit(0)


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
		win.content_scale_size = sz
	root.get_viewport().warp_mouse(Vector2(8, 8))
	var ui := root.get_node_or_null("/root/UIStyle")
	if ui and ui.has_method("_apply_display_adapt"):
		ui.call("_apply_display_adapt")
	await process_frame
	await process_frame


func _settle() -> void:
	for _i in 8:
		await process_frame
	await create_timer(0.12).timeout


func _select_card(node_name: String) -> void:
	var card := _find_named(current_scene, node_name)
	if card == null:
		printerr("missing card ", node_name)
		return
	if card is Button:
		(card as Button).emit_signal("pressed")
		await process_frame
		await process_frame
		await process_frame
		var fresh := _find_named(current_scene, node_name)
		if fresh == null or not is_instance_valid(fresh) or not (fresh is Control):
			return
		var tile := fresh as Control
		var scroll: Node = tile.get_parent()
		while scroll != null and is_instance_valid(scroll) and not (scroll is ScrollContainer):
			scroll = scroll.get_parent()
		if scroll is ScrollContainer and is_instance_valid(tile) and tile.is_inside_tree():
			var sc := scroll as ScrollContainer
			var grid := tile.get_parent() as GridContainer
			var cols := grid.columns if grid else 1
			var sep := grid.get_theme_constant("v_separation") if grid else 0
			var row := int(tile.get_index() / maxi(cols, 1))
			var stride := int(round(tile.size.y)) + sep
			var view_h := int(round(sc.size.y))
			var visible_rows := maxi(1, int(floor(float(view_h + sep) / float(maxi(stride, 1)))))
			var row_top := row * stride
			var row_bottom := row_top + int(round(tile.size.y))
			var scroll_y := sc.scroll_vertical
			if row_top < scroll_y or row_bottom > scroll_y + view_h:
				var target := maxi(0, (row - visible_rows + 1) * stride)
				sc.scroll_vertical = target
			await process_frame


func _wait_named(node_name: String, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		if _find_named(current_scene, node_name) != null:
			return
		await create_timer(0.05).timeout
		left -= 0.05
	printerr("timeout waiting for ", node_name)


func _find_named(node: Node, node_name: String) -> Node:
	if node == null:
		return null
	return node.find_child(node_name, true, false)


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("null image ", name)
		return
	img.save_png(ART + "/" + name)
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name))
	print("saved ", name, " ", img.get_width(), "x", img.get_height())
