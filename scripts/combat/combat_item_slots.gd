extends Control

## Bottom-right combat consumable slots.
## Empty slot: click opens the owned-item list and registers the pick.
## Registered slot: click uses that item.
## The slot under the mouse lights up and shows an X that clears it. On a touch screen a long
## press shows the X, and that press does not use the item.

const I18n = preload("res://scripts/core/i18n.gd")
const SiegeItemRules := preload("res://scripts/combat/siege_item_rules.gd")
const SLOT_COUNT := 10
const SLOT_COLS := 5
const SLOT_ROWS := 2
const SLOT_PX := 46
const SLOT_GAP := 4
## Match the party status panel: left edge 268px from the right, right inset 10px.
const TRAY_LEFT := 268.0
const TRAY_RIGHT := 10.0
const ICON_DIR := "res://assets/items/slots/" ## Made by tools/build_slot_icons.py.
const HOLD_MSEC := 450
const POTION_ORDER := [
	"potion_hp_s", "potion_hp_m", "potion_hp_party", "potion_revive",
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
var _hot: int = -1 ## Slot that is lit and shows its X.
var _hold_slot: int = -1
var _hold_from: int = 0
var _held: bool = false
static var _icons: Dictionary = {}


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
		_paint_slot(i)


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
	set_process(false)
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
	var big := UIStyle.is_big_text()
	var btn := Button.new()
	btn.name = "ItemSlot%d" % index
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for part in ["Shadow", "Icon"]:
		var picture := TextureRect.new()
		picture.name = part
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		## The pictures are shrunk with premultiplied alpha, which keeps dark fringes off the outline.
		var blend := CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		picture.material = blend
		if part == "Shadow":
			picture.modulate = Color(0, 0, 0, 0.55)
		btn.add_child(picture)
	var plus := UIStyle.label("+", 18 if big else 14, UIStyle.TEXT_DIM)
	plus.name = "Plus"
	plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(plus)
	var qty := UIStyle.number_label("", 15 if big else 11, UIStyle.TEXT)
	qty.name = "Qty"
	qty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	qty.offset_right = -3
	qty.offset_bottom = 2
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	qty.add_theme_color_override("font_outline_color", UIStyle.SHADE)
	qty.add_theme_constant_override("outline_size", 5)
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(qty)

	var clear_btn := Button.new()
	clear_btn.name = "Clear"
	clear_btn.visible = false
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		clear_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	clear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var mark := ClearMark.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	clear_btn.add_child(mark)
	clear_btn.pressed.connect(_on_clear_pressed.bind(index))
	btn.add_child(clear_btn)

	btn.resized.connect(_paint_slot.bind(index))
	btn.gui_input.connect(_on_slot_input.bind(index))
	btn.pressed.connect(_on_slot_pressed.bind(index))
	return btn


func _paint_slot(index: int) -> void:
	if index >= _slots.size():
		return
	var btn: Button = _slots[index]
	var item_id := assigned_id(index)
	var item: Dictionary = GameState.get_item(item_id) if item_id != "" and GameState != null else {}
	var hot := index == _hot
	var look := [hot, item.is_empty()]
	if btn.get_meta("look", []) != look: ## Repainted on every hit, so leave the theme alone.
		btn.set_meta("look", look)
		var style := _slot_style(hot, item.is_empty())
		for state in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(state, style)
	(btn.get_node("Qty") as Label).text = "" if item.is_empty() else str(GameState.inventory_qty(item_id))
	var clear_btn: Button = btn.get_node("Clear")
	clear_btn.visible = hot and not item.is_empty()
	## The X must leave the middle of the slot free for use; after a long press a finger gets more.
	var reach := 30.0 if _held else ClearMark.side()
	clear_btn.offset_left = -reach
	clear_btn.offset_bottom = reach
	var plus: Label = btn.get_node("Plus")
	plus.visible = item.is_empty()
	plus.modulate.a = 1.0 if hot else 0.35

	var icon: TextureRect = btn.get_node("Icon")
	var shadow: TextureRect = btn.get_node("Shadow")
	var scale_now := _screen_scale()
	icon.texture = null if item.is_empty() or btn.size.x < 12.0 else _icon(item, (btn.size - Vector2(6, 4)) * scale_now)
	shadow.texture = icon.texture
	if icon.texture == null:
		return
	## One picture pixel on one screen pixel, or the outline turns rough again.
	var side := icon.texture.get_size() / scale_now
	var corner := btn.global_position + (btn.size - side) * 0.5
	icon.size = side
	icon.position = (corner * scale_now).round() / scale_now - btn.global_position
	shadow.size = side
	shadow.position = icon.position + Vector2(0, 1.5)


func _screen_scale() -> float:
	var scaled := get_viewport().get_screen_transform().get_scale().y if is_inside_tree() else 1.0
	return scaled if scaled >= 0.25 else 1.0 ## Headless reports a tiny dummy scale.


## The item's picture shrunk once, smoothly, to the pixels it covers.
static func _icon(item: Dictionary, box: Vector2) -> Texture2D:
	var path := ICON_DIR + str(item.get("icon", "")).get_file()
	var source: Texture2D = load(path) if ResourceLoader.exists(path) else ItemUI.load_icon(item)
	if source == null:
		return null
	var ratio := minf(box.x / source.get_width(), box.y / source.get_height())
	var px := Vector2i((source.get_size() * ratio).round()).max(Vector2i.ONE)
	var key := "%s|%s" % [source.resource_path, px]
	if not _icons.has(key):
		var img := source.get_image()
		if img == null or img.is_empty():
			return source
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		img.premultiply_alpha()
		img.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
		_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]


