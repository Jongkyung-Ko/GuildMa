extends Control

const I18n = preload("res://scripts/core/i18n.gd")
const FACILITY_ORDER := ["guild", "inn", "shop", "blacksmith", "training", "warehouse", "infirmary", "quest", "gate"]
const CASTLE_FACILITY_ORDER := ["guild", "infirmary", "blacksmith", "shop", "warehouse", "accounting", "workshop", "mine"]

const FACILITY_ICON := {
	"guild": "res://assets/sprites/buildings/guild_hq.png",
	"inn": "res://assets/sprites/buildings/inn.png",
	"shop": "res://assets/sprites/buildings/shop.png",
	"blacksmith": "res://assets/sprites/buildings/blacksmith.png",
	"training": "res://assets/sprites/buildings/training.png",
	"warehouse": "res://assets/sprites/buildings/warehouse.png",
	"infirmary": "res://assets/sprites/buildings/infirmary.png",
	"quest": "res://assets/sprites/buildings/quest_board.png",
	"gate": "res://assets/sprites/buildings/gate.png",
	"accounting": "res://assets/sprites/buildings/warehouse.png",
	"workshop": "res://assets/sprites/buildings/blacksmith.png",
	"mine": "res://assets/sprites/buildings/mine.png",
}

const INTERIOR := {
	"guild": "res://assets/backgrounds/guild_interior.png",
	"inn": "res://assets/backgrounds/inn_interior.png",
	"shop": "res://assets/backgrounds/shop_interior.png",
	"blacksmith": "res://assets/backgrounds/smith_interior.png",
	"training": "res://assets/backgrounds/train_interior.png",
	"warehouse": "res://assets/backgrounds/warehouse_interior.png",
	"infirmary": "res://assets/backgrounds/med_interior.png",
	"quest": "res://assets/backgrounds/quest_interior.png",
	"gate": "res://assets/backgrounds/hunt_select.png",
	"accounting": "res://assets/backgrounds/warehouse_interior.png",
	"workshop": "res://assets/backgrounds/smith_interior.png",
	"mine": "res://assets/backgrounds/mine_interior.png",
}

## Backdrop of each card on the gate screen.
const GATE_HUNT_BG := "res://assets/backgrounds/hunt_select.png"
const GATE_DUNGEON_BG := "res://assets/backgrounds/dungeon_bg.png"
const GATE_DUNGEON_CROP := Rect2i(360, 0, 560, 490) ## The torch-lit doorway. The rest is bare floor.
const GATE_BOSS_COLOR := Color(1.0, 0.69, 0.63)

const WorkshopPanelScript := preload("res://scripts/ui/workshop_panel.gd")
const WarehousePanelScript := preload("res://scripts/ui/warehouse_panel.gd")

## What the player picked in a trade panel. A language change builds the panel again.
const PANEL_STATE := ["mode", "category", "selected_id", "selected_enhance", "selected_sockets", "selected_gem_id",
	"selected_socket_slot", "buy_qty", "member_id", "focus_slot"]

## Quest card under the mouse: how far its picture grows, and how long that takes.
const QUEST_HOVER_ZOOM := 1.1
const QUEST_HOVER_SEC := 0.25

var facility_id: String = "guild"
var _content: VBoxContainer
var _toast: Label
var _gold_label: Label
var _confirm: AcceptDialog
var _main_host: PanelContainer
var _main_box: HBoxContainer
var _left_visual: VBoxContainer
var _right_scroll: ScrollContainer
var _trade_mode: bool = false
var _inn_mode: bool = false
var _training_sig: String = ""
var _quest_sig: String = ""
var _lang := ""


func _ready() -> void:
	facility_id = str(get_tree().root.get_meta("facility_id", "guild"))
	_build_shell()
	GameState.state_changed.connect(_rebuild_content)
	GameState.message_emitted.connect(_on_message)
	_rebuild_content()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _toast != null:
		_rebuild.call_deferred()


## Build the open facility again in the new language and keep what the player had selected.
func _rebuild() -> void:
	var panel := _open_panel()
	while panel != null and (panel.get("_busy") == true or panel.get("_crafting") == true):
		await get_tree().process_frame ## Let a running forge or craft finish first.
		panel = _open_panel()
	if not is_inside_tree() or _lang == I18n.current():
		return
	var kept := {}
	if panel != null:
		for key in PANEL_STATE:
			if key in panel:
				kept[key] = panel.get(key)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_trade_mode = false
	_inn_mode = false
	_training_sig = ""
	_build_shell()
	_rebuild_content()
	panel = _open_panel()
	if panel != null and not kept.is_empty():
		for key in kept:
			panel.set(key, kept[key])
		panel.call("_refresh")


func _open_panel() -> Control:
	if not _trade_mode or _main_box.get_child_count() == 0:
		return null
	return _main_box.get_child(0) as Control


func _build_shell() -> void:
	_lang = I18n.current()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.12)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	# Top HUD
	var top := UIStyle.make_panel()
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_left = 8
	top.offset_right = -8
	top.offset_top = 6
	top.offset_bottom = 64
	add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	top.add_child(top_row)
	top_row.add_child(UIStyle.label("GuildMaster", 20, UIStyle.GOLD_BRIGHT))
	top_row.add_child(UIStyle.label(tr("FACILITY_GUILD") % I18n.a(GameState.guild_name), 16))
	_gold_label = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	_gold_label.name = "FacilityMoney"
	top_row.add_child(_gold_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	var town_btn := Button.new()
	town_btn.name = "BackToTown"
	town_btn.text = tr("FACILITY_BACK_TO_CASTLE") if SceneRouter.hub_kind() == "castle" else tr("COMMON_BACK_TO_TOWN")
	UIStyle.apply_button(town_btn)
	town_btn.pressed.connect(func(): SceneRouter.go_hub())
	top_row.add_child(town_btn)

	# Left nav — every facility shares the rail height, so nothing scrolls at 844×390 / 1280 / 1366.
	var nav := UIStyle.make_panel()
	nav.name = "FacilityNav"
	nav.anchor_left = 0.0
	nav.anchor_right = 0.0
	nav.anchor_top = 0.0
	nav.anchor_bottom = 1.0
	nav.offset_left = 8
	nav.offset_right = 188
	nav.offset_top = 76
	nav.offset_bottom = -40
	add_child(nav)
	var nav_box := VBoxContainer.new()
	nav_box.add_theme_constant_override("separation", 5)
	nav.add_child(nav_box)
	nav_box.add_child(UIStyle.label(tr("FACILITY_FACILITIES"), 14, UIStyle.TEXT_DIM))
	var nav_ids: Array = CASTLE_FACILITY_ORDER if SceneRouter.hub_kind() == "castle" else FACILITY_ORDER
	for fid in nav_ids:
		nav_box.add_child(_nav_button(fid))

	# Main area — anchor to viewport so right-edge content stays visible
	_main_host = UIStyle.make_panel()
	_main_host.anchor_left = 0.0
	_main_host.anchor_right = 1.0
	_main_host.anchor_top = 0.0
	_main_host.anchor_bottom = 1.0
	_main_host.offset_left = 200
	_main_host.offset_right = -8
	_main_host.offset_top = 76
	_main_host.offset_bottom = -40
	add_child(_main_host)
	_main_box = HBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 12)
	_main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_host.add_child(_main_box)

	# Shop/blacksmith trade UIs remount `_main_box` immediately — skip loading an
	# interior texture that would be freed the same frame (BGM hitch on web).
	if facility_id != "shop" and facility_id != "blacksmith" and facility_id != "inn" and facility_id != "mine" and facility_id != "workshop" and facility_id != "warehouse" and facility_id != "quest" and facility_id != "gate":
		_left_visual = VBoxContainer.new()
		var short_facility := facility_id == "accounting"
		var left_w := 340.0
		_left_visual.custom_minimum_size = Vector2(left_w, 0)
		_left_visual.clip_contents = true
		_main_box.add_child(_left_visual)
		var interior := TextureRect.new()
		interior.name = "InteriorTex"
		interior.clip_contents = true
		var interior_h := 148.0 if short_facility else 280.0
		interior.custom_minimum_size = Vector2(left_w, interior_h)
		interior.size = Vector2(left_w, interior_h)
		UIStyle.apply_cover_texture(interior, load(INTERIOR.get(facility_id, INTERIOR["guild"])) as Texture2D)
		_left_visual.add_child(interior)
		var fac_title := UIStyle.facility_name(facility_id)
		if SceneRouter.hub_kind() == "castle" and facility_id == "infirmary":
			fac_title = tr("COMMON_HOSPITAL")
		_left_visual.add_child(UIStyle.label(fac_title, 22, UIStyle.GOLD_BRIGHT))
		_left_visual.add_child(UIStyle.label(_facility_blurb(), 14, UIStyle.TEXT_DIM))

		_mount_content_scroll()

	if facility_id == "mine":
		_mount_content_scroll()

	if facility_id == "quest" or facility_id == "gate":
		## The quest or gate cards fill the panel, so there is no side picture and no scroll.
		_content = VBoxContainer.new()
		_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content.add_theme_constant_override("separation", 8)
		_main_box.add_child(_content)

	_toast = UIStyle.label("", 14, UIStyle.TEXT)
	_toast.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_toast.offset_left = 210
	_toast.offset_right = -20
	_toast.offset_top = -36
	_toast.offset_bottom = -8
	add_child(_toast)

	_confirm = AcceptDialog.new()
	_confirm.title = tr("COMMON_OK")
	_confirm.ok_button_text = tr("COMMON_OK")
	add_child(_confirm)

	_refresh_gold()


