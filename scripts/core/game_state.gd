extends Node

signal state_changed
signal message_emitted(text: String, is_error: bool)

const SAVE_PATH := "user://guildmaster_save.json"
const CombatPowerCalculatorScript = preload("res://scripts/combat/combat_power_calculator.gd")
const PartyPowerCalculatorScript = preload("res://scripts/combat/party_power_calculator.gd")
const CharacterRoleResolverScript = preload("res://scripts/combat/character_role_resolver.gd")
const CombatPowerConfigScript = preload("res://scripts/combat/combat_power_config.gd")
const MemberStatCalculatorScript = preload("res://scripts/combat/member_stat_calculator.gd")
const MonsterStatCalculatorScript = preload("res://scripts/combat/monster_stat_calculator.gd")
const ItemRegistryScript = preload("res://scripts/combat/item_registry.gd")

var balance: Dictionary = {}
var catalog_items: Array = []
var adventurer_pool: Array = []
var quest_catalog: Array = []
var mission_catalog: Array = []
## Per village+type completion count. Next offer uses this as cycle n.
var mission_clears: Dictionary = {}
## Accepted missions only. Offers are derived from mission_clears.
var mission_active: Array = []
const MISSION_TYPES := ["kill", "gather", "scout", "escort"]
var dungeon_catalog: Dictionary = {}
var hunt_catalog: Dictionary = {}
var boss_catalog: Dictionary = {}
## Cleared boss ids (fenrir, malkav, …) for spawn gates / Morgana unlock.
var bosses_cleared: Dictionary = {}
## Special encounter clears keyed by encounter_id.
var special_encounters_cleared: Dictionary = {}

var gold: int = 0
var reputation: int = 0
var guild_name: String = "라이온하트"
var guild_level: int = 1
var day: int = 1
var season: String = "봄"
var hour: int = 8
var minute: int = 0
var members: Array = []
var inventory: Array = [] # {id, qty}
var active_quests: Array = []
var recruited_ids: Array = []
## Separate from hunting-ground exploration. Keyed by dungeon id.
var dungeon_progress: Dictionary = {}
## Hunting-ground maze runs. Keyed by hunt id. Separate from dungeon floors.
var hunt_progress: Dictionary = {}
## Active run map snapshot (also mirrored under hunt_progress[hunt_id].map).
var active_hunt_id: String = ""
## Guild Hall mission parties — member id lists only (not full copies).
## hunt syncs to member.in_party for combat spawn (max 5).
## Exclusive: a member may belong to at most one of hunt / train / defend.
var guild_parties: Dictionary = {"hunt": [], "train": [], "defend": []}
var selected_guild_member_id: String = ""
const GUILD_PARTY_KINDS := ["hunt", "train", "defend"]
const GUILD_PARTY_MAX := {"hunt": 5, "train": 5, "defend": 5}
var _combat_balance: Dictionary = {}
var has_save: bool = false
var is_playing: bool = false
var message_log: Array = []
var _time_accum: float = 0.0


func _ready() -> void:
	_load_static_data()
	has_save = FileAccess.file_exists(SAVE_PATH)


func _process(delta: float) -> void:
	if not is_playing:
		return
	var rate: float = float(balance.get("minutes_per_real_second", 2))
	_time_accum += delta * rate
	while _time_accum >= 1.0:
		_time_accum -= 1.0
		minute += 1
		if minute >= 60:
			minute = 0
			hour += 1
			if hour >= 24:
				hour = 0
				day += 1
				if day > 30:
					day = 1
					season = _next_season(season)
		state_changed.emit()


func _load_static_data() -> void:
	balance = _read_json("res://data/balance.json")
	catalog_items = _read_json("res://data/items.json").get("items", [])
	_merge_official_items()
	adventurer_pool = _read_json("res://data/adventurers.json").get("pool", [])
	_normalize_adventurer_grades()
	quest_catalog = _read_json("res://data/quests.json").get("quests", [])
	mission_catalog = _read_json("res://data/missions/village_missions.json").get("villages", [])
	dungeon_catalog = _read_json("res://data/combat/dungeons.json")
	hunt_catalog = _read_json("res://data/combat/hunts.json")
	boss_catalog = _read_json("res://data/combat/bosses.json")
	_apply_boss_design_overlay()
	_combat_balance = _read_json("res://data/combat/balance_combat.json")


func _merge_official_items() -> void:
	## Append design v1.2 official registry; keep legacy shop/blacksmith materials.
	var seen := {}
	for it in catalog_items:
		seen[str(it.get("id", ""))] = true
	for entry in ItemRegistryScript.catalog_entries():
		var iid := str(entry.get("id", ""))
		if iid == "" or seen.has(iid):
			continue
		catalog_items.append(entry)
		seen[iid] = true


func _normalize_adventurer_grades() -> void:
	for adv in adventurer_pool:
		if typeof(adv) != TYPE_DICTIONARY:
			continue
		if not adv.has("grade"):
			adv["grade"] = MemberStatCalculatorScript.normalize_grade(adv.get("rarity", "C"))


func _apply_boss_design_overlay() -> void:
	## Overlay design fixed boss stats/skills; preserve spawn/sprite/rewards.
	if typeof(boss_catalog.get("bosses", null)) != TYPE_ARRAY:
		return
	boss_catalog["phase_thresholds"] = MonsterStatCalculatorScript.phase_thresholds()
	var bosses: Array = boss_catalog.get("bosses", [])
	for i in range(bosses.size()):
		if typeof(bosses[i]) != TYPE_DICTIONARY:
			continue
		bosses[i] = MonsterStatCalculatorScript.apply_boss_design_to_def(bosses[i])
	boss_catalog["bosses"] = bosses


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to read %s" % path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data


func new_game() -> void:
	gold = int(balance.get("starting_gold", 5000))
	reputation = int(balance.get("starting_reputation", 10))
	guild_name = str(balance.get("guild_name_default", "라이온하트"))
	guild_level = 1
	day = int(balance.get("starting_day", 1))
	season = str(balance.get("starting_season", "봄"))
	hour = int(balance.get("starting_hour", 8))
	minute = int(balance.get("starting_minute", 0))
	inventory = []
	active_quests = []
	mission_clears = {}
	mission_active = []
	recruited_ids = []
	dungeon_progress = {}
	hunt_progress = {}
	bosses_cleared = {}
	special_encounters_cleared = {}
	active_hunt_id = ""
	message_log = []
	members = _create_starting_party()
	guild_parties = {"hunt": [], "train": [], "defend": []}
	for m in members:
		if bool(m.get("in_party", false)):
			guild_parties["hunt"].append(str(m.get("id")))
	selected_guild_member_id = str(members[0].get("id", "")) if not members.is_empty() else ""
	# Starter smithing kit so blacksmith enhance is usable after buying gear.
	add_item("enhance_stone", 8)
	add_item("ore_iron", 4)
	add_item("crystal_fire", 2)
	is_playing = true
	if is_inside_tree():
		get_tree().root.set_meta("village_town_id", "elderwood")
	save_game()
	emit_message("새 게임을 시작합니다. 마을에 오신 것을 환영합니다.")
	state_changed.emit()


func _create_starting_party() -> Array:
	## Design v1.2: lord balanced attrs; guild roles use job tables + fixed grade C.
	## The first five stay the hunt party. The rest join the guild on standby.
	var party: Array = [
		_member("m_lord", "아렌", "lord", 1, {"str": 10, "vit": 10, "agi": 10, "int": 10, "wis": 10}, ["지휘"], false, "C"),
		_member("m_tank", "가렌", "tank", 1, {}, ["방패 막기"], false, "C"),
		_member("m_dps", "리사", "dps", 1, {}, ["연속 베기"], false, "C"),
		_member("m_healer", "세이라", "healer", 1, {}, ["치유"], false, "C"),
		_member("m_mage", "카이", "mage", 1, {}, ["마력탄"], false, "C"),
	]
	# id, name, job, skill, portrait file, motion folder
	var bench: Array = [
		["m_bram", "브람", "tank", "방패 막기", "portrait_tank_bram.png", "tank_bram"],
		["m_nera", "네라", "dps", "연속 베기", "portrait_dps_nera.png", "dps_nera"],
		["m_mira", "미라", "healer", "치유", "portrait_healer_mira.png", "healer_mira"],
		["m_ysolde", "이솔데", "mage", "마력탄", "portrait_mage_ysolde.png", "mage_ysolde"],
		["m_hilda", "힐다", "tank", "방패 막기", "portrait_tank_hilda.png", "tank_hilda"],
		["m_voss", "보스", "dps", "연속 베기", "portrait_dps_voss.png", "dps_voss"],
		["m_lune", "루네", "healer", "치유", "portrait_healer_lune.png", "healer_lune"],
		["m_quill", "퀼", "mage", "마력탄", "portrait_mage_quill.png", "mage_quill"],
		["m_orin", "오린", "tank", "방패 막기", "portrait_tank_orin.png", "tank_orin"],
		["m_soren", "소렌", "dps", "연속 베기", "portrait_dps_soren.png", "dps_soren"],
		["m_theo", "테오", "healer", "치유", "portrait_healer_theo.png", "healer_theo"],
		["m_nia", "니아", "mage", "마력탄", "portrait_mage_nia.png", "mage_nia"],
	]
	for row in bench:
		var m := _member(str(row[0]), str(row[1]), str(row[2]), 1, {}, [str(row[3])], false, "C")
		m["in_party"] = false
		m["portrait"] = "res://assets/sprites/characters/portrait_drafts/%s" % str(row[4])
		m["sprite_dir"] = "res://assets/sprites/characters/motion_drafts/%s" % str(row[5])
		party.append(m)
	return party


