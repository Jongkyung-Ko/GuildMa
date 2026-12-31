extends Control

## Bottom-right combat consumable slots.
## Each slot is half the mockup flask (32px vs ~64px).
## Empty slot: click opens the owned-item list and registers the pick.
## Registered slot: click uses that item. Each registered slot has its own X to clear.

const I18n = preload("res://scripts/core/i18n.gd")
const SiegeItemRules := preload("res://scripts/combat/siege_item_rules.gd")
const SLOT_COUNT := 10
const SLOT_COLS := 5
const SLOT_ROWS := 2
const SLOT_PX := 32
const SLOT_GAP := 4
## Match the party status panel: left edge 268px from the right, right inset 10px.
const TRAY_LEFT := 268.0
const TRAY_RIGHT := 10.0
const POTION_ORDER := [
	"potion_hp_s", "potion_hp_m", "potion_hp_party",
	"potion_mp_s", "potion_mp_m", "potion_mp_party",
	"elixir_str",
	"party_invuln", "party_atk_x2", "party_def_x2",
	"bomb_low", "bomb_mid", "bomb_high",
	"bot_mage", "bot_healer", "bot_archer",
	"summon_dragon", "summon_golem", "summon_goblin",
	"summon_demon_king", "summon_behemoth",
	"elf_bot_mage", "elf_bot_healer", "elf_bot_archer",
	"elf_summon_dragon", "elf_summon_golem", "elf_summon_goblin",
	"elf_summon_demon_king", "elf_summon_behemoth",
	"orc_bot_mage", "orc_bot_healer", "orc_bot_archer",
	"orc_summon_dragon", "orc_summon_golem", "orc_summon_goblin",
	"orc_summon_demon_king", "orc_summon_behemoth",
]

var _manager: Node = null
var _slots: Array = []
var _assigned: Array = ["", "", "", "", "", "", "", "", "", ""]
var _open_index: int = -1
var _dim: ColorRect
var _picker: PanelContainer
var _picker_box: VBoxContainer
var _tray: PanelContainer = null
var _bottom_pad: float = 8.0


func setup(manager: Node) -> void:
	_manager = manager
	_load_shortcuts()
	_build()
	refresh_qty()


func slot_size() -> int:
	return SLOT_PX


func tray_height() -> float:
	return float(SLOT_ROWS * SLOT_PX + (SLOT_ROWS - 1) * SLOT_GAP + 10)


func assigned_id(index: int) -> String:
	if index < 0 or index >= _assigned.size():
		return ""
	var item_id := str(_assigned[index])
	## Hide blocked shortcuts during siege boss battles, preserving them for other battles.
	if item_id != "" and GameState != null and _blocked_here(GameState.get_item(item_id)):
		return ""
	return item_id


func _blocked_here(item: Dictionary) -> bool:
	return _manager != null and is_instance_valid(_manager) \
		and _manager.has_method("is_siege_combat") and bool(_manager.is_siege_combat()) \
		and SiegeItemRules.is_blocked(item)


func is_picker_open() -> bool:
	return _picker != null and _picker.visible


func picker_item_ids() -> Array:
	var ids: Array = []
	if _picker_box == null:
		return ids
	for child in _picker_box.get_children():
		var id := str(child.get_meta("item_id", ""))
		if id != "":
			ids.append(id)
	return ids


func open_slot(index: int) -> void:
	_on_slot_pressed(index)


func assign_slot(index: int, item_id: String) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	if item_id != "" and not _is_usable(GameState.get_item(item_id) if GameState else {}):
		return
	_assigned[index] = item_id
	if GameState != null and GameState.has_method("set_combat_item_shortcut"):
		GameState.set_combat_item_shortcut(index, item_id)
	_close_picker()
	refresh_qty()


func clear_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	assign_slot(index, "")


func use_assigned(index: int) -> Dictionary:
	if _manager == null or not _manager.has_method("use_combat_item"):
		return {"ok": false, "reason": tr("COMMON_NO_SUCH_ITEM")}
	var item_id := assigned_id(index)
	if item_id == "":
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var result: Dictionary = _manager.use_combat_item(item_id)
	_close_picker()
	refresh_qty()
	return result


