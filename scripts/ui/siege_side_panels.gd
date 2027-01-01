extends RefCounted
class_name SiegeSidePanels

## Interactive left/right siege panels. Keeps package sizes; no combat AI.

## Left plate matches the supplied 864×1152 reference (3:4) inside the 776px column.
const I18n = preload("res://scripts/core/i18n.gd")
const LEFT_W := 356.0
const RIGHT_W := 356.0
const MAIN_H := 776.0
const TOP_H := 64.0
const CENTER_W := 936.0
const RIGHT_REF := "res://assets/ui/siege/right_battle_ref.png"
const RIGHT_PLATE := Vector2(528, 1152)
const LEFT_REF := "res://assets/ui/siege/left_battle_live.png"
const REF_PLATE := Vector2(864, 1152)
const MINIMAP_SIZE := Vector2(200, 112)
const MAP_FULL := Vector2(4288, 3104)
const MEMBER_COLS := 3
const MEMBER_VISIBLE_MAX := 18
const ITEM_COLS := 4

const COL_ATK := Color(0.35, 0.62, 0.95)
const COL_DEF := Color(0.9, 0.35, 0.38)
const COL_GOLD := Color(1.0, 0.88, 0.45)
const COL_TEXT := Color(0.95, 0.93, 0.88)
const COL_DIM := Color(0.72, 0.7, 0.64)
const COL_OK := Color(0.45, 0.85, 0.5)
const COL_WARN := Color(0.95, 0.75, 0.25)
const COL_BAD := Color(0.9, 0.35, 0.35)
const COL_MP := Color(0.35, 0.65, 0.95)
const PANEL_EDGE := Color(0.82, 0.68, 0.32, 0.55)

const JOB_ICON := {
	"lord": "res://assets/icons/job/job_leader.png",
	"tank": "res://assets/icons/job/job_tank.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"mage": "res://assets/icons/job/job_mage.png",
}
const BUFF_ICON := {
	"atk": "res://assets/icons/siege/buff_sword.png",
	"def": "res://assets/icons/siege/buff_fortress.png",
	"rally": "res://assets/icons/siege/buff_rally.png",
}
const GATE_ATTACK_ICON := {
	"서문": "res://assets/icons/siege/gate_west_attack.png",
	"중문": "res://assets/icons/siege/gate_center_attack.png",
	"동문": "res://assets/icons/siege/gate_east_attack.png",
}
const ICON_ALLY := "res://assets/icons/siege/faction_ally.png"
const ICON_ENEMY := "res://assets/icons/siege/faction_enemy.png"
const ICON_GATE := "res://assets/icons/siege/gate_door.png"
const ICON_HP := "res://assets/icons/stat/stat_hp.png"
const ICON_MP := "res://assets/icons/siege/stat_mp.png"

const Zones := preload("res://scripts/ui/siege_zones.gd")
const ItemRules := preload("res://scripts/combat/siege_item_rules.gd")
## Camera focus points on the 4288×3104 plate — painted gate passages.
const GATE_CAM := Zones.GATE_CENTER

var host: Control ## Design1648x928
var camera_goto: Callable ## func(center_on_plate: Vector2)
var toast: Callable ## func(msg: String)
var speech_command: Callable
var speech_buff: Callable

var gates: Dictionary = {} ## name -> {atk, def, state, atk_hp, atk_max, def_hp, def_max}
var buffs: Dictionary = {} ## id -> {name, active, desc}
var items: Array = [] ## {id, name, count, color, icon}
var commands: Dictionary = {} ## gate -> command string
var members: Array = [] ## member dicts for grid
## Live faction totals (summed across gates).
var faction_totals: Dictionary = {
	"atk_hp": 0.0, "atk_max": 0.0, "def_hp": 0.0, "def_max": 0.0,
	"atk_cp": 0, "def_cp": 0, "atk_n": 0, "def_n": 0,
}

var _gate_rows: Dictionary = {}
var _hp_rows: Dictionary = {}
var _buff_btns: Dictionary = {}
var _item_btns: Array = []
var _cmd_opts: Dictionary = {}
var _lord_btns: Dictionary = {}
var lord_goto: Callable
var use_item: Callable ## func(item_id: String) -> Dictionary {ok, reason, message}
var replace_member: Callable ## func(source_id: String) -> void
var _member_grid: GridContainer
var _detail_panel: PanelContainer
var _detail_body: Label
var _minimap: Control
var _minimap_tex: TextureRect
var _minimap_view: ColorRect
var _atk_dot: ColorRect
var _def_dot: ColorRect
var _lord_dot: ColorRect
var _get_cam: Callable
var _get_zoom: Callable
var _map_plate_tex: Texture2D
var _faction_cards: Dictionary = {}
var _live_cp: Dictionary = {}
var _live_hp: Dictionary = {}
var _live_fill: Dictionary = {}
var _live_track: Dictionary = {} ## "atk"|"def" -> card root
var _member_cell_size := Vector2(110, 70)
var _gate_row_sig: Dictionary = {}
var _member_cell_sig: String = ""
var _gate_style_idle: StyleBoxFlat = null
var _gate_style_attack: StyleBoxFlat = null
var _lord_gate_shown: String = ""
var lord_policy: String = "rear"
var set_lord_policy: Callable
var _support_btns: Dictionary = {}
var _policy_btns: Dictionary = {}
var _member_title: Label
var member_gate := ""
var _member_empty: Label
var _rainbow: Control


func setup(p_host: Control, map_tex: Texture2D, p_camera_goto: Callable, p_toast: Callable, p_get_cam: Callable, p_get_zoom: Callable) -> void:
	host = p_host
	_map_plate_tex = map_tex
	camera_goto = p_camera_goto
	toast = p_toast
	_get_cam = p_get_cam
	_get_zoom = p_get_zoom
	_init_test_data()
	_build_left()
	_build_right()
	refresh_all()


func _init_test_data() -> void:
	gates = {
		"서문": {"atk": 12, "def": 15, "state": "공격 중", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0, "gate_hp": 800, "gate_max": 800},
		"중문": {"atk": 8, "def": 18, "state": "정상", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0, "gate_hp": 800, "gate_max": 800},
		"동문": {"atk": 14, "def": 11, "state": "돌파", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0, "gate_hp": 800, "gate_max": 800},
		"탑": {"atk": 0, "def": 10, "state": "정상", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0, "gate_hp": 5550, "gate_max": 5550},
	}
	buffs = {
		"atk": {"name": "SIEGE_ATTACK_UP", "active": false, "desc": "SIEGE_ALLIES_ATTACK_15"},
		"def": {"name": "SIEGE_DEFENSE_UP", "active": false, "desc": "SIEGE_ALLIES_DEFENSE_10"},
		"rally": {"name": "SIEGE_BATTLE_RALLY", "active": false, "desc": "SIEGE_MORALE_UP_MOVE_SPEED_5"},
	}
	## Battle tray is rebuilt from GameState.inventory (shop-bought + starter siege gear).
	items = []
	## Siege (attacker) menus map 1:1 to gate attack commands.
	commands = {"서문": "공격", "중문": "공격", "동문": "공격"}
	members = [
		{"name": "마르크", "job": "tank", "job_name": tr("COMMON_TANK"), "hp": 820, "max_hp": 900, "mp": 120, "max_mp": 160, "level": 4, "cp": 220, "state": "전투 중", "portrait": "res://assets/sprites/characters/portrait_tank.png"},
		{"name": "레이나", "job": "dps", "job_name": tr("COMMON_DPS"), "hp": 540, "max_hp": 620, "mp": 90, "max_mp": 140, "level": 4, "cp": 210, "state": "전투 중", "portrait": "res://assets/sprites/characters/portrait_dps.png"},
		{"name": "카이", "job": "healer", "job_name": tr("COMMON_HEALER"), "hp": 480, "max_hp": 560, "mp": 200, "max_mp": 260, "level": 3, "cp": 185, "state": "대기", "portrait": "res://assets/sprites/characters/portrait_healer.png"},
		{"name": "린", "job": "mage", "job_name": tr("COMMON_MAGE"), "hp": 210, "max_hp": 500, "mp": 180, "max_mp": 280, "level": 3, "cp": 190, "state": "부상", "portrait": "res://assets/sprites/characters/portrait_mage.png"},
		{"name": "보린", "job": "tank", "job_name": tr("COMMON_TANK"), "hp": 760, "max_hp": 880, "mp": 100, "max_mp": 150, "level": 3, "cp": 175, "state": "전투 중", "portrait": "res://assets/sprites/characters/portrait_tank.png"},
		{"name": "세라", "job": "dps", "job_name": tr("COMMON_DPS"), "hp": 600, "max_hp": 640, "mp": 110, "max_mp": 160, "level": 3, "cp": 180, "state": "대기", "portrait": "res://assets/sprites/characters/portrait_dps.png"},
	]


