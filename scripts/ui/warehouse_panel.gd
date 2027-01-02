extends RefCounted
class_name WarehousePanel

## Warehouse: member faces across the top, large item icons, selected-item detail on the right.

const I18n = preload("res://scripts/core/i18n.gd")
const SLOT_LABEL := {"weapon": "COMMON_WEAPON", "armor": "COMMON_ARMOR", "accessory": "COMMON_ACCESSORY"}
const DETAIL_FACE := {
	"lord": "res://assets/sprites/characters/party_detail/portrait_lord_aren.png",
	"tank": "res://assets/sprites/characters/party_detail/portrait_tank_garen.png",
	"dps": "res://assets/sprites/characters/party_detail/portrait_dps_risa.png",
	"healer": "res://assets/sprites/characters/party_detail/portrait_healer_seira.png",
	"mage": "res://assets/sprites/characters/party_detail/portrait_mage_kai.png",
}
## Demo ratios from the approved 1280x720 mock.
## Member cards are larger than item tiles, and names sit above the cards.
const CARD_OF_TILE := 1.42
const WORN_OF_CARD := 0.24
const DETAIL_ICON_OF_TILE := 1.58
const SLOT_OF_TILE := 0.90
const BOTTOM_FACE_OF_TILE := 0.84
const COLS := 8
const FILTERS := ["all", "weapon", "armor", "accessory", "consumable", "material", "siege"]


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
	var selected_sockets: Array = []
	var member_id: String = ""
	var focus_slot: String = ""
	var category: String = "all"
	var _grid: GridContainer
	var _detail_body: VBoxContainer
	var _detail_panel: PanelContainer
	var _member_list: HBoxContainer
	var _member_scroll: ScrollContainer
	var _slot_row: HBoxContainer
	var _equip_btn: Button
	var _unequip_btn: Button
	var _use_btn: Button
	var _scroll: ScrollContainer
	var _bottom_face: Control
	var _bottom_name: Label
	var _member_scroll_x: int = 0
	var _grid_scroll_y: int = 0
	var _refreshing: bool = false
	var _fitting: bool = false
	var _fit_key: String = ""
	var _fitted_strip_w: float = 0.0
	var _tile: float = 88.0
	var _portrait: float = 80.0
	var _card_w: float = 118.0
	var _card_h: float = 114.0
	var _name_h: float = 18.0
	var _strip_h: float = 140.0
	var _worn: float = 28.0
	var _detail_w: float = 248.0
	var _detail_icon: float = 120.0
	var _bottom_face_sz: float = 76.0
	var _slot: float = 64.0
	var _hole: float = 26.0
	var _gap: int = 5
	var _hsep: int = 5
	var _cols: int = 8
	var _name_fs: int = 13
	var _body_fs: int = 13
	var _title_fs: int = 18
	var _filter_fs: int = 15
	var _filter_h: float = 34.0
	var _grid_center: CenterContainer
	var _filter_buttons: Dictionary = {}

	func build() -> void:
		name = "WarehousePanelRoot"
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip_contents = true
		if GameState.members.size() > 0:
			member_id = str(GameState.selected_guild_member_id)
			if member_id == "" or GameState.get_member_by_id(member_id).is_empty():
				member_id = str(GameState.members[0].get("id", ""))
		GameState.state_changed.connect(_refresh)
		_recompute_fit(Vector2(1280, 720))
		_rebuild_layout()
		resized.connect(_on_resized)
		call_deferred("_on_resized")

	func _viewport_size() -> Vector2:
		var vp := get_viewport()
		if vp != null:
			var r := vp.get_visible_rect().size
			if r.x > 40.0 and r.y > 40.0:
				return r
		return Vector2(1280, 720)

	func _compact_window() -> bool:
		var win := DisplayServer.window_get_size()
		return win.y > 0 and win.y < 520

	func _badge_fs() -> int:
		if _compact_window():
			return 18
		return 12 if _tile < 80.0 else 14

	func _fit_member_cards(strip_w: float) -> void:
		var sep := float(_gap + 2)
		var min_card := maxf(56.0, floorf(_tile * 1.28))
		var fitted := min_card
		var n := 1
		while n <= 16:
			var card := floorf((strip_w - sep * float(n - 1)) / float(n))
			if card < min_card:
				break
			fitted = card
			n += 1
		_card_w = fitted
		_card_h = maxf(58.0, _card_w + 6.0)
		_portrait = maxf(42.0, _card_w - 8.0)
		_worn = maxf(14.0, floorf(_card_w * WORN_OF_CARD))
		_strip_h = _name_h + _card_h + 8.0
		_fitted_strip_w = strip_w

	func _snap_member_scroll() -> void:
		if _member_scroll == null or not is_instance_valid(_member_scroll):
			return
		var pitch := _card_w + float(_gap + 2)
		if pitch < 8.0:
			return
		var snapped := int(round(float(_member_scroll.scroll_horizontal) / pitch) * pitch)
		_member_scroll.scroll_horizontal = snapped
		_member_scroll_x = snapped

	func _panel_size() -> Vector2:
		if size.x > 80.0 and size.y > 80.0:
			return size
		var vp := _viewport_size()
		# Facility main host sits right of the nav and under the HUD.
		return Vector2(maxf(320.0, vp.x - 232.0), maxf(240.0, vp.y - 136.0))

	func _recompute_fit(panel: Vector2) -> void:
		var short := panel.y < 500.0
		_gap = 4 if short else 6
		_hsep = _gap
		_cols = COLS
		_name_fs = 14 if short else 15
		_name_h = 18.0 if short else 20.0
		_filter_h = 34.0 if short else 42.0
		_filter_fs = 16 if short else 19
		# Wide expanded canvases get a wider detail column so the item grid
		# does not open huge gaps between the eight tiles.
		var detail_frac := 0.246 if panel.x < 1180.0 else 0.28
		_detail_w = clampf(panel.x * detail_frac, 196.0 if short else 248.0, 300.0 if panel.x < 1180.0 else 380.0)
		var grid_w := maxf(160.0, panel.x - _detail_w - float(_gap) - 18.0)
		var rows_want := 3.0 if short else 4.0
		var tile := 86.0
		for _i in 8:
			_card_w = maxf(56.0, floorf(tile * CARD_OF_TILE))
			_card_h = maxf(58.0, _card_w + 6.0)
			_portrait = maxf(42.0, _card_w - 8.0)
			_worn = maxf(14.0, floorf(_card_w * WORN_OF_CARD))
			_strip_h = _name_h + _card_h + 8.0
			_bottom_face_sz = maxf(36.0, floorf(tile * BOTTOM_FACE_OF_TILE))
			_slot = maxf(32.0, floorf(tile * SLOT_OF_TILE))
			var bottom_h := maxf(_bottom_face_sz, _slot) + 8.0
			var grid_h := panel.y - (_strip_h + 10.0) - (_filter_h + 4.0) - bottom_h - float(_gap) * 3.0 - 2.0
			var tile_h: float = floorf((grid_h - 16.0 - float(_gap) * (rows_want - 1.0)) / rows_want)
			var tile_w: float = floorf((grid_w - float(_gap) * float(COLS - 1)) / float(COLS))
			tile = minf(tile_w, tile_h)
			tile = clampf(tile, 44.0 if short else 62.0, 104.0)
		_tile = tile
		_cols = COLS
		_fit_member_cards(grid_w)
		var spread := int(floor((grid_w - _tile * float(COLS)) / float(COLS - 1)))
		# Eight columns fill the inventory row, including the wider canvas used
		# by a short landscape window.
		_hsep = maxi(_gap, spread)
		_detail_icon = clampf(floorf(_tile * DETAIL_ICON_OF_TILE), 56.0, 148.0)
		_bottom_face_sz = maxf(36.0, floorf(_tile * BOTTOM_FACE_OF_TILE))
		_slot = maxf(32.0, floorf(_tile * SLOT_OF_TILE))
		_hole = maxf(18.0, floorf(_tile * 0.34))
		_name_fs = 14 if short else (15 if _tile < 74.0 else 16)
		_body_fs = 15 if _detail_w >= 250.0 else 13
		_title_fs = 22 if _detail_w >= 250.0 else 17
		_fit_key = "%d:%d:%d:%d:%d:%d:%d:%d" % [int(panel.x), int(panel.y), int(_tile), int(_card_w), _hsep, int(_detail_w), _badge_fs(), int(_filter_h)]

	func _on_resized() -> void:
		if _fitting:
			return
		var panel := _panel_size()
		var prev := _fit_key
		_recompute_fit(panel)
		if _fit_key != prev:
			_fitting = true
			_rebuild_layout()
			_fitting = false
		else:
			_apply_tile_sizes()

	func _rebuild_layout() -> void:
		_remember_scroll()
		for c in get_children():
			c.free()
		var root := VBoxContainer.new()
		root.set_anchors_preset(PRESET_FULL_RECT)
		root.add_theme_constant_override("separation", _gap)
		add_child(root)

		var mid := HBoxContainer.new()
		mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_theme_constant_override("separation", _gap)
		root.add_child(mid)

		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", _gap)
		mid.add_child(left)
		left.add_child(_build_member_strip())
		left.add_child(_build_filter_row())
		left.add_child(_build_grid_panel())
		mid.add_child(_build_detail_panel())
		root.add_child(_build_bottom_bar())
		_refresh()
		call_deferred("_restore_scroll")
		call_deferred("_apply_tile_sizes")

	func _remember_scroll() -> void:
		if _member_scroll != null and is_instance_valid(_member_scroll):
			_member_scroll_x = _member_scroll.scroll_horizontal
		if _scroll != null and is_instance_valid(_scroll):
			_grid_scroll_y = _scroll.scroll_vertical

	func _restore_scroll() -> void:
		if _member_scroll != null and is_instance_valid(_member_scroll):
			_member_scroll.scroll_horizontal = _member_scroll_x
			_snap_member_scroll()
		if _scroll != null and is_instance_valid(_scroll):
			_scroll.scroll_vertical = _grid_scroll_y

	func _build_member_strip() -> Control:
		var panel := PanelContainer.new()
		panel.name = "WarehouseMemberPanel"
		panel.add_theme_stylebox_override("panel", _panel_style(false))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size = Vector2(0, _strip_h + 10.0)
		_member_scroll = ScrollContainer.new()
		_member_scroll.name = "WarehouseMemberScroll"
		_member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		_member_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_member_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_member_scroll.custom_minimum_size = Vector2(0, _strip_h)
		_member_scroll.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and not ev.pressed:
				call_deferred("_snap_member_scroll")
		)
		_member_list = HBoxContainer.new()
		_member_list.add_theme_constant_override("separation", _gap + 2)
		_member_list.alignment = BoxContainer.ALIGNMENT_BEGIN
		_member_scroll.add_child(_member_list)
		panel.add_child(_member_scroll)
		return panel

	func _build_filter_row() -> Control:
		var row := HBoxContainer.new()
		row.name = "WarehouseCategoryRow"
		row.add_theme_constant_override("separation", 6 if _filter_h < 36.0 else 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, _filter_h)
		_filter_buttons.clear()
		for cat in FILTERS:
			var cat_id := str(cat)
			var btn := Button.new()
			btn.name = "WarehouseCat_%s" % cat_id
			btn.text = ItemUI.category_label(cat_id)
			btn.focus_mode = Control.FOCUS_NONE
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, _filter_h)
			btn.clip_text = false
			UIStyle.apply_button(btn)
			btn.custom_minimum_size = Vector2(0, _filter_h)
			btn.add_theme_font_size_override("font_size", _filter_fs)
			var picked := cat_id
			btn.pressed.connect(func():
				_set_category(picked)
			)
			_filter_buttons[cat_id] = btn
			row.add_child(btn)
		_paint_filters()
		return row

	func _filter_style(selected: bool) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.72, 0.54, 0.22, 1) if selected else Color(0.07, 0.07, 0.11, 1)
		s.border_color = Color(0.86, 0.68, 0.30, 1) if selected else Color(0.62, 0.48, 0.22, 1)
		s.set_border_width_all(2)
		s.set_corner_radius_all(10)
		s.content_margin_left = 4
		s.content_margin_right = 4
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		return s

	func _paint_filters() -> void:
		for cat in _filter_buttons.keys():
			var btn: Button = _filter_buttons[cat]
			if btn == null or not is_instance_valid(btn):
				continue
			var on := str(cat) == category
			var style := _filter_style(on)
			btn.add_theme_stylebox_override("normal", style)
			btn.add_theme_stylebox_override("hover", _filter_style(true) if on else style)
			btn.add_theme_stylebox_override("pressed", _filter_style(true))
			btn.add_theme_stylebox_override("focus", style)
			btn.add_theme_color_override("font_color", Color(0.12, 0.08, 0.03) if on else UIStyle.TEXT)
			btn.add_theme_color_override("font_hover_color", Color(0.12, 0.08, 0.03) if on else UIStyle.GOLD_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color(0.12, 0.08, 0.03))
			btn.add_theme_font_size_override("font_size", _filter_fs)

	func _set_category(cat: String) -> void:
		if category == cat:
			return
		category = cat
		if selected_id != "" and not _item_matches_filter(selected_id):
			selected_id = ""
			selected_enhance = 0
			selected_sockets = []
		focus_slot = ""
		call_deferred("_refresh")

	func _item_matches_filter(item_id: String) -> bool:
		if category == "" or category == "all":
			return true
		var item := GameState.get_item(item_id)
		return str(item.get("category", "")) == category

	func _build_grid_panel() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _panel_style(false))
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll = ScrollContainer.new()
		_scroll.name = "WarehouseGridScroll"
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		panel.add_child(_scroll)
		_grid_center = CenterContainer.new()
		_grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_scroll.add_child(_grid_center)
		_grid = GridContainer.new()
		_grid.columns = _cols
		_grid.add_theme_constant_override("h_separation", _hsep)
		_grid.add_theme_constant_override("v_separation", _gap)
		_grid_center.add_child(_grid)
		return panel

	func _build_detail_panel() -> Control:
		_detail_panel = PanelContainer.new()
		_detail_panel.name = "WarehouseDetailPanel"
		_detail_panel.add_theme_stylebox_override("panel", _panel_style(false))
		_detail_panel.custom_minimum_size = Vector2(_detail_w, 0)
		_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_detail_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
		_detail_panel.clip_contents = true
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_detail_panel.add_child(scroll)
		_detail_body = VBoxContainer.new()
		_detail_body.add_theme_constant_override("separation", 3)
		_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_detail_body.custom_minimum_size = Vector2(_detail_w - 24.0, 0)
		_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var pad := MarginContainer.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_top", 4)
		pad.add_theme_constant_override("margin_bottom", 6)
		pad.add_child(_detail_body)
		scroll.add_child(pad)
		return _detail_panel

	func _build_bottom_bar() -> Control:
		var panel := PanelContainer.new()
		panel.name = "WarehouseBottomBar"
		panel.add_theme_stylebox_override("panel", _panel_style(false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(row)
		_bottom_face = _face_box(_bottom_face_sz)
		row.add_child(_bottom_face)
		_bottom_name = UIStyle.label("", _name_fs + 2, UIStyle.GOLD_BRIGHT)
		_bottom_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bottom_name.custom_minimum_size = Vector2(56, 0)
		row.add_child(_bottom_name)
		_slot_row = HBoxContainer.new()
		_slot_row.add_theme_constant_override("separation", 6)
		row.add_child(_slot_row)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)
		_equip_btn = _action_button("WarehouseEquipButton", tr("COMMON_EQUIP"))
		_unequip_btn = _action_button("WarehouseUnequipButton", tr("COMMON_UNEQUIP"))
		_use_btn = _action_button("WarehouseUseButton", tr("STORAGE_USE"))
		_equip_btn.pressed.connect(_on_equip)
		_unequip_btn.pressed.connect(_on_unequip)
		_use_btn.pressed.connect(_on_use)
		var auto_btn := _action_button("WarehouseAutoEquipButton", tr("STORAGE_AUTO_EQUIP"))
		var strip_btn := _action_button("WarehouseUnequipAllButton", tr("STORAGE_UNEQUIP_ALL"))
		auto_btn.pressed.connect(_on_auto_equip)
		strip_btn.pressed.connect(_on_unequip_all)
		row.add_child(auto_btn)
		row.add_child(strip_btn)
		row.add_child(_equip_btn)
		row.add_child(_unequip_btn)
		row.add_child(_use_btn)
		return panel

	func _action_button(node_name: String, caption: String) -> Button:
		var b := Button.new()
		b.name = node_name
		b.text = caption
		var h := maxf(34.0, _slot * 0.58)
		b.custom_minimum_size = Vector2(maxf(86.0, _slot + 32.0), maxf(36.0, h))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UIStyle.apply_button(b)
		b.add_theme_font_size_override("font_size", _name_fs)
		return b

	func _panel_style(active: bool) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.06, 0.055, 0.07, 0.96)
		UIStyle.outline(s, active)
		s.content_margin_left = 6
		s.content_margin_right = 6
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		return s

	func _tile_style(selected: bool) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.045, 0.04, 0.05, 1)
		s.bg_color = Color(0.12, 0.09, 0.05, 1) if selected else Color(0.045, 0.04, 0.05, 1)
		s.border_color = UIStyle.GOLD_BRIGHT if selected else Color(0.62, 0.48, 0.22, 1)
		s.set_border_width_all(3 if selected else 2)
		s.set_corner_radius_all(6)
		s.content_margin_left = 2
		s.content_margin_right = 2
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		return s

	func _apply_tile_sizes() -> void:
		if _grid == null or not is_instance_valid(_grid):
			return
		if _member_scroll != null and is_instance_valid(_member_scroll) and _member_scroll.size.x > 80.0:
			if absf(_member_scroll.size.x - _fitted_strip_w) > 8.0 and not _fitting:
				_fitting = true
				_fit_member_cards(_member_scroll.size.x)
				_rebuild_layout()
				_fitting = false
				return
		if _grid_center != null and is_instance_valid(_grid_center):
			_grid_center.custom_minimum_size = Vector2(0, 0)
		if _detail_body != null and is_instance_valid(_detail_body) and _detail_panel != null and is_instance_valid(_detail_panel):
			_detail_body.custom_minimum_size = Vector2(maxf(120.0, _detail_w - 40.0), maxf(0.0, _detail_panel.size.y - 20.0))
		for c in _grid.get_children():
			if c is Control:
				(c as Control).custom_minimum_size = Vector2(_tile, _tile)

	func _refresh() -> void:
		if _grid == null or _refreshing:
			return
		_refreshing = true
		_remember_scroll()
		_ensure_selection()
		_paint_filters()
		_populate_members()
		_populate_slots()
		_populate_grid()
		_populate_detail()
		_populate_bottom()
		_refreshing = false
		call_deferred("_restore_scroll")
		call_deferred("_apply_tile_sizes")

	func _ensure_selection() -> void:
		if selected_id != "" and GameState.inventory_qty(selected_id, selected_enhance) > 0 and _item_matches_filter(selected_id):
			selected_sockets = _inventory_sockets(selected_id, selected_enhance)
			return
		selected_id = ""
		selected_enhance = 0
		selected_sockets = []
		for e in GameState.inventory:
			if int(e.get("qty", 0)) <= 0:
				continue
			var item_id := str(e.get("id", ""))
			if not _item_matches_filter(item_id):
				continue
			selected_id = item_id
			selected_enhance = int(e.get("enhance", 0))
			selected_sockets = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
			return

	func _inventory_sockets(item_id: String, enhance: int) -> Array:
		for e in GameState.inventory:
			if str(e.get("id", "")) == item_id and int(e.get("enhance", 0)) == enhance and int(e.get("qty", 0)) > 0:
				return e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
		return []

	func _populate_members() -> void:
		if _member_list == null:
			return
		for c in _member_list.get_children():
			_member_list.remove_child(c)
			c.queue_free()
		for m in GameState.members:
			if typeof(m) == TYPE_DICTIONARY:
				_member_list.add_child(_member_card(m))

	func _member_card(member: Dictionary) -> Control:
		var mid := str(member.get("id", ""))
		var selected := mid == member_id
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		wrap.custom_minimum_size = Vector2(_card_w, _strip_h)
		var name_lbl := UIStyle.label(str(member.get("name", mid)), _name_fs, UIStyle.GOLD_BRIGHT if selected else UIStyle.GOLD)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.custom_minimum_size = Vector2(_card_w, _name_h)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		wrap.add_child(name_lbl)
		var btn := Button.new()
		btn.name = "WarehouseMember_%s" % mid
		btn.flat = false
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_contents = true
		btn.custom_minimum_size = Vector2(_card_w, _card_h)
		btn.add_theme_stylebox_override("normal", _tile_style(selected))
		btn.add_theme_stylebox_override("hover", _tile_style(true))
		btn.add_theme_stylebox_override("pressed", _tile_style(true))
		btn.add_theme_stylebox_override("focus", _tile_style(selected))
		var face := _face(member, _portrait)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_preset(PRESET_FULL_RECT)
		face.offset_left = 4
		face.offset_top = 4
		face.offset_right = -4
		face.offset_bottom = -4
		btn.add_child(face)
		var gear := HBoxContainer.new()
		gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gear.alignment = BoxContainer.ALIGNMENT_CENTER
		gear.add_theme_constant_override("separation", 3)
		gear.set_anchors_preset(PRESET_BOTTOM_WIDE)
		gear.offset_left = 4
		gear.offset_right = -4
		gear.offset_top = -(_worn + 8.0)
		gear.offset_bottom = -6
		var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			gear.add_child(_mini_icon(eq, slot, _worn))
		btn.add_child(gear)
		var id_copy := mid
		var pick := func():
			member_id = id_copy
			GameState.selected_guild_member_id = id_copy
			focus_slot = ""
			call_deferred("_refresh")
		btn.pressed.connect(pick)
		name_lbl.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				pick.call()
		)
		wrap.add_child(btn)
		return wrap

	func _populate_slots() -> void:
		if _slot_row == null:
			return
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
			btn.custom_minimum_size = Vector2(_slot, _slot)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.add_theme_stylebox_override("normal", _tile_style(focus_slot == slot))
			btn.add_theme_stylebox_override("hover", _tile_style(true))
			btn.add_theme_stylebox_override("pressed", _tile_style(true))
			btn.clip_contents = true
			if iid == "":
				btn.text = str(SLOT_LABEL[slot])
				btn.add_theme_font_size_override("font_size", 10 if _tile < 70.0 else 12)
			else:
				var item := GameState.get_item(iid)
				btn.text = ""
				var icon := TextureRect.new()
				icon.texture = ItemUI.load_icon(item)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				icon.set_anchors_preset(PRESET_FULL_RECT)
				icon.offset_left = 4
				icon.offset_top = 4
				icon.offset_right = -4
				icon.offset_bottom = -4
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				btn.add_child(icon)
				btn.tooltip_text = "%s · %s" % I18n.a([str(SLOT_LABEL[slot]), str(item.get("name", iid))])
			var slot_id: String = slot
			btn.pressed.connect(func():
				focus_slot = slot_id
				var eq_raw = GameState.get_member_by_id(member_id).get("equipment", {})
				var worn := _equip_entry(eq_raw.get(slot_id, "") if typeof(eq_raw) == TYPE_DICTIONARY else "")
				if str(worn.get("id", "")) != "":
					selected_id = str(worn.get("id", ""))
					selected_enhance = int(worn.get("enhance", 0))
					selected_sockets = worn.get("sockets", []) if typeof(worn.get("sockets", [])) == TYPE_ARRAY else []
				call_deferred("_refresh")
			)
			_slot_row.add_child(btn)

	func _populate_bottom() -> void:
		var member := GameState.get_member_by_id(member_id)
		if _bottom_name != null:
			_bottom_name.text = str(member.get("name", ""))
		if _bottom_face == null:
			return
		for c in _bottom_face.get_children():
			_bottom_face.remove_child(c)
			c.queue_free()
		if member.is_empty():
			return
		var tr := TextureRect.new()
		tr.texture = _portrait_tex(member)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.set_anchors_preset(PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bottom_face.add_child(tr)

	func _equip_entry(raw) -> Dictionary:
		if typeof(raw) == TYPE_DICTIONARY:
			var socks: Array = raw.get("sockets", []) if typeof(raw.get("sockets", [])) == TYPE_ARRAY else []
			return {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0)), "sockets": socks}
		return {"id": str(raw), "enhance": 0, "sockets": []}

	func _populate_grid() -> void:
		for c in _grid.get_children():
			_grid.remove_child(c)
			c.queue_free()
		var any := false
		var seen := {}
		for e in GameState.inventory:
			var qty := int(e.get("qty", 0))
			if qty <= 0:
				continue
			var item := GameState.get_item(str(e.get("id", "")))
			if item.is_empty():
				continue
			if not _item_matches_filter(str(item.get("id", ""))):
				continue
			any = true
			var id := str(item.get("id", ""))
			var enhance := int(e.get("enhance", 0))
			var key := "%s#%d" % [id, enhance]
			var serial := int(seen.get(key, 0))
			seen[key] = serial + 1
			var socks: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
			_grid.add_child(_make_tile(item, enhance, qty, socks, serial))
		if not any:
			var empty := tr("STORAGE_THE_WAREHOUSE_IS_EMPTY") if category == "all" else tr("STORAGE_NO_ITEMS_OF_THIS_TYPE")
			_grid.add_child(UIStyle.label(empty, 13, UIStyle.TEXT_DIM))

	func _make_tile(item: Dictionary, enhance: int, qty: int, sockets: Array, serial: int) -> Control:
		var id := str(item.get("id", ""))
		var selected := selected_id == id and selected_enhance == enhance
		var btn := Button.new()
		btn.name = "WarehouseItemCard_%s_%d" % [id, enhance] if serial == 0 else "WarehouseItemCard_%s_%d_%d" % [id, enhance, serial]
		btn.flat = false
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(_tile, _tile)
		btn.clip_contents = true
		btn.add_theme_stylebox_override("normal", _tile_style(selected))
		btn.add_theme_stylebox_override("hover", _tile_style(true))
		btn.add_theme_stylebox_override("pressed", _tile_style(true))
		btn.add_theme_stylebox_override("focus", _tile_style(selected))
		btn.add_theme_stylebox_override("disabled", _tile_style(selected))
		var icon := TextureRect.new()
		icon.texture = ItemUI.load_icon(item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.set_anchors_preset(PRESET_FULL_RECT)
		var inset := 4.0 if _tile >= 72.0 else 2.0
		icon.offset_left = inset
		icon.offset_top = inset
		icon.offset_right = -inset
		icon.offset_bottom = -inset
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)
		var badge_fs := _badge_fs()
		if enhance > 0:
			var enh := UIStyle.label("+%d" % enhance, badge_fs, UIStyle.GOLD_BRIGHT)
			enh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			enh.set_anchors_preset(PRESET_TOP_LEFT)
			enh.offset_left = 4
			enh.offset_top = 1
			btn.add_child(enh)
		var badge := UIStyle.label("x%d" % qty, badge_fs, UIStyle.GOLD_BRIGHT)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.95))
		badge.add_theme_constant_override("outline_size", 4 if _compact_window() else 3)
		badge.set_anchors_preset(PRESET_BOTTOM_RIGHT)
		var badge_h := float(badge_fs) + 8.0
		badge.offset_left = -56
		badge.offset_top = -badge_h
		badge.offset_right = -3
		badge.offset_bottom = -1
		btn.add_child(badge)
		var id_copy := id
		var enh_copy := enhance
		var sock_copy := sockets.duplicate()
		btn.pressed.connect(func():
			selected_id = id_copy
			selected_enhance = enh_copy
			selected_sockets = sock_copy
			focus_slot = ""
			call_deferred("_refresh")
		)
		return btn

	func _detail_label(text: String, size: int, color: Color, center: bool = false) -> Label:
		var lbl := UIStyle.label(text, size, color)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.custom_minimum_size = Vector2(0, 0)
		if center:
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return lbl

	func _detail_rule() -> ColorRect:
		var rule := ColorRect.new()
		rule.color = Color(0.45, 0.36, 0.18, 0.9)
		rule.custom_minimum_size = Vector2(0, 1)
		rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return rule

	func _stat_row(text: String) -> Control:
		var cut := text.rfind(" ")
		var rich := RichTextLabel.new()
		rich.bbcode_enabled = true
		rich.fit_content = true
		rich.scroll_active = false
		rich.autowrap_mode = TextServer.AUTOWRAP_OFF
		rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rich.add_theme_font_size_override("normal_font_size", _body_fs)
		rich.add_theme_color_override("default_color", UIStyle.TEXT)
		if cut > 0:
			var left := text.substr(0, cut)
			var right := text.substr(cut + 1)
			rich.text = "%s [color=#%s]%s[/color]" % I18n.a([left, UIStyle.GOLD_BRIGHT.to_html(false), right])
		else:
			rich.text = text
		return rich

	func _populate_detail() -> void:
		for c in _detail_body.get_children():
			_detail_body.remove_child(c)
			c.queue_free()
		_equip_btn.disabled = true
		_unequip_btn.disabled = true
		_use_btn.disabled = true
		if selected_id == "":
			_detail_body.add_child(_detail_label(tr("COMMON_CHOOSE_AN_ITEM"), _body_fs, UIStyle.TEXT_DIM, true))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var icon_host := CenterContainer.new()
		icon_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(_detail_icon, _detail_icon)
		icon.texture = ItemUI.load_icon(item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon_host.add_child(icon)
		_detail_body.add_child(icon_host)
		var enh := (" +%d" % selected_enhance) if selected_enhance > 0 else ""
		_detail_body.add_child(_detail_label("%s%s" % I18n.a([str(item.get("name", selected_id)), enh]), _title_fs, UIStyle.GOLD_BRIGHT, true))
		var rarity := str(item.get("rarity", "common"))
		_detail_body.add_child(_detail_label(ItemUI.rarity_label(rarity), _body_fs + 1, ItemUI.rarity_color(rarity), true))
		_detail_body.add_child(_detail_rule())
		_detail_body.add_child(_detail_label(_wrap_desc(str(item.get("desc", ""))), _body_fs, UIStyle.TEXT))
		_detail_body.add_child(_detail_rule())
		for line in _stat_lines(item, selected_enhance):
			_detail_body.add_child(_stat_row(str(line)))
		var req := int(item.get("req_level", 0))
		if req > 0:
			_detail_body.add_child(_stat_row(tr("STORAGE_REQUIRED_LEVEL") % req))
		_detail_body.add_child(_detail_rule())
		var owned := GameState.inventory_qty(selected_id, selected_enhance)
		var slot := str(item.get("slot", ""))
		var free := GameState.available_equip_qty(selected_id, selected_enhance) if slot != "" else owned
		_detail_body.add_child(_detail_label(tr("STORAGE_OWNED_FREE") % [owned, free], _body_fs, UIStyle.TEXT))
		_detail_body.add_child(_detail_rule())
		var sockets_n := GameState.socket_slot_count(selected_id, selected_enhance) if slot != "" else 0
		if sockets_n <= 0:
			_detail_body.add_child(_detail_label(tr("STORAGE_CANT_HOLD_GEMS"), _body_fs, UIStyle.TEXT_DIM, true))
		else:
			_detail_body.add_child(_detail_label(tr("STORAGE_CAN_HOLD_GEMS_SOCKETS") % sockets_n, _body_fs, UIStyle.TEXT, true))
			_detail_body.add_child(_socket_row(sockets_n, slot))
			var spacer := Control.new()
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			spacer.custom_minimum_size = Vector2(0, 8)
			_detail_body.add_child(spacer)
			_detail_body.add_child(_detail_label(tr("STORAGE_SET_FIRE_CRYSTALS_AND_OTHER_GEMS"), maxi(11, _body_fs - 1), UIStyle.TEXT_DIM, true))
		var worn_here := _member_wears(member_id, selected_id, selected_enhance)
		if slot != "":
			var level_block := GameState.equip_level_block_reason(member_id, selected_id) if member_id != "" and not worn_here else ""
			_equip_btn.disabled = member_id == "" or worn_here or free <= 0 or level_block != ""
			if level_block != "":
				_detail_body.add_child(_detail_label(level_block, _body_fs, UIStyle.DANGER, true))
			if free <= 0 and not worn_here:
				_detail_body.add_child(_detail_label(tr("STORAGE_NONE_LEFT_TO_GIVE_TO_OTHER"), maxi(10, _body_fs - 1), UIStyle.TEXT_DIM, true))
			_unequip_btn.disabled = not worn_here and focus_slot == ""
			if focus_slot != "":
				var worn := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
				_unequip_btn.disabled = str(worn.get("id", "")) == ""
		elif str(item.get("category", "")) == "consumable":
			if bool(item.get("grade_up", false)):
				_use_btn.disabled = member_id == "" or owned <= 0
			elif item.has("revive_hp_percent"):
				_use_btn.disabled = owned <= 0 or not bool(GameState.get_member_by_id(member_id).get("injured", false))
			else:
				_detail_body.add_child(_detail_label(tr("STORAGE_THIS_CONSUMABLE_IS_USED_IN_BATTLE"), maxi(10, _body_fs - 1), UIStyle.TEXT_DIM, true))
				_use_btn.disabled = false
		if focus_slot != "" and slot == "":
			var worn2 := _equip_entry(GameState.get_member_by_id(member_id).get("equipment", {}).get(focus_slot, ""))
			_unequip_btn.disabled = str(worn2.get("id", "")) == ""

	func _wrap_desc(text: String) -> String:
		var cleaned := I18n.t(text).strip_edges()
		var cut := cleaned.find(". ")
		if cut >= 0 and cut < cleaned.length() - 2:
			return cleaned.substr(0, cut + 1) + "\n" + cleaned.substr(cut + 2)
		return cleaned

	func _stat_lines(item: Dictionary, enhance: int) -> Array:
		var lines: Array = []
		for line in ItemUI.stats_lines(item, enhance):
			var text := str(line)
			if text.begins_with(tr("STORAGE_REQUIRED_LEVEL_2")):
				continue
			lines.append(text)
		return lines

	func _socket_row(count: int, slot: String) -> Control:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		var socks := GameState.ensure_socket_array(selected_id, selected_enhance, selected_sockets)
		for i in count:
			var hole := Panel.new()
			hole.custom_minimum_size = Vector2(_hole, _hole)
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.04, 0.035, 0.04, 1)
			style.border_color = UIStyle.GOLD
			style.set_border_width_all(2)
			style.set_corner_radius_all(int(_hole * 0.5))
			hole.add_theme_stylebox_override("panel", style)
			var gem_id := str(socks[i]) if i < socks.size() else ""
			if gem_id != "":
				var gem := GameState.get_item(gem_id)
				if gem.is_empty():
					gem = GameState.get_socket_gem(gem_id)
				var tex := TextureRect.new()
				tex.texture = ItemUI.load_icon(gem) if not gem.is_empty() else null
				tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tex.set_anchors_preset(PRESET_FULL_RECT)
				tex.offset_left = 2
				tex.offset_top = 2
				tex.offset_right = -2
				tex.offset_bottom = -2
				hole.add_child(tex)
				var summary := GameState.gem_effect_summary(gem_id, slot)
				if summary != "":
					hole.tooltip_text = summary
			row.add_child(hole)
		return row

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
		GameState.equip_item(member_id, selected_id, selected_enhance, selected_sockets)

	func _on_unequip() -> void:
		var slot := _slot_of_selected()
		if member_id == "" or slot == "":
			return
		GameState.unequip_item(member_id, slot)
		focus_slot = ""

	## Members of the first three parties, the lord's party first.
	func _front_party_members() -> Array:
		var pids: Array = GameState.list_guild_party_ids()
		pids.erase(GameState.expedition_party_id)
		pids.push_front(GameState.expedition_party_id)
		var out: Array = []
		for pid in pids.slice(0, 3):
			out.append_array(GameState.get_guild_party(str(pid)))
		return out

	func _worn_entry(mid: String, slot: String) -> Dictionary:
		var eq = GameState.get_member_by_id(mid).get("equipment", {})
		return _equip_entry(eq.get(slot, "") if typeof(eq) == TYPE_DICTIONARY else "")

	## The same item can sit in stacks with different gems. Count free copies of this exact stack.
	func _stack_is_free(stack: Dictionary) -> bool:
		if GameState.available_equip_qty(stack.id, stack.enhance) <= 0:
			return false
		var free := GameState.inventory_qty(stack.id, stack.enhance, stack.sockets)
		for m in GameState.members:
			var worn := _worn_entry(str(m.get("id", "")), stack.slot)
			if worn.id == stack.id and worn.enhance == stack.enhance and GameState.sockets_equal(worn.sockets, stack.sockets):
				free -= 1
		return free > 0

	## Free gear that raises this member's combat power the most, or {} when nothing does.
	func _best_gear(mid: String, slot: String, stacks: Array) -> Dictionary:
		var member := GameState.get_member_by_id(mid)
		var best := {}
		var best_cp := GameState.get_member_combat_power(mid)
		for stack in stacks:
			if stack.slot != slot or stack.req_level > int(member.get("level", 1)) or not _stack_is_free(stack):
				continue
			var cp := int(GameState.compute_combat_power_detail(member, {slot: stack}).get("cp", 0))
			if cp > best_cp:
				best_cp = cp
				best = stack
		return best

	func _on_auto_equip() -> void:
		var stacks: Array = []
		for e in GameState.inventory:
			var item := GameState.get_item(str(e.get("id", "")))
			if SLOT_LABEL.has(str(item.get("slot", ""))) and int(e.get("qty", 0)) > 0:
				var entry := _equip_entry(e)
				entry["slot"] = str(item.slot)
				entry["req_level"] = int(item.get("req_level", 0))
				stacks.append(entry)
		var changed := {}
		_refreshing = true ## One redraw at the end instead of one per item.
		for mid in _front_party_members():
			for slot in SLOT_LABEL:
				var best := _best_gear(str(mid), slot, stacks)
				if not best.is_empty() and GameState.equip_item(str(mid), best.id, best.enhance, best.sockets):
					changed[mid] = true
		_refreshing = false
		_refresh()
		GameState.emit_message(tr("STORAGE_MEMBERS_CHANGED_GEAR") % changed.size() if not changed.is_empty() else tr("STORAGE_THE_WAREHOUSE_HAS_NOTHING_BETTER"))

	func _on_unequip_all() -> void:
		var dialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
		dialog.open(self, tr("STORAGE_UNEQUIP_ALL"), tr("STORAGE_TAKE_OFF_ALL_WEAPONS_ARMOR_AND"), tr("STORAGE_UNEQUIP_ALL_2"), true, _confirm_unequip_all)

	func _confirm_unequip_all() -> void:
		var changed := {}
		_refreshing = true
		for mid in _front_party_members():
			for slot in SLOT_LABEL:
				if _worn_entry(str(mid), slot).id != "" and GameState.unequip_item(str(mid), slot):
					changed[mid] = true
		_refreshing = false
		focus_slot = ""
		_refresh()
		GameState.emit_message(tr("STORAGE_MEMBERS_UNEQUIPPED") % changed.size() if not changed.is_empty() else tr("STORAGE_NO_GEAR_TO_TAKE_OFF"))

	func _on_use() -> void:
		if selected_id == "" or member_id == "":
			return
		GameState.use_warehouse_item(member_id, selected_id)

	func _mini_icon(eq: Dictionary, slot: String, size: float) -> Control:
		var entry := _equip_entry(eq.get(slot, ""))
		var iid := str(entry.get("id", ""))
		var frame := Panel.new()
		frame.custom_minimum_size = Vector2(size, size)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.07, 0.06, 1)
		style.border_color = Color(0.86, 0.70, 0.32, 1)
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		frame.add_theme_stylebox_override("panel", style)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if iid == "":
			return frame
		var item := GameState.get_item(iid)
		var icon := TextureRect.new()
		icon.texture = ItemUI.load_icon(item)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.set_anchors_preset(PRESET_FULL_RECT)
		icon.offset_left = 1
		icon.offset_top = 1
		icon.offset_right = -1
		icon.offset_bottom = -1
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(icon)
		return frame

	func _face_box(face_size: float) -> Control:
		var host_face := Control.new()
		host_face.custom_minimum_size = Vector2(face_size, face_size)
		host_face.size = Vector2(face_size, face_size)
		host_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		host_face.clip_contents = true
		host_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return host_face

	func _face(member: Dictionary, face_size: float) -> Control:
		var host_face := _face_box(face_size)
		var tr := TextureRect.new()
		tr.texture = _portrait_tex(member)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.set_anchors_preset(PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host_face.add_child(tr)
		return host_face

	func _portrait_tex(member: Dictionary) -> Texture2D:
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