func refresh_qty() -> void:
	for i in SLOT_COUNT:
		var btn: Button = _slots[i]
		var icon: TextureRect = btn.get_node("Icon")
		var qty: Label = btn.get_node("Qty")
		var item_id := assigned_id(i)
		var clear_btn: Button = btn.get_node_or_null("Clear")
		if item_id == "" or GameState == null:
			icon.texture = null
			qty.text = ""
			if clear_btn:
				clear_btn.visible = false
			_layout_slot(btn)
			continue
		var item: Dictionary = GameState.get_item(item_id)
		icon.texture = ItemUI.load_icon(item) if not item.is_empty() else null
		qty.text = "x%d" % GameState.inventory_qty(item_id)
		if clear_btn:
			clear_btn.visible = true
		_layout_slot(btn)


func set_bottom_pad(pad: float) -> void:
	_bottom_pad = maxf(8.0, pad)
	_apply_tray_offsets()
	_layout_all_slots()


func _apply_tray_offsets() -> void:
	if _tray == null:
		return
	var tray_h := int(tray_height())
	_tray.offset_left = -TRAY_LEFT
	_tray.offset_right = -TRAY_RIGHT
	_tray.offset_bottom = -_bottom_pad
	_tray.offset_top = -(_bottom_pad + float(tray_h))
	if _picker != null:
		var picker_h := absf(_picker.offset_bottom - _picker.offset_top)
		if picker_h < 80.0:
			picker_h = 168.0
		_picker.offset_right = -TRAY_RIGHT
		_picker.offset_left = -TRAY_LEFT
		_picker.offset_bottom = -(_bottom_pad + float(tray_h) + 6.0)
		_picker.offset_top = _picker.offset_bottom - picker_h


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_dim = ColorRect.new()
	_dim.name = "ItemPickerDim"
	_dim.color = Color(0, 0, 0, 0.35)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.offset_left = 0
	_dim.offset_top = 0
	_dim.offset_right = 0
	_dim.offset_bottom = 0
	_dim.visible = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)

	_tray = PanelContainer.new()
	_tray.name = "ItemTray"
	_tray.mouse_filter = Control.MOUSE_FILTER_STOP
	_tray.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tray.add_theme_stylebox_override("panel", _tray_style())
	add_child(_tray)
	_apply_tray_offsets()

	var grid := GridContainer.new()
	grid.columns = SLOT_COLS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", SLOT_GAP)
	grid.add_theme_constant_override("v_separation", SLOT_GAP)
	_tray.add_child(grid)

	for i in SLOT_COUNT:
		var btn := _make_slot(i)
		grid.add_child(btn)
		_slots.append(btn)
		_layout_slot(btn)

	_picker = PanelContainer.new()
	_picker.name = "ItemPicker"
	_picker.visible = false
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	var picker_style := UIStyle.hud_style()
	picker_style.bg_color.a = 0.98
	_picker.add_theme_stylebox_override("panel", picker_style)
	add_child(_picker)
	_picker.offset_top = -168.0
	_picker.offset_bottom = 0.0
	_apply_tray_offsets()

	_picker_box = VBoxContainer.new()
	_picker_box.add_theme_constant_override("separation", 3)
	var picker_scroll := ScrollContainer.new()
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker.add_child(picker_scroll)
	picker_scroll.add_child(_picker_box)