func _nav_button(fid: String) -> Button:
	var b := Button.new()
	b.name = "Nav_%s" % fid
	b.text = UIStyle.facility_name(fid)
	if SceneRouter.hub_kind() == "castle" and fid == "infirmary":
		b.text = tr("COMMON_HOSPITAL")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UIStyle.apply_button(b)
	b.custom_minimum_size.y = 40
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if I18n.current() == "en":
		## Longer names take two lines in the narrow rail.
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 12)
	var here := fid == facility_id
	for state in ["normal", "hover", "pressed"]:
		var box := UIStyle.button_pressed() if here or state == "pressed" else (UIStyle.button_hover() if state == "hover" else UIStyle.button_normal())
		UIStyle.outline(box, here or state != "normal")
		box.content_margin_left = 58
		box.content_margin_right = 4
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		b.add_theme_stylebox_override(state, box)
	if here:
		b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	## The picture sits in a fixed column, so every name starts at the same place.
	var icon := TextureRect.new()
	icon.texture = load(FACILITY_ICON[fid])
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	icon.offset_left = 6
	icon.offset_right = 52
	icon.offset_top = 5
	icon.offset_bottom = -5
	b.add_child(icon)
	b.pressed.connect(_make_nav_cb(fid))
	return b


func _make_nav_cb(fid: String) -> Callable:
	return func(): SceneRouter.go_facility(fid)


func _facility_blurb() -> String:
	match facility_id:
		"guild":
			return tr("FACILITY_MANAGE_YOUR_GUILD_MEMBERS_AND_PARTIES")
		"inn":
			return tr("FACILITY_MEET_VISITING_ADVENTURERS_AND_RECRUIT_T")
		"shop":
			return tr("FACILITY_BUY_AND_SELL_WEAPONS_ARMOR_CONSUMABLES")
		"blacksmith":
			return tr("FACILITY_ENHANCE_GEAR_FROM_0_TO_10")
		"training":
			return tr("FACILITY_PAY_GOLD_TO_TRAIN_A_WHOLE")
		"warehouse":
			return tr("FACILITY_SEE_YOUR_ITEMS_AS_ICONS_EQUIP")
		"infirmary":
			return tr("FACILITY_HEAL_INJURED_MEMBERS")
		"accounting":
			return tr("FACILITY_SETTLE_AND_COLLECT_TAX_FROM_THE")
		"workshop":
			return tr("FACILITY_MAKE_SPECIAL_POTIONS_AND_GEAR_FROM")
		"mine":
			return tr("FACILITY_SEND_PARTIES_TO_HOLD_OFF_MONSTERS")
		"quest":
			return tr("FACILITY_ACCEPT_QUESTS")
		"gate":
			return tr("FACILITY_GO_TO_THE_HUNTING_GROUND")
		_:
			return ""


