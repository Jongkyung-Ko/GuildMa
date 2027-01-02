extends RefCounted
class_name ItemUI

## Shared item presentation helpers (rarity borders, icons, category labels).

const I18n = preload("res://scripts/core/i18n.gd")
const RARITY_COLORS := {
	"common": Color(0.62, 0.64, 0.68),
	"uncommon": Color(0.35, 0.78, 0.42),
	"rare": Color(0.35, 0.55, 0.95),
	"epic": Color(0.72, 0.38, 0.92),
	"legendary": Color(1.0, 0.72, 0.18),
	"mythic": Color(0.95, 0.25, 0.28),
	## Design v1.2 rarity codes
	"N": Color(0.62, 0.64, 0.68),
	"U": Color(0.35, 0.78, 0.42),
	"R": Color(0.35, 0.55, 0.95),
	"E": Color(0.72, 0.38, 0.92),
	"L": Color(1.0, 0.72, 0.18),
	"M": Color(0.95, 0.25, 0.28),
}

const CATEGORY_LABELS := {
	"all": "COMMON_ALL_2",
	"weapon": "COMMON_WEAPON",
	"armor": "COMMON_ARMOR",
	"accessory": "COMMON_ACCESSORY",
	"consumable": "COMMON_CONSUMABLE",
	"material": "COMMON_MATERIAL",
	"siege": "COMMON_SIEGE",
}

const CATEGORY_ORDER := ["weapon", "armor", "accessory", "consumable", "material", "siege"]

const CARD_BG := Color(0.09, 0.08, 0.1, 0.96)
const CARD_BG_DEEP := Color(0.07, 0.06, 0.08, 0.98)
const SLOT_BG := Color(0.05, 0.045, 0.055, 1.0)


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["common"])


static func rarity_label(rarity: String) -> String:
	match rarity:
		"common", "N":
			return I18n.t("ITEM_RARITY_COMMON")
		"uncommon", "U":
			return I18n.t("ITEM_UNCOMMON")
		"rare", "R":
			return I18n.t("ITEM_RARE")
		"epic", "E":
			return I18n.t("ITEM_EPIC")
		"legendary", "L":
			return I18n.t("ITEM_LEGENDARY")
		"mythic", "M":
			return I18n.t("ITEM_MYTHIC")
		_:
			return rarity if rarity != "" else I18n.t("ITEM_NOT_SET")


static func category_label(category: String) -> String:
	return CATEGORY_LABELS.get(category, category)


static func load_icon(item: Dictionary) -> Texture2D:
	var path := str(item.get("icon", ""))
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	var icon_path := str(item.get("icon_path", ""))
	if icon_path != "":
		var res_path := icon_path if icon_path.begins_with("res://") else ("res://" + icon_path)
		if ResourceLoader.exists(res_path):
			return load(res_path) as Texture2D
	var by_id := "res://assets/items/%s.png" % str(item.get("id", item.get("item_id", "")))
	if ResourceLoader.exists(by_id):
		return load(by_id) as Texture2D
	var legacy := "res://assets/sprites/items/%s.png" % str(item.get("id", ""))
	if ResourceLoader.exists(legacy):
		return load(legacy) as Texture2D
	if ResourceLoader.exists("res://assets/items/iron_sword.png"):
		return load("res://assets/items/iron_sword.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/icons/shop.png"):
		return load("res://assets/sprites/icons/shop.png") as Texture2D
	return null