func _make_slot(index: int) -> Button:
	var btn := Button.new()
	btn.name = "ItemSlot%d" % index
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = ""
	var normal := _slot_style(false)
	var hover := _slot_style(true)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", normal)
	# clip_contents drops the bottom gold border once the 844×390 canvas shrinks the slot.
	btn.clip_contents = false
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.add_child(icon)
	var qty := Label.new()
	qty.name = "Qty"
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty.set_anchors_preset(Control.PRESET_TOP_LEFT)
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qty.add_theme_font_size_override("font_size", 10)
	qty.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	qty.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	qty.add_theme_constant_override("outline_size", 2)
	UIStyle.apply_font(qty, 10)
	btn.add_child(qty)
	var qty_mark := QtyMark.new()
	qty_mark.name = "QtyMark"
	qty_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty_mark.visible = false
	qty_mark.set_anchors_preset(Control.PRESET_TOP_LEFT)
	btn.add_child(qty_mark)
	var clear_btn := Button.new()
	clear_btn.name = "Clear"
	clear_btn.text = ""
	clear_btn.visible = false
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	clear_btn.clip_text = true
	clear_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var clear_style := _clear_style(false)
	clear_btn.add_theme_stylebox_override("normal", clear_style)
	clear_btn.add_theme_stylebox_override("hover", clear_style)
	clear_btn.add_theme_stylebox_override("pressed", clear_style)
	clear_btn.add_theme_stylebox_override("focus", clear_style)
	var mark := ClearMark.new()
	mark.name = "Mark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.offset_left = 0
	mark.offset_top = 0
	mark.offset_right = 0
	mark.offset_bottom = 0
	clear_btn.add_child(mark)
	clear_btn.pressed.connect(_on_clear_pressed.bind(index))
	btn.add_child(clear_btn)
	btn.resized.connect(_layout_slot.bind(btn))
	btn.pressed.connect(_on_slot_pressed.bind(index))
	return btn


func _stretch_scale() -> float:
	var vp := get_viewport()
	if vp != null:
		var scaled := vp.get_screen_transform().get_scale().y
		# Headless reports a tiny dummy scale. Real windows stay near 0.5–1.2.
		if scaled >= 0.25:
			return scaled
	var logical_h := 720.0
	if vp != null and vp.get_visible_rect().size.y >= 1.0:
		logical_h = vp.get_visible_rect().size.y
	var window_h := float(DisplayServer.window_get_size().y)
	if window_h < 1.0:
		return 1.0
	return window_h / logical_h


