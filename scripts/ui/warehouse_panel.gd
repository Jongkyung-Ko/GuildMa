extends RefCounted
class_name WarehousePanel

## Icon warehouse: select an item, read it on the right, then equip, unequip, or use.


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		c.free()
	var root := WarehousePanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class WarehousePanelRoot extends Control:
	var host: Node
	var selected_id: String = ""
	var selected_enhance: int = 0
	var member_id: String = ""
	var focus_slot: String = ""
	var _grid: GridContainer
	var _detail_body: VBoxContainer
	var _member_opt: OptionButton
	var _slot_row: HBoxContainer
	var _equip_btn: Button
	var _unequip_btn: Button
	var _use_btn: Button
	var _scroll: ScrollContainer
	var _short: bool = false
	var _snapping: bool = false
	var _snap_tries: int = 0

	func build() -> void:
		name = "WarehousePanelRoot"
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		if GameState.members.size() > 0:
			member_id = str(GameState.selected_guild_member_id)
			if member_id == "" or GameState.get_member_by_id(member_id).is_empty():
				member_id = str(GameState.members[0].get("id", ""))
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
		panel.size_flags_stretch_ratio = 1.45
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("창고", 18, UIStyle.GOLD_BRIGHT))
		var hint := UIStyle.label("아이콘을 고르면 오른쪽에 설명이 나옵니다.", 12, UIStyle.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(hint)
		var scroll := ScrollContainer.new()
		scroll.name = "WarehouseGridScroll"
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.resized.connect(_queue_snap)
		vb.add_child(scroll)
		_scroll = scroll
		_grid = GridContainer.new()
		_grid.columns = 3 if _short else 4
		_grid.add_theme_constant_override("h_separation", 6)
		_grid.add_theme_constant_override("v_separation", 6)
		_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_grid)
		return panel

	func _build_detail_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(true))
		panel.custom_minimum_size = Vector2(240 if _short else 300, 0)
		panel.size_flags_horizontal = Control.SIZE_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("상세 정보", 16, UIStyle.GOLD_BRIGHT))

		_member_opt = OptionButton.new()
		_member_opt.name = "WarehouseMemberOption"
		_member_opt.custom_minimum_size = Vector2(0, 32)
		_fill_members()
		_member_opt.item_selected.connect(func(i):
			member_id = str(_member_opt.get_item_metadata(i))
			focus_slot = ""
			call_deferred("_refresh")
		)
		vb.add_child(_member_opt)

		_slot_row = HBoxContainer.new()
		_slot_row.add_theme_constant_override("separation", 6)
		vb.add_child(_slot_row)

		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(scroll)
		_detail_body = VBoxContainer.new()
		_detail_body.add_theme_constant_override("separation", 6)
		_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_detail_body)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		vb.add_child(actions)
		_equip_btn = _action_button("WarehouseEquipButton", "장착")
		_unequip_btn = _action_button("WarehouseUnequipButton", "장착 해제")
		_use_btn = _action_button("WarehouseUseButton", "사용")
		_equip_btn.pressed.connect(_on_equip)
		_unequip_btn.pressed.connect(_on_unequip)
		_use_btn.pressed.connect(_on_use)
		actions.add_child(_equip_btn)
		actions.add_child(_unequip_btn)
		actions.add_child(_use_btn)
		return panel

	func _action_button(node_name: String, caption: String) -> Button:
		var b := Button.new()
		b.name = node_name
		b.text = caption
		b.custom_minimum_size = Vector2(0, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.apply_button(b)
		return b

	func _fill_members() -> void:
		_member_opt.clear()
		var select := 0
		for m in GameState.members:
			var mid := str(m.get("id", ""))
			_member_opt.add_item("%s  %s" % [str(m.get("name", mid)), UIStyle.job_name(m.get("job"))])
			_member_opt.set_item_metadata(_member_opt.item_count - 1, mid)
			if mid == member_id:
				select = _member_opt.item_count - 1
		if _member_opt.item_count > 0:
			_member_opt.select(select)
			member_id = str(_member_opt.get_item_metadata(select))

	func _refresh() -> void:
		if _grid == null:
			return
		_ensure_selection()
		_populate_slots()
		_populate_grid()
		_populate_detail()
		call_deferred("_snap_grid_rows")

	func _ensure_selection() -> void:
		if selected_id != "" and GameState.inventory_qty(selected_id, selected_enhance) > 0:
			return
		selected_id = ""
		selected_enhance = 0
		for e in GameState.inventory:
			if int(e.get("qty", 0)) <= 0:
				continue
			selected_id = str(e.get("id", ""))
			selected_enhance = int(e.get("enhance", 0))
			return

	func _populate_slots() -> void:
		for c in _slot_row.get_children():
			_slot_row.remove_child(c)
			c.queue_free()
		var member := GameState.get_member_by_id(member_id)
		var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
		var labels := {"weapon": "무기", "armor": "방어구", "accessory": "장신구"}
		for slot in ["weapon", "armor", "accessory"]:
			var entry := _equip_entry(eq.get(slot, ""))
			var iid := str(entry.get("id", ""))
			var btn := Button.new()
			btn.name = "WarehouseSlot_%s" % slot
			btn.custom_minimum_size = Vector2(0, 52 if _short else 64)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIStyle.apply_button(btn)
			if iid == "":
				btn.text = str(labels[slot])
			else:
				var item := GameState.get_item(iid)
				btn.text = ""
				btn.icon = ItemUI.load_icon(item)
				btn.expand_icon = true
				btn.tooltip_text = "%s · %s" % [str(labels[slot]), str(item.get("name", iid))]
			var slot_id: String = slot
			btn.pressed.connect(func():
				focus_slot = slot_id
				var eq_raw = GameState.get_member_by_id(member_id).get("equipment", {})
				var worn := _equip_entry(eq_raw.get(slot_id, "") if typeof(eq_raw) == TYPE_DICTIONARY else "")
				if str(worn.get("id", "")) != "":
					selected_id = str(worn.get("id", ""))
					selected_enhance = int(worn.get("enhance", 0))
				call_deferred("_refresh")
			)
			_slot_row.add_child(btn)

	func _equip_entry(raw) -> Dictionary:
		if typeof(raw) == TYPE_DICTIONARY:
			return {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0))}
		return {"id": str(raw), "enhance": 0}

	func _populate_grid() -> void:
		for c in _grid.get_children():
			_grid.remove_child(c)
			c.queue_free()
		var any := false
		for e in GameState.inventory:
			var qty := int(e.get("qty", 0))
			if qty <= 0:
				continue
			var item := GameState.get_item(str(e.get("id", "")))
			if item.is_empty():
				continue
			any = true
			_grid.add_child(_make_card(item, int(e.get("enhance", 0)), qty))
		if not any:
			_grid.add_child(UIStyle.label("보관 중인 아이템이 없습니다.", 13, UIStyle.TEXT_DIM))

	func _make_card(item: Dictionary, enhance: int, qty: int) -> Control:
		var id := str(item.get("id", ""))
		var enh_txt := (" +%d" % enhance) if enhance > 0 else ""
		var cell := ItemUI.make_item_card(item, {
			"enhance": enhance,
			"selected": selected_id == id and selected_enhance == enhance,
			"price_text": "x%d" % qty,
			"sub_text": enh_txt.strip_edges(),
			"show_rarity": false,
			"gold_border": true,
			"icon_size": 40 if _short else 46,
			"min_w": 0,
			"min_h": 86 if _short else 90,
		})
		cell.name = "WarehouseItemCard_%s_%d" % [id, enhance]
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.focus_mode = Control.FOCUS_NONE
		cell.pressed.connect(func():
			selected_id = id
			selected_enhance = enhance
			focus_slot = ""
			call_deferred("_refresh")
		)
		return cell

	func _populate_detail() -> void:
		for c in _detail_body.get_children():
			_detail_body.remove_child(c)
			c.queue_free()
		_equip_btn.disabled = true
		_unequip_btn.disabled = true
		_use_btn.disabled = true
		if selected_id == "":
			_detail_body.add_child(UIStyle.label("아이템을 선택하세요.", 13, UIStyle.TEXT_DIM))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var hero := TextureRect.new()
		hero.custom_minimum_size = Vector2(0, 64 if _short else 112)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero.texture = ItemUI.load_icon(item)
		_detail_body.add_child(hero)
		var enh := (" +%d" % selected_enhance) if selected_enhance > 0 else ""
		var title := UIStyle.label("%s%s" % [str(item.get("name", selected_id)), enh], 16, UIStyle.GOLD_BRIGHT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(title)
		var desc := UIStyle.label(str(item.get("desc", "")), 12, UIStyle.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(desc)
		for line in ItemUI.stats_lines(item, selected_enhance):
			var stat := UIStyle.label(str(line), 12, UIStyle.OK)
			stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail_body.add_child(stat)
		_detail_body.add_child(UIStyle.label(
			"보유 %d" % GameState.inventory_qty(selected_id, selected_enhance),
			12,
			UIStyle.TEXT_DIM
		))
		var slot := str(item.get("slot", ""))
		var worn_here := _member_wears(member_id, selected_id, selected_enhance)
		if slot != "":
			var prev: Dictionary = GameState.preview_equip_combat_power(member_id, selected_id, selected_enhance)
			if not prev.is_empty():
				var delta := int(prev.get("delta", 0))
				var delta_txt := ("+%d" % delta) if delta >= 0 else str(delta)
				_detail_body.add_child(UIStyle.label(
					"장착 시 CP %s (%s)" % [GameState.format_combat_power(int(prev.get("after_cp", 0))), delta_txt],
					12,
					UIStyle.GOLD_BRIGHT
				))
			_equip_btn.disabled = GameState.inventory_qty(selected_id, selected_enhance) <= 0 or member_id == ""
			_unequip_btn.disabled = not worn_here and focus_slot == ""
			if focus_slot != "":
				var worn := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
				_unequip_btn.disabled = str(worn.get("id", "")) == ""
		elif str(item.get("category", "")) == "consumable":
			if bool(item.get("grade_up", false)):
				_use_btn.disabled = member_id == "" or GameState.inventory_qty(selected_id) <= 0
			else:
				_detail_body.add_child(UIStyle.label("이 소모품은 전투 중에 사용합니다.", 12, UIStyle.TEXT_DIM))
				_use_btn.disabled = false
		if focus_slot != "" and slot == "":
			var worn2 := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
			_unequip_btn.disabled = str(worn2.get("id", "")) == ""

	func _queue_snap() -> void:
		call_deferred("_snap_grid_rows")

	func _snap_grid_rows() -> void:
		## Keep the warehouse viewport on whole card rows so names and counts stay readable.
		if _snapping or _scroll == null or not is_instance_valid(_scroll):
			return
		if _grid == null or not is_instance_valid(_grid) or _grid.get_child_count() == 0:
			return
		var card := _grid.get_child(0) as Control
		if card == null or not is_instance_valid(card) or card.size.y < 8.0:
			_snap_tries += 1
			if _snap_tries < 16 and is_inside_tree():
				call_deferred("_snap_grid_rows")
			return
		_snap_tries = 0
		var host_box := _scroll.get_parent() as Control
		if host_box == null or host_box.size.y < 8.0:
			return
		var row_h := card.size.y
		var sep := float(_grid.get_theme_constant("v_separation"))
		var avail := host_box.size.y - _scroll.position.y
		if avail < row_h:
			return
		var rows := int(floor((avail + sep) / (row_h + sep)))
		rows = maxi(rows, 1)
		var fitted := row_h * float(rows) + sep * float(maxi(rows - 1, 0))
		if absf(_scroll.custom_minimum_size.y - fitted) < 0.5 and _scroll.size_flags_vertical == Control.SIZE_SHRINK_BEGIN:
			return
		_snapping = true
		_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_scroll.custom_minimum_size.y = fitted
		_snapping = false

	func _member_wears(mid: String, item_id: String, enhance: int) -> bool:
		var member := GameState.get_member_by_id(mid)
		var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			var entry := _equip_entry(eq.get(slot, ""))
			if str(entry.get("id", "")) == item_id and int(entry.get("enhance", 0)) == enhance:
				return true
		return false

	func _slot_of_selected() -> String:
		var item := GameState.get_item(selected_id)
		var slot := str(item.get("slot", ""))
		if focus_slot != "":
			return focus_slot
		if slot != "" and _member_wears(member_id, selected_id, selected_enhance):
			return slot
		return slot

	func _on_equip() -> void:
		if selected_id == "" or member_id == "":
			return
		GameState.equip_item(member_id, selected_id, selected_enhance)

	func _on_unequip() -> void:
		var slot := _slot_of_selected()
		if member_id == "" or slot == "":
			return
		GameState.unequip_item(member_id, slot)
		focus_slot = ""

	func _on_use() -> void:
		if selected_id == "" or member_id == "":
			return
		GameState.use_warehouse_item(member_id, selected_id)