func _member(id: String, name: String, job: String, level: int, stats: Dictionary, skills: Array, injured: bool, grade: String = "C") -> Dictionary:
	return {
		"id": id,
		"name": name,
		"job": job,
		"level": level,
		"exp": 0,
		"grade": MemberStatCalculatorScript.normalize_grade(grade),
		"stats": stats.duplicate(true),
		"skills": skills.duplicate(),
		"traits": [],
		"upkeep": 20 if job != "lord" else 0,
		"injured": injured,
		"equipment": {"weapon": "", "armor": "", "accessory": ""},
		"in_party": true,
	}


func time_text() -> String:
	return "%s %d일 %02d:%02d" % [season, day, hour, minute]


func member_count_text() -> String:
	return "%d / %d" % [members.size(), int(balance.get("max_members", 50))]


func get_item(item_id: String) -> Dictionary:
	for it in catalog_items:
		if it.get("id") == item_id:
			return it
	return {}


func items_by_category(category: String) -> Array:
	var out: Array = []
	for it in catalog_items:
		if category == "" or category == "all" or str(it.get("category", "")) == category:
			out.append(it)
	return out


func shop_items_by_category(category: String) -> Array:
	## Shop lists only priced catalog rows. Design DRAFT items keep price=null until economy is set.
	var out: Array = []
	for it in items_by_category(category):
		if it.get("price", null) == null:
			continue
		out.append(it)
	return out


func inventory_qty(item_id: String, enhance: int = -1) -> int:
	var total := 0
	for e in inventory:
		if str(e.get("id", "")) != item_id:
			continue
		if enhance >= 0 and int(e.get("enhance", 0)) != enhance:
			continue
		total += int(e.get("qty", 0))
	return total


func add_item(item_id: String, qty: int = 1, enhance: int = 0) -> void:
	if qty <= 0:
		return
	for e in inventory:
		if str(e.get("id", "")) == item_id and int(e.get("enhance", 0)) == enhance:
			e["qty"] = int(e.get("qty", 0)) + qty
			state_changed.emit()
			return
	inventory.append({"id": item_id, "qty": qty, "enhance": enhance})
	state_changed.emit()


func remove_item(item_id: String, qty: int = 1, enhance: int = 0) -> bool:
	if qty <= 0:
		return true
	for e in inventory:
		if str(e.get("id", "")) != item_id:
			continue
		if int(e.get("enhance", 0)) != enhance:
			continue
		var have: int = int(e.get("qty", 0))
		if have < qty:
			return false
		e["qty"] = have - qty
		if int(e["qty"]) <= 0:
			inventory.erase(e)
		state_changed.emit()
		return true
	return false


func sell_price_of(item_id: String) -> int:
	var item := get_item(item_id)
	if item.is_empty():
		return 0
	var ratio: float = float(balance.get("sell_price_ratio", 0.4))
	return maxi(1, int(round(float(item.get("price", 0)) * ratio)))


func sell_item(item_id: String, qty: int = 1, enhance: int = 0) -> bool:
	var item := get_item(item_id)
	if item.is_empty():
		emit_message("존재하지 않는 아이템입니다.", true)
		return false
	if not remove_item(item_id, qty, enhance):
		emit_message("판매할 아이템이 부족합니다.", true)
		return false
	var unit := sell_price_of(item_id)
	# Enhanced gear sells slightly higher.
	if enhance > 0:
		unit = int(round(float(unit) * (1.0 + 0.08 * float(enhance))))
	var gained: int = unit * qty
	add_gold(gained)
	var enh_txt := (" +%d" % enhance) if enhance > 0 else ""
	emit_message("%s%s x%d 판매 (+%d G)" % [item.get("name"), enh_txt, qty, gained])
	save_game()
	return true


func enhance_cfg() -> Dictionary:
	var cfg = balance.get("enhance", {})
	return cfg if typeof(cfg) == TYPE_DICTIONARY else {}


func enhance_max_level() -> int:
	return int(enhance_cfg().get("max_level", 10))


func enhance_success_rate(current_level: int) -> int:
	var rates: Array = enhance_cfg().get("success_rates", [])
	if current_level < 0 or current_level >= rates.size():
		return 0
	return int(rates[current_level])


func enhance_gold_cost(current_level: int) -> int:
	var costs: Array = enhance_cfg().get("gold_costs", [])
	if current_level < 0 or current_level >= costs.size():
		return 0
	return int(costs[current_level])


func enhance_materials_for(current_level: int) -> Array:
	var mats: Array = enhance_cfg().get("materials", [])
	if current_level < 0 or current_level >= mats.size():
		return []
	var entry = mats[current_level]
	# Support either a single material dict or a list of dicts.
	if typeof(entry) == TYPE_ARRAY:
		return entry
	if typeof(entry) == TYPE_DICTIONARY:
		return [entry]
	return []


func enhanced_stat_value(base_value: int, enhance_level: int) -> int:
	if base_value == 0:
		return 0
	var bonus: float = float(enhance_cfg().get("stat_bonus_per_level", 0.08))
	return int(round(float(base_value) * (1.0 + bonus * float(enhance_level))))


func can_enhance_item(item_id: String) -> bool:
	var item := get_item(item_id)
	var slot := str(item.get("slot", ""))
	return slot == "weapon" or slot == "armor"


func enhance_item(item_id: String, current_enhance: int = 0) -> Dictionary:
	## Returns {ok, success, new_enhance, message}. Mutates inventory/gold on attempt.
	var result := {"ok": false, "success": false, "new_enhance": current_enhance, "message": ""}
	var item := get_item(item_id)
	if item.is_empty() or not can_enhance_item(item_id):
		result["message"] = "강화할 수 없는 아이템입니다."
		emit_message(result["message"], true)
		return result
	if current_enhance >= enhance_max_level():
		result["message"] = "이미 최대 강화 단계입니다."
		emit_message(result["message"], true)
		return result
	if inventory_qty(item_id, current_enhance) <= 0:
		result["message"] = "보유하지 않은 장비입니다."
		emit_message(result["message"], true)
		return result
	var gold_cost := enhance_gold_cost(current_enhance)
	if gold < gold_cost:
		result["message"] = "골드가 부족합니다."
		emit_message(result["message"], true)
		return result
	var mats := enhance_materials_for(current_enhance)
	for m in mats:
		var mid := str(m.get("id", ""))
		var need: int = int(m.get("qty", 1))
		var have := inventory_qty(mid)
		if have < need and m.has("alt_id"):
			mid = str(m.get("alt_id"))
			need = int(m.get("alt_qty", need))
			have = inventory_qty(mid)
		if have < need:
			result["message"] = "강화 재료가 부족합니다."
			emit_message(result["message"], true)
			return result
	# Consume costs first.
	if not spend_gold(gold_cost):
		result["message"] = "골드가 부족합니다."
		return result
	for m2 in mats:
		var mid2 := str(m2.get("id", ""))
		var need2: int = int(m2.get("qty", 1))
		if inventory_qty(mid2) < need2 and m2.has("alt_id"):
			mid2 = str(m2.get("alt_id"))
			need2 = int(m2.get("alt_qty", need2))
		remove_item(mid2, need2, 0)
	if not remove_item(item_id, 1, current_enhance):
		# rollback gold roughly
		gold += gold_cost
		result["message"] = "장비 차감에 실패했습니다."
		emit_message(result["message"], true)
		state_changed.emit()
		return result
	var rate := enhance_success_rate(current_enhance)
	var roll := randi() % 100
	var success: bool = roll < rate
	var new_level := current_enhance
	var fail_rule := str(enhance_cfg().get("failure_rule", "keep"))
	if success:
		new_level = current_enhance + 1
		add_item(item_id, 1, new_level)
		result["ok"] = true
		result["success"] = true
		result["new_enhance"] = new_level
		result["message"] = "%s 강화 성공! (+%d → +%d)" % [item.get("name"), current_enhance, new_level]
		emit_message(result["message"])
	else:
		match fail_rule:
			"destroy":
				result["message"] = "%s 강화 실패… 장비가 파괴되었습니다." % item.get("name")
			"downgrade":
				new_level = maxi(0, current_enhance - 1)
				add_item(item_id, 1, new_level)
				result["message"] = "%s 강화 실패… (+%d → +%d)" % [item.get("name"), current_enhance, new_level]
			_:
				new_level = current_enhance
				add_item(item_id, 1, new_level)
				result["message"] = "%s 강화 실패… 단계는 유지됩니다. (+%d)" % [item.get("name"), new_level]
		result["ok"] = true
		result["success"] = false
		result["new_enhance"] = new_level
		emit_message(result["message"], true)
	# Keep equipped copies in sync if this stack was equipped.
	_sync_equipment_enhance(item_id, current_enhance, new_level if success or fail_rule != "destroy" else -1)
	save_game()
	state_changed.emit()
	return result


func _sync_equipment_enhance(item_id: String, from_enhance: int, to_enhance: int) -> void:
	for m in members:
		var eq: Dictionary = m.get("equipment", {})
		for slot in eq.keys():
			var entry = _normalize_equip_entry(eq[slot])
			if entry.get("id") == item_id and int(entry.get("enhance", 0)) == from_enhance:
				if to_enhance < 0:
					eq[slot] = ""
				else:
					eq[slot] = {"id": item_id, "enhance": to_enhance}
		m["equipment"] = eq