func _set_hot(index: int) -> void:
	if index == _hot:
		return
	var before := _hot
	_hot = index
	for i in [before, index]:
		if i >= 0:
			_paint_slot(i)


## Touches also arrive as mouse events, marked with the emulation device.
func _on_slot_input(event: InputEvent, index: int) -> void:
	var touch := event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseMotion and not touch:
		_set_hot(index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = false
			if touch:
				_set_hot(-1)
			_hold_slot = index if touch and assigned_id(index) != "" else -1
			_hold_from = Time.get_ticks_msec()
		else:
			_hold_slot = -1
		set_process(_hold_slot >= 0)


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - _hold_from < HOLD_MSEC:
		return
	set_process(false)
	_held = true
	_set_hot(_hold_slot)


## The light goes out when the mouse leaves the slot, or at the next press elsewhere.
func _input(event: InputEvent) -> void:
	if _hot < 0:
		return
	var leaves: bool = event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION
	var press: bool = event is InputEventMouseButton and event.pressed
	if (leaves or press) and not _slots[_hot].get_global_rect().has_point(event.position):
		_held = false
		_set_hot(-1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		## The window may keep the slots at one size and still change their pixels.
		refresh_qty.call_deferred()
	elif what == NOTIFICATION_WM_MOUSE_EXIT and not _held:
		_set_hot(-1)


func _load_shortcuts() -> void:
	_assigned = []
	for _i in SLOT_COUNT:
		_assigned.append("")
	if GameState == null or not GameState.has_method("combat_item_shortcut"):
		return
	for i in SLOT_COUNT:
		_assigned[i] = str(GameState.combat_item_shortcut(i))


func _on_clear_pressed(index: int) -> void:
	_held = false
	_set_hot(-1)
	clear_slot(index)


func _on_slot_pressed(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT or _held:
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
	btn.custom_minimum_size = Vector2(220, 30)
	for state in ["normal", "hover", "pressed"]:
		## A hairline below each row, and a light back under the pointer.
		var box := StyleBoxFlat.new()
		box.bg_color = Color(UIStyle.TEXT_DIM, 0.0 if state == "normal" else 0.38)
		box.border_color = Color(UIStyle.GOLD, 0.16)
		box.border_width_bottom = 2 if UIStyle.is_big_text() else 1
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
	icon.custom_minimum_size = Vector2(26, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon(item, Vector2(26, 24) * _screen_scale())
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	icon.material = blend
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
	var h := 16 + rows * 33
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
		or int(item.get("revive_hp_percent", 0)) > 0 \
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


func _slot_style(hot: bool, empty: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UIStyle.TEXT_DIM, (0.18 if empty else 0.38) if hot else (0.05 if empty else 0.12))
	s.set_corner_radius_all(4)
	if hot:
		s.border_color = UIStyle.GOLD_BRIGHT
		s.set_border_width_all(2 if UIStyle.is_big_text() else 1)
	return s


class ClearMark extends Control:
	static func side() -> float:
		return 20.0 if UIStyle.is_big_text() else 18.0

	func _draw() -> void:
		var middle := Vector2(size.x - side() * 0.5, side() * 0.5)
		var arm := side() * 0.17
		draw_circle(middle, side() * 0.36, Color(UIStyle.SHADE, 0.6))
		for turn in [Vector2(1, 1), Vector2(1, -1)]:
			draw_line(middle - turn * arm, middle + turn * arm, UIStyle.GOLD_BRIGHT, 2.0 if UIStyle.is_big_text() else 1.3, true)
