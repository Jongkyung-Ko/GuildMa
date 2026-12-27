extends Control

const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")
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

const WorkshopPanelScript := preload("res://scripts/ui/workshop_panel.gd")
const WarehousePanelScript := preload("res://scripts/ui/warehouse_panel.gd")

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


func _ready() -> void:
	facility_id = str(get_tree().root.get_meta("facility_id", "guild"))
	_build_shell()
	GameState.state_changed.connect(_rebuild_content)
	GameState.message_emitted.connect(_on_message)
	_rebuild_content()


func _build_shell() -> void:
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
	top_row.add_child(UIStyle.label("길드: %s" % GameState.guild_name, 16))
	_gold_label = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	top_row.add_child(_gold_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	var town_btn := Button.new()
	town_btn.text = "성으로 돌아가기" if SceneRouter.hub_kind() == "castle" else "마을로 돌아가기"
	UIStyle.apply_button(town_btn)
	town_btn.pressed.connect(func(): SceneRouter.go_hub())
	top_row.add_child(town_btn)

	# Left nav — scroll so all facilities stay reachable at 844×390 / 1280 / 1366.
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
	nav.clip_contents = true
	add_child(nav)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name = "FacilityNavScroll"
	nav_scroll.set_anchors_preset(PRESET_FULL_RECT)
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	nav_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(nav_scroll)
	var nav_box := VBoxContainer.new()
	nav_box.add_theme_constant_override("separation", 6)
	nav_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_scroll.add_child(nav_box)
	nav_box.add_child(UIStyle.label("시설", 16, UIStyle.TEXT_DIM))
	var nav_ids: Array = CASTLE_FACILITY_ORDER if SceneRouter.hub_kind() == "castle" else FACILITY_ORDER
	for fid in nav_ids:
		var b := Button.new()
		b.text = UIStyle.facility_name(fid)
		if SceneRouter.hub_kind() == "castle" and fid == "infirmary":
			b.text = "병원"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = false
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_constant_override("h_separation", 8)
		b.add_theme_constant_override("icon_max_width", 40)
		var icon_path := str(FACILITY_ICON.get(fid, ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			b.icon = load(icon_path)
		UIStyle.apply_button(b)
		if fid == facility_id:
			b.add_theme_stylebox_override("normal", UIStyle.button_pressed())
			b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		b.pressed.connect(_make_nav_cb(fid))
		nav_box.add_child(b)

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
	if facility_id != "shop" and facility_id != "blacksmith" and facility_id != "inn" and facility_id != "mine" and facility_id != "workshop" and facility_id != "warehouse":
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
			fac_title = "병원"
		_left_visual.add_child(UIStyle.label(fac_title, 22, UIStyle.GOLD_BRIGHT))
		_left_visual.add_child(UIStyle.label(_facility_blurb(), 14, UIStyle.TEXT_DIM))

		_mount_content_scroll()

	if facility_id == "mine":
		_mount_content_scroll()

	_toast = UIStyle.label("", 14, UIStyle.TEXT)
	_toast.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_toast.offset_left = 210
	_toast.offset_right = -20
	_toast.offset_top = -36
	_toast.offset_bottom = -8
	add_child(_toast)

	_confirm = AcceptDialog.new()
	_confirm.title = "확인"
	add_child(_confirm)

	_refresh_gold()


func _make_nav_cb(fid: String) -> Callable:
	return func(): SceneRouter.go_facility(fid)


func _facility_blurb() -> String:
	match facility_id:
		"guild":
			return "길드 정보와 길드원·파티를 관리합니다."
		"inn":
			return "방문 모험가를 확인하고 영입합니다."
		"shop":
			return "무기·방어구·소모품·재료를 사고팝니다."
		"blacksmith":
			return "장비를 +0~+10까지 강화하고 장착합니다."
		"training":
			return "파티 단위로 골드를 내고 일정 시간 훈련합니다. 완료하면 파티원이 레벨업합니다."
		"warehouse":
			return "보유 아이템을 아이콘으로 보고 장착·해제·사용합니다."
		"infirmary":
			return "부상 길드원을 회복합니다."
		"accounting":
			return "점령한 성 아래 마을 세금을 정리하고 수령합니다."
		"workshop":
			return "마석으로 특수 물약과 장비를 만듭니다."
		"mine":
			return "파티원을 보내 몬스터를 막고, 시간마다 마석을 캡니다."
		"quest":
			return "의뢰를 수락합니다."
		"gate":
			return "사냥터로 이동합니다. (전투는 다음 단계)"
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
	_gold_label.text = "골드 %d G  |  마석 %d  |  명성 %d  |  %s" % [GameState.gold, GameState.mana_stones, GameState.reputation, GameState.time_text()]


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
			_content.add_child(UIStyle.label("준비 중", 18))


func _build_guild() -> void:
	_content.add_child(UIStyle.label("길드 정보", 20, UIStyle.GOLD_BRIGHT))
	_content.add_child(UIStyle.label("이름: %s   레벨: %d   명성: %d   인원: %s" % [GameState.guild_name, GameState.guild_level, GameState.reputation, GameState.member_count_text()], 15))
	_content.add_child(UIStyle.label("재정: %d G (유지비 합계 추정 %d G/주기)" % [GameState.gold, _total_upkeep()], 15))

	_content.add_child(HSeparator.new())
	var member_head := HBoxContainer.new()
	member_head.add_theme_constant_override("separation", 10)
	_content.add_child(member_head)
	var member_title := UIStyle.label("길드원 관리", 18, UIStyle.GOLD_BRIGHT)
	member_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	member_head.add_child(member_title)
	member_head.add_child(UIStyle.label("전투력 높은 순", 12, UIStyle.TEXT_DIM))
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
		row.add_child(_make_member_sprite(m, 72.0))
		var cp_v := GameState.get_member_combat_power_value(m)
		var info := "%s  |  %s  |  Lv.%d  |  CP %s  |  %s" % [
			m.get("name"), UIStyle.job_name(m.get("job")), m.get("level"),
			GameState.format_combat_power(cp_v),
			"부상" if m.get("injured") else ("파티" if m.get("in_party") else "대기")
		]
		var info_l := UIStyle.label(info, 14)
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info_l)
		_content.add_child(row)

	_content.add_child(HSeparator.new())
	_content.add_child(UIStyle.label("군주파티 (군주 + 4)", 18, UIStyle.GOLD_BRIGHT))
	var hunt_ids: Array = GameState.get_guild_party(GameState.expedition_party_id)
	var party_pwr: Dictionary = GameState.compute_party_combat_power(hunt_ids)
	_content.add_child(UIStyle.label(
		"파티 CP %s  (합계 %s · 조합 +%d%%)" % [
			GameState.format_combat_power(int(party_pwr.get("party_cp", 0))),
			GameState.format_combat_power(int(party_pwr.get("sum_cp", 0))),
			int(round(float(party_pwr.get("bonus_frac", 0.0)) * 100.0)),
		],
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
	_content.add_child(UIStyle.label("길드 활동 현황", 18, UIStyle.GOLD_BRIGHT))
	if GameState.message_log.is_empty():
		_content.add_child(UIStyle.label("아직 활동 기록이 없습니다.", 14, UIStyle.TEXT_DIM))
	else:
		for i in range(mini(5, GameState.message_log.size())):
			var e = GameState.message_log[i]
			_content.add_child(UIStyle.label("- %s" % e.get("text"), 13, UIStyle.TEXT_DIM))


func _build_inn() -> void:
	_content.add_child(UIStyle.label("방문 모험가", 20, UIStyle.GOLD_BRIGHT))
	_content.add_child(UIStyle.label("현재 마을의 레벨대에 맞는 모험가만 등장합니다. 영입 시 계약금이 차감되며 중복 영입되지 않습니다.", 13, UIStyle.TEXT_DIM))
	var visitors: Array = GameState.inn_adventurers_for_current_village()
	if visitors.is_empty():
		_content.add_child(UIStyle.label("이 마을 여관에는 아직 방문 모험가가 없습니다.", 14, UIStyle.TEXT_DIM))
		return
	for adv in visitors:
		var already: bool = GameState.recruited_ids.has(adv.get("id"))
		var card := UIStyle.make_panel(already)
		var vb := VBoxContainer.new()
		card.add_child(vb)
		var grade := str(adv.get("grade", adv.get("rarity", "C")))
		vb.add_child(UIStyle.label("%s  (%s / 등급 %s / Lv.%d)" % [adv.get("name"), UIStyle.job_name(adv.get("job")), grade, adv.get("level")], 16, UIStyle.GOLD_BRIGHT))
		vb.add_child(UIStyle.label("능력 STR%d VIT%d AGI%d INT%d WIS%d" % [adv.get("str"), adv.get("vit"), adv.get("agi"), adv.get("int"), adv.get("wis")], 13))
		vb.add_child(UIStyle.label("스킬: %s   특성: %s" % [", ".join(adv.get("skills", [])), ", ".join(adv.get("traits", []))], 13, UIStyle.TEXT_DIM))
		var need_rep := GameState.adventurer_req_reputation(adv)
		vb.add_child(UIStyle.label("계약금 %d G  /  유지비 %d G  /  필요 명성 %d" % [adv.get("contract"), adv.get("upkeep"), need_rep], 13))
		var btn := Button.new()
		var low_rep := GameState.reputation < need_rep
		if already:
			btn.text = "이미 영입됨"
			btn.disabled = true
		elif low_rep:
			btn.text = "명성 부족 (%d)" % need_rep
			btn.disabled = true
		else:
			btn.text = ("재고용 (%d G)" if bool(adv.get("dismissed", false)) else "영입 (%d G)") % int(adv.get("contract"))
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
		_confirm.dialog_text = "%s 을(를) %d G에 영입할까요?" % [adv.get("name"), adv.get("contract")]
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
		return "인원 없음"
	if GameState.is_party_training(pid):
		return "훈련 중"
	var party: Dictionary = GameState._party_by_id(pid)
	if str(party.get("duty_status", "")) == "running":
		return "업무 중"
	if GameState.is_mine_party(pid):
		return "광산 배치"
	for mid in ids:
		if bool(GameState.get_member_by_id(str(mid)).get("injured", false)):
			return "부상자 있음"
	return ""


func _build_training() -> void:
	_training_sig = _training_signature()
	_content.add_child(UIStyle.label("훈련장", 20, UIStyle.GOLD_BRIGHT))
	var hint := UIStyle.label(
		"파티를 골라 훈련합니다. 1인당 %d G, 소요시간 %s. 훈련이 끝나면 파티원이 1레벨 오릅니다. 파티에 없는 길드원은 훈련할 수 없습니다." % [
			GameState.training_gold_cost_per_member(),
			GameState._format_game_minutes(GameState.training_duration_min()),
		],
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
		_content.add_child(UIStyle.label("미편성 %d명 · 파티에 넣어야 훈련할 수 있습니다." % standby, 13, UIStyle.TEXT_DIM))
	for pid in GameState.list_guild_party_ids():
		var party_id := str(pid)
		var ids: Array = GameState.get_guild_party(party_id)
		var names: PackedStringArray = PackedStringArray()
		for mid in ids:
			var m: Dictionary = GameState.get_member_by_id(str(mid))
			names.append("%s Lv.%d" % [str(m.get("name", mid)), int(m.get("level", 1))])
		var roster := ", ".join(names) if names.size() > 0 else "인원 없음"
		var card := UIStyle.make_panel(GameState.is_party_training(party_id))
		card.set_meta("party_id", party_id)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var title := UIStyle.label("%s  %d명  ·  %d G" % [
			GameState.guild_party_label(party_id),
			ids.size(),
			GameState.party_training_cost(party_id),
		], 16, UIStyle.GOLD_BRIGHT)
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
		var status_l := UIStyle.label("훈련 가능" if reason == "" else reason, 13, UIStyle.OK if reason == "" else UIStyle.TEXT_DIM)
		status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status_l)
		var btn := Button.new()
		btn.name = "TrainParty_%s" % party_id
		btn.text = "훈련 중" if GameState.is_party_training(party_id) else "훈련 시작"
		btn.custom_minimum_size = Vector2(96, 34)
		btn.disabled = reason != ""
		UIStyle.apply_button(btn)
		btn.pressed.connect(func(): GameState.start_party_training(party_id))
		row.add_child(btn)
		vb.add_child(row)
		_content.add_child(card)


func _build_infirmary() -> void:
	var infirmary_title := "병원" if SceneRouter.hub_kind() == "castle" else "의무실"
	_content.add_child(UIStyle.label(infirmary_title, 20, UIStyle.GOLD_BRIGHT))
	var unit_cost: int = GameState.heal_gold_cost() if GameState.has_method("heal_gold_cost") else int(GameState.balance.get("heal_gold_cost", 80))
	_content.add_child(UIStyle.label(
		"부상한 길드원만 표시됩니다. 1인 치료 %d G." % unit_cost,
		13, UIStyle.TEXT_DIM
	))
	var injured: Array = GameState.list_injured_members() if GameState.has_method("list_injured_members") else []
	if injured.is_empty():
		_content.add_child(UIStyle.label("현재 부상 길드원이 없습니다.", 14, UIStyle.TEXT_DIM))
		return
	var total: int = injured.size() * unit_cost
	var all_btn := Button.new()
	all_btn.text = "전체 회복 (%d명 · %d G)" % [injured.size(), total]
	all_btn.disabled = GameState.gold < total
	UIStyle.apply_button(all_btn)
	all_btn.pressed.connect(func():
		GameState.heal_all_injured()
	)
	_content.add_child(all_btn)
	_content.add_child(UIStyle.label("개별 치료", 14, UIStyle.GOLD_BRIGHT))
	for m in injured:
		var mid := str(m.get("id", ""))
		var job := UIStyle.job_name(str(m.get("job", "")))
		var btn := Button.new()
		btn.text = "%s  (%s)  ·  %d G" % [str(m.get("name", mid)), job, unit_cost]
		btn.disabled = GameState.gold < unit_cost
		btn.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_button(btn)
		btn.pressed.connect(func():
			GameState.heal_member(mid)
		)
		_content.add_child(btn)


func _build_accounting() -> void:
	_content.add_child(UIStyle.label("회계소", 20, UIStyle.GOLD_BRIGHT))
	var castle_id := str(get_tree().root.get_meta("castle_town_id", ""))
	if castle_id == "" or GameState == null or not GameState.player_owns_castle(castle_id):
		_content.add_child(UIStyle.label("점령한 성의 회계소에서만 세금을 정리할 수 있습니다.", 14, UIStyle.TEXT_DIM))
		return
	var summary: Dictionary = GameState.castle_tax_summary(castle_id)
	var cname := str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))
	_content.add_child(UIStyle.label("%s 관할 마을 세금" % cname, 16, UIStyle.TEXT))
	var hint := UIStyle.label(
		"일정 시간(게임 1시간)마다 성 아래 3개 마을에서 세금이 쌓입니다. 수령하면 이번 정산 주기가 비워집니다.",
		13,
		UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(hint)
	var last := str(summary.get("last_collect", ""))
	_content.add_child(UIStyle.label(
		"미수령 %d G · 이번 주기 %d G%s" % [
			int(summary.get("pending", 0)),
			int(summary.get("window_gold", 0)),
			(" · 마지막 수령 %s" % last) if last != "" else "",
		],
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
			"%s  ·  시간당 %d G" % [str(raw.get("name_ko", raw.get("village_id", ""))), int(raw.get("hour_rate", 0))],
			15,
			UIStyle.GOLD_BRIGHT
		)
		name_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block.add_child(name_line)
		var amount_line := UIStyle.label(
			"미수령 %d G   ·   이번 주기 %d G" % [int(raw.get("pending", 0)), int(raw.get("window", 0))],
			14,
			UIStyle.TEXT
		)
		amount_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block.add_child(amount_line)
		_content.add_child(block)
	var collect := Button.new()
	collect.text = "세금 수령"
	collect.disabled = int(summary.get("pending", 0)) <= 0
	collect.custom_minimum_size = Vector2(0, 40)
	UIStyle.apply_button(collect)
	collect.pressed.connect(func():
		GameState.collect_castle_tax(castle_id)
	)
	_content.add_child(collect)


func _build_mine() -> void:
	_content.add_child(UIStyle.label("광산", 20, UIStyle.GOLD_BRIGHT))
	var castle_id := ""
	var tree := get_tree()
	if tree != null:
		castle_id = str(tree.root.get_meta("castle_town_id", ""))
	if castle_id == "" and GameState != null:
		castle_id = GameState.current_mine_castle_id()
	if GameState == null or castle_id == "" or not GameState.player_owns_castle(castle_id):
		_content.add_child(UIStyle.label("점령한 성의 광산만 운영할 수 있습니다.", 14, UIStyle.TEXT_DIM))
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
		frame_style.border_color = UIStyle.GOLD
		frame_style.set_border_width_all(2)
		frame_style.set_corner_radius_all(6)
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
	var yield_l := UIStyle.label("채취량  시간당 %d개" % yield_n, 14 if short else 16, UIStyle.GOLD_BRIGHT)
	yield_l.name = "MineYieldLabel"
	nums.add_child(yield_l)
	var remain_l := UIStyle.label("잔여량  %d / %d" % [rem, cap], 14 if short else 16, UIStyle.GOLD_BRIGHT if rem > 0 else UIStyle.DANGER)
	remain_l.name = "MineRemainingLabel"
	nums.add_child(remain_l)
	stats.add_child(nums)
	_content.add_child(stats)
	var cname := str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))
	_content.add_child(UIStyle.label("%s 광산" % cname, 15, UIStyle.TEXT))
	var hint := UIStyle.label(
		"파티를 광산에 보내면 몬스터를 막으며 일합니다. 별도 전투는 없고, 게임 1시간마다 배치한 파티 1개당 마석 1개를 캡니다. 파티가 많을수록 채취량이 늘어납니다. 이 성은 최대 %d개까지 캘 수 있습니다. 배치된 파티는 출정과 공성에 나가지 않습니다." % cap,
		13,
		UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_content.add_child(hint)
	var stationed: Array = GameState.mine_parties_at(castle_id)
	_content.add_child(UIStyle.label(
		"배치 %d개 파티" % stationed.size(),
		14,
		UIStyle.TEXT_DIM
	))
	for pid in GameState.list_guild_party_ids():
		var ids: Array = GameState.get_guild_party(str(pid))
		var names: PackedStringArray = PackedStringArray()
		for mid in ids:
			names.append(str(GameState.get_member_by_id(str(mid)).get("name", mid)))
		var roster := ", ".join(names) if names.size() > 0 else "인원 없음"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var here := GameState.is_mine_party_at(str(pid), castle_id)
		var elsewhere := (not here) and GameState.is_mine_party(str(pid))
		var party: Dictionary = GameState._party_by_id(str(pid))
		var busy := str(party.get("duty_status", "")) == "running" and not here
		var mark := ""
		if here:
			mark = "  · 채굴 중"
		elif elsewhere:
			mark = "  · 다른 성 채굴 중"
		elif busy:
			mark = "  · 업무 중"
		var info := UIStyle.label("%s  %d명  %s%s" % [
			GameState.guild_party_label(str(pid)),
			ids.size(),
			roster,
			mark,
		], 14, UIStyle.TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var btn := Button.new()
		btn.name = "MinePartyToggle_%s" % str(pid)
		btn.text = "복귀" if here else "광산 배치"
		btn.custom_minimum_size = Vector2(96, 34)
		btn.disabled = (not here) and (rem <= 0 or ids.is_empty() or busy)
		UIStyle.apply_button(btn)
		btn.pressed.connect(func():
			GameState.toggle_mine_party(str(pid), castle_id)
		)
		row.add_child(btn)
		_content.add_child(row)


func _build_quest() -> void:
	var here := GameState.current_village_town_id()
	var vname := str(GameState.get_village_boss_link(here).get("village_name_ko", here))
	_content.add_child(UIStyle.label("%s 의뢰 게시판" % vname, 20, UIStyle.GOLD_BRIGHT))
	var expedition := Button.new()
	expedition.text = GameState.expedition_party_caption()
	expedition.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(expedition)
	expedition.pressed.connect(func():
		GameState.cycle_expedition_party()
		_rebuild_content()
	)
	_content.add_child(expedition)
	var max_clears := GameState.mission_max_clears()
	_content.add_child(UIStyle.label(
		"미션은 마을마다 독립입니다. 최종 칸 보스를 처치하면 클리어됩니다. 동일 미션은 마을당 최대 %d회." % max_clears,
		13, UIStyle.TEXT_DIM
	))
	_content.add_child(UIStyle.label(
		"이 마을 진행 중: %d  ·  다른 마을 진행 중: %d (영향 없음)" % [
			GameState.count_village_quests(here, true),
			GameState.count_other_village_quests(here),
		],
		14, UIStyle.TEXT_DIM
	))
	for q in GameState.quest_catalog:
		var shown: Dictionary = GameState.localize_quest_for_village(q, here)
		# Strict: only this village's instance — never another town's progress.
		var active_q: Dictionary = GameState.get_active_quest(str(q.get("id")), here)
		if not active_q.is_empty() and str(active_q.get("village_id", "")) != here:
			active_q = {}
		var active := not active_q.is_empty()
		var completed := active and str(active_q.get("status", "")) == "completed"
		var clears := int(active_q.get("clear_count", 0)) if active else 0
		var can_replay := completed and clears < max_clears
		var card := UIStyle.make_panel(active and not completed)
		var vb := VBoxContainer.new()
		card.add_child(vb)
		var title_src: Dictionary = active_q if active else shown
		var enemy_lv := GameState.mission_enemy_level_for(shown, here)
		if active and typeof(active_q.get("mission_run", {})) == TYPE_DICTIONARY:
			enemy_lv = int(active_q.get("mission_run", {}).get("enemy_level", enemy_lv))
		elif can_replay:
			enemy_lv = GameState.mission_enemy_level_for(shown, here) + clears
		vb.add_child(UIStyle.label(
			"%s  (난이도 %d · 적 Lv.%d)" % [title_src.get("name"), title_src.get("difficulty"), enemy_lv],
			16, UIStyle.GOLD_BRIGHT
		))
		vb.add_child(UIStyle.label("[%s 전용]" % vname, 12, UIStyle.TEXT_DIM))
		vb.add_child(UIStyle.label(str(title_src.get("desc")), 13, UIStyle.TEXT_DIM))
		var band := int(GameState.get_village_boss_link(here).get("design_village", 1))
		var mult := 1.0
		var table = GameState.quest_file.get("village_band_mult", {})
		if typeof(table) == TYPE_DICTIONARY and table.has(str(band)):
			mult = float(table[str(band)])
		var payout_g := int(round(float(shown.get("gold", 0)) * mult))
		var payout_r := int(round(float(shown.get("reputation", 0)) * mult))
		var boss_name := str(GameState.get_boss_def(str(GameState.get_village_boss_link(here).get("boss_id", ""))).get("name", "보스"))
		vb.add_child(UIStyle.label("보상: %d G / 명성 %d (×%.2f) · 최종 보스: %s" % [payout_g, payout_r, mult, boss_name], 13))
		var qid := str(q.get("id"))
		if completed:
			vb.add_child(UIStyle.label("완료 %d/%d회 · 맵 초기화됨" % [clears, max_clears], 14, UIStyle.OK))
			if can_replay:
				vb.add_child(UIStyle.label("재도전 시 적 레벨 +%d" % clears, 13, UIStyle.TEXT_DIM))
				var again := Button.new()
				again.text = "재도전 (%d/%d)" % [clears + 1, max_clears]
				UIStyle.apply_button(again)
				again.pressed.connect(func():
					GameState.restart_mission(qid, here)
				)
				vb.add_child(again)
			else:
				vb.add_child(UIStyle.label("이 마을에서 최대 횟수 완료", 14, UIStyle.TEXT_DIM))
		elif active:
			var run: Dictionary = active_q.get("mission_run", {})
			if typeof(run) == TYPE_DICTIONARY and not run.is_empty():
				var cur := int(run.get("current_tile", 1))
				var max_t := int(run.get("tile_count", 7))
				var score := int(run.get("score", 0))
				var progress := "이 마을 진행 %d/%d칸 · 적 Lv.%d · 완료 %d/%d" % [
					cur, max_t, int(run.get("enemy_level", enemy_lv)), clears, max_clears,
				]
				if str(run.get("mission_type", "")) == "combat_score":
					progress += " · 스코어 %d" % score
				vb.add_child(UIStyle.label(progress, 13, UIStyle.TEXT_DIM))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var stuck := Button.new()
			stuck.text = "진행 중"
			stuck.disabled = true
			UIStyle.apply_button(stuck)
			row.add_child(stuck)
			var go := Button.new()
			go.text = "미션 수행"
			UIStyle.apply_button(go)
			go.pressed.connect(func():
				var gate: Dictionary = SceneRouter.go_mission(qid)
				if not bool(gate.get("ok", false)):
					GameState.emit_message(str(gate.get("reason", "미션에 입장할 수 없습니다.")), true)
			)
			row.add_child(go)
			vb.add_child(row)
		else:
			var btn := Button.new()
			btn.text = "수락"
			UIStyle.apply_button(btn)
			btn.pressed.connect(func(): GameState.accept_quest(qid))
			vb.add_child(btn)
		_content.add_child(card)


func _build_gate() -> void:
	var here := GameState.current_village_town_id() if GameState else "elderwood"
	var summary: Dictionary = GameState.village_content_summary(here) if GameState else {}
	var village_name := str(summary.get("village_name_ko", here))
	_content.add_child(UIStyle.label("%s 성문" % village_name, 20, UIStyle.GOLD_BRIGHT))
	var hint := UIStyle.label(
		"이 마을에 연결된 사냥터와 던전만 입장할 수 있습니다. 사냥터는 미로(동서남북), 던전은 위/아래 층으로 더 깊이 들어갑니다. 다른 마을은 세계 지도로 이동 후 성문을 이용하세요.",
		13, UIStyle.TEXT_DIM
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(hint)
	var expedition := Button.new()
	expedition.text = GameState.expedition_party_caption()
	expedition.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(expedition)
	expedition.pressed.connect(func():
		GameState.cycle_expedition_party()
		_rebuild_content()
	)
	_content.add_child(expedition)

	if bool(summary.get("ok", false)):
		var castle_name := str(summary.get("castle_name_ko", ""))
		if castle_name != "":
			_content.add_child(UIStyle.label(castle_name, 16, UIStyle.GOLD_BRIGHT))
		_add_village_gate_row(here)
	else:
		_content.add_child(UIStyle.label("이 마을의 사냥터·던전 데이터가 없습니다.", 14, UIStyle.TEXT_DIM))

	_content.add_child(UIStyle.label("특수 보스 조우 (단독)", 15, UIStyle.GOLD_BRIGHT))
	for enc in [
		{"id": "vorak_rift", "label": "보락 — 균열 조우"},
		{"id": "morgana_sanctum", "label": "모르가나 — 성소"},
	]:
		var erow := HBoxContainer.new()
		erow.add_theme_constant_override("separation", 8)
		var el := UIStyle.label(str(enc["label"]), 14)
		el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		el.clip_text = true
		erow.add_child(el)
		var ebtn := Button.new()
		ebtn.text = "도전"
		ebtn.custom_minimum_size = Vector2(64, 0)
		UIStyle.apply_button(ebtn)
		var eid := str(enc["id"])
		ebtn.pressed.connect(func():
			var gate: Dictionary = GameState.can_start_special_encounter(eid)
			if not bool(gate.get("ok", false)):
				GameState.emit_message(str(gate.get("reason", "아직 도전할 수 없습니다.")), true)
				return
			SceneRouter.go_special_encounter(eid)
		)
		erow.add_child(ebtn)
		_content.add_child(erow)

	_add_gate_back_row()


func _add_village_gate_row(village_id: String) -> void:
	var summary: Dictionary = GameState.village_content_summary(village_id)
	if not bool(summary.get("ok", false)):
		return
	var card := UIStyle.make_panel(false)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	vb.add_child(UIStyle.label(
		"%s  ·  설계 마을 %d" % [str(summary.get("village_name_ko", village_id)), int(summary.get("design_village", 0))],
		15, UIStyle.GOLD_BRIGHT
	))
	var hunt_row := HBoxContainer.new()
	hunt_row.add_theme_constant_override("separation", 8)
	var hunt_bonus := int(summary.get("hunt_level_bonus", 0))
	var hunt_text := "사냥터  %s  Lv.%d–%d" % [
		str(summary.get("hunt_name", "")),
		int(summary.get("hunt_level_min", 0)),
		int(summary.get("hunt_level_max", 0)),
	]
	if hunt_bonus > 0:
		hunt_text += " (+%d · %d회 클리어)" % [hunt_bonus, int(summary.get("hunt_clear_count", 0))]
	var hunt_lbl := UIStyle.label(hunt_text, 14)
	hunt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hunt_row.add_child(hunt_lbl)
	var hunt_btn := Button.new()
	hunt_btn.text = "입장"
	hunt_btn.custom_minimum_size = Vector2(72, 0)
	UIStyle.apply_button(hunt_btn)
	var vid_hunt := village_id
	hunt_btn.pressed.connect(func(): SceneRouter.go_village_hunt(vid_hunt, true))
	hunt_row.add_child(hunt_btn)
	vb.add_child(hunt_row)

	var dun_row := HBoxContainer.new()
	dun_row.add_theme_constant_override("separation", 8)
	var dun_bonus := int(summary.get("dungeon_level_bonus", 0))
	var dun_text := "던전  %s  보스 Lv.%d" % [str(summary.get("dungeon_name", "")), int(summary.get("dungeon_level", 0))]
	if dun_bonus > 0:
		dun_text += " (+%d · %d회 클리어)" % [dun_bonus, int(summary.get("dungeon_clear_count", 0))]
	var dun_lbl := UIStyle.label(dun_text, 14)
	dun_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dun_row.add_child(dun_lbl)
	var dun_btn := Button.new()
	dun_btn.text = "입장"
	dun_btn.custom_minimum_size = Vector2(72, 0)
	UIStyle.apply_button(dun_btn)
	var vid_dun := village_id
	dun_btn.pressed.connect(func(): SceneRouter.go_village_dungeon(vid_dun))
	dun_row.add_child(dun_btn)
	vb.add_child(dun_row)
	_content.add_child(card)


func _add_gate_back_row() -> void:
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 10)
	var test_lbl := UIStyle.label("전투 시험 (미로 없음)", 15, UIStyle.TEXT_DIM)
	test_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_row.add_child(test_lbl)
	var test_btn := Button.new()
	test_btn.text = "출정"
	test_btn.custom_minimum_size = Vector2(80, 0)
	UIStyle.apply_button(test_btn)
	test_btn.pressed.connect(func(): SceneRouter.go_combat("phase_2_1_test"))
	test_row.add_child(test_btn)
	_content.add_child(test_row)

	var back := Button.new()
	back.text = "성으로 돌아가기" if SceneRouter.hub_kind() == "castle" else "마을로 돌아가기"
	UIStyle.apply_button(back)
	back.pressed.connect(func(): SceneRouter.go_hub())
	_content.add_child(back)


func _portrait_for(job: String) -> Texture2D:
	var path := "res://assets/sprites/characters/portrait_%s.png" % job
	if ResourceLoader.exists(path):
		return load(path)
	return load("res://assets/sprites/characters/portrait_lord.png")


func _idle_frame_for(member: Dictionary) -> Texture2D:
	## Prefer combat idle sheet (hunt visual) over low-res portrait thumbs.
	var job := str(member.get("job", "dps"))
	var sprite_dir := LookCatalogScript.draw_dir(member)
	var sheet := sprite_dir + "/combat_00.png" if sprite_dir != "" else "res://assets/sprites/characters/%s/combat_00.png" % job
	if ResourceLoader.exists(sheet):
		return load(sheet) as Texture2D
	var custom := str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom) as Texture2D
	return _portrait_for(job)


func _make_member_sprite(member: Dictionary, size: float = 72.0) -> Control:
	## Static hunt-sheet frame at NEAREST — matches combat art quality without anim cost.
	var host := Control.new()
	host.custom_minimum_size = Vector2(size, size)
	host.clip_contents = true
	var tr := TextureRect.new()
	tr.texture = _idle_frame_for(member)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.set_anchors_preset(PRESET_FULL_RECT)
	host.add_child(tr)
	return host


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