func _normalize_equip_entry(raw) -> Dictionary:
	if typeof(raw) == TYPE_DICTIONARY:
		return {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0))}
	var sid := str(raw) if raw != null else ""
	return {"id": sid, "enhance": 0}


func spend_gold(amount: int) -> bool:
	if gold < amount:
		emit_message("골드가 부족합니다.", true)
		return false
	gold -= amount
	state_changed.emit()
	return true


func add_gold(amount: int) -> void:
	gold += amount
	state_changed.emit()


func can_recruit(adv_id: String) -> bool:
	return not recruited_ids.has(adv_id)


func recruit_adventurer(adv: Dictionary) -> bool:
	var adv_id: String = str(adv.get("id", ""))
	if recruited_ids.has(adv_id):
		emit_message("이미 영입한 모험가입니다.", true)
		return false
	if members.size() >= int(balance.get("max_members", 50)):
		emit_message("길드 인원이 가득 찼습니다.", true)
		return false
	var fee: int = int(adv.get("contract", 0))
	if not spend_gold(fee):
		return false
	var grade := MemberStatCalculatorScript.normalize_grade(adv.get("grade", adv.get("rarity", "C")))
	var m := _member(
		adv_id,
		str(adv.get("name")),
		str(adv.get("job")),
		int(adv.get("level", 1)),
		{
			"str": int(adv.get("str", 5)),
			"vit": int(adv.get("vit", 5)),
			"agi": int(adv.get("agi", 5)),
			"int": int(adv.get("int", 5)),
			"wis": int(adv.get("wis", 5)),
		},
		adv.get("skills", []),
		false,
		grade
	)
	m["traits"] = adv.get("traits", []).duplicate()
	m["upkeep"] = int(adv.get("upkeep", 40))
	m["in_party"] = false
	## Grade is fixed at recruit (design v1.2); training/level-up must not change it.
	m["grade"] = grade
	members.append(m)
	recruited_ids.append(adv_id)
	emit_message("%s 을(를) 길드에 영입했습니다." % m["name"])
	save_game()
	return true


func buy_item(item_id: String, qty: int = 1) -> bool:
	var item := get_item(item_id)
	if item.is_empty():
		emit_message("존재하지 않는 아이템입니다.", true)
		return false
	## Design v1.2: prices undecided → do not invent; refuse buy when price is null/missing.
	if item.get("price", null) == null:
		emit_message("가격이 미정인 아이템입니다. (설계서 기준)", true)
		return false
	var price: int = int(item.get("price", 0)) * qty
	if not spend_gold(price):
		return false
	add_item(item_id, qty)
	emit_message("%s x%d 구매 완료 (−%d G)" % [item.get("name"), qty, price])
	save_game()
	return true


func equip_item(member_id: String, item_id: String, enhance: int = 0) -> bool:
	var item := get_item(item_id)
	var slot: String = str(item.get("slot", ""))
	if slot == "":
		emit_message("장착할 수 없는 아이템입니다.", true)
		return false
	if inventory_qty(item_id, enhance) <= 0:
		emit_message("보유하지 않은 장비입니다.", true)
		return false
	for m in members:
		if m.get("id") == member_id:
			m["equipment"][slot] = {"id": item_id, "enhance": enhance}
			var enh := (" +%d" % enhance) if enhance > 0 else ""
			emit_message("%s 에게 %s%s 장착" % [m.get("name"), item.get("name"), enh])
			var audio := get_node_or_null("/root/AudioManager")
			if audio and audio.has_method("play_equip"):
				audio.play_equip()
			state_changed.emit()
			save_game()
			return true
	emit_message("길드원을 찾을 수 없습니다.", true)
	return false


func train_member(member_id: String) -> bool:
	var cost: int = int(balance.get("train_gold_cost", 50))
	var exp_gain: int = int(balance.get("train_exp_gain", 25))
	if not spend_gold(cost):
		return false
	for m in members:
		if m.get("id") == member_id:
			if m.get("injured", false):
				emit_message("부상 중인 길드원은 훈련할 수 없습니다.", true)
				gold += cost
				return false
			m["exp"] = int(m.get("exp", 0)) + exp_gain
			while int(m["exp"]) >= 100:
				m["exp"] = int(m["exp"]) - 100
				m["level"] = int(m["level"]) + 1
				emit_message("%s 레벨 업! (Lv.%d)" % [m["name"], m["level"]])
			emit_message("%s 훈련 완료 (+%d EXP)" % [m["name"], exp_gain])
			state_changed.emit()
			save_game()
			return true
	gold += cost
	emit_message("길드원을 찾을 수 없습니다.", true)
	return false


func heal_member(member_id: String) -> bool:
	var cost: int = int(balance.get("heal_gold_cost", 80))
	for m in members:
		if m.get("id") == member_id:
			if not m.get("injured", false):
				emit_message("회복이 필요한 상태가 아닙니다.", true)
				return false
			if not spend_gold(cost):
				return false
			m["injured"] = false
			emit_message("%s 가 회복되었습니다." % m["name"])
			save_game()
			return true
	emit_message("길드원을 찾을 수 없습니다.", true)
	return false


func accept_quest(quest_id: String) -> bool:
	for q in active_quests:
		if q.get("id") == quest_id:
			emit_message("이미 수락한 의뢰입니다.", true)
			return false
	for q in quest_catalog:
		if q.get("id") == quest_id:
			var aq: Dictionary = q.duplicate(true)
			aq["status"] = "active"
			active_quests.append(aq)
			emit_message("의뢰 수락: %s" % q.get("name"))
			# Phase1: no combat — mark ready for later completion pipeline
			state_changed.emit()
			save_game()
			return true
	emit_message("의뢰를 찾을 수 없습니다.", true)
	return false


func mission_scale(n: int) -> float:
	return 1.0 + 0.10 * float(maxi(0, n))


func mission_scaled_count(base: int, n: int) -> int:
	var scaled := int(round(float(base) * mission_scale(n)))
	return maxi(base + maxi(0, n), scaled)


func mission_gold(base_gold: int, n: int) -> int:
	return int(round(float(base_gold) * mission_scale(n)))


func mission_reputation(base_rep: int, n: int) -> int:
	var rep := base_rep
	for i in range(1, maxi(0, n) + 1):
		var scaled := int(round(float(base_rep) * mission_scale(i)))
		rep = maxi(rep, scaled)
	return rep


func mission_rows(village_id: String) -> Array:
	var def := _mission_def(village_id)
	if def.is_empty():
		return []
	var rows: Array = []
	for typ in MISSION_TYPES:
		rows.append(_mission_row(def, typ))
	return rows


func accept_mission(village_id: String, typ: String) -> bool:
	if not MISSION_TYPES.has(typ) or _mission_def(village_id).is_empty():
		emit_message("의뢰를 찾을 수 없습니다.", true)
		return false
	if not _mission_active_entry(village_id, typ).is_empty():
		emit_message("이미 수락한 의뢰입니다.", true)
		return false
	var n := mission_clear_count(village_id, typ)
	var entry := {
		"village_id": village_id,
		"type": typ,
		"n": n,
		"progress": 0,
		"status": "escort_ready" if typ == "escort" else "active",
		"escort_cell": 0,
	}
	mission_active.append(entry)
	emit_message("의뢰 수락: %s" % _mission_title(_mission_def(village_id), typ))
	state_changed.emit()
	save_game()
	return true


func report_mission(village_id: String, typ: String) -> bool:
	var entry := _mission_active_entry(village_id, typ)
	if entry.is_empty() or str(entry.get("status", "")) != "ready":
		emit_message("보고할 의뢰가 없습니다.", true)
		return false
	if typ == "gather":
		var need := _mission_required(village_id, entry)
		var item_id := str(_mission_type_block(_mission_def(village_id), typ).get("item_id", ""))
		if inventory_qty(item_id) < need or not remove_item(item_id, need):
			emit_message("재료가 부족합니다.", true)
			return false
	_pay_mission(village_id, entry)
	_bump_mission_clear(village_id, typ, int(entry.get("n", 0)))
	mission_active.erase(entry)
	emit_message("의뢰 완료: %s" % _mission_title(_mission_def(village_id), typ))
	state_changed.emit()
	save_game()
	return true


func begin_escort(village_id: String) -> bool:
	var entry := _mission_active_entry(village_id, "escort")
	if entry.is_empty() or str(entry.get("status", "")) != "escort_ready":
		emit_message("시작할 호위 의뢰가 없습니다.", true)
		return false
	entry["escort_cell"] = 1
	save_game()
	state_changed.emit()
	return true


func escort_in_progress() -> bool:
	for entry in mission_active:
		if str(entry.get("type", "")) == "escort" and int(entry.get("escort_cell", 0)) > 0:
			return true
	return false


func escort_cell() -> int:
	for entry in mission_active:
		if str(entry.get("type", "")) == "escort" and int(entry.get("escort_cell", 0)) > 0:
			return int(entry.get("escort_cell", 0))
	return 0


func escort_cell_name(village_id: String) -> String:
	var cells: Array = _mission_def(village_id).get("escort_cells", [])
	var cell := 1
	var entry := _mission_active_entry(village_id, "escort")
	if not entry.is_empty():
		cell = maxi(1, int(entry.get("escort_cell", 1)))
	var idx := clampi(cell - 1, 0, maxi(0, cells.size() - 1))
	if cells.is_empty():
		return ""
	return str(cells[idx])


