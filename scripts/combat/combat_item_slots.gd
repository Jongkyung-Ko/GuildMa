extends Control

## Bottom-right combat consumable slots.
## Each slot is half the mockup flask (32px vs ~64px).
## Empty slot: click opens the owned-item list and registers the pick.
## Registered slot: click uses that item. Each registered slot has its own X to clear.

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
	return str(_assigned[index])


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
		return {"ok": false, "reason": "없는 아이템"}
	var item_id := assigned_id(index)
	if item_id == "":
		return {"ok": false, "reason": "아이템이 없습니다"}
	var result: Dictionary = _manager.use_combat_item(item_id)
	_close_picker()
	refresh_qty()
	return result


func refresh_qty() -> void:
	for i in SLOT_COUNT:
		var btn: Button = _slots[i]
		var icon: TextureRect = btn.get_node("Icon")
		var qty: Label = btn.get_node("Qty")
		var item_id := str(_assigned[i])
		var clear_btn: Button = btn.get_node_or_null("Clear")
		if item_id == "" or GameState == null:
			icon.texture = null
			qty.text = ""
			if clear_btn:
				clear_btn.visible = false
			continue
		var item: Dictionary = GameState.get_item(item_id)
		icon.texture = ItemUI.load_icon(item) if not item.is_empty() else null
		qty.text = "x%d" % GameState.inventory_qty(item_id)
		if clear_btn:
			clear_btn.visible = true


func set_bottom_pad(pad: float) -> void:
	_bottom_pad = maxf(8.0, pad)
	_apply_tray_offsets()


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

	_picker = PanelContainer.new()
	_picker.name = "ItemPicker"
	_picker.visible = false
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_picker.add_theme_stylebox_override("panel", UIStyle.panel_style())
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
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 2
	icon.offset_top = 2
	icon.offset_right = -2
	icon.offset_bottom = -2
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.add_child(icon)
	var qty := Label.new()
	qty.name = "Qty"
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	qty.offset_left = -34
	qty.offset_top = -14
	qty.offset_right = -2
	qty.offset_bottom = -1
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty.add_theme_font_size_override("font_size", 11)
	qty.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	qty.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	qty.add_theme_constant_override("outline_size", 2)
	UIStyle.apply_font(qty, 11)
	btn.add_child(qty)
	var clear_btn := Button.new()
	clear_btn.name = "Clear"
	clear_btn.text = "×"
	clear_btn.visible = false
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	clear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clear_btn.offset_left = -16
	clear_btn.offset_top = 1
	clear_btn.offset_right = -1
	clear_btn.offset_bottom = 17
	clear_btn.add_theme_font_size_override("font_size", 12)
	clear_btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	var clear_style := StyleBoxFlat.new()
	clear_style.bg_color = Color(0.08, 0.06, 0.04, 0.92)
	clear_style.border_color = UIStyle.GOLD
	clear_style.set_border_width_all(1)
	clear_style.set_corner_radius_all(2)
	clear_btn.add_theme_stylebox_override("normal", clear_style)
	clear_btn.add_theme_stylebox_override("hover", clear_style)
	clear_btn.add_theme_stylebox_override("pressed", clear_style)
	clear_btn.add_theme_stylebox_override("focus", clear_style)
	clear_btn.pressed.connect(_on_clear_pressed.bind(index))
	btn.add_child(clear_btn)
	btn.pressed.connect(_on_slot_pressed.bind(index))
	return btn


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
	var title := UIStyle.label("사용할 아이템", 13, UIStyle.GOLD_BRIGHT)
	_picker_box.add_child(title)
	var current := assigned_id(_open_index)
	if current != "":
		var item: Dictionary = GameState.get_item(current) if GameState else {}
		var use_btn := Button.new()
		use_btn.name = "UseAssigned"
		use_btn.text = "사용  %s" % str(item.get("name", current))
		use_btn.custom_minimum_size = Vector2(0, 28)
		use_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_button(use_btn)
		use_btn.add_theme_font_size_override("font_size", 12)
		use_btn.pressed.connect(func(): use_assigned(_open_index))
		_picker_box.add_child(use_btn)
	var owned := _owned_usable()
	if owned.is_empty():
		var empty := UIStyle.label("보유한 사용 아이템이 없습니다", 12, UIStyle.TEXT_DIM)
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
	var name := UIStyle.label("%s   x%d" % [str(item.get("name", item_id)), qty], 12, UIStyle.TEXT)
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
	if item.is_empty():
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
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.06, 0.09, 0.92)
	s.border_color = UIStyle.GOLD
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s


func _slot_style(hot: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	s.border_color = UIStyle.GOLD_BRIGHT if hot else UIStyle.GOLD
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 1
	s.content_margin_right = 1
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	return s
