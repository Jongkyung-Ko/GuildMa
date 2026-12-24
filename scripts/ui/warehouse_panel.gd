extends RefCounted
class_name WarehousePanel

## Warehouse: bag on the left, scrollable guild list in the center, selected member actions on the right.

const SLOT_LABEL := {"weapon": "무기", "armor": "방어구", "accessory": "장신구"}
const DETAIL_FACE := {
	"lord": "res://assets/sprites/characters/party_detail/portrait_lord_aren.png",
	"tank": "res://assets/sprites/characters/party_detail/portrait_tank_garen.png",
	"dps": "res://assets/sprites/characters/party_detail/portrait_dps_risa.png",
	"healer": "res://assets/sprites/characters/party_detail/portrait_healer_seira.png",
	"mage": "res://assets/sprites/characters/party_detail/portrait_mage_kai.png",
}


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
	var _member_list: VBoxContainer
	var _member_scroll: ScrollContainer
	var _slot_row: HBoxContainer
	var _equip_btn: Button
	var _unequip_btn: Button
	var _use_btn: Button
	var _scroll: ScrollContainer
	var _short: bool = false
	var _member_scroll_y: int = 0
	var _refreshing: bool = false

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
		var win := DisplayServer.window_get_size()
		var short := win.x <= 960 or win.y <= 480
		if short != _short:
			_short = short
			_rebuild_layout()

	func _rebuild_layout() -> void:
		if _member_scroll != null and is_instance_valid(_member_scroll):
			_member_scroll_y = _member_scroll.scroll_vertical
		for c in get_children():
			c.free()
		var body := HBoxContainer.new()
		body.set_anchors_preset(PRESET_FULL_RECT)
		body.add_theme_constant_override("separation", 8 if _short else 10)
		add_child(body)
		body.add_child(_build_grid_panel())
		body.add_child(_build_member_panel())
		body.add_child(_build_detail_panel())
		_refresh()
		call_deferred("_restore_member_scroll")

	func _restore_member_scroll() -> void:
		if _member_scroll != null and is_instance_valid(_member_scroll):
			_member_scroll.scroll_vertical = _member_scroll_y

	func _build_grid_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_stretch_ratio = 1.05
		panel.custom_minimum_size = Vector2(132 if _short else 200, 0)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("창고", 16 if _short else 18, UIStyle.GOLD_BRIGHT))
		var hint := UIStyle.label("아이템을 고른 뒤 길드원에게 장착하거나 사용합니다.", 11 if _short else 12, UIStyle.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(hint)
		var scroll := ScrollContainer.new()
		scroll.name = "WarehouseGridScroll"
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(scroll)
		_scroll = scroll
		_grid = GridContainer.new()
		_grid.columns = 2 if _short else 3
		_grid.add_theme_constant_override("h_separation", 6)
		_grid.add_theme_constant_override("v_separation", 6)
		_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_grid)
		return panel

	func _build_member_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(true))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_stretch_ratio = 1.45 if _short else 1.2
		panel.custom_minimum_size = Vector2(236 if _short else 250, 0)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("길드원", 16 if _short else 18, UIStyle.GOLD_BRIGHT))
		vb.add_child(UIStyle.label("스크롤해서 고르세요.", 11, UIStyle.TEXT_DIM))
		_member_scroll = ScrollContainer.new()
		_member_scroll.name = "WarehouseMemberScroll"
		_member_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_member_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_member_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		vb.add_child(_member_scroll)
		_member_list = VBoxContainer.new()
		_member_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_member_list.add_theme_constant_override("separation", 6)
		_member_scroll.add_child(_member_list)
		return panel

	func _build_detail_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.custom_minimum_size = Vector2(156 if _short else 230, 0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_stretch_ratio = 0.95
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)
		vb.add_child(UIStyle.label("상세 정보", 16, UIStyle.GOLD_BRIGHT))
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
		b.custom_minimum_size = Vector2(0, 32 if _short else 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.apply_button(b)
		return b

	func _refresh() -> void:
		if _grid == null or _refreshing:
			return
		_refreshing = true
		if _member_scroll != null and is_instance_valid(_member_scroll):
			_member_scroll_y = _member_scroll.scroll_vertical
		_ensure_selection()
		_populate_members()
		_populate_slots()
		_populate_grid()
		_populate_detail()
		_refreshing = false
		call_deferred("_restore_member_scroll")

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

	func _populate_members() -> void:
		if _member_list == null:
			return
		for c in _member_list.get_children():
			_member_list.remove_child(c)
			c.queue_free()
		for m in GameState.members:
			if typeof(m) == TYPE_DICTIONARY:
				_member_list.add_child(_member_row(m))

	func _member_row(member: Dictionary) -> Control:
		var mid := str(member.get("id", ""))
		var selected := mid == member_id
		var btn := Button.new()
		btn.name = "WarehouseMember_%s" % mid
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 78 if _short else 68)
		btn.clip_contents = false
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.apply_button(btn)
		if selected:
			btn.add_theme_stylebox_override("normal", UIStyle.button_pressed())
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		row.set_anchors_preset(PRESET_FULL_RECT)
		row.offset_left = 4
		row.offset_right = -4
		btn.add_child(row)
		row.add_child(_face(member, 36 if _short else 48))
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vb.custom_minimum_size = Vector2(72 if _short else 64, 0)
		vb.add_theme_constant_override("separation", 1)
		row.add_child(vb)
		var name_lbl := UIStyle.label(str(member.get("name", mid)), 13 if _short else 14, UIStyle.GOLD_BRIGHT)
		name_lbl.clip_text = false
		vb.add_child(name_lbl)
		var job := UIStyle.job_name(str(member.get("job", "")))
		if bool(member.get("injured", false)):
			job += " · 부상"
		vb.add_child(UIStyle.label(job, 10 if _short else 11, UIStyle.TEXT_DIM))
		var gear := HBoxContainer.new()
		gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gear.add_theme_constant_override("separation", 3)
		var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			gear.add_child(_mini_icon(eq, slot, 24 if _short else 28))
		if _short:
			vb.add_child(gear)
		else:
			gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(gear)
		var id_copy := mid
		btn.pressed.connect(func():
			member_id = id_copy
			GameState.selected_guild_member_id = id_copy
			focus_slot = ""
			call_deferred("_refresh")
		)
		return btn

	func _populate_slots() -> void:
		for c in _slot_row.get_children():
			_slot_row.remove_child(c)
			c.queue_free()
		var member := GameState.get_member_by_id(member_id)
		var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			var entry := _equip_entry(eq.get(slot, ""))
			var iid := str(entry.get("id", ""))
			var btn := Button.new()
			btn.name = "WarehouseSlot_%s" % slot
			btn.custom_minimum_size = Vector2(0, 44 if _short else 56)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIStyle.apply_button(btn)
			if iid == "":
				btn.text = str(SLOT_LABEL[slot])
			else:
				var item := GameState.get_item(iid)
				btn.text = ""
				btn.icon = ItemUI.load_icon(item)
				btn.expand_icon = true
				btn.tooltip_text = "%s · %s" % [str(SLOT_LABEL[slot]), str(item.get("name", iid))]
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
		var slot := str(item.get("slot", ""))
		var free := GameState.available_equip_qty(id, enhance) if slot != "" else qty
		var sub := ("여유 %d" % free) if slot != "" else ""
		var cell := ItemUI.make_item_card(item, {
			"enhance": enhance,
			"selected": selected_id == id and selected_enhance == enhance,
			"price_text": "x%d" % qty,
			"sub_text": sub,
			"show_rarity": false,
			"gold_border": true,
			"icon_size": 36 if _short else 42,
			"min_w": 0,
			"min_h": 78 if _short else 86,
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
		var member := GameState.get_member_by_id(member_id)
		if not member.is_empty():
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 8)
			head.add_child(_face(member, 48 if _short else 64))
			var who := VBoxContainer.new()
			who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			who.add_theme_constant_override("separation", 0)
			who.add_child(UIStyle.label(str(member.get("name", "")), 14 if _short else 16, UIStyle.GOLD_BRIGHT))
			who.add_child(UIStyle.label(UIStyle.job_name(str(member.get("job", ""))), 11, UIStyle.TEXT_DIM))
			head.add_child(who)
			_detail_body.add_child(head)
		if selected_id == "":
			_detail_body.add_child(UIStyle.label("아이템을 선택하세요.", 13, UIStyle.TEXT_DIM))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var enh := (" +%d" % selected_enhance) if selected_enhance > 0 else ""
		_detail_body.add_child(UIStyle.label("선택한 아이템", 11, UIStyle.TEXT_DIM))
		var title := UIStyle.label("%s%s" % [str(item.get("name", selected_id)), enh], 14 if _short else 16, UIStyle.GOLD_BRIGHT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(title)
		var desc := UIStyle.label(str(item.get("desc", "")), 12, UIStyle.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(desc)
		for line in ItemUI.stats_lines(item, selected_enhance):
			var stat := UIStyle.label(str(line), 12, UIStyle.OK)
			stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail_body.add_child(stat)
		var owned := GameState.inventory_qty(selected_id, selected_enhance)
		_detail_body.add_child(UIStyle.label("보유 %d" % owned, 12, UIStyle.TEXT_DIM))
		var slot := str(item.get("slot", ""))
		var worn_here := _member_wears(member_id, selected_id, selected_enhance)
		if slot != "":
			var free := GameState.available_equip_qty(selected_id, selected_enhance)
			_detail_body.add_child(UIStyle.label("장착 가능 %d" % free, 12, UIStyle.TEXT_DIM))
			var prev: Dictionary = GameState.preview_equip_combat_power(member_id, selected_id, selected_enhance)
			if not prev.is_empty():
				var delta := int(prev.get("delta", 0))
				var delta_txt := ("+%d" % delta) if delta >= 0 else str(delta)
				_detail_body.add_child(UIStyle.label(
					"장착 시 CP %s (%s)" % [GameState.format_combat_power(int(prev.get("after_cp", 0))), delta_txt],
					12,
					UIStyle.GOLD_BRIGHT
				))
			_equip_btn.disabled = member_id == "" or worn_here or free <= 0
			if free <= 0 and not worn_here:
				_detail_body.add_child(UIStyle.label("남은 수량이 없어 다른 길드원에게 줄 수 없습니다.", 11, UIStyle.DANGER))
			_unequip_btn.disabled = not worn_here and focus_slot == ""
			if focus_slot != "":
				var worn := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
				_unequip_btn.disabled = str(worn.get("id", "")) == ""
		elif str(item.get("category", "")) == "consumable":
			if bool(item.get("grade_up", false)):
				_use_btn.disabled = member_id == "" or owned <= 0
			else:
				_detail_body.add_child(UIStyle.label("이 소모품은 전투 중에 사용합니다.", 12, UIStyle.TEXT_DIM))
				_use_btn.disabled = false
		if focus_slot != "" and slot == "":
			var worn2 := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
			_unequip_btn.disabled = str(worn2.get("id", "")) == ""
		_detail_body.add_child(UIStyle.label("한 장비는 한 명의 길드원만 착용합니다.", 11, UIStyle.TEXT_DIM))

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

	func _mini_icon(eq: Dictionary, slot: String, size: float) -> Control:
		var entry := _equip_entry(eq.get(slot, ""))
		var iid := str(entry.get("id", ""))
		if iid == "":
			var empty := ColorRect.new()
			empty.custom_minimum_size = Vector2(size, size)
			empty.color = Color(0.08, 0.07, 0.08, 1)
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return empty
		var item := GameState.get_item(iid)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(size, size)
		icon.texture = ItemUI.load_icon(item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return icon

	func _face(member: Dictionary, size: float) -> Control:
		var host_face := Control.new()
		host_face.custom_minimum_size = Vector2(size, size)
		host_face.clip_contents = true
		host_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tr := TextureRect.new()
		tr.texture = _portrait(member)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.set_anchors_preset(PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host_face.add_child(tr)
		return host_face

	func _portrait(member: Dictionary) -> Texture2D:
		var custom := str(member.get("portrait", ""))
		if custom != "" and ResourceLoader.exists(custom):
			return load(custom) as Texture2D
		var job := str(member.get("job", "lord"))
		var detail := str(DETAIL_FACE.get(job, ""))
		if detail != "" and ResourceLoader.exists(detail):
			return load(detail) as Texture2D
		var path := "res://assets/sprites/characters/portrait_%s.png" % job
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
		return load("res://assets/sprites/characters/portrait_lord.png") as Texture2D