func _layout_slot(btn: Button) -> void:
	## Icon stays left and square. Quantity sits bottom-right and may overlap the icon.
	## The X button keeps its own border, inset from the slot border. Quantity also stays inside.
	if btn == null or not is_instance_valid(btn):
		return
	var sz := btn.size
	if sz.x < 12.0 or sz.y < 12.0:
		return
	var icon: TextureRect = btn.get_node_or_null("Icon")
	var qty: Label = btn.get_node_or_null("Qty")
	var clear_btn: Button = btn.get_node_or_null("Clear")
	if icon == null or qty == null or clear_btn == null:
		return
	var scale := maxf(_stretch_scale(), 0.25)
	var compact := scale < 0.85
	# Slot border is 1 layout pixel. Leave a dark gap between that border
	# and the X box / quantity, including after the 844×390 shrink.
	var inset := clampf(ceilf(2.6 / scale), 3.0, 5.0)
	var gap := 1.0
	var clear_side := 13.0
	var qty_floor := 12.0
	if compact:
		# 1 logical pixel is under 1 screen pixel here, so the X and the
		# count need a wider layout gap or their borders touch.
		inset = clampf(ceilf(2.2 / scale), 3.0, 4.0)
		gap = maxf(2.0, ceilf(1.4 / scale))
		clear_side = 11.0
		qty_floor = ceilf(5.0 / scale)
	var inner := sz.y - inset * 2.0
	if clear_side + gap + qty_floor > inner:
		clear_side = maxf(9.0, inner - gap - qty_floor)
	clear_side = minf(clear_side, sz.x - inset * 2.0)
	clear_side = maxf(clear_side, 9.0)

	_style_clear(clear_btn, compact)
	clear_btn.custom_minimum_size = Vector2.ZERO
	clear_btn.anchor_left = 0.0
	clear_btn.anchor_top = 0.0
	clear_btn.anchor_right = 0.0
	clear_btn.anchor_bottom = 0.0
	clear_btn.offset_left = sz.x - inset - clear_side
	clear_btn.offset_top = inset
	clear_btn.offset_right = sz.x - inset
	clear_btn.offset_bottom = inset + clear_side

	var mark: ClearMark = clear_btn.get_node_or_null("Mark")
	if mark != null:
		mark.stroke = 1.7 if compact else 1.6
		mark.queue_redraw()

	var qty_top := clear_btn.offset_bottom + gap
	# Label glyphs and outline paint past the control rect. Keep extra room
	# so the count stays off the slot's bottom gold border.
	var qty_bottom := sz.y - inset - (0.0 if compact else 3.0)
	if qty_bottom < qty_top + 6.0:
		qty_bottom = minf(sz.y - 2.0, qty_top + 6.0)
	var qty_h := maxf(6.0, qty_bottom - qty_top)
	var qty_mark: QtyMark = btn.get_node_or_null("QtyMark")
	qty.visible = not compact or qty.text == ""
	if qty_mark != null:
		qty_mark.visible = compact and qty.text != ""
		# One bitmap pixel stays about one screen pixel, and the 5-row
		# glyph must fit under the X without crossing its border.
		qty_mark.pixel = minf(1.0 / scale, qty_h / 5.0)
		qty_mark.label_text = qty.text
		qty_mark.queue_redraw()

	var font_px := clampi(int(floor(qty_h)), 9, 12)
	qty.add_theme_constant_override("outline_size", 1)
	qty.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	qty.add_theme_font_size_override("font_size", font_px)
	UIStyle.apply_font(qty, font_px)
	qty.clip_text = false
	var qsz := qty.get_minimum_size()
	var qty_w := maxf(ceilf(qsz.x) + 1.0, 16.0)
	if compact and qty_mark != null:
		qty_w = maxf(qty_mark.text_width(), 8.0)
	qty_w = minf(qty_w, sz.x - inset - 2.0)

	qty.anchor_left = 0.0
	qty.anchor_top = 0.0
	qty.anchor_right = 0.0
	qty.anchor_bottom = 0.0
	var qty_right := sz.x - inset - (1.0 if compact else 0.0)
	qty.offset_right = qty_right
	qty.offset_left = qty_right - qty_w
	qty.offset_top = qty_top
	qty.offset_bottom = qty_bottom
	if qty_mark != null:
		qty_mark.anchor_left = 0.0
		qty_mark.anchor_top = 0.0
		qty_mark.anchor_right = 0.0
		qty_mark.anchor_bottom = 0.0
		qty_mark.offset_left = qty.offset_left
		qty_mark.offset_top = qty.offset_top
		qty_mark.offset_right = qty.offset_right
		qty_mark.offset_bottom = qty.offset_bottom

	# Icon stays on the left, square, and clear of the X. Quantity may overlap it.
	var icon_side := minf(sz.y - 4.0, clear_btn.offset_left - 3.0)
	icon_side = clampf(icon_side, 10.0, sz.y - 2.0)
	var icon_top := (sz.y - icon_side) * 0.5
	icon.anchor_left = 0.0
	icon.anchor_top = 0.0
	icon.anchor_right = 0.0
	icon.anchor_bottom = 0.0
	icon.offset_left = 2.0
	icon.offset_top = icon_top
	icon.offset_right = 2.0 + icon_side
	icon.offset_bottom = icon_top + icon_side


func _layout_all_slots() -> void:
	for btn in _slots:
		_layout_slot(btn)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_all_slots()


func _load_shortcuts() -> void:
	_assigned = []
	for _i in SLOT_COUNT:
		_assigned.append("")
	if GameState == null or not GameState.has_method("combat_item_shortcut"):
		return
	for i in SLOT_COUNT:
		_assigned[i] = str(GameState.combat_item_shortcut(i))


func _on_clear_pressed(index: int) -> void:
	clear_slot(index)