func _panel_shell(size: Vector2, pos: Vector2, node_name: String) -> VBoxContainer:
	var shell := Control.new()
	shell.name = node_name
	shell.position = pos
	shell.size = size
	shell.custom_minimum_size = size
	shell.clip_contents = true
	host.add_child(shell)

	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.96)
	sb.border_color = PANEL_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	bg.add_theme_stylebox_override("panel", sb)
	shell.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	shell.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	margin.add_child(vb)
	return vb


func _section(parent: VBoxContainer, title: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	parent.add_child(wrap)
	var t := UIStyle.label(title, 12, COL_GOLD)
	wrap.add_child(t)
	var line := ColorRect.new()
	line.color = Color(0.82, 0.68, 0.32, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	wrap.add_child(body)
	return body


func _build_left() -> void:
	## Narrow column, but the reference plate keeps its 864×1152 aspect.
	var shell := Control.new()
	shell.name = "LeftSituation"
	shell.position = Vector2(0, TOP_H)
	shell.size = Vector2(LEFT_W, MAIN_H)
	shell.custom_minimum_size = shell.size
	shell.clip_contents = true
	host.add_child(shell)

	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.055, 0.03, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(bg)

	var plate := TextureRect.new()
	plate.name = "LeftRefPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate.texture = _load_tex(LEFT_REF)
	var plate_size := Vector2(LEFT_W, LEFT_W * REF_PLATE.y / REF_PLATE.x)
	plate.position = Vector2.ZERO
	plate.size = plate_size
	plate.custom_minimum_size = plate_size
	shell.add_child(plate)

	## Live CP / HP sit where the plate's baked numbers were.
	_live_cp["atk"] = _plate_label(shell, Rect2(268, 176, 322, 70), 30, Color(0.95, 0.80, 0.45))
	_live_hp["atk"] = _plate_label(shell, Rect2(300, 276, 260, 42), 16, Color(0.93, 0.90, 0.84))
	_live_cp["def"] = _plate_label(shell, Rect2(268, 412, 322, 78), 30, Color(0.95, 0.80, 0.45))
	_live_hp["def"] = _plate_label(shell, Rect2(300, 524, 260, 42), 16, Color(0.93, 0.90, 0.84))
	_live_fill["atk"] = _plate_bar(shell, Rect2(286, 252, 316, 14), Color(0.12, 0.50, 0.95))
	_live_fill["def"] = _plate_bar(shell, Rect2(286, 500, 326, 13), Color(0.90, 0.24, 0.14))
	_refresh_left_live()
	_mount_lord_controls(shell)
	_mount_item_grid(shell)
	shell.move_child(shell.get_node("LordControls"), -1)


func _plate_scale() -> float:
	return LEFT_W / REF_PLATE.x


func _plate_to_local(r: Rect2) -> Rect2:
	var s := _plate_scale()
	return Rect2(r.position * s, r.size * s)


func _plate_label(parent: Control, ref_rect: Rect2, font_size: int, color: Color) -> Label:
	var local := _plate_to_local(ref_rect)
	var lbl := Label.new()
	lbl.position = local.position
	lbl.size = local.size
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shown := maxi(9, int(round(float(font_size) * LEFT_W / 582.0)))
	lbl.add_theme_font_size_override("font_size", shown)
	if UIStyle:
		UIStyle.apply_font(lbl, shown)
	parent.add_child(lbl)
	return lbl


func _plate_bar(parent: Control, ref_rect: Rect2, color: Color) -> Panel:
	var local := _plate_to_local(ref_rect)
	var fill := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(maxf(2.0, local.size.y * 0.5)))
	fill.add_theme_stylebox_override("panel", sb)
	fill.position = local.position
	fill.size = local.size
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)
	_live_track[fill] = local.size.x
	return fill


func _refresh_left_live() -> void:
	_paint_side_live("atk")
	_paint_side_live("def")


func _paint_side_live(side: String) -> void:
	var is_atk := side == "atk"
	var hp := float(faction_totals.get("atk_hp" if is_atk else "def_hp", 0))
	var mx := float(faction_totals.get("atk_max" if is_atk else "def_max", 0))
	var cp := int(faction_totals.get("atk_cp" if is_atk else "def_cp", 0))
	var ceiling := maxf(mx, hp)
	var ratio := 0.0 if ceiling <= 0.01 else clampf(hp / ceiling, 0.0, 1.0)
	var cp_lbl: Label = _live_cp.get(side)
	if cp_lbl:
		cp_lbl.text = "CP  %s" % _fmt_int(cp)
	var hp_lbl: Label = _live_hp.get(side)
	if hp_lbl:
		hp_lbl.text = "HP  %d / %d" % [int(round(hp)), int(round(ceiling))]
	var fill: Panel = _live_fill.get(side)
	if fill:
		var full_w := float(_live_track.get(fill, fill.size.x))
		var w := full_w * ratio
		if ratio > 0.02:
			w = maxf(w, fill.size.y)
		fill.size.x = w
		fill.visible = w > 0.5


func _make_faction_card(side: String, title: String, icon_path: String, accent: Color) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Faction_%s" % side
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.12, 0.18, 0.95)
	psb.border_color = accent
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 8
	psb.content_margin_right = 8
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", psb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = _load_tex(icon_path)
	row.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UIStyle.label(title, 12, accent))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var n_lbl := UIStyle.label("SIEGE_0", 10, COL_DIM)
	n_lbl.name = "Count"
	head.add_child(n_lbl)

	var cp_lbl := UIStyle.label("CP 0", 14, COL_GOLD)
	cp_lbl.name = "Cp"
	col.add_child(cp_lbl)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	col.add_child(hp_row)
	var hp_icon := TextureRect.new()
	hp_icon.custom_minimum_size = Vector2(14, 14)
	hp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hp_icon.texture = _load_tex(ICON_HP)
	hp_row.add_child(hp_icon)
	var hp_lbl := UIStyle.label("0 / 0", 11, COL_TEXT)
	hp_lbl.name = "Hp"
	hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(hp_lbl)

	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	col.add_child(bar)

	_faction_cards[side] = panel
	return panel