func escort_is_last_cell() -> bool:
	return escort_cell() >= 7


func advance_escort_cell() -> int:
	for entry in mission_active:
		if str(entry.get("type", "")) != "escort":
			continue
		var cell := int(entry.get("escort_cell", 0))
		if cell <= 0 or cell >= 7:
			continue
		entry["escort_cell"] = cell + 1
		save_game()
		return int(entry["escort_cell"])
	return 0


func finish_escort_success(village_id: String) -> bool:
	var entry := _mission_active_entry(village_id, "escort")
	if entry.is_empty():
		return false
	if int(entry.get("escort_cell", 0)) < 7:
		return false
	_pay_mission(village_id, entry)
	_bump_mission_clear(village_id, "escort", int(entry.get("n", 0)))
	mission_active.erase(entry)
	emit_message("호위 완료: %s" % str(_mission_def(village_id).get("escort_name", "호위")))
	state_changed.emit()
	save_game()
	return true


func fail_escort() -> void:
	var failed := false
	for entry in mission_active:
		if str(entry.get("type", "")) != "escort":
			continue
		if int(entry.get("escort_cell", 0)) <= 0:
			continue
		entry["escort_cell"] = 0
		entry["status"] = "escort_ready"
		failed = true
	if not failed:
		return
	emit_message("호위 실패. 게시판에서 다시 시작할 수 있습니다.", true)
	state_changed.emit()
	save_game()


func escort_spawn_ids(village_id: String) -> Array:
	var entry := _mission_active_entry(village_id, "escort")
	var n := int(entry.get("n", 0)) if not entry.is_empty() else mission_clear_count(village_id, "escort")
	var cell := int(entry.get("escort_cell", 1)) if not entry.is_empty() else 1
	var hunt := get_hunt_def(str(_mission_def(village_id).get("hunt_id", "")))
	var pool: Array = hunt.get("monster_pool", [])
	var elite: Array = hunt.get("elite_pool", [])
	if pool.is_empty():
		return []
	var count := mission_scaled_count(3, n)
	var ids: Array = []
	if cell >= 5 and not elite.is_empty():
		ids.append(str(elite[(cell - 5) % elite.size()]))
		for i in range(count - 1):
			ids.append(str(pool[i % pool.size()]))
	else:
		for i in range(count):
			ids.append(str(pool[i % pool.size()]))
	return ids


func mission_escort_stat_scale(village_id: String) -> float:
	var entry := _mission_active_entry(village_id, "escort")
	var n := int(entry.get("n", 0)) if not entry.is_empty() else 0
	return mission_scale(n)


func mission_scout_stat_scale(hunt_id: String, room_name: String) -> float:
	if hunt_id == "" or room_name == "":
		return 1.0
	for entry in mission_active:
		if str(entry.get("type", "")) != "scout":
			continue
		if str(entry.get("status", "")) == "ready":
			continue
		var def := _mission_def(str(entry.get("village_id", "")))
		if str(def.get("hunt_id", "")) != hunt_id:
			continue
		var scout: Dictionary = def.get("scout", {})
		if str(scout.get("room_name", "")) != room_name:
			continue
		return mission_scale(int(entry.get("n", 0)))
	return 1.0


func notify_mission_kill(hunt_id: String, enemy_id: String) -> void:
	if hunt_id == "" or enemy_id == "":
		return
	for entry in mission_active:
		if str(entry.get("type", "")) != "kill" or str(entry.get("status", "")) != "active":
			continue
		var def := _mission_def(str(entry.get("village_id", "")))
		if str(def.get("hunt_id", "")) != hunt_id:
			continue
		var target := str(def.get("kill", {}).get("enemy_id", ""))
		if enemy_id != target and enemy_id != "elite_%s" % target:
			continue
		_advance_mission_progress(entry, 1)
		return


func notify_mission_gather(hunt_id: String, item_id: String, qty: int) -> void:
	if hunt_id == "" or item_id == "" or qty <= 0:
		return
	for entry in mission_active:
		if str(entry.get("type", "")) != "gather" or str(entry.get("status", "")) != "active":
			continue
		var def := _mission_def(str(entry.get("village_id", "")))
		if str(def.get("hunt_id", "")) != hunt_id:
			continue
		if str(def.get("gather", {}).get("item_id", "")) != item_id:
			continue
		_advance_mission_progress(entry, qty)
		return


func notify_mission_scout(hunt_id: String, room_name: String) -> void:
	if hunt_id == "" or room_name == "":
		return
	for entry in mission_active:
		if str(entry.get("type", "")) != "scout" or str(entry.get("status", "")) != "active":
			continue
		var def := _mission_def(str(entry.get("village_id", "")))
		if str(def.get("hunt_id", "")) != hunt_id:
			continue
		if str(def.get("scout", {}).get("room_name", "")) != room_name:
			continue
		_advance_mission_progress(entry, 1)
		return


func mission_clear_count(village_id: String, typ: String) -> int:
	var row = mission_clears.get(village_id, {})
	if typeof(row) != TYPE_DICTIONARY:
		return 0
	return int(row.get(typ, 0))


func _load_mission_state(raw) -> void:
	mission_clears = {}
	mission_active = []
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var clears = raw.get("clears", {})
	if typeof(clears) == TYPE_DICTIONARY:
		mission_clears = clears.duplicate(true)
	var active = raw.get("active", [])
	if typeof(active) == TYPE_ARRAY:
		mission_active = active.duplicate(true)
	for entry in mission_active:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str(entry.get("type", "")) == "escort" and int(entry.get("escort_cell", 0)) > 0:
			entry["escort_cell"] = 0
			entry["status"] = "escort_ready"


func _mission_def(village_id: String) -> Dictionary:
	for row in mission_catalog:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("village_id", "")) == village_id:
			return row
	return {}


func _mission_type_block(def: Dictionary, typ: String) -> Dictionary:
	var block = def.get(typ, {})
	return block if typeof(block) == TYPE_DICTIONARY else {}


func _mission_title(def: Dictionary, typ: String) -> String:
	if typ == "escort":
		return str(def.get("escort_name", "호위"))
	return str(_mission_type_block(def, typ).get("name", typ))


func _mission_active_entry(village_id: String, typ: String) -> Dictionary:
	for entry in mission_active:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str(entry.get("village_id", "")) == village_id and str(entry.get("type", "")) == typ:
			return entry
	return {}


func _mission_required(village_id: String, entry: Dictionary) -> int:
	var typ := str(entry.get("type", ""))
	var block := _mission_type_block(_mission_def(village_id), typ)
	var n := int(entry.get("n", 0))
	if typ == "kill" or typ == "gather":
		return mission_scaled_count(int(block.get("count", 1)), n)
	if typ == "scout":
		return 1
	return 7


func _mission_row(def: Dictionary, typ: String) -> Dictionary:
	var village_id := str(def.get("village_id", ""))
	var entry := _mission_active_entry(village_id, typ)
	var n := int(entry.get("n", mission_clear_count(village_id, typ))) if not entry.is_empty() else mission_clear_count(village_id, typ)
	var block := _mission_type_block(def, typ)
	var title := _mission_title(def, typ)
	var detail := ""
	var need := 1
	if typ == "kill":
		need = mission_scaled_count(int(block.get("count", 1)), n)
		detail = "%s에서 %s %d마리" % [str(def.get("hunt_name", "")), str(block.get("enemy_name", "")), need]
	elif typ == "gather":
		need = mission_scaled_count(int(block.get("count", 1)), n)
		var item_name := str(block.get("name", ""))
		var item := get_item(str(block.get("item_id", "")))
		if not item.is_empty():
			item_name = str(item.get("name", item_name))
		detail = "%s에서 %s %d개" % [str(def.get("hunt_name", "")), item_name, need]
	elif typ == "scout":
		detail = "%s의 %s 클리어" % [str(def.get("hunt_name", "")), str(block.get("room_name", ""))]
		need = 1
	else:
		need = mission_scaled_count(3, n)
		detail = "한 방향 7칸. 칸마다 몹 %d. 5칸부터 정예 1." % need
	var progress := int(entry.get("progress", 0)) if not entry.is_empty() else 0
	var button := "수락"
	var action := "accept"
	var enabled := true
	if not entry.is_empty():
		if typ == "escort":
			button = "호위 시작"
			action = "escort"
		elif str(entry.get("status", "")) == "ready":
			button = "보고"
			action = "report"
		else:
			button = "진행 중 %d/%d" % [progress, need]
			action = ""
			enabled = false
	return {
		"village_id": village_id,
		"type": typ,
		"title": title,
		"detail": detail,
		"progress": progress,
		"need": need,
		"gold": mission_gold(int(block.get("gold", 0)), n),
		"reputation": mission_reputation(int(block.get("reputation", 0)), n),
		"button": button,
		"action": action,
		"enabled": enabled,
		"n": n,
	}


func _advance_mission_progress(entry: Dictionary, amount: int) -> void:
	if str(entry.get("status", "")) != "active":
		return
	var village_id := str(entry.get("village_id", ""))
	var need := _mission_required(village_id, entry)
	var before := int(entry.get("progress", 0))
	entry["progress"] = before + amount
	if int(entry["progress"]) >= need and str(entry.get("status", "")) == "active":
		entry["status"] = "ready"
		emit_message("의뢰 조건 달성: %s" % _mission_title(_mission_def(village_id), str(entry.get("type", ""))))
	state_changed.emit()
	save_game()


