extends RefCounted
class_name ShopPanel

## Full shop trade UI mounted into the facility main area.

const I18n = preload("res://scripts/core/i18n.gd")
const NPC_LINES := [
	"SHOP_WELCOME_LOOKING_FOR_SOMETHING",
	"SHOP_A_GOOD_CHOICE_MAKES_A_STRONG",
	"SHOP_IF_YOU_HAVE_SOMETHING_TO_SELL",
]


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()
	var root := ShopPanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class ShopPanelRoot extends Control:
	var host: Node
	var mode: String = "buy" # buy | sell
	var category: String = "siege"
	var selected_id: String = ""
	var selected_enhance: int = 0
	var buy_qty: int = 1
	var _grid: GridContainer
	var _detail: VBoxContainer
	var _gold_chip: Label
	var _level_chip: Label
	var _dialogue: Label
	var _feedback: Label
	var _confirm: AcceptDialog
	var _compact: bool = false
	var _cat_buttons: Dictionary = {}
	var _mode_buy: Button
	var _mode_sell: Button
	var _rendered_state: Array = []

	func build() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		_confirm = AcceptDialog.new()
		_confirm.title = tr("SHOP_CONFIRM_PURCHASE")
		add_child(_confirm)
		GameState.state_changed.connect(_on_state_changed)
		_rebuild_layout()
		resized.connect(_on_resized)
		_on_resized()

	func _on_resized() -> void:
		var compact := size.x > 0 and (size.x < 720 or size.y > size.x or size.y < 480)
		if compact != _compact:
			_compact = compact
			_rebuild_layout()

	func _rebuild_layout() -> void:
		for c in get_children():
			if c == _confirm:
				continue
			remove_child(c)
			c.queue_free()
		_cat_buttons.clear()
		var scroll := ScrollContainer.new()
		scroll.set_anchors_preset(PRESET_FULL_RECT)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(scroll)

		var body: Control = VBoxContainer.new() if _compact else HBoxContainer.new()
		body.add_theme_constant_override("separation", 10)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)

		body.add_child(_build_left_npc())
		body.add_child(_build_center_grid())
		body.add_child(_build_detail())
		_refresh()

	func _build_left_npc() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.custom_minimum_size = Vector2(210 if not _compact else 0, 0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact else Control.SIZE_FILL
		panel.size_flags_stretch_ratio = 0.82
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)

		vb.add_child(UIStyle.label(tr("SHOP_SHOPKEEPER"), 16, UIStyle.GOLD_BRIGHT))
		var portrait := TextureRect.new()
		portrait.texture = load("res://assets/backgrounds/shop_interior.png")
		portrait.custom_minimum_size = Vector2(0, 120 if _compact else 168)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		vb.add_child(portrait)

		_dialogue = UIStyle.label(NPC_LINES[0], 12, UIStyle.TEXT)
		_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_dialogue)

		var cat_grid := GridContainer.new()
		cat_grid.columns = 2
		cat_grid.add_theme_constant_override("h_separation", 6)
		cat_grid.add_theme_constant_override("v_separation", 6)
		vb.add_child(cat_grid)
		var cat_icons := {
			"weapon": "res://assets/icons/equipment/equipment_weapon.png",
			"armor": "res://assets/icons/equipment/equipment_armor.png",
			"accessory": "res://assets/items/silver_ring.png",
			"consumable": "res://assets/items/health_potion.png",
			"material": "res://assets/items/iron_ore.png",
			"siege": "res://assets/items/siege/trebuchet.png",
		}
		var cat_labels := {
			"weapon": tr("COMMON_WEAPON"),
			"armor": tr("COMMON_ARMOR"),
			"accessory": tr("COMMON_ACCESSORY"),
			"consumable": tr("COMMON_CONSUMABLE"),
			"material": tr("COMMON_MATERIAL"),
			"siege": tr("SHOP_SIEGE_GEAR"),
		}
		for cat in ItemUI.CATEGORY_ORDER:
			var cat_str: String = str(cat)
			var b := _icon_menu_button(str(cat_labels.get(cat_str, cat_str)), str(cat_icons.get(cat_str, "")))
			var cat_id: String = cat_str
			b.pressed.connect(func():
				category = cat_id
				selected_id = ""
				buy_qty = 1
				_refresh()
			)
			_cat_buttons[cat_str] = b
			cat_grid.add_child(b)

		_mode_buy = _icon_menu_button(tr("SHOP_BUY"), "")
		_mode_buy.pressed.connect(func():
			mode = "buy"
			selected_id = ""
			_dialogue.text = NPC_LINES[0]
			_refresh()
		)
		cat_grid.add_child(_mode_buy)
		_mode_sell = _icon_menu_button(tr("SHOP_SELL"), "")
		_mode_sell.pressed.connect(func():
			mode = "sell"
			selected_id = ""
			_dialogue.text = NPC_LINES[2]
			_refresh()
		)
		cat_grid.add_child(_mode_sell)
		return panel

	func _icon_menu_button(label: String, icon_path: String) -> Button:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 68)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.apply_button(b)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(vb)
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var ic := TextureRect.new()
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.custom_minimum_size = Vector2(36, 36)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = load(icon_path)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			vb.add_child(ic)
		var lab := UIStyle.label(label, 12, UIStyle.TEXT)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(lab)
		b.set_meta("caption", lab)
		return b

	func _build_center_grid() -> Control:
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
		top.add_child(UIStyle.label(tr("COMMON_SHOP"), 18, UIStyle.GOLD_BRIGHT))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(spacer)
		_gold_chip = UIStyle.label("", 14, UIStyle.GOLD_BRIGHT)
		top.add_child(_gold_chip)
		_level_chip = UIStyle.label("", 13, UIStyle.TEXT_DIM)
		top.add_child(_level_chip)

		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size = Vector2(0, 240)
		vb.add_child(scroll)
		_grid = GridContainer.new()
		_grid.columns = 2 if _compact else 4
		_grid.add_theme_constant_override("h_separation", 10)
		_grid.add_theme_constant_override("v_separation", 10)
		_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_grid)

		_feedback = UIStyle.label("", 13, UIStyle.OK)
		_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_feedback)
		return panel

	func _build_detail() -> Control:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(true))
		panel.custom_minimum_size = Vector2(260 if not _compact else 0, 0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _compact else Control.SIZE_FILL
		panel.size_flags_stretch_ratio = 1.05
		_detail = VBoxContainer.new()
		_detail.add_theme_constant_override("separation", 8)
		panel.add_child(_detail)
		return panel

	func _style_active_buttons() -> void:
		for cat in _cat_buttons.keys():
			_paint_menu_button(_cat_buttons[cat], str(cat) == category)
		if _mode_buy:
			_paint_menu_button(_mode_buy, mode == "buy")
		if _mode_sell:
			_paint_menu_button(_mode_sell, mode == "sell")

	func _paint_menu_button(b: Button, active: bool) -> void:
		if b == null:
			return
		if active:
			b.add_theme_stylebox_override("normal", UIStyle.button_pressed())
		else:
			UIStyle.apply_button(b)
		var lab: Label = b.get_meta("caption", null)
		if lab:
			lab.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if active else UIStyle.TEXT)

	func _shop_state() -> Array:
		var items: Array = GameState.shop_items_by_category(category)
		var inventory: Array = GameState.inventory if mode == "sell" else []
		return [
			GameState.gold,
			GameState.current_village_town_id(),
			items.duplicate(true),
			inventory.duplicate(true),
			mode, category, selected_id, selected_enhance, buy_qty,
		]

	func _update_header() -> void:
		_gold_chip.text = tr("SHOP_GOLD_G") % GameState.gold
		var lvl := 1
		if GameState.members.size() > 0:
			lvl = int(GameState.members[0].get("level", 1))
		_level_chip.text = tr("SHOP_LORD_LV") % lvl

	func _on_state_changed() -> void:
		if _gold_chip == null:
			return
		_update_header()
		# Game clock updates must not replace a button while the player is clicking it.
		if not _rendered_state.is_empty() and _rendered_state == _shop_state():
			return
		_refresh()

	func _refresh() -> void:
		if _gold_chip == null:
			return
		_update_header()
		_style_active_buttons()
		_ensure_selection()
		_populate_grid()
		_populate_detail()
		_rendered_state = _shop_state()

	func _ensure_selection() -> void:
		if selected_id != "" and GameState.get_item(selected_id):
			if mode == "buy":
				return
			if GameState.inventory_qty(selected_id, selected_enhance) > 0:
				return
		selected_id = ""
		selected_enhance = 0
		if mode == "buy":
			var list: Array = GameState.shop_items_by_category(category)
			if list.size() > 0:
				selected_id = str(list[0].get("id", ""))
			return
		for e in GameState.inventory:
			var item := GameState.get_item(str(e.get("id", "")))
			if item.is_empty():
				continue
			if str(item.get("category", "")) != category:
				continue
			selected_id = str(item.get("id", ""))
			selected_enhance = int(e.get("enhance", 0))
			return

	func _populate_grid() -> void:
		for c in _grid.get_children():
			_grid.remove_child(c)
			c.queue_free()
		if mode == "buy":
			for item in GameState.shop_items_by_category(category):
				_grid.add_child(_make_buy_card(item))
		else:
			var any := false
			for e in GameState.inventory:
				var item := GameState.get_item(str(e.get("id", "")))
				if item.is_empty():
					continue
				if str(item.get("category", "")) != category:
					continue
				any = true
				_grid.add_child(_make_sell_card(item, int(e.get("enhance", 0)), int(e.get("qty", 0))))
			if not any:
				_grid.add_child(UIStyle.label(tr("SHOP_YOU_OWN_NOTHING_IN_THIS_CATEGORY"), 13, UIStyle.TEXT_DIM))

	func _make_buy_card(item: Dictionary) -> Control:
		var id := str(item.get("id", ""))
		var selected := selected_id == id and selected_enhance == 0
		var cell := ItemUI.make_item_card(item, {
			"selected": selected,
			"price_text": "%d G" % int(item.get("price", 0)),
			"show_rarity": false,
			"gold_border": true,
			"icon_size": 64 if _compact else 72,
			"min_w": 0,
			"min_h": 132 if _compact else 136,
		})
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.pressed.connect(func():
			selected_id = id
			selected_enhance = 0
			buy_qty = 1
			_refresh()
		)
		return cell

	func _make_sell_card(item: Dictionary, enhance: int, qty: int) -> Control:
		var id := str(item.get("id", ""))
		var selected := selected_id == id and selected_enhance == enhance
		var unit := GameState.sell_price_of(id)
		if enhance > 0:
			unit = int(round(float(unit) * (1.0 + 0.08 * float(enhance))))
		var cell := ItemUI.make_item_card(item, {
			"enhance": enhance,
			"selected": selected,
			"price_text": "%d G" % unit,
			"sub_text": tr("SHOP_OWNED_X") % qty,
			"icon_size": 64 if _compact else 72,
			"min_w": 0,
			"min_h": 132 if _compact else 136,
			"gold_border": true,
			"show_rarity": false,
		})
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.pressed.connect(func():
			selected_id = id
			selected_enhance = enhance
			_refresh()
		)
		return cell

	func _populate_detail() -> void:
		# The clicked button may still be emitting its signal.
		for c in _detail.get_children():
			_detail.remove_child(c)
			c.queue_free()
		_detail.add_child(UIStyle.label(tr("COMMON_DETAILS"), 16, UIStyle.GOLD_BRIGHT))
		if selected_id == "":
			_detail.add_child(UIStyle.label(tr("COMMON_CHOOSE_AN_ITEM"), 13, UIStyle.TEXT_DIM))
			return
		var item := GameState.get_item(selected_id)
		if item.is_empty():
			return
		var hero := TextureRect.new()
		hero.custom_minimum_size = Vector2(0, 168 if _compact else 210)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero.texture = ItemUI.load_icon(item)
		_detail.add_child(hero)
		_detail.add_child(UIStyle.label(str(item.get("name")), 18, UIStyle.GOLD_BRIGHT))
		if selected_enhance > 0:
			_detail.add_child(UIStyle.label(tr("COMMON_ENHANCE") % selected_enhance, 13, UIStyle.GOLD_BRIGHT))
		var badge_row := HBoxContainer.new()
		badge_row.add_theme_constant_override("separation", 6)
		_detail.add_child(badge_row)
		if str(item.get("category", "")) == "siege":
			badge_row.add_child(_badge(str(item.get("siege_role", "GATE"))))
			var atk_tag := "AT" if float(item.get("atk", 0)) > 0.0 else ""
			if atk_tag != "":
				badge_row.add_child(_badge(atk_tag))
		var desc_text := str(item.get("desc", "")).strip_edges()
		if desc_text != "":
			var desc := UIStyle.label(desc_text, 12, UIStyle.TEXT)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail.add_child(desc)
		if item.has("atk"):
			_detail.add_child(_stat_row("res://assets/icons/stat/stat_atk.png", "ATK  %d" % int(item.get("atk", 0))))
		var dur := int(item.get("duration_sec", 0))
		if dur > 0:
			_detail.add_child(_stat_row("res://assets/sprites/icons/time.png", tr("SHOP_DURATION_S") % dur))

		if mode == "buy":
			var qty_row := HBoxContainer.new()
			qty_row.add_theme_constant_override("separation", 8)
			_detail.add_child(qty_row)
			var minus := Button.new()
			minus.text = "-"
			minus.custom_minimum_size = Vector2(44, 44)
			UIStyle.apply_button(minus)
			minus.pressed.connect(func():
				buy_qty = maxi(1, buy_qty - 1)
				_refresh()
			)
			qty_row.add_child(minus)
			var qty_box := PanelContainer.new()
			var qty_style := StyleBoxFlat.new()
			qty_style.bg_color = Color(0.08, 0.08, 0.1, 1)
			qty_style.border_color = UIStyle.GOLD
			qty_style.set_border_width_all(1)
			qty_style.set_corner_radius_all(4)
			qty_style.content_margin_left = 14
			qty_style.content_margin_right = 14
			qty_style.content_margin_top = 6
			qty_style.content_margin_bottom = 6
			qty_box.add_theme_stylebox_override("panel", qty_style)
			qty_box.add_child(UIStyle.label(str(buy_qty), 15, UIStyle.TEXT))
			qty_row.add_child(qty_box)
			var plus := Button.new()
			plus.text = "+"
			plus.custom_minimum_size = Vector2(44, 44)
			UIStyle.apply_button(plus)
			plus.pressed.connect(func():
				buy_qty = mini(99, buy_qty + 1)
				_refresh()
			)
			qty_row.add_child(plus)

			var unit: int = int(item.get("price", 0))
			var total: int = unit * buy_qty
			_detail.add_child(UIStyle.label(tr("SHOP_EACH_G_TOTAL_G") % [unit, total], 14, UIStyle.GOLD_BRIGHT))
			var can_buy := GameState.gold >= total
			var buy := Button.new()
			buy.text = tr("SHOP_BUY_G") % total
			buy.custom_minimum_size = Vector2(0, 50)
			buy.disabled = not can_buy
			UIStyle.apply_button(buy)
			buy.pressed.connect(_on_buy_pressed)
			_detail.add_child(buy)
			if not can_buy:
				var short: int = total - GameState.gold
				_detail.add_child(UIStyle.label(tr("SHOP_YOU_ARE_G_SHORT") % short, 13, UIStyle.DANGER))
		else:
			var unit2 := GameState.sell_price_of(selected_id)
			if selected_enhance > 0:
				unit2 = int(round(float(unit2) * (1.0 + 0.08 * float(selected_enhance))))
			var own := GameState.inventory_qty(selected_id, selected_enhance)
			var sell := Button.new()
			sell.text = tr("SHOP_SELL_G_OWNED") % [unit2, own]
			sell.custom_minimum_size = Vector2(0, 50)
			sell.disabled = own <= 0
			UIStyle.apply_button(sell)
			sell.pressed.connect(_on_sell_pressed)
			_detail.add_child(sell)

	func _badge(text: String) -> PanelContainer:
		var p := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.16, 0.13, 0.08, 1)
		s.border_color = UIStyle.GOLD
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		p.add_theme_stylebox_override("panel", s)
		p.add_child(UIStyle.label(text, 12, UIStyle.GOLD_BRIGHT))
		return p

	func _stat_row(icon_path: String, text: String) -> HBoxContainer:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(18, 18)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture = load(icon_path)
			row.add_child(icon)
		row.add_child(UIStyle.label(text, 13, UIStyle.OK))
		return row

	func _on_buy_pressed() -> void:
		var item := GameState.get_item(selected_id)
		_confirm.dialog_text = tr("SHOP_BUY_X_FOR_G") % I18n.a([
			item.get("name"), buy_qty, int(item.get("price", 0)) * buy_qty
		])
		if _confirm.confirmed.is_connected(_do_buy):
			_confirm.confirmed.disconnect(_do_buy)
		_confirm.confirmed.connect(_do_buy, CONNECT_ONE_SHOT)
		_confirm.popup_centered()

	func _do_buy() -> void:
		var ok := GameState.buy_item(selected_id, buy_qty)
		_feedback.text = tr("SHOP_PURCHASED") if ok else tr("SHOP_PURCHASE_FAILED")
		_feedback.add_theme_color_override("font_color", UIStyle.OK if ok else UIStyle.DANGER)
		_dialogue.text = NPC_LINES[1] if ok else tr("SHOP_IT_SEEMS_YOURE_SHORT_ON_GOLD")
		_refresh()

	func _on_sell_pressed() -> void:
		var ok := GameState.sell_item(selected_id, 1, selected_enhance)
		_feedback.text = tr("SHOP_SOLD") if ok else tr("SHOP_SALE_FAILED")
		_feedback.add_theme_color_override("font_color", UIStyle.OK if ok else UIStyle.DANGER)
		if ok and GameState.inventory_qty(selected_id, selected_enhance) <= 0:
			selected_id = ""
		_refresh()