static func deep_panel_style(active: bool = false, border: Color = UIStyle.GOLD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CARD_BG if not active else Color(0.14, 0.11, 0.07, 0.97)
	if border == UIStyle.GOLD and not active:
		UIStyle.outline(s)
	else: ## Chosen cells and rarity colours keep a heavier line.
		s.border_color = UIStyle.GOLD_BRIGHT if active else border
		s.set_border_width_all(3 if active else 2)
		s.set_corner_radius_all(8)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 5
	return s


## Detail column: the warm fill of an active panel inside the shared menu outline.
static func detail_panel_style() -> StyleBoxFlat:
	var s := deep_panel_style(true)
	UIStyle.outline(s)
	return s


static func make_icon_frame(item: Dictionary, size: float = 72.0, enhance: int = 0, selected: bool = false) -> PanelContainer:
	var rarity := str(item.get("rarity", "common"))
	var border := rarity_color(rarity)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = SLOT_BG
	style.border_color = UIStyle.GOLD_BRIGHT if selected else border
	style.set_border_width_all(4 if selected else 3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(size, size)

	var stack := Control.new()
	stack.custom_minimum_size = Vector2(size - 10, size - 10)
	panel.add_child(stack)

	var tex := TextureRect.new()
	tex.texture = load_icon(item)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Painted icons look better with light filtering; nearest kept as fallback for tiny art.
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(tex)

	if enhance > 0:
		var badge := Label.new()
		badge.text = "+%d" % enhance
		badge.add_theme_font_size_override("font_size", 13)
		badge.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -34
		badge.offset_top = 0
		badge.offset_right = -2
		badge.offset_bottom = 18
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stack.add_child(badge)
	return panel


static func make_item_card(item: Dictionary, opts: Dictionary = {}) -> Button:
	## Shop/blacksmith selectable card: icon + name + rarity + price/qty.
	var enhance: int = int(opts.get("enhance", 0))
	var selected: bool = bool(opts.get("selected", false))
	var price_text: String = str(opts.get("price_text", ""))
	var sub_text: String = str(opts.get("sub_text", ""))
	var icon_size: float = float(opts.get("icon_size", 72))
	var min_w: float = float(opts.get("min_w", 118))
	var min_h: float = float(opts.get("min_h", 148))
	var name_size: int = int(opts.get("name_size", 12))
	var price_size: int = int(opts.get("price_size", 12))
	var sub_size: int = int(opts.get("sub_size", 11))

	var cell := Button.new()
	cell.flat = true
	cell.custom_minimum_size = Vector2(min_w, min_h)
	UIStyle.apply_button(cell)
	var wrap := PanelContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := UIStyle.GOLD if bool(opts.get("gold_border", false)) else rarity_color(str(item.get("rarity", "common")))
	wrap.add_theme_stylebox_override("panel", deep_panel_style(selected, border))
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	cell.add_child(wrap)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	if bool(opts.get("center_content", false)):
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(vb)
	var icon_row := CenterContainer.new()
	icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_row.add_child(make_icon_frame(item, icon_size, enhance, selected))
	vb.add_child(icon_row)
	var name_l := UIStyle.label(str(item.get("name")), name_size, UIStyle.TEXT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size = Vector2(maxf(0.0, min_w - 16.0), 0)
	vb.add_child(name_l)
	if bool(opts.get("show_rarity", true)):
		var rar := UIStyle.label(rarity_label(str(item.get("rarity", "common"))), 11, rarity_color(str(item.get("rarity", "common"))))
		rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(rar)
	if price_text != "":
		var pl := UIStyle.label(price_text, price_size, UIStyle.GOLD_BRIGHT)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(pl)
	if sub_text != "":
		var sl := UIStyle.label(sub_text, sub_size, UIStyle.TEXT_DIM)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(sl)
	return cell


static func make_gem_tile(item: Dictionary, opts: Dictionary = {}) -> Control:
	## Gem picker tile (mockup): mid-size crystal, name / rarity·qty / effect — no clipped captions.
	var selected: bool = bool(opts.get("selected", false))
	var qty_text: String = str(opts.get("qty_text", ""))
	var effect_text: String = str(opts.get("effect_text", ""))
	var gem_size: float = float(opts.get("gem_size", 76))
	var min_w: float = float(opts.get("min_w", 156.0))
	var effect_size: int = int(opts.get("effect_size", 11))
	var row_layout: bool = bool(opts.get("row_layout", false))
	var rarity := str(item.get("rarity", "common"))
	var border := rarity_color(rarity)
	## name(~18) + rarity(~16) + effect (1–2 lines) + separations + bottom pad
	var caption_h := 48.0 if effect_text == "" else (104.0 if gem_size < 64.0 else 118.0)
	if opts.has("caption_h"):
		caption_h = float(opts.get("caption_h"))
	var tile_h := gem_size + 16.0 if row_layout else gem_size + caption_h + 16.0
	if row_layout:
		tile_h = maxf(gem_size + 20.0, caption_h + 16.0)

	var expand: bool = bool(opts.get("expand", false))
	var hflag := Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_BEGIN
	var wrap := MarginContainer.new()
	wrap.size_flags_horizontal = hflag
	wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	## Do not clip — effect line must stay fully readable inside the card.
	wrap.clip_contents = false
	wrap.custom_minimum_size = Vector2(min_w, tile_h)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = hflag
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_BEGIN
	panel.clip_contents = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.09, 0.96) if not selected else Color(0.18, 0.14, 0.08, 0.98)
	style.border_color = UIStyle.GOLD_BRIGHT if selected else border
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 10
	style.shadow_size = 0
	panel.add_theme_stylebox_override("panel", style)
	wrap.add_child(panel)

	## Single PanelContainer child: stack VBox + full-rect hit button.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = false
	holder.size_flags_horizontal = hflag
	var inner_h := tile_h - 20.0
	holder.custom_minimum_size = Vector2(min_w - 16.0, inner_h)
	panel.add_child(holder)

	var body: BoxContainer = HBoxContainer.new() if row_layout else VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 8 if row_layout else 4)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(body)

	var icon_host := CenterContainer.new()
	icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_host.custom_minimum_size = Vector2(gem_size, gem_size)
	icon_host.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if row_layout else Control.SIZE_EXPAND_FILL
	icon_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER if row_layout else Control.SIZE_FILL
	body.add_child(icon_host)

	var tex := TextureRect.new()
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.texture = load_icon(item)
	tex.custom_minimum_size = Vector2(gem_size, gem_size)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_host.add_child(tex)

	var text_col: Control = body
	if row_layout:
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		body.add_child(vb)
		text_col = vb

	## Mockup tones: name TEXT, rarity·qty in rarity color, effect TEXT (readable white).
	var name_size := int(opts.get("name_size", 13))
	var name_l := UIStyle.label(str(item.get("name", "")), name_size, UIStyle.TEXT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if row_layout else HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.custom_minimum_size = Vector2(0.0 if row_layout else maxf(0.0, min_w - 24.0), 0)
	text_col.add_child(name_l)

	var meta_txt := rarity_label(rarity)
	if qty_text != "":
		meta_txt = "%s %s" % I18n.a([meta_txt, qty_text])
	var meta := UIStyle.label(meta_txt, int(opts.get("meta_size", 12)), border)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if row_layout else HORIZONTAL_ALIGNMENT_CENTER
	meta.clip_text = true
	text_col.add_child(meta)

	if effect_text != "":
		var el := UIStyle.label(effect_text, effect_size, UIStyle.TEXT)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if row_layout else HORIZONTAL_ALIGNMENT_CENTER
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.clip_text = false
		el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var effect_h := 36.0 + float(effect_size) * 2.0
		if opts.has("effect_h"):
			effect_h = float(opts.get("effect_h"))
		el.custom_minimum_size = Vector2(0.0 if row_layout else maxf(0.0, min_w - 24.0), effect_h)
		text_col.add_child(el)

	## Invisible full-rect button for click/hover without stealing layout from the gem.
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	holder.add_child(hit)
	wrap.set_meta("gem_button", hit)
	return wrap


static func gem_tile_button(tile: Control) -> Button:
	return tile.get_meta("gem_button") as Button if tile.has_meta("gem_button") else null


static func stats_lines(item: Dictionary, enhance: int = 0) -> Array:
	var lines: Array = []
	var keys := [
		["atk", I18n.t("COMMON_ATTACK_2")], ["matk", I18n.t("ITEM_MAGIC_ATTACK")], ["def", I18n.t("COMMON_DEFENSE")], ["mdef", I18n.t("ITEM_MAGIC_DEFENSE")],
		["hp", I18n.t("COMMON_MAX_HP")], ["mp", I18n.t("COMMON_MAX_MP")],
		["acc", I18n.t("COMMON_ACCURACY")], ["crit", I18n.t("COMMON_CRITICAL")], ["heal", I18n.t("ITEM_HP_RECOVERY")],
		["heal_mp", I18n.t("ITEM_MP_RECOVERY")], ["buff_atk", I18n.t("ITEM_TEMPORARY_ATTACK")], ["bomb_damage", I18n.t("ITEM_DAMAGE_TO_ALL")],
		["str", "STR"], ["vit", "VIT"], ["agi", "AGI"],
	]
	var party_heal := bool(item.get("heal_party", false))
	for pair in keys:
		var k: String = str(pair[0])
		var label: String = str(pair[1])
		if not item.has(k):
			continue
		var base: int = int(item.get(k, 0))
		var shown: int = base
		if enhance > 0 and k in ["atk", "matk", "def", "acc", "crit"]:
			shown = GameState.enhanced_stat_value(base, enhance)
		var delta: String = ""
		if enhance > 0 and shown != base:
			delta = " (+%d)" % (shown - base)
		if party_heal and (k == "heal" or k == "heal_mp"):
			label = I18n.t("ITEM_ALL") % I18n.a(label)
		if str(item.get("category", "")) == "siege" and k == "atk":
			label = I18n.t("ITEM_SIEGE_ATTACK")
		lines.append("%s +%d%s" % I18n.a([label, shown, delta]))
	if item.has("revive_hp_percent"):
		lines.append(I18n.t("ITEM_REVIVES_ONE") % int(item.revive_hp_percent))
	var party_buff := str(item.get("party_buff", ""))
	if party_buff == "invuln":
		lines.append(I18n.t("ITEM_PARTY_INVINCIBLE_FOR_S_ATTACK_2") % int(item.get("buff_sec", 10)))
	elif party_buff == "atk_x2":
		lines.append(I18n.t("ITEM_PARTY_ATTACK_2_FOR_S") % int(item.get("buff_sec", 10)))
	elif party_buff == "def_x2":
		lines.append(I18n.t("ITEM_PARTY_DEFENSE_2_FOR_S") % int(item.get("buff_sec", 10)))
	if str(item.get("summon_role", "")) != "":
		var hold := int(item.get("summon_sec", 0))
		if hold > 0:
			lines.append(I18n.t("ITEM_SUMMON_FOR_S_OR_UNTIL_HP") % hold)
		else:
			lines.append(I18n.t("ITEM_STAYS_FOR_A_HUNT_MISSION_OR"))
	var proc_chance := float(item.get("summon_attack_chance", 0.0))
	if proc_chance > 0.0:
		var pct := proc_chance * 100.0
		var pct_text := str(int(round(pct))) if is_equal_approx(pct, round(pct)) else "%.1f" % pct
		lines.append(I18n.t("ITEM_SUMMON_ON_ATTACK_CHANCE_FOR_S") % I18n.a([pct_text, int(round(float(item.get("summon_attack_sec", 15.0))))]))
	lines.append_array(siege_usage_lines(item))
	var req := int(item.get("req_level", 0))
	if req > 0:
		lines.append(I18n.t("ITEM_REQUIRED_LEVEL_LV") % req)
	return lines


static func siege_role_label(role: String) -> String:
	match role:
		"GATE":
			return I18n.t("ITEM_GATE_BREAKING")
		"ASSAULT":
			return I18n.t("ITEM_ATTACKS_BOSSES_AND_STRUCTURES")
		"DUAL":
			return I18n.t("ITEM_GATES_AND_BOSSES")
		_:
			return role


static func siege_usage_lines(item: Dictionary) -> Array:
	## Shop/detail copy for siege deployables (time-limited gate gear, boss-zone tools).
	if str(item.get("category", "")) != "siege":
		return []
	var lines: Array = []
	var role := str(item.get("siege_role", ""))
	if role != "":
		lines.append(I18n.t("ITEM_PURPOSE") % I18n.a(siege_role_label(role)))
	var contexts: Array = item.get("siege_contexts", [])
	if typeof(contexts) == TYPE_ARRAY and not contexts.is_empty():
		var bits: PackedStringArray = PackedStringArray()
		for c in contexts:
			match str(c):
				"siege_gate":
					bits.append(I18n.t("ITEM_SIEGE_GATE"))
				"boss_zone":
					bits.append(I18n.t("ITEM_BOSS_ZONE"))
				_:
					bits.append(str(c))
		lines.append(I18n.t("ITEM_WHERE_TO_USE") % I18n.a(" · ".join(bits)))
	var dur := int(item.get("duration_sec", 0))
	var despawn := str(item.get("despawn", ""))
	if role == "GATE" or despawn == "timer":
		if dur > 0:
			lines.append(I18n.t("ITEM_RUNS_S_THEN_DISAPPEARS") % dur)
	elif despawn == "timer_or_hp" and dur > 0:
		lines.append(I18n.t("ITEM_RUNS_S_OR_UNTIL_ITS_HP") % dur)
	elif despawn == "explode" and dur > 0:
		lines.append(I18n.t("ITEM_EXPLODES_AND_DISAPPEARS_AFTER_S") % dur)
	var shp := int(item.get("structure_hp", 0))
	if shp > 0:
		lines.append(I18n.t("ITEM_STRUCTURE_HP") % shp)
	return lines


static func stat_delta_lines(item: Dictionary, from_enhance: int, to_enhance: int) -> Array:
	## Returns {text, positive} dicts for before→after display.
	var out: Array = []
	var keys := [["atk", I18n.t("COMMON_ATTACK_2")], ["matk", I18n.t("ITEM_MAGIC_ATTACK")], ["def", I18n.t("COMMON_DEFENSE")], ["acc", I18n.t("COMMON_ACCURACY")], ["crit", I18n.t("COMMON_CRITICAL")]]
	for pair in keys:
		var k: String = str(pair[0])
		if not item.has(k):
			continue
		var base: int = int(item.get(k, 0))
		var a: int = GameState.enhanced_stat_value(base, from_enhance) if from_enhance > 0 else base
		if from_enhance == 0:
			a = base
		var b: int = GameState.enhanced_stat_value(base, to_enhance)
		var diff: int = b - a
		var col_positive := diff >= 0
		var text := "%s  %d → %d" % I18n.a([str(pair[1]), a, b])
		if diff != 0:
			text += " (%s%d)" % ["+" if diff > 0 else "", diff]
		out.append({"text": text, "positive": col_positive, "diff": diff})
	return out