func _mount_content_scroll() -> void:
	_right_scroll = ScrollContainer.new()
	_right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main_box.add_child(_right_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	_right_scroll.add_child(_content)


func _refresh_gold() -> void:
	_gold_label.text = tr("FACILITY_GOLD_G_MANA_STONES_FAME") % I18n.a([GameState.gold, GameState.mana_stones, GameState.fame_now(), GameState.time_text()])


func _ensure_default_layout() -> void:
	if not _trade_mode:
		return
	_trade_mode = false
	for c in _main_box.get_children():
		c.free()
	_left_visual = VBoxContainer.new()
	_left_visual.custom_minimum_size = Vector2(340, 0)
	_main_box.add_child(_left_visual)
	var interior := TextureRect.new()
	interior.custom_minimum_size = Vector2(340, 280)
	UIStyle.apply_cover_texture(interior, load(INTERIOR.get(facility_id, INTERIOR["guild"])) as Texture2D)
	_left_visual.add_child(interior)
	_left_visual.add_child(UIStyle.label(UIStyle.facility_name(facility_id), 22, UIStyle.GOLD_BRIGHT))
	_left_visual.add_child(UIStyle.label(_facility_blurb(), 14, UIStyle.TEXT_DIM))
	_right_scroll = ScrollContainer.new()
	_right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main_box.add_child(_right_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	_right_scroll.add_child(_content)


func _mount_trade_panel() -> void:
	_trade_mode = true
	for c in _main_box.get_children():
		c.free()
	_content = null
	_left_visual = null
	_right_scroll = null
	if facility_id == "shop":
		ShopPanel.mount(_main_box, self)
	elif facility_id == "workshop":
		WorkshopPanelScript.mount(_main_box, self)
	elif facility_id == "warehouse":
		WarehousePanelScript.mount(_main_box, self)
	else:
		BlacksmithPanel.mount(_main_box, self)


func _mount_inn_panel() -> void:
	_inn_mode = true
	for c in _main_box.get_children():
		c.free()
	_content = null
	_left_visual = null
	_right_scroll = null
	var InnPanelScript = load("res://scripts/ui/inn_panel.gd")
	InnPanelScript.mount(_main_box, self)


func _rebuild_content() -> void:
	if not is_inside_tree():
		return
	_refresh_gold()
	if facility_id == "inn":
		if not _inn_mode:
			_mount_inn_panel()
		return
	if facility_id == "shop" or facility_id == "blacksmith" or facility_id == "workshop" or facility_id == "warehouse":
		# Trade-style UIs own their refresh; remount only when entering.
		if not _trade_mode:
			_mount_trade_panel()
		return
	_ensure_default_layout()
	if _content == null:
		return
	if facility_id == "training" and _training_sig != "" and _training_sig == _training_signature() and _content.get_child_count() > 0:
		_sync_training_live()
		return
	if facility_id == "quest":
		## The clock reports a change twice a second. Keep the cards unless something on them changed,
		## so the hover effect runs through and a click is not lost.
		var sig := _quest_signature()
		if sig == _quest_sig and _content.get_child_count() > 0:
			return
		_quest_sig = sig
	for c in _content.get_children():
		c.free()
	match facility_id:
		"guild":
			_build_guild()
		"inn":
			_build_inn()
		"training":
			_build_training()
		"infirmary":
			_build_infirmary()
		"accounting":
			_build_accounting()
		"mine":
			_build_mine()
		"quest":
			_build_quest()
		"gate":
			_build_gate()
		_:
			_content.add_child(UIStyle.label(tr("FACILITY_COMING_SOON"), 18))


func _build_guild() -> void:
	_content.add_child(UIStyle.label(tr("COMMON_GUILD_INFO"), 20, UIStyle.GOLD_BRIGHT))
	_content.add_child(UIStyle.label(tr("FACILITY_NAME_LEVEL_FAME_MEMBERS") % I18n.a([GameState.guild_name, GameState.guild_level, GameState.reputation, GameState.member_count_text()]), 15))
	_content.add_child(UIStyle.label(tr("FACILITY_FUNDS_G_ESTIMATED_UPKEEP_G_PER") % [GameState.gold, _total_upkeep()], 15))

	_content.add_child(HSeparator.new())
	var member_head := HBoxContainer.new()
	member_head.add_theme_constant_override("separation", 10)
	_content.add_child(member_head)
	var member_title := UIStyle.label(tr("FACILITY_MANAGE_MEMBERS"), 18, UIStyle.GOLD_BRIGHT)
	member_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_head.add_child(member_title)
	member_head.add_child(UIStyle.label(tr("COMMON_HIGHEST_CP"), 12, UIStyle.TEXT_DIM))
	var roster: Array = GameState.members.duplicate()
	roster.sort_custom(func(a, b):
		var ca := GameState.get_member_combat_power_value(a)
		var cb := GameState.get_member_combat_power_value(b)
		if ca != cb:
			return ca > cb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	for m in roster:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		# Hunt-quality idle frame (same sheet as combat) — not tiny soft portraits.
		row.add_child(MemberSprite.make(m, 72.0))
		var cp_v := GameState.get_member_combat_power_value(m)
		var info := "%s  |  %s  |  Lv.%d  |  CP %s  |  %s" % I18n.a([
			m.get("name"), UIStyle.job_name(m.get("job")), m.get("level"),
			GameState.format_combat_power(cp_v),
			tr("FACILITY_INJURED") if m.get("injured") else (tr("COMMON_PARTY") if m.get("in_party") else tr("COMMON_STANDBY"))
		])
		var info_l := UIStyle.label(info, 14)
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info_l)
		_content.add_child(row)

	_content.add_child(HSeparator.new())
	_content.add_child(UIStyle.label(tr("FACILITY_LORDS_PARTY_LORD_4"), 18, UIStyle.GOLD_BRIGHT))
	var hunt_ids: Array = GameState.get_guild_party(GameState.expedition_party_id)
	var party_pwr: Dictionary = GameState.compute_party_combat_power(hunt_ids)
	_content.add_child(UIStyle.label(
		tr("FACILITY_PARTY_CP_SUM_COMBO") % I18n.a([
			GameState.format_combat_power(int(party_pwr.get("party_cp", 0))),
			GameState.format_combat_power(int(party_pwr.get("sum_cp", 0))),
			int(round(float(party_pwr.get("bonus_frac", 0.0)) * 100.0)),
		]),
		14, UIStyle.GOLD_BRIGHT
	))
	var party := HBoxContainer.new()
	for mid in hunt_ids:
		var m2: Dictionary = GameState.get_member_by_id(str(mid))
		if m2.is_empty():
			continue
		var slot := UIStyle.make_panel(true)
		var vb := VBoxContainer.new()
		slot.add_child(vb)
		vb.add_child(UIStyle.label(str(m2.get("name")), 13, UIStyle.GOLD_BRIGHT))
		vb.add_child(UIStyle.label(UIStyle.job_name(m2.get("job")), 12, UIStyle.TEXT_DIM))
		vb.add_child(UIStyle.label(
			"CP %s" % GameState.format_combat_power(GameState.get_member_combat_power_value(m2)),
			12, UIStyle.GOLD
		))
		party.add_child(slot)
	_content.add_child(party)

	_content.add_child(HSeparator.new())
	_content.add_child(UIStyle.label(tr("FACILITY_GUILD_ACTIVITY"), 18, UIStyle.GOLD_BRIGHT))
	if GameState.message_log.is_empty():
		_content.add_child(UIStyle.label(tr("FACILITY_NO_ACTIVITY_YET"), 14, UIStyle.TEXT_DIM))
	else:
		for i in range(mini(5, GameState.message_log.size())):
			var e = GameState.message_log[i]
			_content.add_child(UIStyle.label("- %s" % I18n.a(e.get("text")), 13, UIStyle.TEXT_DIM))


func _build_inn() -> void:
	_content.add_child(UIStyle.label(tr("FACILITY_VISITING_ADVENTURERS"), 20, UIStyle.GOLD_BRIGHT))
	_content.add_child(UIStyle.label(tr("FACILITY_ONLY_ADVENTURERS_NEAR_THIS_TOWNS_LEVEL"), 13, UIStyle.TEXT_DIM))
	var visitors: Array = GameState.inn_adventurers_for_current_village()
	if visitors.is_empty():
		_content.add_child(UIStyle.label(tr("FACILITY_NO_ADVENTURERS_ARE_VISITING_THIS_INN"), 14, UIStyle.TEXT_DIM))
		return
	for adv in visitors:
		var already: bool = GameState.recruited_ids.has(adv.get("id"))
		var card := UIStyle.make_panel(already)
		var vb := VBoxContainer.new()
		card.add_child(vb)
		var grade := str(adv.get("grade", adv.get("rarity", "C")))
		vb.add_child(UIStyle.label(tr("FACILITY_RANK_LV") % I18n.a([adv.get("name"), UIStyle.job_name(adv.get("job")), grade, adv.get("level")]), 16, UIStyle.GOLD_BRIGHT))
		vb.add_child(UIStyle.label(tr("FACILITY_STATS_STR_VIT_AGI_INT_WIS") % [adv.get("str"), adv.get("vit"), adv.get("agi"), adv.get("int"), adv.get("wis")], 13))
		vb.add_child(UIStyle.label(tr("FACILITY_SKILLS_TRAITS") % [I18n.join(", ", adv.get("skills", [])), I18n.join(", ", adv.get("traits", []))], 13, UIStyle.TEXT_DIM))
		var need_rep := GameState.adventurer_req_reputation(adv)
		vb.add_child(UIStyle.label(tr("FACILITY_SIGNING_FEE_G_UPKEEP_G_FAME") % [adv.get("contract"), adv.get("upkeep"), need_rep], 13))
		var btn := Button.new()
		var low_rep := GameState.fame_now() < need_rep
		if already:
			btn.text = tr("COMMON_RECRUITED")
			btn.disabled = true
		elif low_rep:
			btn.text = tr("FACILITY_NEED_MORE_FAME") % need_rep
			btn.disabled = true
		else:
			btn.text = (tr("FACILITY_REHIRE_G") if bool(adv.get("dismissed", false)) else tr("FACILITY_RECRUIT_G")) % int(adv.get("contract"))
			btn.disabled = false
		UIStyle.apply_button(btn)
		var adv_copy: Dictionary = adv.duplicate(true)
		btn.pressed.connect(_make_recruit_cb(adv_copy))
		vb.add_child(btn)
		_content.add_child(card)


func prompt_recruit(adv: Dictionary) -> void:
	_make_recruit_cb(adv).call()


func _make_recruit_cb(adv: Dictionary) -> Callable:
	return func():
		_confirm.dialog_text = tr("FACILITY_RECRUIT_FOR_G") % I18n.a([adv.get("name"), adv.get("contract")])
		if _confirm.confirmed.is_connected(_on_confirm_recruit):
			_confirm.confirmed.disconnect(_on_confirm_recruit)
		_confirm.set_meta("adv", adv)
		_confirm.confirmed.connect(_on_confirm_recruit, CONNECT_ONE_SHOT)
		_confirm.popup_centered()


func _on_confirm_recruit() -> void:
	var adv: Dictionary = _confirm.get_meta("adv", {})
	GameState.recruit_adventurer(adv)


func _training_signature() -> String:
	var parts: PackedStringArray = []
	parts.append(str(GameState.gold))
	for pid in GameState.list_guild_party_ids():
		var ids: Array = GameState.get_guild_party(str(pid))
		var levels: PackedStringArray = PackedStringArray()
		var injured := false
		for mid in ids:
			var m: Dictionary = GameState.get_member_by_id(str(mid))
			levels.append("%s:%d" % [str(mid), int(m.get("level", 1))])
			if bool(m.get("injured", false)):
				injured = true
		var party: Dictionary = GameState._party_by_id(str(pid))
		parts.append("%s:%s:%s:%s:%s:%s" % [
			str(pid),
			",".join(levels),
			str(injured),
			str(GameState.is_party_training(str(pid))),
			str(party.get("duty_status", "")),
			str(GameState.is_mine_party(str(pid))),
		])
	return "|".join(parts)


func _sync_training_live() -> void:
	if _content == null:
		return
	for child in _content.get_children():
		var time_l := child.find_child("TrainTime", true, false) as Label
		if time_l == null:
			continue
		var pid := str(child.get_meta("party_id", ""))
		if pid == "":
			continue
		if GameState.is_party_training(pid):
			time_l.text = GameState.party_training_time_text(pid)
			time_l.visible = true
		else:
			time_l.visible = false


func _party_train_block_reason(pid: String) -> String:
	var ids: Array = GameState.get_guild_party(pid)
	if ids.is_empty():
		return tr("FACILITY_NO_MEMBERS")
	if GameState.is_party_training(pid):
		return tr("COMMON_TRAINING_2")
	var party: Dictionary = GameState._party_by_id(pid)
	if str(party.get("duty_status", "")) == "running":
		return tr("COMMON_ON_DUTY")
	if GameState.is_mine_party(pid):
		return tr("FACILITY_SEND_TO_MINE")
	for mid in ids:
		if bool(GameState.get_member_by_id(str(mid)).get("injured", false)):
			return tr("FACILITY_HAS_INJURED_MEMBERS")
	return GameState.training_block_reason(pid)


func _build_training() -> void:
	_training_sig = _training_signature()
	_content.add_child(UIStyle.label(tr("COMMON_TRAINING_GROUND"), 20, UIStyle.GOLD_BRIGHT))
	var hint := UIStyle.label(
		tr("FACILITY_CHOOSE_A_PARTY_TO_TRAIN_G") % I18n.a([
			GameState.training_gold_cost_per_member(),
			GameState._format_game_minutes(GameState.training_duration_min()),
			GameState.training_level_cap(),
		]),
		13,
		UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(hint)
	var standby := 0
	for m in GameState.members:
		if GameState.member_party_kind(str(m.get("id", ""))) == "":
			standby += 1
	if standby > 0:
		_content.add_child(UIStyle.label(tr("FACILITY_WITHOUT_A_PARTY_PUT_THEM_IN") % standby, 13, UIStyle.TEXT_DIM))
	for pid in GameState.list_guild_party_ids():
		var party_id := str(pid)
		var ids: Array = GameState.get_guild_party(party_id)
		var names: PackedStringArray = PackedStringArray()
		for mid in ids:
			var m: Dictionary = GameState.get_member_by_id(str(mid))
			names.append("%s Lv.%d" % I18n.a([str(m.get("name", mid)), int(m.get("level", 1))]))
		var roster := I18n.join(", ", names) if names.size() > 0 else tr("FACILITY_NO_MEMBERS")
		var card := UIStyle.make_panel(GameState.is_party_training(party_id))
		card.set_meta("party_id", party_id)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var title := UIStyle.label(tr("FACILITY_MEMBERS_G") % I18n.a([
			GameState.guild_party_label(party_id),
			ids.size(),
			GameState.party_training_cost(party_id),
		]), 16, UIStyle.GOLD_BRIGHT)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(title)
		var roster_l := UIStyle.label(roster, 13, UIStyle.TEXT)
		roster_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		roster_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(roster_l)
		var time_l := UIStyle.label("", 14, UIStyle.GOLD_BRIGHT)
		time_l.name = "TrainTime"
		time_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if GameState.is_party_training(party_id):
			time_l.text = GameState.party_training_time_text(party_id)
		else:
			time_l.visible = false
		vb.add_child(time_l)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var reason := _party_train_block_reason(party_id)
		var status_l := UIStyle.label(tr("FACILITY_READY_TO_TRAIN") if reason == "" else reason, 13, UIStyle.OK if reason == "" else UIStyle.TEXT_DIM)
		status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status_l)
		var btn := Button.new()
		btn.name = "TrainParty_%s" % party_id
		btn.text = tr("COMMON_TRAINING_2") if GameState.is_party_training(party_id) else tr("FACILITY_START_TRAINING")
		btn.custom_minimum_size = Vector2(96, 34)
		btn.disabled = reason != ""
		UIStyle.apply_button(btn)
		btn.pressed.connect(func(): GameState.start_party_training(party_id))
		row.add_child(btn)
		vb.add_child(row)
		_content.add_child(card)


func _build_infirmary() -> void:
	var infirmary_title := tr("COMMON_HOSPITAL") if SceneRouter.hub_kind() == "castle" else tr("COMMON_INFIRMARY")
	_content.add_child(UIStyle.label(infirmary_title, 20, UIStyle.GOLD_BRIGHT))
	var unit_cost: int = GameState.heal_gold_cost() if GameState.has_method("heal_gold_cost") else int(GameState.balance.get("heal_gold_cost", 80))
	_content.add_child(UIStyle.label(
		tr("FACILITY_ONLY_INJURED_MEMBERS_ARE_SHOWN_TREATMEN") % unit_cost,
		13, UIStyle.TEXT_DIM
	))
	var injured: Array = GameState.list_injured_members() if GameState.has_method("list_injured_members") else []
	if injured.is_empty():
		_content.add_child(UIStyle.label(tr("FACILITY_NO_ONE_IS_INJURED"), 14, UIStyle.TEXT_DIM))
		return
	var total: int = injured.size() * unit_cost
	var all_btn := Button.new()
	all_btn.text = tr("FACILITY_HEAL_ALL_G") % [injured.size(), total]
	all_btn.disabled = GameState.gold < total
	UIStyle.apply_button(all_btn)
	all_btn.pressed.connect(func():
		GameState.heal_all_injured()
	)
	_content.add_child(all_btn)
	_content.add_child(UIStyle.label(tr("FACILITY_ONE_BY_ONE"), 14, UIStyle.GOLD_BRIGHT))
	for m in injured:
		var mid := str(m.get("id", ""))
		var job := UIStyle.job_name(str(m.get("job", "")))
		var btn := Button.new()
		btn.text = "%s  (%s)  ·  %d G" % I18n.a([str(m.get("name", mid)), job, unit_cost])
		btn.disabled = GameState.gold < unit_cost
		btn.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_button(btn)
		btn.pressed.connect(func():
			GameState.heal_member(mid)
		)
		_content.add_child(btn)


func _build_accounting() -> void:
	_content.add_child(UIStyle.label(tr("COMMON_TAX_OFFICE"), 20, UIStyle.GOLD_BRIGHT))
	var castle_id := str(get_tree().root.get_meta("castle_town_id", ""))
	if castle_id == "" or GameState == null or not GameState.player_owns_castle(castle_id):
		_content.add_child(UIStyle.label(tr("FACILITY_TAX_CAN_ONLY_BE_SETTLED_AT"), 14, UIStyle.TEXT_DIM))
		return
	var summary: Dictionary = GameState.castle_tax_summary(castle_id)
	var cname := str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))
	_content.add_child(UIStyle.label(tr("FACILITY_TAXES_FROM_TOWNS_UNDER") % I18n.a(cname), 16, UIStyle.TEXT))
	var hint := UIStyle.label(
		tr("FACILITY_EVERY_GAME_HOUR_TAX_BUILDS_UP"),
		13,
		UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(hint)
	var last := str(summary.get("last_collect", ""))
	_content.add_child(UIStyle.label(
		tr("FACILITY_UNCOLLECTED_G_THIS_CYCLE_G") % I18n.a([
			int(summary.get("pending", 0)),
			int(summary.get("window_gold", 0)),
			(tr("FACILITY_LAST_COLLECTED") % I18n.a(last)) if last != "" else "",
		]),
		15,
		UIStyle.GOLD_BRIGHT
	))
	for raw in summary.get("villages", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 2)
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_line := UIStyle.label(
			tr("FACILITY_G_PER_HOUR") % I18n.a([str(raw.get("name_ko", raw.get("village_id", ""))), int(raw.get("hour_rate", 0))]),
			15,
			UIStyle.GOLD_BRIGHT
		)
		name_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block.add_child(name_line)
		var amount_line := UIStyle.label(
			tr("FACILITY_UNCOLLECTED_G_THIS_CYCLE_G_2") % [int(raw.get("pending", 0)), int(raw.get("window", 0))],
			14,
			UIStyle.TEXT
		)
		amount_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block.add_child(amount_line)
		_content.add_child(block)
	var collect := Button.new()
	collect.text = tr("FACILITY_COLLECT_TAX")
	collect.disabled = int(summary.get("pending", 0)) <= 0
	collect.custom_minimum_size = Vector2(0, 40)
	UIStyle.apply_button(collect)
	collect.pressed.connect(func():
		GameState.collect_castle_tax(castle_id)
	)
	_content.add_child(collect)


func _build_mine() -> void:
	_content.add_child(UIStyle.label(tr("COMMON_MINE"), 20, UIStyle.GOLD_BRIGHT))
	var castle_id := ""
	var tree := get_tree()
	if tree != null:
		castle_id = str(tree.root.get_meta("castle_town_id", ""))
	if castle_id == "" and GameState != null:
		castle_id = GameState.current_mine_castle_id()
	if GameState == null or castle_id == "" or not GameState.player_owns_castle(castle_id):
		_content.add_child(UIStyle.label(tr("COMMON_YOU_CAN_ONLY_RUN_THE_MINE"), 14, UIStyle.TEXT_DIM))
		return
	var rem: int = GameState.castle_mine_remaining(castle_id)
	var cap: int = GameState.castle_mine_max()
	var win := DisplayServer.window_get_size()
	var short := win.x <= 960 or win.y <= 480
	var mine_tex_path := "res://assets/backgrounds/mine_interior.png"
	if FileAccess.file_exists(mine_tex_path) or ResourceLoader.exists(mine_tex_path):
		var frame := PanelContainer.new()
		frame.name = "MineInteriorFrame"
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.custom_minimum_size = Vector2(0, 92 if short else 176)
		frame.clip_contents = true
		var frame_style := StyleBoxFlat.new()
		frame_style.bg_color = Color(0.04, 0.05, 0.08, 1.0)
		UIStyle.outline(frame_style)
		frame_style.content_margin_left = 0
		frame_style.content_margin_right = 0
		frame_style.content_margin_top = 0
		frame_style.content_margin_bottom = 0
		frame.add_theme_stylebox_override("panel", frame_style)
		var banner := TextureRect.new()
		banner.name = "MineInterior"
		banner.custom_minimum_size = Vector2(0, 88 if short else 172)
		banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UIStyle.apply_cover_texture(banner, load(mine_tex_path) as Texture2D)
		frame.add_child(banner)
		_content.add_child(frame)
	var stats := HBoxContainer.new()
	stats.name = "MineStatsRow"
	stats.add_theme_constant_override("separation", 12)
	var icon := TextureRect.new()
	icon.name = "MineStoneIcon"
	var icon_sz := 40.0 if short else 56.0
	icon.custom_minimum_size = Vector2(icon_sz, icon_sz)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var stone_tex := ItemUI.load_icon(GameState.get_item("mana_stone"))
	if stone_tex != null:
		icon.texture = stone_tex
	stats.add_child(icon)
	var nums := VBoxContainer.new()
	nums.add_theme_constant_override("separation", 2)
	var yield_n: int = GameState.mine_yield_per_hour(castle_id)
	var yield_l := UIStyle.label(tr("FACILITY_YIELD_PER_HOUR") % yield_n, 14 if short else 16, UIStyle.GOLD_BRIGHT)
	yield_l.name = "MineYieldLabel"
	nums.add_child(yield_l)
	var remain_l := UIStyle.label(tr("FACILITY_REMAINING") % [rem, cap], 14 if short else 16, UIStyle.GOLD_BRIGHT if rem > 0 else UIStyle.DANGER)
	remain_l.name = "MineRemainingLabel"
	nums.add_child(remain_l)
	stats.add_child(nums)
	_content.add_child(stats)
	var cname := str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))
	_content.add_child(UIStyle.label(tr("FACILITY_MINE") % I18n.a(cname), 15, UIStyle.TEXT))
	var hint := UIStyle.label(
		tr("FACILITY_PARTIES_SENT_TO_THE_MINE_WORK") % cap,
		13,
		UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if I18n.current() == "ko" else TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(hint)
	var stationed: Array = GameState.mine_parties_at(castle_id)
	_content.add_child(UIStyle.label(
		tr("FACILITY_PARTIES_SENT") % stationed.size(),
		14,
		UIStyle.TEXT_DIM
	))
	for pid in GameState.list_guild_party_ids():
		var ids: Array = GameState.get_guild_party(str(pid))
		var names: PackedStringArray = PackedStringArray()
		for mid in ids:
			names.append(str(GameState.get_member_by_id(str(mid)).get("name", mid)))
		var roster := I18n.join(", ", names) if names.size() > 0 else tr("FACILITY_NO_MEMBERS")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var here := GameState.is_mine_party_at(str(pid), castle_id)
		var elsewhere := (not here) and GameState.is_mine_party(str(pid))
		var party: Dictionary = GameState._party_by_id(str(pid))
		var busy := str(party.get("duty_status", "")) == "running" and not here
		var mark := ""
		if here:
			mark = tr("FACILITY_MINING")
		elif elsewhere:
			mark = tr("FACILITY_MINING_AT_ANOTHER_CASTLE")
		elif busy:
			mark = tr("FACILITY_ON_DUTY")
		var info := UIStyle.label(tr("FACILITY_MEMBERS") % I18n.a([
			GameState.guild_party_label(str(pid)),
			ids.size(),
			roster,
			mark,
		]), 14, UIStyle.TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var btn := Button.new()
		btn.name = "MinePartyToggle_%s" % str(pid)
		btn.text = tr("FACILITY_RECALL") if here else tr("FACILITY_SEND_TO_MINE")
		btn.custom_minimum_size = Vector2(96, 34)
		btn.disabled = (not here) and (rem <= 0 or ids.is_empty() or busy)
		UIStyle.apply_button(btn)
		btn.pressed.connect(func():
			GameState.toggle_mine_party(str(pid), castle_id)
		)
		row.add_child(btn)
		_content.add_child(row)


## Quest board: header line, then every quest as one card in a 2-column grid. No scrolling.
func _build_quest() -> void:
	var here := GameState.current_village_town_id()
	var vname := str(GameState.get_village_boss_link(here).get("village_name_ko", here))
	var max_clears := GameState.mission_max_clears()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_content.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	head.add_child(titles)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	titles.add_child(title_row)
	title_row.add_child(_quest_text(tr("FACILITY_QUEST_BOARD") % I18n.a(vname), 20, UIStyle.GOLD_BRIGHT, true))
	title_row.add_child(UIStyle.label(
		tr("FACILITY_ACTIVE_HERE_ACTIVE_IN_OTHER_TOWNS") % [
			GameState.count_village_quests(here, true),
			GameState.count_other_village_quests(here),
		],
		13, UIStyle.TEXT
	))
	var rules := UIStyle.label(tr("FACILITY_MISSIONS_ARE_SEPARATE_FOR_EACH_TOWN") % max_clears, 13, UIStyle.TEXT_DIM)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(rules)
	var expedition := Button.new()
	expedition.name = "ExpeditionParty"
	expedition.text = GameState.expedition_party_caption()
	expedition.custom_minimum_size = Vector2(0, 42)
	expedition.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(expedition)
	expedition.pressed.connect(func():
		GameState.cycle_expedition_party()
		_rebuild_content()
	, CONNECT_DEFERRED)
	head.add_child(expedition)

	var grid := GridContainer.new()
	grid.name = "QuestGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_content.add_child(grid)
	for q in GameState.quest_catalog:
		grid.add_child(_quest_card(q, here, max_clears))
	## After a click the new card lies under a still mouse: let it notice.
	get_tree().process_frame.connect(func():
		if is_inside_tree():
			get_viewport().update_mouse_cursor_state()
	, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _quest_signature() -> String:
	var here := GameState.current_village_town_id()
	var parts := [I18n.current(), here, GameState.expedition_party_caption(), GameState.count_other_village_quests(here)]
	for q in GameState.quest_catalog:
		parts.append(GameState.get_active_quest(str(q.get("id")), here))
	return str(parts)


func _quest_card(q: Dictionary, here: String, max_clears: int) -> Control:
	var qid := str(q.get("id"))
	var link: Dictionary = GameState.get_village_boss_link(here)
	var shown: Dictionary = GameState.localize_quest_for_village(q, here)
	# Strict: only this village's instance — never another town's progress.
	var active_q: Dictionary = GameState.get_active_quest(qid, here)
	if not active_q.is_empty() and str(active_q.get("village_id", "")) != here:
		active_q = {}
	var active := not active_q.is_empty()
	var completed := active and str(active_q.get("status", "")) == "completed"
	var clears := int(active_q.get("clear_count", 0)) if active else 0
	var can_replay := completed and clears < max_clears
	var maxed := completed and not can_replay
	var title_src: Dictionary = active_q if active else shown
	var run: Dictionary = {}
	if active and typeof(active_q.get("mission_run", {})) == TYPE_DICTIONARY:
		run = active_q.get("mission_run", {})
	var enemy_lv := int(run.get("enemy_level", GameState.mission_enemy_level_for(shown, here) + clears))

	var card := PanelContainer.new()
	card.name = "QuestCard_%s" % qid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.055, 0.063, 0.11)
	UIStyle.outline(frame, active and not completed)
	if maxed:
		frame.border_color = Color(0.42, 0.4, 0.33, 0.5)
	frame.set_content_margin_all(UIStyle.outline_width())
	card.add_theme_stylebox_override("panel", frame)

	## The stage cuts the art off at the card's edge while the art itself grows on hover.
	var stage := Control.new()
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stage)
	var art := TextureRect.new()
	art.name = "Art"
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.resized.connect(func(): art.pivot_offset = art.size * 0.5)
	stage.add_child(art)
	var art_path := str(q.get("card_art", q.get("background", "")))
	if art_path != "" and ResourceLoader.exists(art_path):
		UIStyle.apply_cover_texture(art, load(art_path) as Texture2D)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if maxed:
			art.modulate = Color(0.4, 0.4, 0.45)
	var veil := TextureRect.new()
	veil.texture = UIStyle.gradient(Color(0.055, 0.063, 0.11), Vector2(1, 0), [0.0, 0.6, 1.0], [0.82, 0.62, 0.04])
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(veil)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	rows.add_child(pad)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	pad.add_child(info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	info.add_child(name_row)
	name_row.add_child(_quest_text(I18n.t(str(title_src.get("name"))), 21, UIStyle.GOLD_BRIGHT, true))
	if completed:
		name_row.add_child(_quest_badge(tr("QUEST_DONE_COUNT") % [clears, max_clears], Color(0.72, 0.74, 0.78) if maxed else UIStyle.OK))
	elif active:
		name_row.add_child(_quest_badge(tr("COMMON_IN_PROGRESS"), UIStyle.GOLD_BRIGHT))

	## Text keeps to the dark left side; the right edge stays free for the art.
	var desc_row := HBoxContainer.new()
	info.add_child(desc_row)
	var desc := _quest_text(_keep_words(I18n.t(str(title_src.get("desc")))), 14, UIStyle.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.size_flags_stretch_ratio = 6.0
	desc_row.add_child(desc)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_row.add_child(gap)

	var rank := HBoxContainer.new()
	rank.add_theme_constant_override("separation", 8)
	info.add_child(rank)
	rank.add_child(_quest_text(tr("DUNGEON_DIFFICULTY"), 14, UIStyle.TEXT))
	rank.add_child(_quest_pips(int(title_src.get("difficulty", 1))))
	rank.add_child(_quest_text(tr("QUEST_ENEMY_LV") % enemy_lv, 14, UIStyle.TEXT, true))
	var boss_row := HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 6)
	info.add_child(boss_row)
	boss_row.add_child(_quest_text(tr("COMBAT_FINAL_BOSS"), 14, UIStyle.TEXT))
	var boss_name := str(GameState.get_boss_def(str(link.get("boss_id", ""))).get("name", tr("FACILITY_BOSS")))
	boss_row.add_child(_quest_text(I18n.t(boss_name), 14, Color(1.0, 0.69, 0.63), true))

	if maxed:
		info.add_child(_quest_text(tr("FACILITY_DONE_THE_MAXIMUM_TIMES_IN_THIS"), 14, UIStyle.TEXT_DIM, true))
	elif can_replay:
		info.add_child(_quest_text(tr("FACILITY_ENEMY_LEVEL_ON_RETRY") % clears, 14, Color(1.0, 0.77, 0.43), true))
	elif not run.is_empty():
		var progress := tr("QUEST_PROGRESS") % [int(run.get("current_tile", 1)), int(run.get("tile_count", 7))]
		if str(run.get("mission_type", "")) == "combat_score":
			progress += tr("COMMON_SCORE") % int(run.get("score", 0))
		progress += " · " + tr("QUEST_DONE_COUNT") % [clears, max_clears]
		info.add_child(_quest_text(progress, 14, UIStyle.TEXT, true))

	## Accepting rebuilds the board and frees this button, so every press runs deferred.
	var btn := Button.new()
	btn.name = "QuestAction"
	btn.custom_minimum_size = Vector2(116, 46)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(btn)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := btn.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.content_margin_left = 8
		box.content_margin_right = 8
		if state == "normal" and not completed:
			box.bg_color = Color(0.54, 0.37, 0.09)
			box.border_color = UIStyle.GOLD_BRIGHT
		btn.add_theme_stylebox_override(state, box)
	if maxed:
		btn.text = tr("QUEST_MAX_DONE")
		btn.disabled = true
	elif can_replay:
		btn.text = tr("FACILITY_RETRY") % [clears + 1, max_clears]
		btn.pressed.connect(func(): GameState.restart_mission(qid, here), CONNECT_DEFERRED)
	elif active:
		btn.text = tr("FACILITY_GO_ON_MISSION")
		btn.pressed.connect(func():
			var gate: Dictionary = SceneRouter.go_mission(qid)
			if not bool(gate.get("ok", false)):
				GameState.emit_message(str(gate.get("reason", tr("FACILITY_YOU_CANT_ENTER_THE_MISSION"))), true)
		, CONNECT_DEFERRED)
	else:
		btn.text = tr("FACILITY_ACCEPT")
		btn.pressed.connect(func(): GameState.accept_quest(qid), CONNECT_DEFERRED)
	rows.add_child(_quest_reward_bar(shown, here, clears, btn))

	## Children let the mouse through, so the button and labels do not end the card's hover.
	for child in card.find_children("*", "Control", true, false):
		if (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	var glow := UIStyle.GOLD_BRIGHT if not maxed else frame.border_color
	var hover := _hover_quest_card.bind(card, art, veil, frame, frame.border_color, glow)
	card.mouse_entered.connect(hover.bind(true))
	card.mouse_exited.connect(hover.bind(false))
	return card


## The card under the mouse: its picture grows and brightens and its outline lights up.
func _hover_quest_card(on: bool, card: Control, art: Control, veil: Control, frame: StyleBoxFlat, line: Color, glow: Color) -> void:
	if card.has_meta("hover_tween"):
		(card.get_meta("hover_tween") as Tween).kill()
	var tween := card.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	card.set_meta("hover_tween", tween)
	tween.tween_property(art, "scale", Vector2.ONE * (QUEST_HOVER_ZOOM if on else 1.0), QUEST_HOVER_SEC)
	tween.tween_property(veil, "modulate:a", 0.8 if on else 1.0, QUEST_HOVER_SEC)
	tween.tween_property(frame, "border_color", glow if on else line, QUEST_HOVER_SEC)


## Gold, fame and clear EXP in large figures, with the card's button on the right.
func _quest_reward_bar(shown: Dictionary, here: String, clears: int, btn: Button) -> Control:
	var bar := PanelContainer.new()
	bar.name = "RewardBar"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.11, 0.04, 0.93)
	style.border_color = Color(UIStyle.GOLD, 0.5)
	style.border_width_top = UIStyle.outline_width()
	style.content_margin_left = 12
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var band := str(int(GameState.get_village_boss_link(here).get("design_village", 1)))
	var mult := float(GameState.quest_file.get("village_band_mult", {}).get(band, 1.0))
	var gold := int(round(float(shown.get("gold", 0)) * mult))
	var fame := int(round(float(shown.get("reputation", 0)) * mult))
	var clear_exp := GameState.mission_clear_exp(shown, here, clears > 0)
	row.add_child(_quest_reward("gold", tr("QUEST_REWARD_GOLD"), "%s G" % _quest_num(gold), UIStyle.GOLD_BRIGHT, 1.2))
	row.add_child(_quest_reward("fame", tr("QUEST_REWARD_FAME"), "+%s" % _quest_num(fame), Color(0.66, 0.83, 1.0), 1.0))
	row.add_child(_quest_reward("exp", tr("QUEST_REWARD_EXP"), "+%s" % _quest_num(clear_exp), Color(0.6, 0.93, 0.65), 1.1))
	row.add_child(btn)
	return bar


func _quest_reward(kind: String, caption: String, amount: String, color: Color, share: float) -> Control:
	var row := HBoxContainer.new()
	row.name = "Reward_%s" % kind
	row.size_flags_stretch_ratio = share
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/sprites/icons/reward_%s.png" % kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2(32, 32)
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -6)
	row.add_child(col)
	col.add_child(UIStyle.label(caption, 12, color.lerp(UIStyle.TEXT, 0.6)))
	col.add_child(_quest_text(amount, 23, color, true))
	return row


func _quest_text(text: String, size: int, color: Color, bold: bool = false) -> Label:
	var l := UIStyle.label(text, size, color)
	var fonts: Node = get_node_or_null("/root/UIStyle")
	if bold and fonts != null and fonts.ui_font_bold != null:
		l.add_theme_font_override("font", fonts.ui_font_bold)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _quest_badge(text: String, color: Color) -> Control:
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	badge.add_theme_stylebox_override("panel", style)
	var l := _quest_text(text, 12, Color(0.07, 0.08, 0.12), true)
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	badge.add_child(l)
	return badge


## Difficulty as filled diamonds out of the four quest ranks.
func _quest_pips(difficulty: int) -> Control:
	var pips := Control.new()
	pips.custom_minimum_size = Vector2(66, 16)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(func():
		for i in 4:
			var c := Vector2(8 + i * 16, 8)
			var pts := PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)])
			pips.draw_colored_polygon(pts, Color(1.0, 0.6, 0.24) if i < difficulty else Color(0, 0, 0, 0.5))
			pts.append(pts[0])
			pips.draw_polyline(pts, Color(1.0, 0.7, 0.36), 1.5, true)
	)
	return pips