func _pay_mission(village_id: String, entry: Dictionary) -> void:
	var typ := str(entry.get("type", ""))
	var block := _mission_type_block(_mission_def(village_id), typ)
	var n := int(entry.get("n", 0))
	var gold_gain := mission_gold(int(block.get("gold", 0)), n)
	var rep_gain := mission_reputation(int(block.get("reputation", 0)), n)
	add_gold(gold_gain)
	reputation += rep_gain
	emit_message("의뢰 보상 +%d G / 명성 %d" % [gold_gain, rep_gain])


func _bump_mission_clear(village_id: String, typ: String, accepted_n: int) -> void:
	if typeof(mission_clears.get(village_id, null)) != TYPE_DICTIONARY:
		mission_clears[village_id] = {}
	mission_clears[village_id][typ] = accepted_n + 1


func set_injured_for_test(member_id: String, value: bool = true) -> void:
	for m in members:
		if m.get("id") == member_id:
			m["injured"] = value
			state_changed.emit()
			return


func emit_message(text: String, is_error: bool = false) -> void:
	message_log.push_front({"text": text, "error": is_error, "time": time_text()})
	if message_log.size() > 40:
		message_log.resize(40)
	message_emitted.emit(text, is_error)


func save_game() -> void:
	var data := {
		"gold": gold,
		"reputation": reputation,
		"guild_name": guild_name,
		"guild_level": guild_level,
		"day": day,
		"season": season,
		"hour": hour,
		"minute": minute,
		"members": members,
		"inventory": inventory,
		"active_quests": active_quests,
		"mission_state": {
			"clears": mission_clears,
			"active": mission_active,
		},
		"recruited_ids": recruited_ids,
		"dungeon_progress": dungeon_progress,
		"hunt_progress": hunt_progress,
		"bosses_cleared": bosses_cleared,
		"special_encounters_cleared": special_encounters_cleared,
		"active_hunt_id": active_hunt_id,
		"guild_parties": guild_parties,
		"selected_guild_member_id": selected_guild_member_id,
		"message_log": message_log,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Save failed")
		return
	f.store_string(JSON.stringify(data, "\t"))
	has_save = true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		emit_message("저장 데이터가 없습니다.", true)
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		emit_message("저장 파일이 손상되었습니다.", true)
		return false
	gold = int(data.get("gold", 0))
	reputation = int(data.get("reputation", 0))
	guild_name = str(data.get("guild_name", "라이온하트"))
	guild_level = int(data.get("guild_level", 1))
	day = int(data.get("day", 1))
	season = str(data.get("season", "봄"))
	hour = int(data.get("hour", 8))
	minute = int(data.get("minute", 0))
	members = data.get("members", [])
	inventory = data.get("inventory", [])
	_normalize_inventory_entries()
	active_quests = data.get("active_quests", [])
	_load_mission_state(data.get("mission_state", {}))
	recruited_ids = data.get("recruited_ids", [])
	dungeon_progress = data.get("dungeon_progress", {})
	if typeof(dungeon_progress) != TYPE_DICTIONARY:
		dungeon_progress = {}
	hunt_progress = data.get("hunt_progress", {})
	if typeof(hunt_progress) != TYPE_DICTIONARY:
		hunt_progress = {}
	bosses_cleared = data.get("bosses_cleared", {})
	if typeof(bosses_cleared) != TYPE_DICTIONARY:
		bosses_cleared = {}
	special_encounters_cleared = data.get("special_encounters_cleared", {})
	if typeof(special_encounters_cleared) != TYPE_DICTIONARY:
		special_encounters_cleared = {}
	active_hunt_id = str(data.get("active_hunt_id", ""))
	message_log = data.get("message_log", [])
	selected_guild_member_id = str(data.get("selected_guild_member_id", ""))
	_load_guild_parties(data.get("guild_parties", null))
	is_playing = true
	emit_message("게임을 불러왔습니다.")
	state_changed.emit()
	return true


# --- Guild Hall parties (id references only) ---

func get_member_by_id(member_id: String) -> Dictionary:
	for m in members:
		if str(m.get("id", "")) == member_id:
			return m
	return {}


func get_guild_party(kind: String) -> Array:
	_ensure_guild_parties()
	var arr = guild_parties.get(kind, [])
	return arr if typeof(arr) == TYPE_ARRAY else []


func guild_party_label(kind: String) -> String:
	match kind:
		"hunt":
			return "사냥 파티"
		"train":
			return "훈련 파티"
		"defend":
			return "수비 파티"
		_:
			return kind


func guild_party_purpose(kind: String) -> String:
	match kind:
		"hunt":
			return "사냥터 탐험 · 몬스터 토벌 · 재료 · 경험치"
		"train":
			return "전투 훈련 · 기술 숙련 · 성장 준비"
		"defend":
			return "길드 성 · 마을 방어 · 위기 대응"
		_:
			return ""


func member_party_kind(member_id: String) -> String:
	_ensure_guild_parties()
	for kind in GUILD_PARTY_KINDS:
		for mid in get_guild_party(kind):
			if str(mid) == member_id:
				return kind
	return ""


func set_guild_party(kind: String, ids: Array) -> bool:
	if not GUILD_PARTY_KINDS.has(kind):
		emit_message("알 수 없는 파티 유형입니다.", true)
		return false
	_ensure_guild_parties()
	var max_n: int = int(GUILD_PARTY_MAX.get(kind, 5))
	var cleaned: Array = []
	var seen := {}
	for raw in ids:
		var mid := str(raw)
		if mid == "" or seen.has(mid):
			continue
		if get_member_by_id(mid).is_empty():
			continue
		seen[mid] = true
		cleaned.append(mid)
		if cleaned.size() >= max_n:
			break
	# Exclusive: remove these members from other mission parties.
	for other in GUILD_PARTY_KINDS:
		if other == kind:
			continue
		var kept: Array = []
		for mid2 in get_guild_party(other):
			if not cleaned.has(str(mid2)):
				kept.append(str(mid2))
		guild_parties[other] = kept
	guild_parties[kind] = cleaned
	_sync_hunt_in_party_flags()
	save_game()
	state_changed.emit()
	emit_message("%s 편성을 저장했습니다. (%d명)" % [guild_party_label(kind), cleaned.size()])
	return true


func toggle_member_in_party(kind: String, member_id: String) -> bool:
	_ensure_guild_parties()
	if not GUILD_PARTY_KINDS.has(kind):
		return false
	if get_member_by_id(member_id).is_empty():
		return false
	var current: Array = get_guild_party(kind).duplicate()
	var sid := str(member_id)
	if current.has(sid):
		current.erase(sid)
	else:
		var max_n: int = int(GUILD_PARTY_MAX.get(kind, 5))
		if current.size() >= max_n:
			emit_message("파티 인원이 가득 찼습니다. (최대 %d)" % max_n, true)
			return false
		current.append(sid)
	return set_guild_party(kind, current)


## Combat-derived preview — same formulas as CombatCharacter.setup_from_member,
## plus CP layer fields (equipment-aware). Crit/dodge use CP defaults until combat owns them.
func compute_combat_preview(member: Dictionary) -> Dictionary:
	var detail := compute_combat_power_detail(member)
	if detail.is_empty():
		return {}
	return {
		"hp": int(detail.get("hp", 0)),
		"mp": int(detail.get("mp", 0)),
		"atk": int(detail.get("atk", 0)),
		"matk": int(detail.get("matk", 0)),
		"def": int(detail.get("def", 0)),
		"mdef": int(detail.get("mdef", 0)),
		"spd": int(detail.get("spd", 0)),
		"aspd": float(detail.get("aspd", 1.0)),
		"crit_chance": float(detail.get("crit_chance", 0.0)),
		"dodge_chance": float(detail.get("dodge_chance", 0.0)),
		"cp": int(detail.get("cp", 0)),
		"offense_score": int(detail.get("offense_score", 0)),
		"survival_score": int(detail.get("survival_score", 0)),
		"utility_score": int(detail.get("utility_score", 0)),
		"role": str(detail.get("role", "")),
		"grade": str(detail.get("grade", "C")),
		"ehp": int(round(float(detail.get("ehp", 0)))),
	}


func get_equipment_bonuses(member: Dictionary, override_equip: Dictionary = {}) -> Dictionary:
	## Sum enhanced item stats for weapon/armor/accessory. override_equip replaces slots for preview.
	## Supports design stat_modifiers (ATK/MATK/DEF/MDEF/HP/MP/CRIT %p) and legacy flat keys.
	var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
	if not override_equip.is_empty():
		eq = eq.duplicate(true)
		for slot in override_equip.keys():
			eq[slot] = override_equip[slot]
	var totals := {"atk": 0, "matk": 0, "def": 0, "mdef": 0, "hp": 0, "mp": 0, "acc": 0, "crit": 0, "heal": 0}
	for slot in ["weapon", "armor", "accessory"]:
		var entry := _normalize_equip_entry(eq.get(slot, ""))
		var iid := str(entry.get("id", ""))
		if iid == "":
			continue
		var item := get_item(iid)
		if item.is_empty():
			continue
		var enh: int = int(entry.get("enhance", 0))
		var mods: Dictionary = item.get("stat_modifiers", {}) if typeof(item.get("stat_modifiers", {})) == TYPE_DICTIONARY else {}
		if not mods.is_empty():
			for mk in mods.keys():
				var uk := str(mk).to_lower()
				var base_v: float = float(mods[mk])
				var shown: float = float(enhanced_stat_value(int(round(base_v)), enh)) if enh > 0 and uk in ["atk", "matk", "def", "mdef", "acc", "crit"] else base_v
				totals[uk] = float(totals.get(uk, 0)) + shown
		for key in ["atk", "matk", "def", "mdef", "hp", "mp", "acc", "crit", "heal"]:
			if mods.has(key.to_upper()) or mods.has(key):
				continue
			if not item.has(key):
				continue
			var base_v2: int = int(item.get(key, 0))
			var shown2: int = enhanced_stat_value(base_v2, enh) if enh > 0 and key in ["atk", "matk", "def", "mdef", "acc", "crit"] else base_v2
			totals[key] = float(totals.get(key, 0)) + float(shown2)
	return totals


func compute_combat_power_detail(member: Dictionary, override_equip: Dictionary = {}) -> Dictionary:
	if member.is_empty():
		return {}
	var bal := _combat_balance if not _combat_balance.is_empty() else _read_json("res://data/combat/balance_combat.json")
	var bonus := get_equipment_bonuses(member, override_equip)
	return CombatPowerCalculatorScript.compute(member, bal, bonus, CombatPowerConfigScript.get_config())


func get_member_combat_power(member_id: String) -> int:
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return 0
	return int(compute_combat_power_detail(m).get("cp", 0))


func get_member_combat_power_value(member: Dictionary) -> int:
	if member.is_empty():
		return 0
	return int(compute_combat_power_detail(member).get("cp", 0))


func compute_party_combat_power(member_ids: Array) -> Dictionary:
	var members_arr: Array = []
	var bonuses: Array = []
	for raw in member_ids:
		var m := get_member_by_id(str(raw))
		if m.is_empty():
			continue
		members_arr.append(m)
		bonuses.append(get_equipment_bonuses(m))
	var bal := _combat_balance if not _combat_balance.is_empty() else _read_json("res://data/combat/balance_combat.json")
	return PartyPowerCalculatorScript.compute(members_arr, bal, CombatPowerConfigScript.get_config(), bonuses)


func preview_equip_combat_power(member_id: String, item_id: String, enhance: int = 0) -> Dictionary:
	## Before confirming equip: current CP → after CP → delta (green/red in UI).
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return {}
	var item := get_item(item_id)
	var slot := str(item.get("slot", ""))
	if slot == "":
		return {}
	var current := compute_combat_power_detail(m)
	var override_eq := {slot: {"id": item_id, "enhance": enhance}}
	var after := compute_combat_power_detail(m, override_eq)
	var cur_cp: int = int(current.get("cp", 0))
	var after_cp: int = int(after.get("cp", 0))
	return {
		"current_cp": cur_cp,
		"after_cp": after_cp,
		"delta": after_cp - cur_cp,
		"current": current,
		"after": after,
		"slot": slot,
		"item_id": item_id,
		"enhance": enhance,
	}


func unequip_item(member_id: String, slot: String) -> bool:
	if not ["weapon", "armor", "accessory"].has(slot):
		emit_message("장착 해제할 수 없는 슬롯입니다.", true)
		return false
	for m in members:
		if str(m.get("id", "")) != member_id:
			continue
		var eq: Dictionary = m.get("equipment", {})
		if typeof(eq) != TYPE_DICTIONARY:
			eq = {"weapon": "", "armor": "", "accessory": ""}
		var entry := _normalize_equip_entry(eq.get(slot, ""))
		if str(entry.get("id", "")) == "":
			emit_message("해당 슬롯에 장착된 장비가 없습니다.", true)
			return false
		eq[slot] = ""
		m["equipment"] = eq
		emit_message("%s 의 %s 장비를 해제했습니다." % [m.get("name"), slot])
		state_changed.emit()
		save_game()
		return true
	emit_message("길드원을 찾을 수 없습니다.", true)
	return false


func format_combat_power(cp: int) -> String:
	return CombatPowerCalculatorScript.format_cp(cp)


func resolve_member_role(member: Dictionary) -> String:
	return CharacterRoleResolverScript.resolve(member)


func select_guild_member(member_id: String) -> void:
	if get_member_by_id(member_id).is_empty():
		return
	selected_guild_member_id = member_id
	save_game()
	state_changed.emit()


func _ensure_guild_parties() -> void:
	if typeof(guild_parties) != TYPE_DICTIONARY:
		guild_parties = {}
	for kind in GUILD_PARTY_KINDS:
		if not guild_parties.has(kind) or typeof(guild_parties[kind]) != TYPE_ARRAY:
			guild_parties[kind] = []


func _load_guild_parties(raw) -> void:
	guild_parties = {"hunt": [], "train": [], "defend": []}
	if typeof(raw) == TYPE_DICTIONARY:
		for kind in GUILD_PARTY_KINDS:
			var src = raw.get(kind, [])
			if typeof(src) != TYPE_ARRAY:
				continue
			for mid in src:
				var sid := str(mid)
				if not get_member_by_id(sid).is_empty() and not guild_parties[kind].has(sid):
					# Skip if already claimed by earlier kind (exclusive migrate).
					var claimed := false
					for other in GUILD_PARTY_KINDS:
						if other == kind:
							break
						if guild_parties[other].has(sid):
							claimed = true
							break
					if not claimed:
						guild_parties[kind].append(sid)
	# Legacy saves: no guild_parties → seed hunt from in_party.
	if get_guild_party("hunt").is_empty() and get_guild_party("train").is_empty() and get_guild_party("defend").is_empty():
		for m in members:
			if bool(m.get("in_party", false)):
				guild_parties["hunt"].append(str(m.get("id")))
	_sync_hunt_in_party_flags()
	if selected_guild_member_id == "" or get_member_by_id(selected_guild_member_id).is_empty():
		if not members.is_empty():
			selected_guild_member_id = str(members[0].get("id", ""))


func _sync_hunt_in_party_flags() -> void:
	_ensure_guild_parties()
	var hunt_set := {}
	for mid in get_guild_party("hunt"):
		hunt_set[str(mid)] = true
	for m in members:
		m["in_party"] = hunt_set.has(str(m.get("id", "")))


# --- Dungeon vertical progression (separate from hunting-ground exploration) ---

func get_dungeon_def(dungeon_id: String) -> Dictionary:
	for d in dungeon_catalog.get("dungeons", []):
		if str(d.get("id", "")) == dungeon_id:
			return d
	return {}


func ensure_dungeon_progress(dungeon_id: String) -> Dictionary:
	if dungeon_progress.has(dungeon_id) and typeof(dungeon_progress[dungeon_id]) == TYPE_DICTIONARY:
		return dungeon_progress[dungeon_id]
	var fresh := {
		"current_floor": 1,
		"deepest_floor": 1,
		"visited": [1],
		"cleared": [],
		"floors": {},
		"mid_boss_defeated": false,
		"final_boss_defeated": false,
	}
	dungeon_progress[dungeon_id] = fresh
	return fresh


func get_dungeon_floor_def(dungeon_id: String, floor: int) -> Dictionary:
	var def := get_dungeon_def(dungeon_id)
	var floors: Dictionary = def.get("floors", {})
	return floors.get(str(floor), {})


func dungeon_current_floor(dungeon_id: String) -> int:
	return int(ensure_dungeon_progress(dungeon_id).get("current_floor", 1))


func dungeon_is_floor_cleared(dungeon_id: String, floor: int) -> bool:
	var prog := ensure_dungeon_progress(dungeon_id)
	var cleared: Array = prog.get("cleared", [])
	return cleared.has(floor) or cleared.has(float(floor)) or cleared.has(str(floor))


func dungeon_is_floor_unlocked(dungeon_id: String, floor: int) -> bool:
	if floor <= 1:
		return true
	# Next floor unlocks only after previous is cleared.
	return dungeon_is_floor_cleared(dungeon_id, floor - 1)


func dungeon_can_go_next(dungeon_id: String) -> bool:
	var prog := ensure_dungeon_progress(dungeon_id)
	var cur := int(prog.get("current_floor", 1))
	var def := get_dungeon_def(dungeon_id)
	var max_f := int(def.get("max_floor", 1))
	if cur >= max_f:
		return false
	if not dungeon_is_floor_cleared(dungeon_id, cur):
		return false
	return dungeon_is_floor_unlocked(dungeon_id, cur + 1)


func dungeon_set_floor(dungeon_id: String, floor: int) -> bool:
	var def := get_dungeon_def(dungeon_id)
	if def.is_empty():
		return false
	var max_f := int(def.get("max_floor", 1))
	floor = clampi(floor, 1, max_f)
	if not dungeon_is_floor_unlocked(dungeon_id, floor):
		emit_message("%d층은 아직 잠겨 있습니다." % floor, true)
		return false
	var prog := ensure_dungeon_progress(dungeon_id)
	prog["current_floor"] = floor
	var visited: Array = prog.get("visited", [])
	if not (visited.has(floor) or visited.has(float(floor)) or visited.has(str(floor))):
		visited.append(floor)
	prog["visited"] = visited
	prog["deepest_floor"] = maxi(int(prog.get("deepest_floor", 1)), floor)
	var floors: Dictionary = prog.get("floors", {})
	if not floors.has(str(floor)):
		floors[str(floor)] = {"cleared": false, "kills": 0}
	prog["floors"] = floors
	dungeon_progress[dungeon_id] = prog
	save_game()
	state_changed.emit()
	return true


func mark_dungeon_floor_cleared(dungeon_id: String, floor: int, kills: int = 0) -> void:
	var prog := ensure_dungeon_progress(dungeon_id)
	var cleared: Array = prog.get("cleared", [])
	if not (cleared.has(floor) or cleared.has(float(floor)) or cleared.has(str(floor))):
		cleared.append(floor)
	prog["cleared"] = cleared
	var floors: Dictionary = prog.get("floors", {})
	var entry: Dictionary = floors.get(str(floor), {"cleared": false, "kills": 0})
	entry["cleared"] = true
	entry["kills"] = maxi(int(entry.get("kills", 0)), kills)
	floors[str(floor)] = entry
	prog["floors"] = floors
	prog["deepest_floor"] = maxi(int(prog.get("deepest_floor", 1)), floor)
	var floor_def := get_dungeon_floor_def(dungeon_id, floor)
	var boss := str(floor_def.get("boss", ""))
	if boss == "mid":
		prog["mid_boss_defeated"] = true
	elif boss == "final":
		prog["final_boss_defeated"] = true
	var bid := str(floor_def.get("boss_id", ""))
	if bid == "":
		var bf: Dictionary = get_dungeon_def(dungeon_id).get("boss_floors", {})
		bid = str(bf.get(str(floor), {}).get("boss_id", ""))
	if bid != "":
		bosses_cleared[bid] = true
	dungeon_progress[dungeon_id] = prog
	save_game()
	state_changed.emit()
	emit_message("%s %d층 클리어" % [str(get_dungeon_def(dungeon_id).get("name", dungeon_id)), floor])


# --- Hunting-ground maze exploration (separate from dungeon vertical floors) ---

func get_hunt_def(hunt_id: String) -> Dictionary:
	for h in hunt_catalog.get("hunts", []):
		if str(h.get("id", "")) == hunt_id:
			return h
	return {}


func list_hunts() -> Array:
	return hunt_catalog.get("hunts", [])


func get_active_hunt_map() -> Dictionary:
	if active_hunt_id == "":
		return {}
	var prog = hunt_progress.get(active_hunt_id, {})
	if typeof(prog) != TYPE_DICTIONARY:
		return {}
	var m = prog.get("map", {})
	return m if typeof(m) == TYPE_DICTIONARY else {}


func start_hunt_run(hunt_id: String, force_new: bool = false, spawn_at_start: bool = false) -> Dictionary:
	## force_new=true ("새 맵"): replace run with a fresh random-seed maze.
	## force_new=false + existing map: resume layout/clears.
	## spawn_at_start=true: town→hunt re-entry — force entrance room (not mid-maze).
	## Mid-hunt room travel must NOT call this with spawn_at_start.
	var def := get_hunt_def(hunt_id)
	if def.is_empty():
		emit_message("사냥터 정보를 찾을 수 없습니다.", true)
		return {}
	active_hunt_id = hunt_id
	var prog: Dictionary = hunt_progress.get(hunt_id, {}) if typeof(hunt_progress.get(hunt_id, null)) == TYPE_DICTIONARY else {}
	var has_map := prog.has("map") and typeof(prog.get("map")) == TYPE_DICTIONARY and not (prog.get("map") as Dictionary).is_empty()
	if force_new or not has_map:
		var seed_v: int = MazeGenerator.fresh_seed()
		var map: Dictionary = MazeGenerator.generate(def, seed_v)
		prog = {
			"map": map,
			"seed": seed_v,
			"runs": int(prog.get("runs", 0)) + 1,
			## Hunt maze goal boss only — never touches dungeon mid/final flags.
			"goal_boss_cleared": false,
			"pending_spawn_at_start": false,
		}
		hunt_progress[hunt_id] = prog
		save_game()
		state_changed.emit()
		emit_message("%s 탐험을 시작합니다. (seed %d)" % [str(def.get("name", hunt_id)), seed_v])
		return map
	# Resume existing map (cleared rooms + layout kept).
	var map_resume: Dictionary = prog.get("map", {})
	var need_start := spawn_at_start or bool(prog.get("pending_spawn_at_start", false))
	if need_start:
		_reset_map_to_start_room(map_resume)
		prog["map"] = map_resume
		prog["pending_spawn_at_start"] = false
		hunt_progress[hunt_id] = prog
		save_game()
		emit_message("%s 입구에서 탐험을 시작합니다." % str(def.get("name", hunt_id)))
	else:
		emit_message("%s 탐험을 이어갑니다." % str(def.get("name", hunt_id)))
	state_changed.emit()
	return map_resume


func get_hunt_start_room_id(map: Dictionary = {}) -> String:
	var m := map if not map.is_empty() else get_active_hunt_map()
	if m.is_empty():
		return ""
	var rooms: Dictionary = m.get("rooms", {})
	for rid in rooms.keys():
		if str(rooms[rid].get("room_type", "")) == "start":
			return str(rid)
	# Fallback: original path head or current.
	var path: Array = m.get("path", [])
	if path.size() > 0:
		return str(path[0])
	return str(m.get("current_room_id", ""))


func _reset_map_to_start_room(map: Dictionary) -> void:
	if map.is_empty():
		return
	var start_id := get_hunt_start_room_id(map)
	if start_id == "":
		return
	map["current_room_id"] = start_id
	map["path"] = [start_id]
	var rooms: Dictionary = map.get("rooms", {})
	if rooms.has(start_id):
		rooms[start_id]["discovered"] = true
	MazeGenerator._discover_adjacent(map, start_id)


## Call when fully leaving the hunt (town / title). Keeps maze progress; clears session spawn.
## hunt_id_override: use combat-local hunt_id when active_hunt_id was already cleared.
func leave_hunt_session(hunt_id_override: String = "") -> void:
	var hid := hunt_id_override if hunt_id_override != "" else active_hunt_id
	if hid == "" and hunt_progress.is_empty():
		active_hunt_id = ""
		return
	if hid != "":
		var prog: Dictionary = hunt_progress.get(hid, {})
		if typeof(prog) != TYPE_DICTIONARY:
			prog = {}
		if prog.has("map") and typeof(prog.get("map")) == TYPE_DICTIONARY:
			var map: Dictionary = prog.get("map", {})
			if not map.is_empty():
				_reset_map_to_start_room(map)
				prog["map"] = map
		# Belt-and-suspenders for next start_hunt_run even if reset was skipped.
		prog["pending_spawn_at_start"] = true
		hunt_progress[hid] = prog
	active_hunt_id = ""
	save_game()
	state_changed.emit()


func _store_active_map(map: Dictionary) -> void:
	if active_hunt_id == "":
		return
	var prog: Dictionary = hunt_progress.get(active_hunt_id, {})
	if typeof(prog) != TYPE_DICTIONARY:
		prog = {}
	prog["map"] = map
	hunt_progress[active_hunt_id] = prog
	save_game()
	state_changed.emit()


func get_current_hunt_room() -> Dictionary:
	var map := get_active_hunt_map()
	if map.is_empty():
		return {}
	var rid := str(map.get("current_room_id", ""))
	var rooms: Dictionary = map.get("rooms", {})
	return rooms.get(rid, {})


func mark_hunt_room_cleared(room_id: String = "") -> void:
	var map := get_active_hunt_map()
	if map.is_empty():
		return
	var rid := room_id if room_id != "" else str(map.get("current_room_id", ""))
	var rooms: Dictionary = map.get("rooms", {})
	if not rooms.has(rid):
		return
	rooms[rid]["cleared"] = true
	rooms[rid]["discovered"] = true
	MazeGenerator._discover_adjacent(map, rid)
	# Maze goal boss clear stays on hunt_progress only (not dungeon_progress).
	var kind := str(rooms[rid].get("boss_kind", ""))
	if bool(rooms[rid].get("boss_flag", false)) or kind == MazeGenerator.BOSS_KIND_HUNT_GOAL:
		var prog: Dictionary = hunt_progress.get(active_hunt_id, {})
		if typeof(prog) != TYPE_DICTIONARY:
			prog = {}
		prog["goal_boss_cleared"] = true
		prog["map"] = map
		hunt_progress[active_hunt_id] = prog
		var hdef := get_hunt_def(active_hunt_id)
		var bid := str(hdef.get("boss_id", ""))
		if bid != "":
			bosses_cleared[bid] = true
		emit_message("%s 클리어 (미로 목표 보스)" % str(rooms[rid].get("name", rid)))
	else:
		emit_message("%s 클리어" % str(rooms[rid].get("name", rid)))
	notify_mission_scout(active_hunt_id, str(rooms[rid].get("name", "")))
	_store_active_map(map)


func hunt_connected_room_ids(room_id: String = "") -> Array:
	var map := get_active_hunt_map()
	if map.is_empty():
		return []
	var rid := room_id if room_id != "" else str(map.get("current_room_id", ""))
	var rooms: Dictionary = map.get("rooms", {})
	if not rooms.has(rid):
		return []
	var out: Array = []
	var cons: Dictionary = rooms[rid].get("connected_rooms", {})
	for d in MazeGenerator.DIRS:
		var o = cons.get(d, null)
		if o != null and str(o) != "":
			out.append(str(o))
	return out


func hunt_can_move_to(target_id: String) -> bool:
	var map := get_active_hunt_map()
	if map.is_empty():
		return false
	var cur := str(map.get("current_room_id", ""))
	if target_id == cur:
		return false
	var rooms: Dictionary = map.get("rooms", {})
	if not rooms.has(target_id) or not rooms.has(cur):
		return false
	# Must clear current room before leaving (revisit already-cleared is OK).
	if not bool(rooms[cur].get("cleared", false)):
		return false
	# Must be directly connected to current
	if not hunt_connected_room_ids(cur).has(target_id):
		return false
	# Destination must be discovered (adjacent after clear, or already visited)
	return bool(rooms[target_id].get("discovered", false))


func hunt_move_to(target_id: String) -> bool:
	if not hunt_can_move_to(target_id):
		emit_message("그 방으로는 이동할 수 없습니다.", true)
		return false
	var map := get_active_hunt_map()
	var rooms: Dictionary = map.get("rooms", {})
	map["current_room_id"] = target_id
	rooms[target_id]["discovered"] = true
	var path: Array = map.get("path", [])
	path.append(target_id)
	if path.size() > 64:
		path = path.slice(path.size() - 64)
	map["path"] = path
	MazeGenerator._discover_adjacent(map, target_id)
	_store_active_map(map)
	emit_message("%s 로 이동" % str(rooms[target_id].get("name", target_id)))
	return true


func list_bosses() -> Array:
	return boss_catalog.get("bosses", [])


const VILLAGE_BOSS_LINKS_PATH := "res://data/world/village_boss_links.json"
var _village_boss_links_cache: Array = []


func list_village_boss_links() -> Array:
	if not _village_boss_links_cache.is_empty():
		return _village_boss_links_cache
	if not FileAccess.file_exists(VILLAGE_BOSS_LINKS_PATH):
		return []
	var f := FileAccess.open(VILLAGE_BOSS_LINKS_PATH, FileAccess.READ)
	if f == null:
		return []
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return []
	var links = data.get("links", [])
	if typeof(links) != TYPE_ARRAY:
		return []
	_village_boss_links_cache = links
	return _village_boss_links_cache


func get_village_boss_link(village_id: String) -> Dictionary:
	for link in list_village_boss_links():
		if typeof(link) != TYPE_DICTIONARY:
			continue
		if str(link.get("village_id", "")) == village_id:
			return link
	return {}


func village_content_summary(village_id: String) -> Dictionary:
	## Hunt band = design doc §4. Dungeon level = design doc §5.2 boss level.
	var link := get_village_boss_link(village_id)
	var hunt := get_hunt_def(str(link.get("hunt_id", "")))
	var dungeon := get_dungeon_def(str(link.get("dungeon_id", "")))
	var hmin := int(hunt.get("rec_level", 0))
	var hmax := int(hunt.get("rec_level_max", hmin))
	var dlv := int(dungeon.get("boss_level", 0))
	return {
		"ok": not link.is_empty() and not hunt.is_empty() and not dungeon.is_empty(),
		"open": bool(link.get("open", false)),
		"link": link,
		"village_name_ko": str(link.get("village_name_ko", village_id)),
		"castle_id": str(link.get("castle_id", "")),
		"castle_name_ko": str(link.get("castle_name_ko", "")),
		"hunt_id": str(hunt.get("id", "")),
		"hunt_name": str(hunt.get("name", "")),
		"hunt_level_min": hmin,
		"hunt_level_max": hmax,
		"dungeon_id": str(dungeon.get("id", "")),
		"dungeon_name": str(dungeon.get("name", "")),
		"dungeon_level": dlv,
		"boss_id": str(link.get("boss_id", "")),
		"design_village": int(link.get("design_village", 0)),
	}


func plan_village_entry(village_id: String, kind: String) -> Dictionary:
	## Resolve hunt or dungeon entry without changing the scene.
	var summary := village_content_summary(village_id)
	if summary.get("link", {}).is_empty():
		return {"ok": false, "reason": "마을 연계 데이터 없음"}
	if not bool(summary.get("open", false)):
		return {"ok": false, "reason": "아직 개방되지 않은 거점입니다."}
	if kind == "hunt":
		if str(summary.get("hunt_id", "")) == "":
			return {"ok": false, "reason": "사냥터가 없습니다."}
		return {
			"ok": true,
			"kind": "hunt",
			"hunt_id": str(summary.get("hunt_id", "")),
			"boss_id": str(summary.get("boss_id", "")),
			"design_village": int(summary.get("design_village", 0)),
		}
	if kind == "dungeon":
		if str(summary.get("dungeon_id", "")) == "":
			return {"ok": false, "reason": "던전이 없습니다."}
		return {
			"ok": true,
			"kind": "dungeon",
			"dungeon_id": str(summary.get("dungeon_id", "")),
			"boss_id": str(summary.get("boss_id", "")),
			"dungeon_level": int(summary.get("dungeon_level", 0)),
			"design_village": int(summary.get("design_village", 0)),
		}
	return {"ok": false, "reason": "알 수 없는 입장"}


func get_boss_def(boss_id: String) -> Dictionary:
	for b in list_bosses():
		if str(b.get("id", "")) == boss_id:
			return b
	return {}


func get_boss_def_by_enemy_id(enemy_id: String) -> Dictionary:
	for b in list_bosses():
		if str(b.get("enemy_id", "")) == enemy_id:
			return b
	return {}


func get_boss_for_special_encounter(encounter_id: String) -> Dictionary:
	for b in list_bosses():
		var spawn: Dictionary = b.get("spawn", {})
		if str(spawn.get("kind", "")) != "special_encounter":
			continue
		if str(spawn.get("encounter_id", "")) == encounter_id:
			return b
	return {}


func is_boss_cleared(boss_id: String) -> bool:
	return bool(bosses_cleared.get(boss_id, false))


func can_start_special_encounter(encounter_id: String) -> Dictionary:
	## Returns {ok:bool, reason:String, boss:Dictionary}
	var bdef := get_boss_for_special_encounter(encounter_id)
	if bdef.is_empty():
		return {"ok": false, "reason": "조우 정보 없음", "boss": {}}
	var spawn: Dictionary = bdef.get("spawn", {})
	var need_tier := int(spawn.get("requires_hunt_tier_min", 0))
	if need_tier > 0:
		var best := 0
		for h in list_hunts():
			best = maxi(best, int(h.get("tier", 0)))
		# Gate on player progress: any hunt of that tier with a cleared goal, else allow entry for testing when tier exists.
		var progressed := false
		for h in list_hunts():
			if int(h.get("tier", 0)) < need_tier:
				continue
			var hid := str(h.get("id", ""))
			var prog = hunt_progress.get(hid, {})
			if typeof(prog) == TYPE_DICTIONARY and bool(prog.get("goal_boss_cleared", false)):
				progressed = true
				break
		if not progressed and best < need_tier:
			return {"ok": false, "reason": "사냥터 %d티어 이상 클리어 필요" % need_tier, "boss": bdef}
	var req: Array = spawn.get("requires_boss_cleared", [])
	for rid in req:
		if not is_boss_cleared(str(rid)):
			return {"ok": false, "reason": "%s 처치 후 도전 가능" % str(rid), "boss": bdef}
	return {"ok": true, "reason": "", "boss": bdef}


func mark_special_encounter_cleared(encounter_id: String) -> void:
	special_encounters_cleared[encounter_id] = true
	var bdef := get_boss_for_special_encounter(encounter_id)
	if not bdef.is_empty():
		bosses_cleared[str(bdef.get("id"))] = true
	save_game()
	state_changed.emit()


func grant_party_exp(amount: int) -> void:
	if amount <= 0:
		return
	for m in members:
		if not bool(m.get("in_party", false)):
			continue
		m["exp"] = int(m.get("exp", 0)) + amount
		while int(m["exp"]) >= 100:
			m["exp"] = int(m["exp"]) - 100
			m["level"] = int(m.get("level", 1)) + 1
			emit_message("%s 레벨 업! (Lv.%d)" % [m.get("name"), m.get("level")])
	state_changed.emit()


func grant_boss_rewards(boss_id: String) -> Dictionary:
	var bdef := get_boss_def(boss_id)
	var summary := {"gold": 0, "exp": 0, "items": {}}
	if bdef.is_empty():
		return summary
	var rewards: Dictionary = bdef.get("rewards", {})
	var gmin := int(rewards.get("gold_min", 50))
	var gmax := int(rewards.get("gold_max", maxi(gmin, 80)))
	var gold_gain := randi_range(gmin, gmax)
	var exp_gain := int(rewards.get("exp", 100))
	add_gold(gold_gain)
	grant_party_exp(exp_gain)
	var items_out := {}
	for entry in rewards.get("materials", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var mid := str(entry.get("id", ""))
		var qty := int(entry.get("qty", 1))
		if mid == "" or qty <= 0:
			continue
		# Only grant catalog materials — never invent craft recipes / overwrite smith.
		if get_item(mid).is_empty():
			continue
		add_item(mid, qty)
		items_out[mid] = int(items_out.get(mid, 0)) + qty
	bosses_cleared[boss_id] = true
	summary["gold"] = gold_gain
	summary["exp"] = exp_gain
	summary["items"] = items_out
	emit_message("%s 처치 보상 — %d G" % [str(bdef.get("name", boss_id)), gold_gain])
	save_game()
	state_changed.emit()
	return summary


func _normalize_inventory_entries() -> void:
	for e in inventory:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if not e.has("enhance"):
			e["enhance"] = 0
		e["qty"] = int(e.get("qty", 0))


func _next_season(s: String) -> String:
	match s:
		"봄":
			return "여름"
		"여름":
			return "가을"
		"가을":
			return "겨울"
		_:
			return "봄"