func _on_slot_pressed(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	if assigned_id(index) != "":
		use_assigned(index)
		return
	if _open_index == index and _picker.visible:
		_close_picker()
		return
	_open_index = index
	_rebuild_picker()
	_dim.visible = true
	_picker.visible = true


func _close_picker() -> void:
	_open_index = -1
	if _dim:
		_dim.visible = false
	if _picker:
		_picker.visible = false


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_picker()


func _rebuild_picker() -> void:
	for child in _picker_box.get_children():
		child.queue_free()
	var title := UIStyle.label(tr("COMBAT_ITEMS"), 13, UIStyle.GOLD_BRIGHT)
	_picker_box.add_child(title)
	var current := assigned_id(_open_index)
	if current != "":
		var item: Dictionary = GameState.get_item(current) if GameState else {}
		var use_btn := Button.new()
		use_btn.name = "UseAssigned"
		use_btn.text = tr("COMBAT_USE") % I18n.a(str(item.get("name", current)))
		use_btn.custom_minimum_size = Vector2(0, 28)
		use_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_text_look(use_btn, 12, 28)
		use_btn.pressed.connect(func(): use_assigned(_open_index))
		_picker_box.add_child(use_btn)
	var owned := _owned_usable()
	if owned.is_empty():
		var empty := UIStyle.label(tr("COMBAT_YOU_HAVE_NO_USABLE_ITEMS"), 12, UIStyle.TEXT_DIM)
		empty.name = "PickerEmpty"
		_picker_box.add_child(empty)
		_fit_picker()
		return
	for item in owned:
		_picker_box.add_child(_make_pick_row(item))
	_fit_picker()


func _make_pick_row(item: Dictionary) -> Button:
	var item_id := str(item.get("id", ""))
	var btn := Button.new()
	btn.name = "Pick_%s" % item_id
	btn.set_meta("item_id", item_id)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.custom_minimum_size = Vector2(220, 28)
	for state in ["normal", "hover", "pressed"]:
		## A hairline below each row, and a gold tint under the pointer.
		var box := StyleBoxFlat.new()
		box.bg_color = Color(UIStyle.GOLD, 0.0 if state == "normal" else 0.18)
		box.border_color = Color(UIStyle.GOLD, 0.16)
		box.border_width_bottom = 1
		btn.add_theme_stylebox_override(state, box)
	var qty := GameState.inventory_qty(item_id) if GameState else 0
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_top = 3
	row.offset_right = -6
	row.offset_bottom = -3
	row.add_theme_constant_override("separation", 6)
	btn.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(18, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = ItemUI.load_icon(item)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var name := UIStyle.label("%s   x%d" % I18n.a([str(item.get("name", item_id)), qty]), 12, UIStyle.TEXT)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name)
	btn.pressed.connect(func(): assign_slot(_open_index, item_id))
	return btn


func _fit_picker() -> void:
	var rows := _picker_box.get_child_count()
	var h := 16 + rows * 30
	h = clampi(h, 64, 280)
	var bottom := _picker.offset_bottom
	_picker.offset_top = bottom - float(h)


func _owned_usable() -> Array:
	var found: Array = []
	var seen := {}
	if GameState == null:
		return found
	for entry in GameState.inventory:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item_id := str(entry.get("id", ""))
		if item_id == "" or seen.has(item_id):
			continue
		if GameState.inventory_qty(item_id) <= 0:
			continue
		var item: Dictionary = GameState.get_item(item_id)
		if not _is_usable(item):
			continue
		seen[item_id] = true
		found.append(item)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _potion_rank(str(a.get("id", ""))) < _potion_rank(str(b.get("id", "")))
	)
	return found


func _is_usable(item: Dictionary) -> bool:
	if item.is_empty() or _blocked_here(item):
		return false
	return float(item.get("heal", 0)) > 0.0 \
		or float(item.get("heal_mp", 0)) > 0.0 \
		or float(item.get("buff_atk", 0)) > 0.0 \
		or str(item.get("party_buff", "")) != "" \
		or float(item.get("bomb_damage", 0)) > 0.0 \
		or str(item.get("summon_role", "")) != ""


func _potion_rank(item_id: String) -> int:
	var idx := POTION_ORDER.find(item_id)
	return idx if idx >= 0 else 100


func _tray_style() -> StyleBoxFlat:
	var s := UIStyle.hud_style()
	s.set_content_margin_all(5)
	return s