## Korean lines break between any two letters by default. Word joiners keep each word whole.
func _keep_words(text: String) -> String:
	if I18n.current() != "ko":
		return text
	var words := PackedStringArray()
	for word in text.split(" "):
		words.append(String.chr(0x2060).join(word.split("")))
	return " ".join(words)


func _quest_num(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


## Gate: the hunting ground and the dungeon as two cards, in the quest board's look.
func _build_gate() -> void:
	var here := GameState.current_village_town_id() if GameState else "elderwood"
	var summary: Dictionary = GameState.village_content_summary(here) if GameState else {}
	var village_name := str(summary.get("village_name_ko", here))
	var ok := bool(summary.get("ok", false))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_content.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	head.add_child(titles)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	titles.add_child(title_row)
	title_row.add_child(_quest_text(tr("FACILITY_GATE") % I18n.a(village_name), 20, UIStyle.GOLD_BRIGHT, true))
	if ok:
		var place := tr("FACILITY_DESIGN_TOWN") % I18n.a([village_name, int(summary.get("design_village", 0))])
		var castle_name := str(summary.get("castle_name_ko", ""))
		if castle_name != "":
			place = "%s  ·  %s" % [I18n.t(castle_name), place]
		title_row.add_child(UIStyle.label(place, 13, UIStyle.TEXT))
	var hint := UIStyle.label(tr("FACILITY_ONLY_THIS_TOWNS_HUNTING_GROUND_AND"), 13, UIStyle.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(hint)
	var expedition := Button.new()
	expedition.name = "ExpeditionParty"
	expedition.text = GameState.expedition_party_caption()
	expedition.custom_minimum_size = Vector2(0, 42)
	expedition.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(expedition)
	expedition.pressed.connect(func():
		GameState.cycle_expedition_party()
		_rebuild_content()
	, CONNECT_DEFERRED)
	head.add_child(expedition)

	if ok:
		_add_gate_cards(here, summary)
	else:
		_content.add_child(UIStyle.label(tr("FACILITY_NO_HUNTING_GROUND_OR_DUNGEON_DATA"), 14, UIStyle.TEXT_DIM))


## Hunting ground on the left, dungeon on the right.
func _add_gate_cards(village_id: String, summary: Dictionary) -> void:
	var columns := HBoxContainer.new()
	columns.name = "GateColumns"
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	_content.add_child(columns)

	var hunt: Dictionary = GameState.get_hunt_def(str(summary.get("hunt_id", "")))
	var dungeon: Dictionary = GameState.get_dungeon_def(str(summary.get("dungeon_id", "")))
	var clear_exp: Dictionary = GameState.leveling_village(int(summary.get("design_village", 1)))
	## Both places share the town boss. Its level rises with the clears of each place.
	var boss_lv := int(dungeon.get("boss_level", 0)) + int(summary.get("hunt_level_bonus", 0))
	var level_text := "Lv.%d–%d" % [int(summary.get("hunt_level_min", 0)), int(summary.get("hunt_level_max", 0))]
	var hunt_card := _gate_card({
		"art": UIStyle.blurred(GATE_HUNT_BG), "kind": tr("COMMON_HUNTING_GROUND"),
		"name": str(summary.get("hunt_name", "")), "about": str(hunt.get("blurb", "")), "how": tr("GATE_HUNT_HOW"),
		"clears": int(summary.get("hunt_clear_count", 0)), "bonus": int(summary.get("hunt_level_bonus", 0)),
		"bosses": [[tr("FACILITY_BOSS"), str(hunt.get("boss_id", "")), boss_lv]],
		"materials": hunt.get("reward_table", {}).get("materials", []),
		"figures": [[tr("GATE_MONSTER_LEVEL"), level_text, UIStyle.GOLD_BRIGHT], [tr("GATE_BOSS_LEVEL"), "Lv.%d" % boss_lv, GATE_BOSS_COLOR]],
		"exp": int(clear_exp.get("hunt_complete", 0)),
	}, func(): SceneRouter.go_village_hunt(village_id, true))
	hunt_card.name = "HuntColumn"
	columns.add_child(hunt_card)

	var bosses := []
	var last_lv := int(summary.get("dungeon_level", 0))
	var floors: Dictionary = dungeon.get("floors", {})
	for n in range(1, int(summary.get("dungeon_max_floor", 7)) + 1):
		var fdef: Dictionary = floors.get(str(n), {})
		if str(fdef.get("boss", "")) == "":
			continue
		last_lv = int(summary.get("dungeon_level", 0)) + int(fdef.get("boss_level_bonus", 0))
		bosses.append([tr("GATE_FLOOR_BOSS") % n, str(fdef.get("boss_id", "")), last_lv])
	var dungeon_card := _gate_card({
		"art": UIStyle.blurred(GATE_DUNGEON_BG, GATE_DUNGEON_CROP), "kind": tr("COMMON_DUNGEON"),
		"name": str(summary.get("dungeon_name", "")), "about": str(dungeon.get("blurb", "")), "how": tr("GATE_DUNGEON_HOW"),
		"clears": int(summary.get("dungeon_clear_count", 0)), "bonus": int(summary.get("dungeon_level_bonus", 0)),
		"bosses": bosses, "materials": [],
		"figures": [[tr("GATE_DEPTH"), tr("GATE_FLOORS") % int(summary.get("dungeon_max_floor", 7)), UIStyle.GOLD_BRIGHT], [tr("COMBAT_FINAL_BOSS"), "Lv.%d" % last_lv, GATE_BOSS_COLOR]],
		"exp": int(clear_exp.get("dungeon_complete", 0)),
	}, func(): SceneRouter.go_village_dungeon(village_id))
	dungeon_card.name = "DungeonColumn"
	columns.add_child(dungeon_card)


## One tall card in the quest card's look. `d.bosses` holds [caption, boss id, level],
## `d.figures` holds [caption, amount, color] for the bottom line.
func _gate_card(d: Dictionary, enter: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.055, 0.063, 0.11)
	UIStyle.outline(frame)
	frame.set_content_margin_all(2)
	card.add_theme_stylebox_override("panel", frame)
	var art := TextureRect.new()
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.apply_cover_texture(art, d.art)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	card.add_child(art)
	var veil := TextureRect.new()
	veil.texture = UIStyle.gradient(Color(0.055, 0.063, 0.11), Vector2(1, 0), [0.0, 0.6, 1.0], [0.82, 0.62, 0.04])
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(veil)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 10)
	rows.add_child(pad)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	pad.add_child(info)

	info.add_child(_quest_text(d.kind, 14, UIStyle.TEXT, true))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	info.add_child(name_row)
	name_row.add_child(_quest_text(I18n.t(d.name), 21, UIStyle.GOLD_BRIGHT, true))
	if int(d.clears) > 0:
		name_row.add_child(_quest_badge(tr("GATE_CLEARED") % int(d.clears), UIStyle.OK))
	for line in [I18n.t(d.about), d.how]:
		var about := _quest_text(_keep_words(line), 14, UIStyle.TEXT)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(about)
	for b in d.bosses:
		var boss_row := HBoxContainer.new()
		boss_row.add_theme_constant_override("separation", 8)
		info.add_child(boss_row)
		boss_row.add_child(_quest_text(b[0], 14, UIStyle.TEXT))
		boss_row.add_child(_quest_text(I18n.t(str(GameState.get_boss_def(b[1]).get("name", tr("FACILITY_BOSS")))), 14, GATE_BOSS_COLOR, true))
		boss_row.add_child(_quest_text("Lv.%d" % int(b[2]), 14, UIStyle.TEXT, true))
	if int(d.bonus) > 0:
		info.add_child(_quest_text(tr("GATE_LEVEL_BONUS") % int(d.bonus), 14, Color(1.0, 0.77, 0.43), true))

	## Only what the game really gives: drops missing from the item catalog have no name or icon.
	var drops := []
	for id in d.materials:
		drops.append([str(id), 0])
	_add_gate_drops(info, tr("GATE_MONSTER_DROPS"), drops)
	drops = []
	var boss_gold := ""
	if not d.bosses.is_empty():
		var boss_id := str(d.bosses[0][1])
		var reward: Dictionary = GameState._boss_reward_block(GameState.get_boss_def(boss_id), boss_id)
		boss_gold = "%s–%s G" % [_quest_num(int(reward.get("gold_min", 50))), _quest_num(int(reward.get("gold_max", 80)))]
		for entry in reward.get("materials", []) + reward.get("items", []):
			drops.append([str(entry.get("id", "")), int(entry.get("qty", 1))])
	_add_gate_drops(info, tr("GATE_BOSS_DROPS"), drops, boss_gold)

	var bar := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.11, 0.04, 0.93)
	style.border_color = Color(UIStyle.GOLD, 0.5)
	style.border_width_top = UIStyle.outline_width()
	style.content_margin_left = 12
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", style)
	rows.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	for figure in d.figures:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = 1.0 if row.get_child_count() > 0 else 1.5 ## Level ranges are the longest figure.
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", -6)
		col.add_child(UIStyle.label(figure[0], 12, (figure[2] as Color).lerp(UIStyle.TEXT, 0.6)))
		col.add_child(_quest_text(figure[1], 23, figure[2], true))
		row.add_child(col)
	row.add_child(_quest_reward("exp", tr("GATE_CLEAR_EXP"), "+%s" % _quest_num(int(d.exp)), Color(0.6, 0.93, 0.65), 1.5))
	var btn := Button.new()
	btn.name = "Enter"
	btn.text = tr("FACILITY_ENTER")
	btn.custom_minimum_size = Vector2(100, 46)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(btn)
	var gold := btn.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	gold.bg_color = Color(0.54, 0.37, 0.09)
	gold.border_color = UIStyle.GOLD_BRIGHT
	btn.add_theme_stylebox_override("normal", gold)
	btn.pressed.connect(enter, CONNECT_DEFERRED) ## Entering rebuilds this screen, which frees the button.
	row.add_child(btn)
	return card


