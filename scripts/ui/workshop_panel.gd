extends RefCounted
class_name WorkshopPanel

## Shop-like mana workshop: recipe cards, right-hand detail, craft feedback.


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		c.free()
	var root := WorkshopPanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class WorkshopPanelRoot extends Control:
	var host: Node
	var selected_id: String = ""
	var _grid: GridContainer
	var _detail_body: VBoxContainer
	var _mana_chip: Label
	var _craft_btn: Button
	var _feedback: Label
	var _crafting: bool = false
	var _short: bool = false
	var _scroll: ScrollContainer
	var _fitting: bool = false
	var _fit_tries: int = 0
	var _fit_icon: float = 160.0
	var _fit_card_h: float = 280.0
	var _fit_card_w: float = 220.0

	func build() -> void:
		name = "WorkshopPanelRoot"
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		GameState.state_changed.connect(_refresh)
		_rebuild_layout()
		resized.connect(_on_resized)
		_on_resized()

	func _on_resized() -> void:
		# canvas_items + expand keeps the logical viewport near 720px tall,
		# so the short landscape layout has to follow the real window.
		var win := DisplayServer.window_get_size()
		var short := win.x <= 960 or win.y <= 480
		if short != _short:
			_short = short
			_rebuild_layout()

	func _rebuild_layout() -> void:
		for c in get_children():
			c.free()
		var body := HBoxContainer.new()
		body.set_anchors_preset(PRESET_FULL_RECT)
		body.add_theme_constant_override("separation", 10)
		add_child(body)
		body.add_child(_build_grid_panel())
		body.add_child(_build_detail_panel())
		_refresh()

	func _build_grid_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_stretch_ratio = 1.55
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		vb.add_child(top)
		top.add_child(UIStyle.label("마석가공소", 18, UIStyle.GOLD_BRIGHT))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(spacer)
		_mana_chip = UIStyle.label("", 14, UIStyle.GOLD_BRIGHT)
		top.add_child(_mana_chip)

		var hint := UIStyle.label("만들 물건을 고르면 오른쪽에 설명이 나옵니다.", 12, UIStyle.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(hint)

		var scroll := ScrollContainer.new()
		scroll.name = "WorkshopGridScroll"
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.resized.connect(_queue_fit)
		vb.add_child(scroll)
		_scroll = scroll
		_grid = GridContainer.new()
		## Two wide cards keep each icon large enough to read, on both landscape sizes.
		_grid.columns = 2
		_grid.add_theme_constant_override("h_separation", 10)
		_grid.add_theme_constant_override("v_separation", 10)
		_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_grid)

		_feedback = UIStyle.label("", 13, UIStyle.OK)
		_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_feedback)
		return panel

	func _build_detail_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(true))
		panel.custom_minimum_size = Vector2(230 if _short else 280, 0)
		panel.size_flags_horizontal = Control.SIZE_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("상세 정보", 16, UIStyle.GOLD_BRIGHT))

		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(scroll)
		_detail_body = VBoxContainer.new()
		_detail_body.add_theme_constant_override("separation", 6)
		_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_detail_body)

		_craft_btn = Button.new()
		_craft_btn.name = "WorkshopCraftButton"
		_craft_btn.text = "제작"
		_craft_btn.custom_minimum_size = Vector2(0, 40)
		UIStyle.apply_button(_craft_btn)
		_craft_btn.pressed.connect(_on_craft_pressed)
		vb.add_child(_craft_btn)
		return panel

	func _refresh() -> void:
		if _crafting or _grid == null or _mana_chip == null:
			return
		_mana_chip.text = "보유 마석 %d" % GameState.mana_stones
		_ensure_selection()
		_populate_grid()
		_populate_detail()
		_queue_fit()

	func _ensure_selection() -> void:
		var recipes: Array = GameState.workshop_recipes()
		for row in recipes:
			if str(row.get("id", "")) == selected_id:
				return
		selected_id = str(recipes[0].get("id", "")) if recipes.size() > 0 else ""

	func _queue_fit() -> void:
		call_deferred("_fit_grid_cards")

	func _caption_h() -> float:
		## Name, cost, and owned count under the icon, plus card padding.
		return 118.0 if _short else 128.0

	func _fit_grid_cards() -> void:
		## One full row of large icons. Later rows stay reachable by scrolling down.
		if _fitting or _scroll == null or not is_instance_valid(_scroll):
			return
		if _grid == null or not is_instance_valid(_grid) or _grid.get_child_count() == 0:
			return
		if not (_grid.get_child(0) is Control):
			return
		var host_box := _scroll.get_parent() as Control
		if host_box == null or host_box.size.y < 40.0 or _scroll.size.x < 40.0:
			_fit_tries += 1
			if _fit_tries < 16 and is_inside_tree():
				call_deferred("_fit_grid_cards")
			return
		var below := 0.0
		if _feedback != null and is_instance_valid(_feedback):
			below = _feedback.size.y + float(host_box.get_theme_constant("separation"))
		var avail_h := host_box.size.y - _scroll.position.y - below
		var grid_w := _grid.size.x
		if grid_w < 40.0:
			grid_w = _scroll.size.x
		if avail_h < 80.0 or grid_w < 80.0:
			_fit_tries += 1
			if _fit_tries < 16 and is_inside_tree():
				call_deferred("_fit_grid_cards")
			return
		_fit_tries = 0
		var cols := 2
		_grid.columns = cols
		var sep_h := float(_grid.get_theme_constant("h_separation"))
		var card_w := (grid_w - sep_h * float(cols - 1)) / float(cols)
		var card_h := floorf(avail_h)
		var icon := floorf(minf(card_w - 36.0, card_h - _caption_h()))
		icon = maxf(icon, 96.0)
		var changed := absf(icon - _fit_icon) > 1.0 or absf(card_h - _fit_card_h) > 1.0 or absf(card_w - _fit_card_w) > 1.0
		_fit_icon = icon
		_fit_card_h = card_h
		_fit_card_w = card_w
		if changed:
			_fitting = true
			_populate_grid()
			_fitting = false
			call_deferred("_snap_fitted_row")
			return
		_snap_fitted_row()

	func _snap_fitted_row() -> void:
		if _scroll == null or not is_instance_valid(_scroll):
			return
		if absf(_scroll.custom_minimum_size.y - _fit_card_h) < 0.5 and _scroll.size_flags_vertical == Control.SIZE_SHRINK_BEGIN:
			return
		_fitting = true
		_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_scroll.custom_minimum_size.y = _fit_card_h
		_fitting = false

	func _cost_of(item_id: String) -> int:
		for row in GameState.workshop_recipes():
			if str(row.get("id", "")) == item_id:
				return int(row.get("cost", 0))
		return -1

	func _populate_grid() -> void:
		for c in _grid.get_children():
			_grid.remove_child(c)
			c.queue_free()
		if GameState == null or not GameState._player_owns_any_castle():
			_grid.add_child(UIStyle.label("점령한 성에서만 마석을 가공할 수 있습니다.", 13, UIStyle.TEXT_DIM))
			return
		for row in GameState.workshop_recipes():
			var item: Dictionary = GameState.get_item(str(row.get("id", "")))
			if item.is_empty():
				continue
			_grid.add_child(_make_card(item, int(row.get("cost", 0))))

	func _make_card(item: Dictionary, cost: int) -> Control:
		var id := str(item.get("id", ""))
		var cell := ItemUI.make_item_card(item, {
			"selected": selected_id == id,
			"price_text": "마석 %d" % cost,
			"sub_text": "보유 x%d" % GameState.inventory_qty(id),
			"show_rarity": false,
			"gold_border": true,
			"icon_size": _fit_icon,
			"min_w": 0,
			"min_h": _fit_card_h,
			"center_content": true,
			"name_size": 16 if _short else 18,
			"price_size": 14 if _short else 16,
			"sub_size": 13 if _short else 14,
		})
		cell.name = "WorkshopItemCard_%s" % id
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(func():
			if _crafting:
				return
			selected_id = id
			call_deferred("_refresh")
		)
		return cell

	func _populate_detail() -> void:
		for c in _detail_body.get_children():
			_detail_body.remove_child(c)
			c.queue_free()
		if selected_id == "":
			_detail_body.add_child(UIStyle.label("아이템을 선택하세요.", 13, UIStyle.TEXT_DIM))
			_craft_btn.disabled = true
			return
		var item := GameState.get_item(selected_id)
		var cost := _cost_of(selected_id)
		var hero := TextureRect.new()
		hero.custom_minimum_size = Vector2(0, 148 if _short else 196)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero.texture = ItemUI.load_icon(item)
		_detail_body.add_child(hero)
		var title := UIStyle.label(str(item.get("name", selected_id)), 16 if _short else 18, UIStyle.GOLD_BRIGHT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(title)
		var desc := UIStyle.label(str(item.get("desc", "")), 12, UIStyle.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(desc)
		for line in ItemUI.stats_lines(item):
			var stat := UIStyle.label(str(line), 12, UIStyle.OK)
			stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail_body.add_child(stat)
		_detail_body.add_child(UIStyle.label("필요 마석 %d" % cost, 14, UIStyle.GOLD_BRIGHT))
		_detail_body.add_child(UIStyle.label("보유 %d개" % GameState.inventory_qty(selected_id), 12, UIStyle.TEXT_DIM))
		var owns := GameState != null and GameState._player_owns_any_castle()
		_craft_btn.disabled = _crafting or not owns or cost < 0 or GameState.mana_stones < cost
		_craft_btn.text = "제작"

	func _on_craft_pressed() -> void:
		if _crafting or selected_id == "":
			return
		var cost := _cost_of(selected_id)
		if cost < 0 or GameState.mana_stones < cost:
			GameState.emit_message("마석이 부족합니다.", true)
			return
		_crafting = true
		_craft_btn.disabled = true
		_craft_btn.text = "제작 중"
		await _play_craft_vfx()
		var crafted_id := selected_id
		var ok := GameState.craft_workshop_item(crafted_id)
		if ok:
			_mana_chip.text = "보유 마석 %d" % GameState.mana_stones
			_populate_grid()
			_populate_detail()
			_craft_btn.disabled = true
			_craft_btn.text = "제작 중"
			await _flash_screen(Color(1.0, 0.92, 0.55, 0.72))
			await _reveal_icon(crafted_id)
			_feedback.text = "%s 제작 완료" % str(GameState.get_item(crafted_id).get("name", crafted_id))
			_feedback.add_theme_color_override("font_color", UIStyle.OK)
		else:
			_feedback.text = "제작하지 못했습니다."
			_feedback.add_theme_color_override("font_color", UIStyle.DANGER)
		_crafting = false
		_refresh()

	func _play_craft_vfx() -> void:
		for _i in 3:
			if AudioManager:
				AudioManager.play_sfx("hammer", 1.0)
			await get_tree().create_timer(0.18).timeout

	func _flash_screen(color: Color) -> void:
		var flash := ColorRect.new()
		flash.name = "CraftFlash"
		flash.color = color
		flash.set_anchors_preset(PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_STOP
		var host_ctrl := host as Control
		if host_ctrl:
			host_ctrl.add_child(flash)
		else:
			add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.38)
		await tw.finished
		if is_instance_valid(flash):
			flash.queue_free()

	func _reveal_icon(item_id: String) -> void:
		var item := GameState.get_item(item_id)
		var layer := Control.new()
		layer.name = "CraftRevealIcon"
		layer.set_anchors_preset(PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var host_ctrl := host as Control
		if host_ctrl:
			host_ctrl.add_child(layer)
		else:
			add_child(layer)
		var dim := ColorRect.new()
		dim.color = Color(0.02, 0.02, 0.04, 0.45)
		dim.set_anchors_preset(PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(dim)
		var icon_px := 168.0 if get_viewport_rect().size.y >= 500.0 else 112.0
		var icon := TextureRect.new()
		icon.texture = ItemUI.load_icon(item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(icon_px, icon_px)
		icon.size = Vector2(icon_px, icon_px)
		icon.pivot_offset = Vector2(icon_px * 0.5, icon_px * 0.5)
		icon.scale = Vector2(0.15, 0.15)
		layer.add_child(icon)
		var caption := UIStyle.label(str(item.get("name", item_id)), 22, UIStyle.GOLD_BRIGHT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(caption)
		await get_tree().process_frame
		var center := get_viewport_rect().size * 0.5
		icon.position = center - Vector2(icon_px * 0.5, icon_px * 0.55)
		caption.position = Vector2(center.x - 160.0, center.y + icon_px * 0.48)
		caption.size = Vector2(320, 36)
		var tw := create_tween()
		tw.tween_property(icon, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw.finished
		await get_tree().create_timer(0.7).timeout
		if is_instance_valid(layer):
			layer.queue_free()