func _slot_style(hot: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UIStyle.TEXT_DIM, 0.07)
	s.border_color = UIStyle.GOLD_BRIGHT if hot else Color(UIStyle.GOLD, 0.4)
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.set_content_margin_all(1)
	return s


func _clear_style(compact: bool) -> StyleBoxFlat:
	var clear_style := StyleBoxFlat.new()
	# Gold face with a dark ×, matching the approved slot drawing.
	clear_style.bg_color = Color(0.78, 0.62, 0.28, 1.0)
	clear_style.border_color = UIStyle.GOLD_BRIGHT
	clear_style.set_border_width_all(1)
	clear_style.set_corner_radius_all(1 if compact else 2)
	clear_style.content_margin_left = 0
	clear_style.content_margin_right = 0
	clear_style.content_margin_top = 0
	clear_style.content_margin_bottom = 0
	return clear_style


func _style_clear(clear_btn: Button, compact: bool) -> void:
	var clear_style := _clear_style(compact)
	clear_btn.add_theme_stylebox_override("normal", clear_style)
	clear_btn.add_theme_stylebox_override("hover", clear_style)
	clear_btn.add_theme_stylebox_override("pressed", clear_style)
	clear_btn.add_theme_stylebox_override("focus", clear_style)


class ClearMark extends Control:
	var stroke: float = 1.35

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if size.x < 4.0 or size.y < 4.0:
			return
		var pad := maxf(2.0, minf(size.x, size.y) * 0.26)
		var col := Color(0.12, 0.08, 0.04, 1)
		var a := Vector2(pad, pad)
		var b := Vector2(size.x - pad, size.y - pad)
		var c := Vector2(size.x - pad, pad)
		var d := Vector2(pad, size.y - pad)
		draw_line(a, b, col, stroke, true)
		draw_line(c, d, col, stroke, true)


class QtyMark extends Control:
	## 3×5 pixel digits. One bitmap pixel maps to about one screen pixel,
	## so the count stays readable after the 844×390 canvas shrink.
	var label_text: String = ""
	var pixel: float = 1.85
	const GLYPHS := {
		"x": ["#.#", ".#.", "#.#", ".#.", "#.#"],
		"0": ["###", "#.#", "#.#", "#.#", "###"],
		"1": [".#.", "##.", ".#.", ".#.", "###"],
		"2": ["###", "..#", "###", "#..", "###"],
		"3": ["###", "..#", "###", "..#", "###"],
		"4": ["#.#", "#.#", "###", "..#", "..#"],
		"5": ["###", "#..", "###", "..#", "###"],
		"6": ["###", "#..", "###", "#.#", "###"],
		"7": ["###", "..#", "..#", "..#", "..#"],
		"8": ["###", "#.#", "###", "#.#", "###"],
		"9": ["###", "#.#", "###", "..#", "###"],
	}

	func text_width() -> float:
		if label_text == "":
			return 0.0
		var n := label_text.length()
		return float(n * 3 + maxi(n - 1, 0)) * pixel

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if label_text == "" or pixel < 0.5:
			return
		var col := UIStyle.GOLD_BRIGHT if UIStyle != null else Color(1.0, 0.88, 0.45)
		var shadow := Color(0, 0, 0, 0.9)
		var w := text_width()
		var h := 5.0 * pixel
		var origin := Vector2(size.x - w, size.y - h)
		_paint(origin + Vector2(pixel * 0.35, pixel * 0.35), shadow)
		_paint(origin, col)

	func _paint(origin: Vector2, col: Color) -> void:
		var cursor := origin.x
		for i in label_text.length():
			var ch := label_text.substr(i, 1)
			var rows: Array = GLYPHS.get(ch, [])
			for y in rows.size():
				var row := str(rows[y])
				for x in row.length():
					if row.substr(x, 1) != "#":
						continue
					draw_rect(Rect2(cursor + float(x) * pixel, origin.y + float(y) * pixel, pixel, pixel), col, true)
			cursor += 4.0 * pixel