## Heading and item chips. `drops` holds [item id, count]; count 0 means a chance drop.
func _add_gate_drops(info: VBoxContainer, heading: String, drops: Array, gold := "") -> void:
	var known := drops.filter(func(drop): return not GameState.get_item(drop[0]).is_empty())
	if known.is_empty() and gold == "":
		return
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	info.add_child(gap)
	info.add_child(_quest_text(heading, 14, UIStyle.GOLD_BRIGHT, true))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 14)
	chips.add_theme_constant_override("v_separation", 6)
	info.add_child(chips)
	if gold != "":
		var purse := HBoxContainer.new()
		purse.add_theme_constant_override("separation", 6)
		var coins := TextureRect.new()
		coins.texture = load("res://assets/sprites/icons/reward_gold.png")
		coins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coins.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		coins.custom_minimum_size = Vector2(36, 40)
		purse.add_child(coins)
		purse.add_child(_quest_text(gold, 14, UIStyle.GOLD_BRIGHT, true))
		chips.add_child(purse)
	for drop in known:
		var item: Dictionary = GameState.get_item(drop[0])
		var chip := HBoxContainer.new()
		chip.name = "Drop_%s" % drop[0]
		chip.add_theme_constant_override("separation", 6)
		chip.add_child(ItemUI.make_icon_frame(item, 40.0))
		var text := I18n.t(str(item.get("name", drop[0])))
		if int(drop[1]) > 0:
			text += " ×%d" % int(drop[1])
		chip.add_child(_quest_text(text, 14, UIStyle.TEXT, true))
		chips.add_child(chip)


func _total_upkeep() -> int:
	var t := 0
	for m in GameState.members:
		t += int(m.get("upkeep", 0))
	return t


func _on_message(text: String, is_error: bool) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		SceneRouter.go_hub()
