extends RefCounted
class_name BlacksmithPanel

const I18n = preload("res://scripts/core/i18n.gd")
const NPC_LINES := [
	"SMITH_WHAT_SHALL_WE_ENHANCE_TODAY",
	"SMITH_WHEN_THE_HAMMER_RINGS_STRENGTH_SINKS",
	"SMITH_DONT_LOSE_HEART_IF_IT_FAILS",
	"SMITH_SET_A_GEM_AND_A_NEW",
	"SMITH_A_FINE_FIT_GO_TEST_IT",
]


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		c.free()
	var root := BlacksmithPanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class BlacksmithPanelRoot extends Control:
	var host: Node
	var selected_id: String = ""
	var selected_enhance: int = 0
	var selected_sockets: Array = []
	var selected_gem_id: String = ""
	var selected_socket_slot: int = 0
	var mode: String = "enhance" ## enhance | socket
	var _equip_grid: GridContainer
	var _detail: VBoxContainer
	var _dialogue: Label
	var _feedback: Label
	var _furnace_glow: ColorRect
	var _spark_layer: Control
	var _hammer: Label
	var _compact: bool = false
	var _busy: bool = false
	var _glow_tween: Tween
	var _tab_enhance: Button
	var _tab_socket: Button
	var _socket_layout_w: float = 0.0
	var _socket_syncing: bool = false

	func build() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		GameState.state_changed.connect(_refresh)
		tree_exiting.connect(_stop_glow)
		_rebuild_layout()
		resized.connect(_on_resized)
		_on_resized()

	func _stop_glow() -> void:
		if _glow_tween and _glow_tween.is_valid():
			_glow_tween.kill()
			_glow_tween = null

	func _on_resized() -> void:
		var compact := size.x > 0 and (size.x < 720 or size.y > size.x or size.y < 480)
		if compact != _compact:
			_compact = compact
			_rebuild_layout()

	func _rebuild_layout() -> void:
		for c in get_children():
			c.free()
		var scroll := ScrollContainer.new()
		scroll.set_anchors_preset(PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(scroll)
		var body: Control = VBoxContainer.new() if _compact else HBoxContainer.new()
		body.add_theme_constant_override("separation", 10)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		body.add_child(_build_npc())
		body.add_child(_build_enhance_stage())
		body.add_child(_build_inventory())
		_refresh()

	func _build_npc() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		var npc_w := 0.0 if _compact else (280.0 if _short_window() else 220.0)
		panel.custom_minimum_size = Vector2(npc_w, 0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact else Control.SIZE_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		vb.add_child(UIStyle.label(tr("COMMON_BLACKSMITH"), 18, UIStyle.GOLD_BRIGHT))

		var stage := Control.new()
		stage.custom_minimum_size = Vector2(0, 130 if _compact else 230)
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(stage)

		var bg := TextureRect.new()
		bg.texture = load("res://assets/backgrounds/smith_interior.png")
		bg.set_anchors_preset(PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		stage.add_child(bg)

		_furnace_glow = ColorRect.new()
		_furnace_glow.color = Color(1.0, 0.45, 0.1, 0.0)
		_furnace_glow.set_anchors_preset(PRESET_FULL_RECT)
		_furnace_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(_furnace_glow)

		_spark_layer = Control.new()
		_spark_layer.set_anchors_preset(PRESET_FULL_RECT)
		_spark_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(_spark_layer)

		_hammer = UIStyle.label(tr("SMITH_CLANG"), 22, UIStyle.GOLD_BRIGHT)
		_hammer.visible = false
		_hammer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hammer.set_anchors_preset(PRESET_CENTER)
		_hammer.offset_left = -40
		_hammer.offset_top = -18
		_hammer.offset_right = 40
		_hammer.offset_bottom = 18
		stage.add_child(_hammer)

		if _glow_tween and _glow_tween.is_valid():
			_glow_tween.kill()
		_glow_tween = create_tween()
		_glow_tween.set_loops(40)
		_glow_tween.tween_property(_furnace_glow, "color:a", 0.28, 1.0)
		_glow_tween.tween_property(_furnace_glow, "color:a", 0.08, 1.0)

		_dialogue = UIStyle.label(NPC_LINES[0], 13, UIStyle.TEXT)
		_dialogue.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if I18n.current() == "ko" else TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_dialogue)
		## Short landscape scales the canvas down and the forge column is narrow.
		## Keep the rules copy bright, and wrap it on character boundaries.
		var short_guide := _short_window()
		var rule := str(GameState.enhance_cfg().get("failure_rule", "keep"))
		var guide_text := (
			tr("SMITH_ENHANCING_AND_SOCKETING_ARE_SEPARATE_ON") % I18n.a([rule, GameState.socket_gold_cost])
			if short_guide
			else tr("SMITH_ENHANCING_STATS_AND_GEM_SOCKETING_BATTLE") % I18n.a([rule, GameState.socket_gold_cost])
		)
		var guide := UIStyle.label(
			guide_text,
			13 if short_guide else 12,
			UIStyle.TEXT if short_guide else UIStyle.TEXT_DIM
		)
		guide.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if I18n.current() == "ko" else TextServer.AUTOWRAP_WORD_SMART
		guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(guide)
		return panel

	func _build_enhance_stage() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_stretch_ratio = 1.4
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 8)
		panel.add_child(wrap)

		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 8)
		wrap.add_child(tabs)
		_tab_enhance = Button.new()
		_tab_enhance.text = tr("SMITH_TAB_ENHANCE")
		_tab_enhance.custom_minimum_size = Vector2(100, 36)
		UIStyle.apply_button(_tab_enhance)
		_tab_enhance.pressed.connect(func():
			mode = "enhance"
			_refresh()
		)
		tabs.add_child(_tab_enhance)
		_tab_socket = Button.new()
		_tab_socket.text = tr("SMITH_SOCKET_GEM")
		_tab_socket.custom_minimum_size = Vector2(140, 36)
		UIStyle.apply_button(_tab_socket)
		_tab_socket.pressed.connect(func():
			mode = "socket"
			_dialogue.text = NPC_LINES[3]
			_refresh()
		)
		tabs.add_child(_tab_socket)

		_detail = VBoxContainer.new()
		_detail.add_theme_constant_override("separation", 8)
		_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_child(_detail)
		return panel

	func _build_inventory() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(true))
		panel.custom_minimum_size = Vector2(240 if not _compact else 0, 0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact else Control.SIZE_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		vb.add_child(UIStyle.label(tr("SMITH_GEAR_LIST"), 16, UIStyle.GOLD_BRIGHT))
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size = Vector2(0, 250)
		vb.add_child(scroll)
		_equip_grid = GridContainer.new()
		_equip_grid.columns = 2
		_equip_grid.add_theme_constant_override("h_separation", 8)
		_equip_grid.add_theme_constant_override("v_separation", 8)
		scroll.add_child(_equip_grid)
		_feedback = UIStyle.label("", 13, UIStyle.OK)
		_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_feedback)
		return panel

	func _refresh() -> void:
		if _equip_grid == null or _busy:
			return
		_ensure_selection()
		_populate_inventory()
		_populate_detail()
		_style_tabs()

	func _style_tabs() -> void:
		if _tab_enhance:
			_tab_enhance.disabled = mode == "enhance"
			_tab_enhance.modulate = Color(1.15, 1.05, 0.7) if mode == "enhance" else Color(1, 1, 1)
		if _tab_socket:
			_tab_socket.disabled = mode == "socket"
			_tab_socket.modulate = Color(1.15, 1.05, 0.7) if mode == "socket" else Color(1, 1, 1)

	func _ensure_selection() -> void:
		if selected_id != "" and GameState.inventory_qty(selected_id, selected_enhance, selected_sockets if not selected_sockets.is_empty() else null) > 0:
			return
		if selected_id != "" and GameState.inventory_qty(selected_id, selected_enhance) > 0:
			# Refresh sockets from inventory.
			for e in GameState.inventory:
				if str(e.get("id", "")) == selected_id and int(e.get("enhance", 0)) == selected_enhance:
					selected_sockets = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
					return
		selected_id = ""
		selected_enhance = 0
		selected_sockets = []
		for e in GameState.inventory:
			var iid := str(e.get("id", ""))
			if GameState.can_enhance_item(iid):
				selected_id = iid
				selected_enhance = int(e.get("enhance", 0))
				selected_sockets = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
				return

	func _socket_badge(sockets: Array) -> String:
		var filled := 0
		for s in sockets:
			if str(s) != "":
				filled += 1
		if sockets.is_empty():
			return ""
		return "◆%d/%d" % [filled, sockets.size()]

	func _populate_inventory() -> void:
		for c in _equip_grid.get_children():
			c.free()
		var any := false
		for e in GameState.inventory:
			var iid := str(e.get("id", ""))
			if not GameState.can_enhance_item(iid):
				continue
			var item := GameState.get_item(iid)
			if item.is_empty():
				continue
			any = true
			var enh := int(e.get("enhance", 0))
			var socks: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
			socks = GameState.ensure_socket_array(iid, enh, socks)
			var selected := selected_id == iid and selected_enhance == enh and GameState.sockets_equal(selected_sockets, socks)
			var badge := _socket_badge(socks)
			var cell := ItemUI.make_item_card(item, {
				"enhance": enh,
				"selected": selected,
				"price_text": "+%d" % enh,
				"sub_text": ("x%d %s" % I18n.a([int(e.get("qty", 0)), badge])).strip_edges(),
				"icon_size": 60 if _compact else 68,
				"min_w": 100,
				"min_h": 132,
			})
			var id_copy := iid
			var enh_copy := enh
			var sock_copy: Array = socks.duplicate()
			cell.pressed.connect(func():
				selected_id = id_copy
				selected_enhance = enh_copy
				selected_sockets = sock_copy
				selected_socket_slot = 0
				_refresh()
			)
			_equip_grid.add_child(cell)
		if not any:
			_equip_grid.add_child(UIStyle.label(tr("SMITH_BUY_A_WEAPON_OR_ARMOR_TO"), 12, UIStyle.TEXT_DIM))

	func _populate_detail() -> void:
		for c in _detail.get_children():
			c.free()
		if mode == "socket":
			_populate_socket_detail()
		else:
			_populate_enhance_detail()

	func _populate_enhance_detail() -> void:
		_detail.add_child(UIStyle.label(tr("SMITH_ENHANCE_GEAR"), 20, UIStyle.GOLD_BRIGHT))
		if selected_id == "":
			_detail.add_child(UIStyle.label(tr("SMITH_CHOOSE_GEAR_ON_THE_RIGHT"), 13, UIStyle.TEXT_DIM))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var cur := selected_enhance
		var nxt := mini(cur + 1, GameState.enhance_max_level())
		var maxed := cur >= GameState.enhance_max_level()

		var compare := HBoxContainer.new()
		compare.alignment = BoxContainer.ALIGNMENT_CENTER
		compare.add_theme_constant_override("separation", 16)
		_detail.add_child(compare)
		var left := VBoxContainer.new()
		left.add_child(ItemUI.make_icon_frame(item, 88 if not _compact else 72, cur, true))
		left.add_child(UIStyle.label(tr("SMITH_NOW") % cur, 15, UIStyle.GOLD_BRIGHT))
		compare.add_child(left)
		compare.add_child(UIStyle.label(">>>", 24, UIStyle.GOLD_BRIGHT))
		var right := VBoxContainer.new()
		right.add_child(ItemUI.make_icon_frame(item, 88 if not _compact else 72, nxt, false))
		right.add_child(UIStyle.label(tr("COMMON_ENHANCE") % nxt, 15, Color(1.0, 0.55, 0.2)))
		compare.add_child(right)

		_detail.add_child(UIStyle.label(str(item.get("name")), 16, UIStyle.GOLD_BRIGHT))
		_detail.add_child(UIStyle.label("%s · %s" % I18n.a([
			ItemUI.rarity_label(str(item.get("rarity", "common"))),
			ItemUI.category_label(str(item.get("category"))),
		]), 12, ItemUI.rarity_color(str(item.get("rarity", "common")))))
		_detail.add_child(UIStyle.label(_socket_line(item), 12, UIStyle.TEXT_DIM))

		if maxed:
			_detail.add_child(UIStyle.label(tr("SMITH_MAXIMUM_ENHANCEMENT_REACHED"), 14, UIStyle.GOLD_BRIGHT))
			return

		_detail.add_child(UIStyle.label(tr("SMITH_STAT_CHANGES"), 14, UIStyle.TEXT_DIM))
		for entry in ItemUI.stat_delta_lines(item, cur, nxt):
			var col := UIStyle.OK if bool(entry.get("positive", true)) else UIStyle.DANGER
			_detail.add_child(UIStyle.label(str(entry.get("text")), 14, col))

		var gold_cost := GameState.enhance_gold_cost(cur)
		var rate := GameState.enhance_success_rate(cur)
		var cost_panel := PanelContainer.new()
		cost_panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false, Color(0.55, 0.4, 0.18)))
		var cost_vb := VBoxContainer.new()
		cost_vb.add_theme_constant_override("separation", 6)
		cost_panel.add_child(cost_vb)
		cost_vb.add_child(UIStyle.label(tr("SMITH_SUCCESS_RATE") % rate, 16, UIStyle.GOLD_BRIGHT))
		cost_vb.add_child(UIStyle.label(tr("SMITH_COST_G") % gold_cost, 14))
		var mats := GameState.enhance_materials_for(cur)
		for m in mats:
			var mid := str(m.get("id", ""))
			var need: int = int(m.get("qty", 1))
			var have := GameState.inventory_qty(mid)
			var mat_item := GameState.get_item(mid)
			var label_txt := "%s  %d / %d" % I18n.a([mat_item.get("name", mid), have, need])
			var col2 := UIStyle.OK if have >= need else UIStyle.DANGER
			if have < need and m.has("alt_id"):
				var alt := str(m.get("alt_id"))
				var alt_need := int(m.get("alt_qty", need))
				var alt_have := GameState.inventory_qty(alt)
				var alt_item := GameState.get_item(alt)
				label_txt += tr("SMITH_OR") % I18n.a([alt_item.get("name", alt), alt_have, alt_need])
				if alt_have >= alt_need:
					col2 = UIStyle.OK
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(ItemUI.make_icon_frame(mat_item if not mat_item.is_empty() else {"id": mid, "rarity": "common"}, 40))
			row.add_child(UIStyle.label(label_txt, 13, col2))
			cost_vb.add_child(row)
		_detail.add_child(cost_panel)

		var btn := Button.new()
		btn.text = tr("SMITH_ENHANCE") % [cur, nxt]
		btn.custom_minimum_size = Vector2(0, 54)
		btn.disabled = _busy
		UIStyle.apply_button(btn)
		btn.pressed.connect(_on_enhance_pressed)
		_detail.add_child(btn)

	func _socket_line(item: Dictionary) -> String:
		var slots := GameState.socket_slot_count(selected_id, selected_enhance)
		var socks := GameState.ensure_socket_array(selected_id, selected_enhance, selected_sockets)
		if slots <= 0:
			return tr("SMITH_NO_GEM_SOCKETS_NEEDS_UNCOMMON_OR")
		var parts: PackedStringArray = PackedStringArray()
		for i in socks.size():
			var gid := str(socks[i])
			if gid == "":
				parts.append(tr("SMITH_EMPTY") % (i + 1))
			else:
				var gem := GameState.get_socket_gem(gid)
				parts.append("[%d] %s" % I18n.a([i + 1, gem.get("name", gid)]))
		return tr("SMITH_SOCKETS") + " · ".join(parts)

	func _populate_socket_detail() -> void:
		var short_screen := _short_window()
		## 844×390 scales the 720p canvas down, so keep the socket form short enough for two gem rows.
		_detail.add_theme_constant_override("separation", 4 if short_screen else 6)
		_detail.add_child(UIStyle.label(tr("SMITH_SOCKET_GEM"), 18 if short_screen else 20, UIStyle.GOLD_BRIGHT))
		_add_socket_action_row()
		if selected_id == "":
			_detail.add_child(UIStyle.label(tr("SMITH_CHOOSE_GEAR_ON_THE_RIGHT"), 13, UIStyle.TEXT_DIM))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var slots := GameState.socket_slot_count(selected_id, selected_enhance)
		var socks := GameState.ensure_socket_array(selected_id, selected_enhance, selected_sockets)
		selected_sockets = socks

		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8 if short_screen else 12)
		_detail.add_child(head)
		var icon_px := 44.0 if short_screen else (64.0 if _compact else 56.0)
		head.add_child(ItemUI.make_icon_frame(item, icon_px, selected_enhance, true))
		var meta := VBoxContainer.new()
		meta.add_theme_constant_override("separation", 1)
		meta.add_child(UIStyle.label("%s +%d" % I18n.a([item.get("name"), selected_enhance]), 15 if short_screen else 16, UIStyle.GOLD_BRIGHT))
		meta.add_child(UIStyle.label("%s · %s" % I18n.a([
			ItemUI.rarity_label(str(item.get("rarity", "common"))),
			ItemUI.category_label(str(item.get("category"))),
		]), 12, ItemUI.rarity_color(str(item.get("rarity", "common")))))
		meta.add_child(UIStyle.label(_socket_line(item), 12, UIStyle.TEXT_DIM))
		head.add_child(meta)

		if slots <= 0:
			_detail.add_child(UIStyle.label(tr("SMITH_THIS_GEAR_HAS_NO_GEM_SOCKETS"), 13, UIStyle.DANGER))
			return

		_detail.add_child(UIStyle.label(tr("SMITH_CHOOSE_SOCKET"), 13 if short_screen else 14, UIStyle.TEXT_DIM))
		var slot_row := HBoxContainer.new()
		slot_row.add_theme_constant_override("separation", 8)
		_detail.add_child(slot_row)
		for i in slots:
			var sb := Button.new()
			var gid := str(socks[i]) if i < socks.size() else ""
			var gem_name := tr("SMITH_EMPTY_2")
			if gid != "":
				gem_name = str(GameState.get_socket_gem(gid).get("name", gid))
			sb.text = "[%d] %s" % I18n.a([i + 1, gem_name])
			sb.custom_minimum_size = Vector2(110, 32 if short_screen else 36)
			UIStyle.apply_button(sb)
			if selected_socket_slot == i:
				sb.modulate = Color(1.2, 1.05, 0.6)
			var idx := i
			sb.pressed.connect(func():
				selected_socket_slot = idx
				_refresh()
			)
			slot_row.add_child(sb)

		var equip_slot := str(item.get("slot", "weapon"))
		_detail.add_child(UIStyle.label(tr("SMITH_YOUR_GEMS"), 13 if short_screen else 14, UIStyle.TEXT_DIM))
		var gem_scroll := ScrollContainer.new()
		gem_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gem_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		## Do not reserve a 280px list; that pushes cards through the panel frame on landscape.
		gem_scroll.custom_minimum_size = Vector2(0, 228 if short_screen else 206)
		gem_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_detail.add_child(gem_scroll)
		var gem_list := VBoxContainer.new()
		gem_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gem_list.add_theme_constant_override("separation", 6)
		gem_scroll.add_child(gem_list)
		## Width comes from the stage column allocation, not from a child that can grow.
		var row_w := _socket_available_width()
		_socket_layout_w = row_w
		gem_list.custom_minimum_size.x = row_w
		var any_gem := false
		## Two wide cards per row so the effect line stays readable and the row fills the column.
		var gem_px := 40.0 if short_screen else 48.0
		var tile_w := 220.0 if short_screen else 180.0
		var effect_size := 18 if short_screen else 14
		var cols := 2 if row_w >= tile_w * 2.0 + 8.0 else 1
		var row: HBoxContainer = null
		var col := 0
		for gem in GameState.list_socket_gems():
			var gid2 := str(gem.get("id", ""))
			var have := GameState.inventory_qty(gid2)
			if have <= 0:
				continue
			any_gem = true
			if row == null or col >= cols:
				row = HBoxContainer.new()
				row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_theme_constant_override("separation", 8)
				gem_list.add_child(row)
				col = 0
			var gitem := GameState.get_item(gid2)
			var selected := selected_gem_id == gid2
			var summary := GameState.gem_effect_summary(gid2, equip_slot)
			var card := ItemUI.make_gem_tile(gitem if not gitem.is_empty() else gem, {
				"selected": selected,
				"qty_text": "x%d" % have,
				"effect_text": summary,
				"gem_size": gem_px,
				"min_w": tile_w,
				"effect_size": effect_size,
				"name_size": 16 if short_screen else 14,
				"meta_size": 13 if short_screen else 12,
				"row_layout": true,
				"caption_h": 92.0 if short_screen else 86.0,
				"effect_h": 44.0 if short_screen else 36.0,
				"expand": true,
			})
			var gid_copy := gid2
			var hit := ItemUI.gem_tile_button(card)
			if hit:
				hit.pressed.connect(func():
					selected_gem_id = gid_copy
					_refresh()
				)
			row.add_child(card)
			col += 1
		if not any_gem:
			gem_list.add_child(UIStyle.label(tr("SMITH_YOU_HAVE_NO_GEMS_GET_THEM"), 12, UIStyle.TEXT_DIM))
		call_deferred("_sync_socket_width")

	func _on_enhance_pressed() -> void:
		if _busy or selected_id == "":
			return
		_busy = true
		await _play_enhance_vfx()
		var result: Dictionary = GameState.enhance_item(selected_id, selected_enhance, selected_sockets)
		_busy = false
		if bool(result.get("ok", false)):
			selected_enhance = int(result.get("new_enhance", selected_enhance))
			selected_sockets = result.get("sockets", selected_sockets) if typeof(result.get("sockets", [])) == TYPE_ARRAY else selected_sockets
			if bool(result.get("success", false)):
				_feedback.text = str(result.get("message", tr("COMMON_SUCCESS")))
				_feedback.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
				_dialogue.text = NPC_LINES[1]
				await _flash_result(Color(1.0, 0.85, 0.2, 0.55))
			else:
				_feedback.text = str(result.get("message", tr("COMMON_FAILURE")))
				_feedback.add_theme_color_override("font_color", UIStyle.DANGER)
				_dialogue.text = NPC_LINES[2]
				await _flash_result(Color(0.9, 0.2, 0.15, 0.55))
		else:
			_feedback.text = str(result.get("message", tr("COMMON_FAILURE")))
			_feedback.add_theme_color_override("font_color", UIStyle.DANGER)
		_refresh()

	func _on_socket_pressed() -> void:
		if _busy or selected_id == "" or selected_gem_id == "":
			return
		_busy = true
		await _play_enhance_vfx()
		var result: Dictionary = GameState.socket_gem_into_item(
			selected_id, selected_enhance, selected_sockets, selected_gem_id, selected_socket_slot
		)
		_busy = false
		if bool(result.get("ok", false)):
			selected_sockets = result.get("sockets", selected_sockets) if typeof(result.get("sockets", [])) == TYPE_ARRAY else selected_sockets
			_feedback.text = str(result.get("message", tr("SMITH_GEM_SOCKETED")))
			_feedback.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
			_dialogue.text = NPC_LINES[4]
			await _flash_result(Color(0.55, 0.75, 1.0, 0.55))
		else:
			_feedback.text = str(result.get("message", tr("SMITH_SOCKETING_FAILED")))
			_feedback.add_theme_color_override("font_color", UIStyle.DANGER)
		_refresh()

	func _add_socket_action_row() -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_detail.add_child(row)
		var btn := Button.new()
		btn.text = tr("SMITH_SOCKET_GEM")
		btn.custom_minimum_size = Vector2(0, 34 if _short_window() else (40 if _compact else 42))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = _busy or selected_id == "" or selected_gem_id == ""
		UIStyle.apply_button(btn)
		btn.pressed.connect(_on_socket_pressed)
		row.add_child(btn)
		if selected_gem_id != "" and selected_id != "":
			var item := GameState.get_item(selected_id)
			var preview := GameState.gem_effect_summary(selected_gem_id, str(item.get("slot", "weapon")))
			_detail.add_child(UIStyle.label(tr("SMITH_PREVIEW") % I18n.a(preview), 12 if _short_window() or _compact else 13, UIStyle.OK))
		_detail.add_child(UIStyle.label(tr("SMITH_COST_G_THE_OLD_GEM_IS") % GameState.socket_gold_cost, 11 if _compact else 12, UIStyle.TEXT_DIM))

	func _short_window() -> bool:
		var win := DisplayServer.window_get_size()
		return win.x <= 960 or win.y <= 480

	func _estimate_socket_width() -> float:
		if size.x < 80.0:
			return 320.0
		if _compact:
			return maxf(size.x - 28.0, 160.0)
		## NPC column, inventory column, HBox gaps, and panel padding.
		return maxf(size.x - 220.0 - 240.0 - 48.0, 180.0)

	func _socket_available_width() -> float:
		## Cap the gem list to the space left beside the NPC and inventory columns.
		## Measuring the stage after the list has grown feeds that growth back in and
		## shoves the right-hand item panel off the frame on every socket refresh.
		var cap := _estimate_socket_width()
		if _detail != null and _detail.get_parent() != null and _detail.get_parent().get_parent() is Control:
			var stage := _detail.get_parent().get_parent() as Control
			var body := stage.get_parent() as Control
			if body is HBoxContainer and body.size.x >= 120.0:
				var others := 0.0
				for child in body.get_children():
					if child == stage or not (child is Control):
						continue
					var col := child as Control
					others += maxf(col.custom_minimum_size.x, 0.0)
				var sep := float(body.get_theme_constant("separation")) * float(maxi(body.get_child_count() - 1, 0))
				var inner := size.x - others - sep - 24.0
				if inner >= 120.0:
					return minf(inner, cap) if cap >= 120.0 else inner
			if stage.size.x >= 120.0 and stage.size.x <= cap + 8.0:
				return minf(maxf(stage.size.x - 24.0, 120.0), cap)
		return cap

	func _sync_socket_width() -> void:
		if mode != "socket" or _detail == null or _socket_syncing:
			return
		var w := _socket_available_width()
		if absf(w - _socket_layout_w) <= 6.0:
			return
		_socket_syncing = true
		_refresh()
		_socket_syncing = false

	func _play_enhance_vfx() -> void:
		_hammer.visible = true
		_hammer.rotation = -0.4
		var tw := create_tween()
		tw.tween_property(_furnace_glow, "color:a", 0.55, 0.15)
		tw.parallel().tween_property(_hammer, "rotation", 0.55, 0.18)
		tw.tween_callback(func():
			if AudioManager:
				AudioManager.play_sfx("hammer", 1.0)
		)
		tw.tween_property(_hammer, "rotation", -0.2, 0.12)
		await tw.finished
		_spawn_sparks()
		await get_tree().create_timer(0.25).timeout
		_hammer.visible = false

	func _spawn_sparks() -> void:
		if _spark_layer == null:
			return
		for i in 12:
			var spark := ColorRect.new()
			spark.color = Color(1.0, 0.75 + randf() * 0.2, 0.2, 1.0)
			spark.size = Vector2(4, 4)
			spark.position = Vector2(80 + randf() * 60, 90 + randf() * 40)
			_spark_layer.add_child(spark)
			var tw := create_tween()
			var dest := spark.position + Vector2(randf_range(-40, 40), randf_range(-70, -20))
			tw.tween_property(spark, "position", dest, 0.35)
			tw.parallel().tween_property(spark, "color:a", 0.0, 0.35)
			tw.tween_callback(spark.queue_free)

	func _flash_result(color: Color) -> void:
		var flash := ColorRect.new()
		flash.color = color
		flash.set_anchors_preset(PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.45)
		tw.tween_callback(flash.queue_free)
		await tw.finished