func _make_gate_attack_btn(gate_name: String) -> Control:
	## One of 서문공격 / 중문공격 / 동문공격 — sets that gate to Attack and focuses it.
	var host_btn := PanelContainer.new()
	host_btn.custom_minimum_size = Vector2(82, 72)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.12, 0.1, 0.08, 0.96)
	psb.border_color = PANEL_EDGE
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(5)
	psb.content_margin_left = 4
	psb.content_margin_right = 4
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	host_btn.add_theme_stylebox_override("panel", psb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	host_btn.add_child(col)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = _load_tex(str(GATE_ATTACK_ICON.get(gate_name, ICON_GATE)))
	col.add_child(icon)

	var lbl := UIStyle.label(tr("SIEGE_ATTACK") % I18n.t("SIEGE_SHORT_%s" % str({"서문": "WEST", "중문": "SOUTH", "동문": "EAST"}[gate_name])), 11, COL_GOLD)
	lbl.name = "Label"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(lbl)
	var state_lbl := UIStyle.label("", 9, COL_DIM)
	state_lbl.name = "State"
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(state_lbl)

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.pressed.connect(func(): _on_gate_attack_pressed(gate_name))
	host_btn.add_child(hit)

	_gate_rows[gate_name] = host_btn
	return host_btn


func _on_gate_attack_pressed(gate_name: String) -> void:
	## Maps siege menus → gate attack command + camera/lord focus.
	if AudioManager:
		AudioManager.play_ui_click()
	commands[gate_name] = "공격"
	var opt: OptionButton = _cmd_opts.get(gate_name) as OptionButton
	if opt != null:
		opt.set_block_signals(true)
		for i in range(opt.item_count):
			if opt.get_item_text(i) == "공격":
				opt.select(i)
				break
		opt.set_block_signals(false)
	_refresh_gate_row(gate_name)
	_on_gate_clicked(gate_name)
	toast.call(tr("SIEGE_ORDERED_ATTACK") % I18n.a(Zones.display_name(gate_name)))


func _make_buff_btn(buff_id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(78, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.text = ""
	b.tooltip_text = str(buffs[buff_id]["name"])
	b.icon = _load_tex(str(BUFF_ICON.get(buff_id, "")))
	b.expand_icon = true
	UIStyle.apply_button(b)
	b.pressed.connect(func(): _on_buff_clicked(buff_id))
	_buff_btns[buff_id] = b
	return b


func _rebuild_items_from_inventory() -> void:
	## Only real bag rows: siege weapons first, then owned consumables.
	## Materials / fake demo rows stay out of the battle tray.
	items.clear()
	if GameState == null:
		return
	if GameState.has_method("grant_starter_siege_weapons"):
		GameState.grant_starter_siege_weapons(3)
	if GameState.has_method("grant_starter_basic_potions"):
		GameState.grant_starter_basic_potions(3)
	var seen := {}
	for it in GameState.catalog_items:
		if str(it.get("category", "")) != "siege":
			continue
		var iid := str(it.get("id", ""))
		var qty := int(GameState.inventory_qty(iid))
		if iid == "" or qty <= 0 or seen.has(iid):
			continue
		if not ItemRules.usable_on_siege_field(it):
			continue
		items.append({
			"id": iid,
			"name": str(it.get("name", iid)),
			"count": qty,
			"icon": str(it.get("icon", "")),
			"inventory": true,
			"category": "siege",
		})
		seen[iid] = true
	for entry in GameState.inventory:
		var iid2 := str(entry.get("id", ""))
		var qty2 := int(entry.get("qty", 0))
		if iid2 == "" or qty2 <= 0 or seen.has(iid2):
			continue
		var def: Dictionary = GameState.get_item(iid2)
		if str(def.get("category", "")) != "consumable":
			continue
		if not ItemRules.usable_on_siege_field(def):
			continue
		items.append({
			"id": iid2,
			"name": str(def.get("name", iid2)),
			"count": qty2,
			"icon": str(def.get("icon", "")),
			"inventory": true,
			"category": "consumable",
		})
		seen[iid2] = true


func _lord_controls_top() -> float:
	return _plate_to_local(Rect2(0, 580, 10, 10)).position.y


func _lord_controls_bottom() -> float:
	return _lord_controls_top() + 208.0


func _lord_control_style(selected: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.36, 0.25, 0.09, 1.0) if selected else Color(0.13, 0.085, 0.05, 1.0)
	if hover:
		sb.bg_color = sb.bg_color.lightened(0.12)
	sb.border_color = COL_GOLD if selected else Color(0.82, 0.68, 0.32, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	return sb


func _style_lord_control(b: Button, selected: bool) -> void:
	b.add_theme_stylebox_override("normal", _lord_control_style(selected))
	b.add_theme_stylebox_override("hover", _lord_control_style(selected, true))
	b.add_theme_stylebox_override("pressed", _lord_control_style(true, true))
	b.add_theme_stylebox_override("disabled", _lord_control_style(selected))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COL_GOLD if selected else COL_TEXT)
	b.add_theme_color_override("font_hover_color", COL_GOLD)
	b.add_theme_color_override("font_pressed_color", COL_GOLD)


func _lord_button(parent: Control, node_name: String, rect: Rect2) -> Button:
	var b := Button.new()
	b.name = node_name
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	_style_lord_control(b, false)
	return b


func _lord_heading(parent: Control, text: String, y: float) -> void:
	var l := UIStyle.label(text, 17, COL_GOLD)
	l.position = Vector2(0, y)
	l.size = Vector2(parent.size.x, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UIStyle.ui_font_bold != null:
		l.add_theme_font_override("font", UIStyle.ui_font_bold)
	parent.add_child(l)


func _mount_lord_controls(shell: Control) -> void:
	var panel := Panel.new()
	panel.name = "LordControls"
	panel.position = Vector2(6, _lord_controls_top())
	panel.size = Vector2(LEFT_W - 12, 208)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.065, 0.04, 1.0)
	bg.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", bg)
	shell.add_child(panel)

	_lord_heading(panel, "SIEGE_LORD_SUPPORT", 1)
	var icons := {"서문": "west", "중문": "south", "동문": "east"}
	var w := (panel.size.x - 12.0 - 12.0) / 3.0
	var i := 0
	for g in ["서문", "중문", "동문"]:
		var b := _lord_button(panel, "LordSupport_%s" % icons[g], Rect2(6.0 + float(i) * (w + 6.0), 32, w, 48))
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.position = Vector2(5, 4)
		icon.size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.texture = _load_tex("res://assets/icons/siege/lord_support_%s.png" % icons[g])
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		## Short name: the button is narrow. The label translates the key itself.
		var l := UIStyle.label("SIEGE_SHORT_%s" % str(icons[g]).to_upper(), 18, COL_TEXT)
		l.position = Vector2(47, 0)
		l.size = Vector2(w - 50, 48)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if UIStyle.ui_font_bold != null:
			l.add_theme_font_override("font", UIStyle.ui_font_bold)
		b.add_child(l)
		b.pressed.connect(_on_lord_support_pressed.bind(g))
		_support_btns[g] = b
		i += 1

	_lord_heading(panel, "SIEGE_LORD_POLICY", 86)
	var pw := panel.size.x - 12.0
	var policies := [
		["attack", "SIEGE_CHARGE", "SIEGE_FIGHTS_CAN_FALL"],
		["rear", "SIEGE_COMMAND", "SIEGE_ATK_25_DMG_15"],
	]
	for j in policies.size():
		var policy: Array = policies[j]
		var id := str(policy[0])
		var b := _lord_button(panel, "LordPolicy_%s" % id, Rect2(6.0, 118.0 + float(j) * 44.0, pw, 40))
		var title := UIStyle.label(str(policy[1]), 18, COL_TEXT)
		title.position = Vector2(12, 0)
		title.size = Vector2(100, 40)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if UIStyle.ui_font_bold != null:
			title.add_theme_font_override("font", UIStyle.ui_font_bold)
		b.add_child(title)
		var desc := UIStyle.label(str(policy[2]), 17, COL_TEXT)
		desc.position = Vector2(116, 0)
		desc.size = Vector2(pw - 128, 40)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(desc)
		b.pressed.connect(_on_lord_policy_pressed.bind(id))
		_policy_btns[id] = b
	retranslate()
	_refresh_lord_controls()


## Tooltips built from parts cannot translate themselves.
func retranslate() -> void:
	for g in _support_btns:
		_support_btns[g].tooltip_text = tr("SIEGE_MOVE_THE_LORD_TO_THE_TO") % I18n.a(Zones.display_name(g))
	for policy in [["attack", "SIEGE_CHARGE", "SIEGE_FIGHTS_CAN_FALL"], ["rear", "SIEGE_COMMAND", "SIEGE_ATK_25_DMG_15"]]:
		if _policy_btns.has(policy[0]):
			_policy_btns[policy[0]].tooltip_text = "%s: %s" % I18n.a([policy[1], policy[2]])
	for id in _buff_btns:
		_refresh_buff_btn(id)


func _on_lord_support_pressed(gate_name: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if lord_goto.is_valid():
		lord_goto.call(gate_name)
	elif camera_goto.is_valid():
		camera_goto.call(GATE_CAM.get(gate_name, Vector2(2144, 1552)))


func _on_lord_policy_pressed(policy: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if set_lord_policy.is_valid():
		if not bool(set_lord_policy.call(policy)):
			toast.call(tr("SIEGE_YOU_CANT_CHANGE_THE_LORDS_POLICY"))
			return
	lord_policy = policy
	_refresh_lord_controls()
	if policy == "attack":
		toast.call(tr("SIEGE_LORD_POLICY_CHARGE_ATTACKS_ENEMY_MEMBERS"))
	else:
		toast.call(tr("SIEGE_LORD_POLICY_COMMAND_BUFFS_ALLIES_AT"))


func _refresh_lord_controls() -> void:
	for g in _support_btns.keys():
		_style_lord_control(_support_btns[g], str(g) == _lord_gate_shown)
	for id in _policy_btns.keys():
		_style_lord_control(_policy_btns[id], str(id) == lord_policy)


func _mount_item_grid(shell: Control) -> void:
	_rebuild_items_from_inventory()
	## Replace the baked item art. Icons stay square; fewer per row.
	var top := _lord_controls_bottom() + 4.0
	var cover := Panel.new()
	cover.name = "ItemGridCover"
	## Overlap the lord controls so the baked plate cannot show through the gap.
	cover.position = Vector2(6, top - 12.0)
	cover.size = Vector2(LEFT_W - 12, MAIN_H - top + 6.0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.065, 0.04, 1.0)
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 8
	bg.content_margin_right = 8
	bg.content_margin_top = 4
	bg.content_margin_bottom = 6
	cover.add_theme_stylebox_override("panel", bg)
	shell.add_child(cover)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_top = 14
	box.offset_right = -8
	box.offset_bottom = -4
	box.add_theme_constant_override("separation", 4)
	cover.add_child(box)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP

	var title := UIStyle.label("COMMON_BATTLE_ITEMS", 15, COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var grid := GridContainer.new()
	grid.columns = ITEM_COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(grid)
	_item_btns.clear()
	for i in range(items.size()):
		grid.add_child(_make_item_btn(i))


func _make_item_btn(idx: int) -> Control:
	var it: Dictionary = items[idx]
	var host_row := Control.new()
	var gap := 6.0
	var avail := LEFT_W - 28.0
	var cell := floorf((avail - gap * float(ITEM_COLS - 1)) / float(ITEM_COLS))
	host_row.custom_minimum_size = Vector2(cell, cell)
	host_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.name = "Back"
	panel.add_theme_stylebox_override("panel", _item_back(false))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_row.add_child(panel)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4
	icon.offset_top = 3
	icon.offset_right = -4
	icon.offset_bottom = -3
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = ItemUI.load_icon(it)
	if icon.texture == null:
		icon.texture = _load_tex(str(it.get("icon", "")))
	host_row.add_child(icon)

	var count_lbl := UIStyle.label("", 13, Color(1, 0.95, 0.82))
	count_lbl.name = "Count"
	count_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	count_lbl.offset_top = -18
	count_lbl.offset_bottom = -1
	count_lbl.offset_right = -3
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_lbl.add_theme_constant_override("outline_size", 5)
	count_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_row.add_child(count_lbl)
	host_row.tooltip_text = str(it.get("name", ""))

	var flash := Panel.new()
	flash.name = "Flash"
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	var light := StyleBoxFlat.new()
	light.bg_color = Color(1.0, 0.95, 0.72)
	light.set_corner_radius_all(6)
	flash.add_theme_stylebox_override("panel", light)
	flash.modulate.a = 0.0
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_row.add_child(flash)
	host_row.move_child(flash, 1) ## Behind the icon, so the item stays readable while it blinks.

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.pressed.connect(func(): _on_item_clicked(idx))
	hit.gui_input.connect(func(event: InputEvent):
		## A touch also arrives as mouse motion; a finger must not leave the light on.
		if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
			_light_item(host_row, true))
	hit.mouse_exited.connect(func(): _light_item(host_row, false))
	host_row.add_child(hit)

	_item_btns.append(host_row)
	_refresh_item_btn(idx)
	return host_row


func _item_back(lit: bool) -> StyleBoxFlat:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.33, 0.36, 0.47, 1.0) if lit else Color(0.08, 0.07, 0.1, 0.95)
	back.border_color = COL_GOLD if lit else PANEL_EDGE
	back.set_border_width_all(2 if lit else 1)
	back.set_corner_radius_all(6)
	return back


func _light_item(row: Control, lit: bool) -> void:
	if bool(row.get_meta("lit", false)) == lit:
		return
	row.set_meta("lit", lit)
	(row.get_node("Back") as Panel).add_theme_stylebox_override("panel", _item_back(lit))


## Two quick blinks on the item that was used. The last one of a kind leaves after its blinks.
func _flash_item(idx: int) -> void:
	var row: Control = _item_btns[idx]
	var flash: Control = row.get_node("Flash")
	var old: Tween = row.get_meta("flash") if row.has_meta("flash") else null
	if old != null:
		old.kill()
	flash.modulate.a = 0.0
	var tween := row.create_tween()
	row.set_meta("flash", tween)
	for peak in [1.0, 0.75]:
		tween.tween_property(flash, "modulate:a", peak, 0.06)
		tween.tween_property(flash, "modulate:a", 0.0, 0.18)
	tween.tween_callback(func():
		row.remove_meta("flash")
		_refresh_item_btn(idx))
	_refresh_item_btn(idx)


func _right_local(r: Rect2) -> Rect2:
	var sx := RIGHT_W / RIGHT_PLATE.x
	var sy := MAIN_H / RIGHT_PLATE.y
	return Rect2(r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy)


func _place_on_right(shell: Control, node: Control, ref_rect: Rect2) -> void:
	var local := _right_local(ref_rect)
	node.position = local.position
	node.size = local.size
	shell.add_child(node)


func _build_right() -> void:
	## Same 528×1152 plate ratio as the presented right UI.
	var shell := Control.new()
	shell.name = "RightCommand"
	shell.position = Vector2(LEFT_W + CENTER_W, TOP_H)
	shell.size = Vector2(RIGHT_W, MAIN_H)
	shell.custom_minimum_size = shell.size
	shell.clip_contents = true
	host.add_child(shell)

	var plate := TextureRect.new()
	plate.name = "RightRefPlate"
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate.texture = _load_tex(RIGHT_REF)
	shell.add_child(plate)

	_build_right_minimap(shell)
	_cover_right_lower(shell)
	_build_right_gates(shell)
	_build_right_stances(shell)
	_build_right_members(shell)

	for gate_name in ["서문", "중문", "동문"]:
		var hidden := _make_command_row(gate_name)
		hidden.visible = false
		shell.add_child(hidden)


func _build_right_minimap(shell: Control) -> void:
	var local := _right_local(Rect2(22, 14, 484, 228))
	_minimap = Control.new()
	_minimap.name = "MinimapSlot"
	_minimap.custom_minimum_size = MINIMAP_SIZE
	_minimap.position = local.position
	_minimap.size = local.size
	_minimap.clip_contents = true
	_minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	shell.add_child(_minimap)

	var mbg := ColorRect.new()
	mbg.color = Color(0.08, 0.12, 0.1, 1)
	mbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(mbg)

	_minimap_tex = TextureRect.new()
	_minimap_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _map_plate_tex != null:
		_minimap_tex.texture = _map_plate_tex
	_minimap.add_child(_minimap_tex)

	_minimap_view = ColorRect.new()
	_minimap_view.color = Color(1.0, 0.88, 0.2, 0.28)
	_minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_view)

	_atk_dot = _dot(COL_ATK)
	_def_dot = _dot(COL_DEF)
	_lord_dot = _dot(COL_GOLD)
	_minimap.add_child(_atk_dot)
	_minimap.add_child(_def_dot)
	_minimap.add_child(_lord_dot)
	_place_dot(_atk_dot, Vector2(800, 1400))
	_place_dot(_def_dot, Vector2(2400, 1560))
	_place_dot(_lord_dot, Vector2(2144, 1552))
	_minimap.gui_input.connect(_on_minimap_gui_input)


func _cover_right_lower(shell: Control) -> void:
	var cover := Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.055, 0.03, 1.0)
	bg.set_corner_radius_all(4)
	cover.add_theme_stylebox_override("panel", bg)
	_place_on_right(shell, cover, Rect2(10, 248, 508, 892))


func _build_right_gates(shell: Control) -> void:
	var title := UIStyle.label("SIEGE_GATE_TOWER_HP", 15, COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place_on_right(shell, title, Rect2(20, 252, 488, 24))
	var ys := [280.0, 318.0, 356.0, 394.0]
	var i := 0
	for gate_name in ["서문", "중문", "동문", "탑"]:
		var row := _make_hp_row(gate_name)
		_place_on_right(shell, row, Rect2(18, ys[i], 492, 36))
		i += 1


func _build_right_stances(shell: Control) -> void:
	var labels := ["공격", "방어", "지원"]
	var cmds := ["공격", "방어", "지원"]
	for i in range(3):
		var b := Button.new()
		b.text = labels[i]
		b.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_button(b)
		UIStyle.apply_font(b, 13)
		var cmd: String = cmds[i]
		b.pressed.connect(func(): _set_all_commands(cmd))
		_place_on_right(shell, b, Rect2(22 + i * 168, 436, 156, 48))


func _set_all_commands(cmd: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	var changed := false
	for gate_name in ["서문", "중문", "동문"]:
		if str(commands.get(gate_name, "")) != cmd:
			changed = true
		commands[gate_name] = cmd
		var opt: OptionButton = _cmd_opts.get(gate_name) as OptionButton
		if opt == null:
			continue
		opt.set_block_signals(true)
		for i in range(opt.item_count):
			if opt.get_item_text(i) == cmd:
				opt.select(i)
				break
		opt.set_block_signals(false)
	toast.call(tr("SIEGE_ALL_GATES") % I18n.a(cmd))
	if changed and speech_command.is_valid():
		speech_command.call("", cmd, true)


func _build_right_members(shell: Control) -> void:
	var title := UIStyle.label("SIEGE_MEMBER_STATUS", 13, COL_GOLD)
	_member_title = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true
	_place_on_right(shell, title, Rect2(20, 500, 488, 22))

	var grid_rect := _right_local(Rect2(12, 548, 504, 580))
	_member_cell_size = Vector2((grid_rect.size.x - 8.0) / 3.0, (grid_rect.size.y - 20.0) / 6.0)
	_member_grid = GridContainer.new()
	_member_grid.columns = MEMBER_COLS
	_member_grid.add_theme_constant_override("h_separation", 4)
	_member_grid.add_theme_constant_override("v_separation", 4)
	_member_grid.position = grid_rect.position
	_member_grid.size = grid_rect.size
	shell.add_child(_member_grid)
	_member_empty = UIStyle.label("SIEGE_NO_MEMBERS_AT_THIS_GATE", 17, COL_TEXT)
	_member_empty.position = grid_rect.position + Vector2(0, 12)
	_member_empty.size = Vector2(grid_rect.size.x, 30)
	_member_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_member_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_member_empty.visible = false
	shell.add_child(_member_empty)
	var rainbow := RainbowOverlay.new()
	rainbow.name = "MemberBuffRainbow"
	rainbow.grid = _member_grid
	rainbow.position = grid_rect.position
	rainbow.size = grid_rect.size
	rainbow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(rainbow)
	_rainbow = rainbow
	_rebuild_members()

	_detail_panel = PanelContainer.new()
	_detail_panel.visible = false
	_detail_panel.position = _right_local(Rect2(16, 900, 496, 220)).position
	_detail_panel.size = _right_local(Rect2(16, 900, 496, 220)).size
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.08, 0.06, 0.04, 0.98)
	dsb.border_color = COL_GOLD
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(4)
	dsb.content_margin_left = 8
	dsb.content_margin_right = 8
	dsb.content_margin_top = 6
	dsb.content_margin_bottom = 6
	_detail_panel.add_theme_stylebox_override("panel", dsb)
	shell.add_child(_detail_panel)
	var dvb := VBoxContainer.new()
	_detail_panel.add_child(dvb)
	dvb.add_child(UIStyle.label("SIEGE_CHARACTER_DETAILS", 12, COL_GOLD))
	_detail_body = UIStyle.label("", 11, COL_TEXT)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(_detail_body)
	var close_b := Button.new()
	close_b.text = "COMMON_CLOSE"
	close_b.custom_minimum_size = Vector2(0, 26)
	UIStyle.apply_button(close_b)
	close_b.pressed.connect(func(): _detail_panel.visible = false)
	dvb.add_child(close_b)



func _dot(col: Color) -> ColorRect:
	var d := ColorRect.new()
	d.custom_minimum_size = Vector2(8, 8)
	d.size = Vector2(8, 8)
	d.color = col
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


func _place_dot(dot: ColorRect, plate_pos: Vector2) -> void:
	var sz := _minimap.size if _minimap != null else MINIMAP_SIZE
	var sx := sz.x / MAP_FULL.x
	var sy := sz.y / MAP_FULL.y
	dot.position = Vector2(plate_pos.x * sx - 4.0, plate_pos.y * sy - 4.0)


func _make_hp_row(gate_name: String) -> Control:
	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 6)
	var name_lbl := UIStyle.label(Zones.name_key(gate_name), 13, COL_TEXT)
	name_lbl.custom_minimum_size = Vector2(40, 0)
	host_row.add_child(name_lbl)
	var count_lbl := UIStyle.label("0/0", 11, COL_DIM)
	count_lbl.name = "Count"
	count_lbl.custom_minimum_size = Vector2(108, 0)
	host_row.add_child(count_lbl)
	var ours := _make_hp_gauge("OursHp", "", Color(0.35, 0.82, 0.38))
	ours.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_row.add_child(ours)
	var theirs := _make_hp_gauge("TheirsHp", "", COL_DEF)
	theirs.visible = false
	host_row.add_child(theirs)
	var state_lbl := UIStyle.label("", 10, COL_WARN)
	state_lbl.name = "State"
	state_lbl.visible = false
	host_row.add_child(state_lbl)
	_hp_rows[gate_name] = host_row
	return host_row


func _make_hp_gauge(node_name: String, caption: String, fill_color: Color) -> Control:
	var wrap := HBoxContainer.new()
	wrap.name = node_name
	wrap.add_theme_constant_override("separation", 4)
	if caption != "":
		var cap := UIStyle.label(caption, 9, fill_color)
		cap.name = "Cap"
		cap.custom_minimum_size = Vector2(28, 0)
		wrap.add_child(cap)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	wrap.add_child(bar)
	var val := UIStyle.label("0%", 9, COL_DIM)
	val.name = "Pct"
	val.custom_minimum_size = Vector2(30, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.visible = caption != ""
	wrap.add_child(val)
	return wrap


func _set_hp_gauge(row: Control, node_name: String, cur: float, mx: float) -> void:
	var wrap: Control = row.find_child(node_name, true, false) as Control
	if wrap == null:
		return
	var bar: ProgressBar = wrap.find_child("Bar", true, false) as ProgressBar
	var pct_lbl: Label = wrap.find_child("Pct", true, false) as Label
	var ceiling := maxf(mx, cur)
	var ratio := 0.0 if ceiling <= 0.01 else clampf(cur / ceiling, 0.0, 1.0)
	if bar:
		bar.max_value = 100.0
		bar.value = ratio * 100.0
	if pct_lbl:
		pct_lbl.text = "%d%%" % int(round(ratio * 100.0))


func _make_command_row(gate_name: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(UIStyle.label(Zones.name_key(gate_name), 11, COL_TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var opt := OptionButton.new()
	opt.add_item("공격")
	opt.add_item("방어")
	opt.add_item("성문 돌파")
	opt.custom_minimum_size = Vector2(84, 26)
	UIStyle.apply_font(opt, 11)
	var cur := str(commands.get(gate_name, "공격"))
	for i in range(opt.item_count):
		if opt.get_item_text(i) == cur:
			opt.select(i)
			break
	opt.item_selected.connect(func(idx: int): _on_command_selected(gate_name, opt.get_item_text(idx)))
	row.add_child(opt)
	var lord_btn := Button.new()
	lord_btn.text = "COMMON_LORD_2"
	lord_btn.custom_minimum_size = Vector2(40, 26)
	lord_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(lord_btn)
	UIStyle.apply_font(lord_btn, 10)
	lord_btn.pressed.connect(func():
		if lord_goto.is_valid():
			lord_goto.call(gate_name)
	)
	row.add_child(lord_btn)
	_cmd_opts[gate_name] = opt
	_lord_btns[gate_name] = lord_btn
	return row


func set_member_gate(gate: String) -> void:
	member_gate = gate
	if _member_title != null:
		var next := tr("SIEGE_MEMBER_STATUS_2") % I18n.a(Zones.display_name(gate))
		if _member_title.text != next and _detail_panel != null:
			_detail_panel.visible = false
		_member_title.text = next


func _rebuild_members() -> void:
	if _member_grid == null:
		return
	var n := mini(members.size(), MEMBER_VISIBLE_MAX)
	if _member_empty != null:
		_member_empty.visible = n == 0
	if _rainbow != null:
		var flags: Array = []
		for i in range(n):
			flags.append(bool(members[i].get("buffed", false)))
		_rainbow.set_flags(flags)
	## Wider cards fit the members of one gate and keep their names readable.
	var cols := 2 if n <= 12 else MEMBER_COLS
	var cols_changed := _member_grid.columns != cols
	_member_grid.columns = cols
	var grid_size := _right_local(Rect2(12, 548, 504, 580)).size
	_member_cell_size = Vector2((grid_size.x - 4.0 * float(cols - 1)) / float(cols), (grid_size.y - 20.0) / 6.0)
	var id_sig := _member_identity_sig(n)
	if not cols_changed and id_sig == _member_cell_sig and _member_grid.get_child_count() == n:
		for i in range(n):
			_update_member_cell(_member_grid.get_child(i), i)
		return
	for c in _member_grid.get_children():
		_member_grid.remove_child(c)
		c.free()
	_member_cell_sig = id_sig
	for i in range(n):
		_member_grid.add_child(_make_member_cell(i))


func _member_identity_sig(n: int) -> String:
	var parts: PackedStringArray = []
	for i in range(n):
		var m: Dictionary = members[i]
		parts.append("%s:%s:%s:%s:%d:%s:%d:%d:%s" % [
			str(m.get("uid", m.get("source_id", m.get("id", "")))),
			str(m.get("name", "")),
			str(m.get("job", "")),
			str(m.get("state", "")),
			int(m.get("level", 1)),
			str(m.get("portrait", "")),
			1 if bool(m.get("can_replace", false)) else 0,
			1 if bool(m.get("replaced", false)) else 0,
			str(m.get("buffed", false)),
		])
	return "|".join(parts)


func _update_member_cell(host_cell: Node, idx: int) -> void:
	if host_cell == null or idx < 0 or idx >= members.size():
		return
	var m: Dictionary = members[idx]
	_set_bar_value(host_cell, "MpBar", float(m.get("mp", 0)), float(m.get("max_mp", 1)))
	_set_bar_value(host_cell, "HpBar", float(m.get("hp", 0)), float(m.get("max_hp", 1)))
	var fallen := str(m.get("state", "")) == "빈사"
	host_cell.modulate = Color(0.72, 0.55, 0.55, 1.0) if fallen else Color(1, 1, 1, 1)
	var btn := host_cell.find_child("ReplaceBtn", true, false) as Button
	if btn != null:
		btn.visible = fallen
		btn.disabled = not bool(m.get("can_replace", false))
		btn.text = tr("SIEGE_SWAPPED") if bool(m.get("replaced", false)) else tr("SIEGE_SWAP")


func _set_bar_value(host_cell: Node, bar_name: String, cur: float, mx: float) -> void:
	var cache_key := "cached_" + bar_name
	var bar: ProgressBar = null
	if host_cell.has_meta(cache_key):
		var cached = host_cell.get_meta(cache_key)
		if cached != null and is_instance_valid(cached):
			bar = cached as ProgressBar
	if bar == null:
		var row := host_cell.find_child(bar_name, true, false)
		if row == null:
			return
		bar = row.get_node_or_null("Bar") as ProgressBar
		if bar == null:
			return
		host_cell.set_meta(cache_key, bar)
	var ceiling := maxf(mx, cur)
	var value := 0.0 if ceiling <= 0.01 else clampf(cur / ceiling, 0.0, 1.0) * 100.0
	if bar.value != value:
		bar.value = value


## Every frame: what a skill or an item just changed on the members of the shown gate.
func tick_effect_notes(delta: float, fighters: Dictionary) -> void:
	for f in fighters.values():
		if f != null and is_instance_valid(f):
			f.effect_notes.tick(delta)
	if _member_grid == null:
		return
	for i in mini(_member_grid.get_child_count(), members.size()):
		var cell := _member_grid.get_child(i)
		var f = fighters.get(members[i].get("uid", ""))
		var notes: EffectNotes = f.effect_notes if f != null and is_instance_valid(f) and not f.is_dead else null
		var shown := notes != null and not notes.is_empty()
		if not shown and not cell.has_meta("note"):
			continue
		var note := cell.find_child("EffectNote", true, false) as Label
		var names := cell.find_child("NameRow", true, false) as Control
		if note == null or names == null:
			continue
		var text := notes.text() if shown else ""
		if text != str(cell.get_meta("note", "")):
			if shown:
				note.custom_minimum_size.y = names.size.y if names.visible else note.custom_minimum_size.y
				_fit_note(note, notes)
				cell.set_meta("note", text)
			else:
				cell.remove_meta("note")
			names.visible = not shown
			note.visible = shown
		if shown:
			note.self_modulate = notes.color()


func _fit_note(note: Label, notes: EffectNotes) -> void:
	## The narrow card of a crowded gate drops the time before the text gets too small.
	var s := notes.short()
	var font := note.get_theme_font("font")
	var room := _member_cell_size.x - 36.0 - 3.0 - 14.0
	for text in [notes.text(), ("%s %s" % [s.label, s.value]).strip_edges()]:
		for px in [14, 13, 12, 11]:
			note.text = text
			note.add_theme_font_size_override("font_size", px)
			if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
				return


func _make_member_cell(idx: int) -> Control:
	## Portrait on the left. Name line, then an MP bar, then an HP bar.
	var m: Dictionary = members[idx]
	var cell := _member_cell_size
	var host_cell := PanelContainer.new()
	host_cell.custom_minimum_size = cell
	host_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.11, 0.07, 0.04, 0.96)
	psb.border_color = Color(0.72, 0.56, 0.28, 0.7)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 6
	psb.content_margin_right = 6
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	host_cell.add_theme_stylebox_override("panel", psb)
	if str(m.get("state", "")) == "빈사":
		host_cell.modulate = Color(0.72, 0.55, 0.55, 1.0)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	host_cell.add_child(row)

	var face_px := 36.0
	var face := TextureRect.new()
	face.name = "Face"
	face.custom_minimum_size = Vector2(face_px, face_px)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.texture = _load_tex(str(m.get("portrait", "")))
	if face.texture == null:
		face.texture = _load_tex("res://assets/sprites/characters/portrait_dps.png")
	row.add_child(face)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 2)
	col.add_child(name_row)
	var lv := UIStyle.label("[%d]" % int(m.get("level", 1)), 13, COL_GOLD)
	lv.name = "Level"
	name_row.add_child(lv)
	var name_lbl := UIStyle.label(str(m.get("name", "")), 16, COL_TEXT)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	name_lbl.custom_minimum_size = Vector2(8, 0)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_lbl)
	var job_icon := TextureRect.new()
	job_icon.name = "JobIcon"
	job_icon.custom_minimum_size = Vector2(16, 16)
	job_icon.size_flags_horizontal = Control.SIZE_SHRINK_END
	job_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	job_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	job_icon.texture = _load_tex(str(JOB_ICON.get(str(m.get("job", "dps")), JOB_ICON["dps"])))
	name_row.add_child(job_icon)

	## Takes the place of the name line while it shows; the portrait still says who it is.
	name_row.name = "NameRow"
	var note := UIStyle.label("", 13, Color.WHITE)
	note.name = "EffectNote"
	note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	note.clip_text = true
	note.visible = false
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(note)

	var mp := _mini_resource_bar("MpBar", float(m.get("mp", 0)), float(m.get("max_mp", 1)), COL_MP, "")
	mp.custom_minimum_size = Vector2(0, 6)
	col.add_child(mp)
	var hp := _mini_resource_bar("HpBar", float(m.get("hp", 0)), float(m.get("max_hp", 1)), Color(0.35, 0.9, 0.4), "")
	hp.custom_minimum_size = Vector2(0, 6)
	col.add_child(hp)

	var fallen := str(m.get("state", "")) == "빈사"
	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	## 빈사 cells need the 교체하기 button to receive clicks.
	hit.mouse_filter = Control.MOUSE_FILTER_IGNORE if fallen else Control.MOUSE_FILTER_STOP
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.pressed.connect(func(): _on_member_clicked(idx))
	host_cell.add_child(hit)

	if fallen:
		## Overlay the bars so the compact 3×6 cell still shows 교체하기.
		var b := Button.new()
		b.name = "ReplaceBtn"
		b.text = tr("SIEGE_SWAPPED") if bool(m.get("replaced", false)) else tr("SIEGE_SWAP")
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		b.offset_left = face_px + 5.0
		b.offset_right = -3.0
		b.offset_top = -20.0
		b.offset_bottom = -3.0
		b.add_theme_font_size_override("font_size", 10)
		b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.9))
		b.add_theme_color_override("font_disabled_color", Color(0.62, 0.55, 0.5))
		var nsb := StyleBoxFlat.new()
		nsb.bg_color = Color(0.52, 0.16, 0.12, 0.98)
		nsb.border_color = Color(0.98, 0.72, 0.38, 1.0)
		nsb.set_border_width_all(1)
		nsb.set_corner_radius_all(3)
		nsb.content_margin_left = 3
		nsb.content_margin_right = 3
		nsb.content_margin_top = 1
		nsb.content_margin_bottom = 1
		var hsb := nsb.duplicate() as StyleBoxFlat
		hsb.bg_color = Color(0.64, 0.22, 0.14, 0.98)
		var dsb := nsb.duplicate() as StyleBoxFlat
		dsb.bg_color = Color(0.22, 0.14, 0.12, 0.95)
		dsb.border_color = Color(0.42, 0.32, 0.28, 0.8)
		b.add_theme_stylebox_override("normal", nsb)
		b.add_theme_stylebox_override("hover", hsb)
		b.add_theme_stylebox_override("pressed", hsb)
		b.add_theme_stylebox_override("disabled", dsb)
		b.disabled = not bool(m.get("can_replace", false))
		var sid := str(m.get("source_id", m.get("id", "")))
		b.pressed.connect(func(): _on_replace_pressed(sid))
		host_cell.add_child(b)
	return host_cell


func _mini_resource_bar(node_name: String, cur: float, mx: float, fill_color: Color, icon_path: String) -> Control:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 2)
	if icon_path != "":
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(10, 10)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = _load_tex(icon_path)
		row.add_child(icon)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 100
	var ceiling := maxf(mx, cur)
	bar.value = 0.0 if ceiling <= 0.01 else clampf(cur / ceiling, 0.0, 1.0) * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return row


func apply_live_gates(live: Dictionary) -> void:
	for gate_name in live.keys():
		gates[gate_name] = live[gate_name]
		_refresh_gate_row(gate_name)
	_recompute_faction_totals()
	_refresh_faction_cards()


func apply_faction_totals(totals: Dictionary) -> void:
	faction_totals = totals.duplicate(true)
	_refresh_faction_cards()


func set_lord_gate(gate: String) -> void:
	if gate == _lord_gate_shown:
		return
	_lord_gate_shown = gate
	_refresh_lord_controls()
	for g in _lord_btns.keys():
		var b: Button = _lord_btns[g]
		if b == null:
			continue
		b.text = "SIEGE_LORD_2" if str(g) == gate else "COMMON_LORD_2"


func move_faction_dots(atk_plate: Vector2, def_plate: Vector2, lord_plate: Vector2) -> void:
	_place_dot(_atk_dot, atk_plate)
	_place_dot(_def_dot, def_plate)
	_place_dot(_lord_dot, lord_plate)


func refresh_all() -> void:
	for gate_name in gates.keys():
		_refresh_gate_row(gate_name)
	_recompute_faction_totals()
	_refresh_faction_cards()
	for buff_id in buffs.keys():
		_refresh_buff_btn(buff_id)
	for i in range(items.size()):
		_refresh_item_btn(i)
	sync_minimap_view()


func _recompute_faction_totals() -> void:
	var atk_hp := 0.0
	var atk_max := 0.0
	var def_hp := 0.0
	var def_max := 0.0
	var atk_n := 0
	var def_n := 0
	for gate_name in gates.keys():
		var g: Dictionary = gates[gate_name]
		atk_hp += float(g.get("atk_hp", 0))
		atk_max += float(g.get("atk_max", 0))
		def_hp += float(g.get("def_hp", 0))
		def_max += float(g.get("def_max", 0))
		atk_n += int(g.get("atk", 0))
		def_n += int(g.get("def", 0))
	faction_totals["atk_hp"] = atk_hp
	faction_totals["atk_max"] = atk_max
	faction_totals["def_hp"] = def_hp
	faction_totals["def_max"] = def_max
	faction_totals["atk_n"] = atk_n
	faction_totals["def_n"] = def_n
	## Keep CP if already injected by the screen; otherwise estimate from members.
	if int(faction_totals.get("atk_cp", 0)) <= 0:
		var cp_sum := 0
		for m in members:
			cp_sum += int(m.get("cp", 0))
		faction_totals["atk_cp"] = cp_sum


func _refresh_faction_cards() -> void:
	_refresh_one_faction_card("atk", COL_ATK)
	_refresh_one_faction_card("def", COL_DEF)
	_refresh_left_live()


func _refresh_one_faction_card(side: String, _accent: Color) -> void:
	var card: Control = _faction_cards.get(side)
	if card == null:
		return
	var is_atk := side == "atk"
	var hp := float(faction_totals.get("atk_hp" if is_atk else "def_hp", 0))
	var mx := float(faction_totals.get("atk_max" if is_atk else "def_max", 0))
	var cp := int(faction_totals.get("atk_cp" if is_atk else "def_cp", 0))
	var n := int(faction_totals.get("atk_n" if is_atk else "def_n", 0))
	var cp_lbl: Label = card.find_child("Cp", true, false) as Label
	var hp_lbl: Label = card.find_child("Hp", true, false) as Label
	var n_lbl: Label = card.find_child("Count", true, false) as Label
	var bar: ProgressBar = card.find_child("Bar", true, false) as ProgressBar
	if cp_lbl:
		cp_lbl.text = "CP %s" % _fmt_int(cp)
	if hp_lbl:
		hp_lbl.text = "%d / %d" % [int(round(hp)), int(round(maxf(mx, hp)))]
	if n_lbl:
		n_lbl.text = tr("COMMON_MEMBERS") % n
	if bar:
		var ceiling := maxf(mx, hp)
		bar.value = 0.0 if ceiling <= 0.01 else clampf(hp / ceiling, 0.0, 1.0) * 100.0


func _fmt_int(v: int) -> String:
	var s := str(maxi(v, 0))
	var out := ""
	var i := s.length()
	while i > 3:
		out = "," + s.substr(i - 3, 3) + out
		i -= 3
	return s.substr(0, i) + out


func _ensure_gate_styles() -> void:
	if _gate_style_idle != null:
		return
	_gate_style_idle = StyleBoxFlat.new()
	_gate_style_idle.bg_color = Color(0.12, 0.1, 0.08, 0.96)
	_gate_style_idle.border_color = PANEL_EDGE
	_gate_style_idle.set_border_width_all(2)
	_gate_style_idle.set_corner_radius_all(5)
	_gate_style_idle.content_margin_left = 4
	_gate_style_idle.content_margin_right = 4
	_gate_style_idle.content_margin_top = 4
	_gate_style_idle.content_margin_bottom = 4
	_gate_style_attack = StyleBoxFlat.new()
	_gate_style_attack.bg_color = Color(0.28, 0.18, 0.08, 0.98)
	_gate_style_attack.border_color = COL_GOLD
	_gate_style_attack.set_border_width_all(2)
	_gate_style_attack.set_corner_radius_all(5)
	_gate_style_attack.content_margin_left = 4
	_gate_style_attack.content_margin_right = 4
	_gate_style_attack.content_margin_top = 4
	_gate_style_attack.content_margin_bottom = 4


func _refresh_gate_row(gate_name: String) -> void:
	var g: Dictionary = gates.get(gate_name, {})
	var state := str(g.get("state", "정상"))
	var def_hp := int(round(float(g.get("def_hp", 0))))
	var def_max := int(round(float(g.get("def_max", 0))))
	var attacking := str(commands.get(gate_name, "")) == "공격"
	var sig := "%s|%d|%d|%d|%d|%d" % [
		state, def_hp, def_max,
		int(round(float(g.get("gate_hp", 0)))),
		int(round(float(g.get("gate_max", 0)))),
		1 if attacking else 0,
	]
	if str(_gate_row_sig.get(gate_name, "")) == sig:
		return
	_gate_row_sig[gate_name] = sig
	_ensure_gate_styles()

	var row: Control = _gate_rows.get(gate_name)
	if row != null:
		var state_lbl: Label = row.find_child("State", true, false) as Label
		if state_lbl:
			state_lbl.text = state
			if state == "정상":
				state_lbl.add_theme_color_override("font_color", COL_OK)
			elif state == "공격 중":
				state_lbl.add_theme_color_override("font_color", COL_WARN)
			else:
				state_lbl.add_theme_color_override("font_color", COL_BAD)
		if row is PanelContainer:
			var style := _gate_style_attack if attacking else _gate_style_idle
			(row as PanelContainer).add_theme_stylebox_override("panel", style)

	var hp_row: Control = _hp_rows.get(gate_name)
	if hp_row != null:
		var hp_state: Label = hp_row.find_child("State", true, false) as Label
		if hp_state:
			hp_state.text = state
			if state == "정상":
				hp_state.add_theme_color_override("font_color", COL_OK)
			elif state == "공격 중":
				hp_state.add_theme_color_override("font_color", COL_WARN)
			else:
				hp_state.add_theme_color_override("font_color", COL_BAD)
		var gate_hp := float(g.get("gate_hp", 0))
		var gate_max := float(g.get("gate_max", 0))
		_set_hp_gauge(hp_row, "OursHp", gate_hp, gate_max)
		_set_hp_gauge(hp_row, "TheirsHp", float(def_hp), float(maxi(def_max, def_hp)))
		var count_lbl: Label = hp_row.find_child("Count", true, false) as Label
		if count_lbl:
			count_lbl.text = "%d/%d" % [int(round(gate_hp)), int(round(maxf(gate_max, gate_hp)))]


func _refresh_buff_btn(buff_id: String) -> void:
	var b: Button = _buff_btns.get(buff_id)
	if b == null:
		return
	var info: Dictionary = buffs[buff_id]
	var on := bool(info.get("active", false))
	b.tooltip_text = "%s%s" % I18n.a([str(info.get("name", "")), tr("SIEGE_ACTIVE") if on else ""])
	b.modulate = Color(1.15, 1.05, 0.75) if on else Color(1, 1, 1)


func _refresh_item_btn(idx: int) -> void:
	if idx < 0 or idx >= _item_btns.size():
		return
	var row: Control = _item_btns[idx]
	var it: Dictionary = items[idx]
	var count_lbl: Label = row.find_child("Count", true, false) as Label
	var left := int(it.get("count", 0))
	row.visible = left > 0 or row.has_meta("flash")
	if count_lbl:
		count_lbl.text = "×%d" % left
	var icon: CanvasItem = row.find_child("Icon", true, false) as CanvasItem
	if icon:
		icon.modulate = Color(1, 1, 1, 1) if left > 0 else Color(1, 1, 1, 0.35)
	var hit: Button = null
	for c in row.get_children():
		if c is Button:
			hit = c
			break
	if hit:
		hit.disabled = int(it.get("count", 0)) <= 0


func sync_minimap_view() -> void:
	if _minimap_view == null or not _get_cam.is_valid() or not _get_zoom.is_valid():
		return
	var cam: Vector2 = _get_cam.call()
	var zoom: float = float(_get_zoom.call())
	var vis := Vector2(CENTER_W, MAIN_H) / maxf(zoom, 0.01)
	var sz := _minimap.size if _minimap != null else MINIMAP_SIZE
	var sx := sz.x / MAP_FULL.x
	var sy := sz.y / MAP_FULL.y
	_minimap_view.position = Vector2(cam.x * sx, cam.y * sy)
	_minimap_view.size = Vector2(vis.x * sx, vis.y * sy)


func _on_gate_clicked(gate_name: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if lord_goto.is_valid():
		lord_goto.call(gate_name)
	else:
		var focus: Vector2 = GATE_CAM.get(gate_name, Vector2(2144, 1552))
		if camera_goto.is_valid():
			camera_goto.call(focus)
	var g: Dictionary = gates.get(gate_name, {})
	toast.call(tr("SIEGE_THE_LORD_APPEARS_AT_ATTACKERS_DEFENDERS") % I18n.a([
		Zones.display_name(gate_name), int(g.get("atk", 0)), int(g.get("def", 0)),
	]))


func _on_buff_clicked(buff_id: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if not buffs.has(buff_id):
		return
	buffs[buff_id]["active"] = not bool(buffs[buff_id].get("active", false))
	_refresh_buff_btn(buff_id)
	var info: Dictionary = buffs[buff_id]
	var on := bool(info.get("active", false))
	toast.call("%s %s" % I18n.a([str(info.get("name", "")), tr("SIEGE_ON_2") if on else tr("COMMON_REMOVE")]))
	if on and speech_buff.is_valid():
		speech_buff.call(buff_id)


func _on_item_clicked(idx: int) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if idx < 0 or idx >= items.size():
		return
	var it: Dictionary = items[idx]
	var count := int(it.get("count", 0))
	if count <= 0:
		toast.call(tr("SIEGE_YOU_HAVE_NO") % I18n.a(str(it.get("name", ""))))
		return
	var iid := str(it.get("id", ""))
	if use_item.is_valid():
		var res: Dictionary = use_item.call(iid)
		if not bool(res.get("ok", false)):
			toast.call(str(res.get("reason", tr("SIEGE_CANT_BE_USED"))))
			return
		if GameState != null:
			it["count"] = GameState.inventory_qty(iid)
		else:
			it["count"] = maxi(0, count - 1)
		items[idx] = it
		_flash_item(idx)
		toast.call(str(res.get("message", tr("SIEGE_USED") % I18n.a(str(it.get("name", ""))))))
		return
	if bool(it.get("inventory", false)) and GameState != null:
		if not GameState.remove_item(iid, 1):
			toast.call(tr("SIEGE_YOU_HAVE_NO") % I18n.a(str(it.get("name", ""))))
			return
		it["count"] = GameState.inventory_qty(iid)
	else:
		it["count"] = count - 1
	items[idx] = it
	_flash_item(idx)
	toast.call(tr("SIEGE_USED_1_LEFT") % I18n.a([str(it.get("name", "")), int(it.get("count", 0))]))


func engage_all_gates() -> void:
	for gate_name in ["서문", "중문", "동문"]:
		if str(commands.get(gate_name, "")) == "성문 돌파":
			continue
		commands[gate_name] = "공격"
		var opt: OptionButton = _cmd_opts.get(gate_name) as OptionButton
		if opt == null:
			continue
		opt.set_block_signals(true)
		for i in range(opt.item_count):
			if opt.get_item_text(i) == "공격":
				opt.select(i)
				break
		opt.set_block_signals(false)


func _on_command_selected(gate_name: String, cmd: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	var changed := str(commands.get(gate_name, "")) != cmd
	commands[gate_name] = cmd
	toast.call(tr("SIEGE_ORDERS") % I18n.a([Zones.display_name(gate_name), cmd]))
	if changed and speech_command.is_valid():
		speech_command.call(gate_name, cmd, false)


func _on_replace_pressed(source_id: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if source_id == "":
		return
	if replace_member.is_valid():
		replace_member.call(source_id)
	elif toast.is_valid():
		toast.call(tr("COMMON_CANT_SWAP"))


func _on_member_clicked(idx: int) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if idx < 0 or idx >= members.size():
		return
	var m: Dictionary = members[idx]
	_detail_body.text = tr("SIEGE_JOB_LV_CP_HP_MP_STATUS") % I18n.a([
		str(m.get("name", "")),
		str(m.get("job_name", UIStyle.job_name(str(m.get("job", ""))))),
		int(m.get("level", 1)),
		int(m.get("cp", 0)),
		int(m.get("hp", 0)),
		int(m.get("max_hp", 0)),
		int(m.get("mp", 0)),
		int(m.get("max_mp", 0)),
		str(m.get("state", "")),
	])
	_detail_panel.visible = true
	toast.call(tr("SIEGE_DETAILS") % I18n.a(str(m.get("name", ""))))


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_goto_minimap(mb.position)
			_minimap.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_goto_minimap(mm.position)
			_minimap.accept_event()


func _goto_minimap(local_pos: Vector2) -> void:
	var sz := _minimap.size if _minimap != null else MINIMAP_SIZE
	var mx := clampf(local_pos.x, 0.0, sz.x) / sz.x * MAP_FULL.x
	var my := clampf(local_pos.y, 0.0, sz.y) / sz.y * MAP_FULL.y
	if camera_goto.is_valid():
		camera_goto.call(Vector2(mx, my))


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var packed := load(path)
		if packed is Texture2D:
			return packed as Texture2D
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


## One overlay animates every buffed member card; battlefield units need no extra effects.
class RainbowOverlay extends Control:
	var grid: GridContainer
	var flags: Array = []
	var _elapsed := 0.0

	func _init() -> void:
		set_process(false)

	func set_flags(next: Array) -> void:
		flags = next
		var any := flags.has(true)
		visible = any
		set_process(any)
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= 0.05:
			_elapsed = 0.0
			queue_redraw()

	func _draw() -> void:
		if grid == null or not is_instance_valid(grid):
			return
		var t := float(Time.get_ticks_msec()) / 1000.0
		for i in mini(flags.size(), grid.get_child_count()):
			if not bool(flags[i]):
				continue
			var cell := grid.get_child(i) as Control
			if cell == null or not cell.visible:
				continue
			var r := Rect2(grid.position - position + cell.position, cell.size).grow(-1.0)
			var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for edge in 4:
				var a: Vector2 = corners[edge]
				var b: Vector2 = corners[(edge + 1) % 4]
				for k in 4:
					var p0 := a.lerp(b, float(k) / 4.0)
					var p1 := a.lerp(b, float(k + 1) / 4.0)
					var hue := fposmod(t * 0.35 + float(edge) * 0.25 + float(k) / 16.0, 1.0)
					draw_line(p0, p1, Color.from_hsv(hue, 0.65, 1.0, 0.95), 2.0, true)
			for k in 3:
				var phase := t * 3.0 + float(k) * 2.1 + float(i) * 0.4
				var pulse := 0.5 + 0.5 * sin(phase)
				var spots := [Vector2(r.end.x - 5, r.position.y + 5), Vector2(r.position.x + 5, r.end.y - 5), Vector2(r.end.x - 5, r.end.y - 5)]
				var c: Vector2 = spots[k]
				var radius := 1.5 + 2.5 * pulse
				var col := Color.from_hsv(fposmod(t * 0.35 + float(k) / 3.0, 1.0), 0.45, 1.0, 0.45 + 0.55 * pulse)
				draw_line(c - Vector2(radius, 0), c + Vector2(radius, 0), col, 1.5, true)
				draw_line(c - Vector2(0, radius), c + Vector2(0, radius), col, 1.5, true)
