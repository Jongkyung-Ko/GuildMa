extends Node

const I18n = preload("res://scripts/core/i18n.gd")

signal state_changed
signal message_emitted(text: String, is_error: bool)
signal guild_roster_removed

const SAVE_SLOT_COUNT := 10
const SAVE_DIR := "user://saves"
## Small per-slot summaries, so the slot window never has to parse whole saves.
const SAVE_INDEX_PATH := "user://saves/index.json"
## The single save from before slots. Moved into slot 1 at startup.
const LEGACY_SAVE_PATH := "user://guildmaster_save.json"
## Saves below this version are from before villages were locked behind guild wars. They start over.
const SAVE_VERSION := 2
const OLD_SAVE_PATH := "user://guildmaster_save_old.json"
const CombatPowerCalculatorScript = preload("res://scripts/combat/combat_power_calculator.gd")
const PartyPowerCalculatorScript = preload("res://scripts/combat/party_power_calculator.gd")
const CharacterRoleResolverScript = preload("res://scripts/combat/character_role_resolver.gd")
const CombatPowerConfigScript = preload("res://scripts/combat/combat_power_config.gd")
const MemberStatCalculatorScript = preload("res://scripts/combat/member_stat_calculator.gd")
const MonsterStatCalculatorScript = preload("res://scripts/combat/monster_stat_calculator.gd")
const ItemRegistryScript = preload("res://scripts/combat/item_registry.gd")
const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")
const GuildwarSetupScript = preload("res://scripts/guildwar/guildwar_setup.gd")
const LordSkillsScript = preload("res://scripts/core/lord_skills.gd")

var balance: Dictionary = {}
var catalog_items: Array = []
var adventurer_pool: Array = []
var quest_catalog: Array = []
## Full quests.json root (bands, tile_count, score tables).
var quest_file: Dictionary = {}
## Level curve and village EXP budgets. See data/design/leveling.json.
var leveling: Dictionary = {}
## Which formed party enters the next hunt, mission, or dungeon.
var expedition_party_kind: String = "p1"
## Party id the lord leads into live combat. Duties belong to the other parties.
var expedition_party_id: String = "p1"
## Active fight payout context: kind, design_village, replay.
var combat_exp_context: Dictionary = {}
## Members of the expedition party who were injured before it set out.
var expedition_absent: Array = []
var dungeon_catalog: Dictionary = {}
var hunt_catalog: Dictionary = {}
var boss_catalog: Dictionary = {}
## Active mission combat quest id (linear 7-tile run). Empty outside mission combat.
var active_mission_quest_id: String = ""
## Village that owns the active mission session (quests are independent per village).
var active_mission_village_id: String = ""
## Cleared boss ids (fenrir, malkav, …) for spawn gates / Morgana unlock.
var bosses_cleared: Dictionary = {}
## Special encounter clears keyed by encounter_id.
var special_encounters_cleared: Dictionary = {}
## Castle ownership: castle_id → "ai" | "player". Missing key means AI-held.
var castle_owners: Dictionary = {}
## Mana stones mined at an owned castle. Shown beside gold in the guild menu.
var mana_stones: int = 0
## Confirmed lord skill tree: {"ranks": {skill_id: rank}, "spec": id}. Rules in lord_skills.gd.
var lord_skills: Dictionary = {}
## Flattened member ids currently mining (any owned castle). Kept in sync with castle_mine parties.
var mine_workers: Array = []
## Per-castle mine ledger: castle_id → { remaining, parties }. Cap is CASTLE_MINE_MAX.
## Yield is 1 mana stone per assigned party per game hour.
const CASTLE_MINE_MAX := 100
var castle_mine: Dictionary = {}
## Occupied-castle tax ledger: castle_id → { pending, villages, window_gold, last_collect }.
var castle_tax: Dictionary = {}
## Cached human world_map_markers.json root (castles + villages).
var world_map_data: Dictionary = {}
## worlds.json catalog plus loaded marker files keyed by world id.
var worlds_catalog: Dictionary = {}
var world_maps: Dictionary = {}
const DESIGN_VILLAGE_MAX := 27
## Castle occupying AI guilds keyed by castle_id.
var occupying_guilds: Dictionary = {}

var gold: int = 0
var reputation: int = 0
## Session debug toggle from Settings. Not written to the save file.
## Enabling raises gold/reputation to debug caps and unlocks travel/combat checks.
var debug_mode: bool = false
const DEBUG_GOLD := 9999999
const DEBUG_REPUTATION := 999999
const DEBUG_ITEM_QTY := 50
## Combat auto-advance: after victory, countdown then move to the next fight.
## Persists across hunt / mission / dungeon until toggled off.
var auto_move_enabled: bool = false
## Four combat item shortcuts. Empty string means the slot is unassigned.
## Shared by hunt, mission, dungeon, and castle fights, and written to the save.
var combat_item_shortcuts: Array = ["", "", "", "", "", "", "", "", "", ""]
var guild_name: String = "라이온하트"
var guild_level: int = 1
var day: int = 1
var season: String = "봄"
var hour: int = 8
var minute: int = 0
var members: Array = []
var inventory: Array = [] # {id, qty, enhance, sockets?}
var socket_gem_catalog: Dictionary = {} ## id → gem def from socket_gems.json
var socket_gold_cost: int = 200
## Flat list rebuilt from village_quests (save compat). Prefer village_quests for logic.
var active_quests: Array = []
## Per-village quest instances: { village_id: [ quest_dict, ... ] }.
var village_quests: Dictionary = {}
var recruited_ids: Array = []
## Dismissed guild members, keyed by member id, waiting at inns to be rehired.
var dismissed_members: Dictionary = {}
## Separate from hunting-ground exploration. Keyed by dungeon id.
var dungeon_progress: Dictionary = {}
## Hunting-ground maze runs. Keyed by hunt id. Separate from dungeon floors.
var hunt_progress: Dictionary = {}
## Active run map snapshot (also mirrored under hunt_progress[hunt_id].map).
var active_hunt_id: String = ""
## Formed parties. Identity is the roster; hunt/train/defend is an assigned duty.
## Each entry: id, member_ids, duty, duty_target, duty_village, duty_status,
## duty_total_min, duty_left_min, duty_design, duty_rec_level, duty_repeat,
## train_status, train_total_min, train_left_min.
var guild_party_list: Array = []
## Legacy mirror (hunt = expedition roster) kept for older readers.
var guild_parties: Dictionary = {"hunt": [], "train": [], "defend": []}
var duty_reports: Array = []
var selected_guild_member_id: String = ""
## Legacy kind names. New code uses party ids (`p1`, `p2`, …).
const GUILD_PARTY_KINDS := ["hunt", "train", "defend"]
const GUILD_PARTY_MAX := {"hunt": 5, "train": 5, "defend": 5}
const PARTY_SIZE_MAX := 5
const PARTY_DUTY_MIN := 4
const FORMATION_FRONT_JOBS := ["lord", "tank", "dps"]
const FORMATION_BACK_JOBS := ["healer", "mage"]
const PARTY_DUTIES := ["hunt", "mission", "dungeon", "train"]
## Guild-wide even split. Defend stays a manual assignment.
const EVEN_DUTY_CYCLE := ["train", "hunt", "mission", "dungeon"]
const HALL_PARTY_STRIP_MAX := 4
const DUTY_MINUTES := {"hunt": 360, "mission": 480, "dungeon": 480, "train": 480, "defend": 480}
var duty_force_success: int = -1 ## test hook: 1 success, 0 fail, -1 roll
var _combat_balance: Dictionary = {}
var has_save: bool = false
## The slot this game is played in. Automatic saves go here. Saving by hand to another slot leaves a copy there.
var current_slot: int = 1
var _save_index: Dictionary = {} ## { "1": summary }
## True for this session when an outdated save was set aside at startup.
var save_was_reset: bool = false
## Villages opened by winning their guild war: { village_id: true }.
var guildwar_wins: Dictionary = {}
var _duty_batch := false
var _duty_batch_save := false
var _duty_batch_changed := false
var is_playing: bool = false
var message_log: Array = []
var _time_accum: float = 0.0


func _ready() -> void:
	_load_static_data()
	_set_aside_old_save()
	_init_save_slots()


func _process(delta: float) -> void:
	if not is_playing:
		return
	var rate: float = float(balance.get("minutes_per_real_second", 2))
	_time_accum += delta * rate
	while _time_accum >= 1.0:
		_time_accum -= 1.0
		_advance_game_minute()
		state_changed.emit()


func _load_static_data() -> void:
	balance = _read_json("res://data/balance.json")
	catalog_items = _read_json("res://data/items.json").get("items", [])
	_merge_official_items()
	_load_socket_gems()
	adventurer_pool = _read_json("res://data/adventurers.json").get("pool", [])
	_normalize_adventurer_grades()
	_apply_looks(adventurer_pool)
	quest_file = _read_json("res://data/quests.json")
	quest_catalog = quest_file.get("quests", [])
	dungeon_catalog = _read_json("res://data/combat/dungeons.json")
	hunt_catalog = _read_json("res://data/combat/hunts.json")
	boss_catalog = _read_json("res://data/combat/bosses.json")
	_apply_boss_design_overlay()
	_combat_balance = _read_json("res://data/combat/balance_combat.json")
	world_map_data = _read_json("res://data/world/world_map_markers.json")
	_load_world_maps()
	_load_occupying_guilds()
	leveling = _read_json("res://data/design/leveling.json")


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


func _apply_looks(rows: Array) -> void:
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY:
			LookCatalogScript.apply(row)


## Inn visitors for one village (name/job/grade first). Empty village_id falls back to elderwood.
func inn_adventurers_for_village(village_id: String = "") -> Array:
	var vid := village_id if village_id != "" else current_village_town_id()
	if vid == "":
		vid = "elderwood"
	var out: Array = []
	var job_order := {"tank": 0, "dps": 1, "healer": 2, "mage": 3}
	for adv in adventurer_pool:
		if typeof(adv) != TYPE_DICTIONARY:
			continue
		if dismissed_members.has(str(adv.get("id", ""))):
			continue
		var adv_vid := str(adv.get("village_id", ""))
		# Legacy rows without village_id belong to the starting village.
		if adv_vid == "":
			adv_vid = "elderwood"
		if adv_vid != vid:
			continue
		out.append(adv)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ja := int(job_order.get(str(a.get("job", "")), 99))
		var jb := int(job_order.get(str(b.get("job", "")), 99))
		if ja != jb:
			return ja < jb
		return int(a.get("level", 0)) < int(b.get("level", 0))
	)
	var returning: Array = []
	for key in dismissed_members.keys():
		var fid := str(key)
		if get_member_by_id(fid).is_empty():
			returning.append(_dismissed_adventurer(fid))
	returning.append_array(out)
	return returning


func _dismissed_adventurer(member_id: String) -> Dictionary:
	if not dismissed_members.has(member_id):
		return {}
	var m: Dictionary = (dismissed_members[member_id] as Dictionary).duplicate(true)
	var original: Dictionary = {}
	for adv in adventurer_pool:
		if typeof(adv) == TYPE_DICTIONARY and str(adv.get("id", "")) == member_id:
			original = adv
			break
	var stats: Dictionary = m.get("stats", {}) if typeof(m.get("stats", {})) == TYPE_DICTIONARY else {}
	for attr in ["str", "vit", "agi", "int", "wis"]:
		m[attr] = int(stats.get(attr, original.get(attr, 5)))
	m["id"] = member_id
	m["contract"] = int(original.get("contract", 200))
	m["req_reputation"] = 0
	m["rarity"] = str(original.get("rarity", m.get("grade", "C")))
	m["dismissed"] = true
	return m


func inn_adventurers_for_current_village() -> Array:
	return inn_adventurers_for_village(current_village_town_id())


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


func new_game(slot: int = 1) -> void:
	current_slot = clampi(slot, 1, SAVE_SLOT_COUNT)
	gold = int(balance.get("starting_gold", 5000))
	reputation = int(balance.get("starting_reputation", 10))
	guild_name = str(balance.get("guild_name_default", "라이온하트"))
	guild_level = 1
	day = int(balance.get("starting_day", 1))
	season = str(balance.get("starting_season", "봄"))
	hour = int(balance.get("starting_hour", 8))
	minute = int(balance.get("starting_minute", 0))
	inventory = []
	combat_item_shortcuts = ["", "", "", "", "", "", "", "", "", ""]
	active_quests = []
	village_quests = {}
	recruited_ids = []
	dismissed_members = {}
	dungeon_progress = {}
	hunt_progress = {}
	bosses_cleared = {}
	special_encounters_cleared = {}
	castle_owners = {}
	guildwar_wins = {}
	castle_tax = {}
	mana_stones = 0
	lord_skills = {}
	mine_workers = []
	castle_mine = {}
	active_hunt_id = ""
	active_mission_quest_id = ""
	active_mission_village_id = ""
	expedition_party_kind = "p1"
	expedition_party_id = "p1"
	combat_exp_context = {}
	expedition_absent.clear()
	duty_reports = []
	duty_force_success = -1
	## Keep auto_move_enabled as a player preference across new games.
	message_log = []
	members = _create_starting_party()
	guild_party_list = []
	guild_parties = {"hunt": [], "train": [], "defend": []}
	_seed_starting_parties()
	selected_guild_member_id = str(members[0].get("id", "")) if not members.is_empty() else ""
	# Starter smithing kit so blacksmith enhance / socket is usable after buying gear.
	add_item("enhance_stone", 8)
	add_item("ore_iron", 4)
	add_item("crystal_fire", 2)
	add_item("crystal_ice", 2)
	add_item("crystal_shadow", 1)
	add_item("crystal_mana", 2)
	# Basic gear so guild-member equip slots are usable from the start.
	grant_starter_equipment()
	# Starter siege weapons + basic potions for the gate battle item tray.
	grant_starter_siege_weapons(3)
	grant_starter_basic_potions(3)
	is_playing = true
	if is_inside_tree():
		get_tree().root.set_meta("village_town_id", "elderwood")
	if debug_mode:
		_apply_debug_resources()
	save_game()
	emit_message(tr("GAME_A_NEW_GAME_BEGINS_WELCOME_TO"))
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
	# id, name, job, skill, portrait file, motion folder, optional sub_job
	var bench: Array = [
		["m_bram", "브람", "tank", "방패 막기", "portrait_tank_bram.png", "tank_bram"],
		["m_nera", "네라", "dps", "연속 베기", "portrait_dps_nera.png", "dps_nera", "rogue"],
		["m_mira", "미라", "healer", "치유", "portrait_healer_mira.png", "healer_mira"],
		["m_ysolde", "이솔데", "mage", "마력탄", "portrait_mage_ysolde.png", "mage_ysolde"],
		["m_hilda", "힐다", "tank", "방패 막기", "portrait_tank_hilda.png", "tank_hilda"],
		["m_voss", "보스", "dps", "연속 베기", "portrait_dps_voss.png", "dps_voss", "rogue"],
		["m_lune", "루네", "healer", "치유", "portrait_healer_lune.png", "healer_lune"],
		["m_quill", "퀼", "mage", "마력탄", "portrait_mage_quill.png", "mage_quill"],
		["m_orin", "오린", "tank", "방패 막기", "portrait_tank_orin.png", "tank_orin"],
		["m_soren", "소렌", "dps", "연속 베기", "portrait_dps_soren.png", "dps_soren", "archer"],
		["m_theo", "테오", "healer", "치유", "portrait_healer_theo.png", "healer_theo"],
		["m_nia", "니아", "mage", "마력탄", "portrait_mage_nia.png", "mage_nia"],
	]
	for row in bench:
		var m := _member(str(row[0]), str(row[1]), str(row[2]), 1, {}, [str(row[3])], false, "C")
		m["in_party"] = false
		m["portrait"] = "res://assets/sprites/characters/portrait_drafts/%s" % str(row[4])
		m["sprite_dir"] = "res://assets/sprites/characters/motion_drafts/%s" % str(row[5])
		if row.size() >= 7 and str(row[6]) != "":
			m["sub_job"] = str(row[6])
		party.append(m)
	# Starter DPS (리사) is dual-dagger rogue; bow users set sub_job=archer.
	party[2]["sub_job"] = "rogue"
	for m in party:
		_apply_job_core_skills(m)
		LookCatalogScript.apply(m)
	return party


## Design: GuildMaster_Skill_Design.md. Every member of a job knows that job's three core skill IDs.
func _apply_job_core_skills(member: Dictionary) -> void:
	var kit: Array = SkillCatalog.job_kit(str(member.get("job", "")))
	if kit.is_empty():
		return
	member["skills"] = kit.duplicate()


func restore_mp_after_battle(member_id: String, current: float, maximum: float, share: float = -1.0) -> float:
	## A battle refunds a fraction of max MP, more with a lord skill. Current MP carries between battles.
	var restored := SkillCatalog.restored_mp(current, maximum, share)
	var m := get_member_by_id(member_id)
	if not m.is_empty():
		m["mp"] = restored
	return restored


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
	return _format_time(season, day, hour, minute)


## Season, day and time that many game minutes from now.
func time_text_after(minutes: int) -> String:
	var total := hour * 60 + minute + maxi(0, minutes)
	var on_day := day + int(total / 1440.0)
	var on_season := season
	while on_day > 30:
		on_day -= 30
		on_season = _next_season(on_season)
	total %= 1440
	return _format_time(on_season, on_day, int(total / 60.0), total % 60)


func _format_time(s: String, d: int, h: int, m: int) -> String:
	return tr("GAME_DAY") % I18n.a([s, d, h, m])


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


func shop_region_for_village(village_id: String = "") -> String:
	## Map castle → shop region key used by item.shop_regions.
	var vid := village_id if village_id != "" else current_village_town_id()
	var castle := str(get_village_boss_link(vid).get("castle_id", "eldria"))
	match castle:
		"icecrown", "arcadia", "kargash":
			return "north"
		"abysscal", "sylphid", "mordum":
			return "south"
		_:
			return "central"


func item_available_in_shop(item: Dictionary, village_id: String = "") -> bool:
	## Region-exclusive gear (shop_regions) + optional min_design_village gate.
	if item.get("price", null) == null:
		return false
	if item.get("shop", true) == false:
		return false
	var vid := village_id if village_id != "" else current_village_town_id()
	var region := shop_region_for_village(vid)
	var band := _village_design_band(vid)
	var regions = item.get("shop_regions", null)
	if typeof(regions) == TYPE_ARRAY and regions.size() > 0:
		var ok_region := false
		for r in regions:
			if str(r) == region:
				ok_region = true
				break
		if not ok_region:
			return false
	var min_v := int(item.get("min_design_village", 0))
	if min_v > 0 and band < min_v:
		return false
	var max_v := int(item.get("max_design_village", 0))
	if max_v > 0 and band > max_v:
		return false
	var shop_world := str(item.get("shop_world", ""))
	if shop_world != "" and shop_world != world_id_for_village(vid):
		return false
	return true


func shop_items_by_category(category: String) -> Array:
	## Shop lists priced catalog rows filtered by current village region / design band.
	## Design DRAFT items keep price=null until economy is set.
	var out: Array = []
	var vid := current_village_town_id()
	for it in items_by_category(category):
		if not item_available_in_shop(it, vid):
			continue
		out.append(it)
	return out


func _load_socket_gems() -> void:
	var root: Dictionary = _read_json("res://data/design/socket_gems.json")
	socket_gold_cost = int(root.get("socket_gold_cost", 200))
	socket_gem_catalog.clear()
	for g in root.get("gems", []):
		if typeof(g) != TYPE_DICTIONARY:
			continue
		var gid := str(g.get("id", ""))
		if gid != "":
			socket_gem_catalog[gid] = g


func get_socket_gem(gem_id: String) -> Dictionary:
	var g = socket_gem_catalog.get(gem_id, {})
	return g if typeof(g) == TYPE_DICTIONARY else {}


func list_socket_gems() -> Array:
	var out: Array = []
	for gid in socket_gem_catalog.keys():
		out.append(socket_gem_catalog[gid])
	out.sort_custom(func(a, b): return str(a.get("name", "")) < str(b.get("name", "")))
	return out


func sockets_equal(a, b) -> bool:
	var aa: Array = a if typeof(a) == TYPE_ARRAY else []
	var bb: Array = b if typeof(b) == TYPE_ARRAY else []
	## All-empty arrays of different lengths still count as "no gems".
	var a_filled := false
	var b_filled := false
	for s in aa:
		if str(s) != "":
			a_filled = true
			break
	for s2 in bb:
		if str(s2) != "":
			b_filled = true
			break
	if not a_filled and not b_filled:
		return true
	if aa.size() != bb.size():
		return false
	for i in aa.size():
		if str(aa[i]) != str(bb[i]):
			return false
	return true


func sockets_signature(sockets) -> String:
	var arr: Array = sockets if typeof(sockets) == TYPE_ARRAY else []
	var parts: PackedStringArray = PackedStringArray()
	for s in arr:
		parts.append(str(s))
	return "|".join(parts)


func socket_slot_count(item_id: String, enhance: int = 0) -> int:
	var item := get_item(item_id)
	if item.is_empty():
		return 0
	var rarity := str(item.get("rarity", "common"))
	var slots := 0
	match rarity:
		"common":
			slots = 0
		"uncommon":
			slots = 1
		"rare":
			slots = 1
		"epic", "legendary", "mythic":
			slots = 2
		_:
			slots = 0
	if rarity == "rare" and enhance >= 7:
		slots = 2
	return slots


func ensure_socket_array(item_id: String, enhance: int, sockets: Array = []) -> Array:
	var need := socket_slot_count(item_id, enhance)
	var out: Array = []
	for i in need:
		if i < sockets.size():
			out.append(str(sockets[i]))
		else:
			out.append("")
	return out


func gem_effect_summary(gem_id: String, equip_slot: String) -> String:
	var gem := get_socket_gem(gem_id)
	if gem.is_empty():
		return ""
	var key := "weapon_effect" if equip_slot == "weapon" else "armor_effect"
	var fx = gem.get(key, {})
	if typeof(fx) != TYPE_DICTIONARY:
		return ""
	return str(fx.get("summary", ""))


func inventory_qty(item_id: String, enhance: int = -1, sockets = null) -> int:
	var total := 0
	for e in inventory:
		if str(e.get("id", "")) != item_id:
			continue
		if enhance >= 0 and int(e.get("enhance", 0)) != enhance:
			continue
		var esockets: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
		if sockets != null:
			if not sockets_equal(esockets, sockets):
				continue
		total += int(e.get("qty", 0))
	return total


func siege_catalog_ids() -> Array:
	var out: Array = []
	for it in catalog_items:
		if str(it.get("category", "")) == "siege":
			var iid := str(it.get("id", ""))
			if iid != "":
				out.append(iid)
	return out


func grant_starter_siege_weapons(qty: int = 3) -> void:
	## Give `qty` of each catalog siege weapon when the bag has none yet.
	## Skips if the player already owns any siege item (bought or leftover).
	if qty <= 0:
		return
	for iid in siege_catalog_ids():
		if inventory_qty(str(iid)) > 0:
			return
	for iid in siege_catalog_ids():
		add_item(str(iid), qty)


func grant_starter_basic_potions(qty: int = 3) -> void:
	## Basic healing / magic potions for siege and combat trays.
	## Skips when the bag already has either potion (shop buy or leftover).
	if qty <= 0:
		return
	if inventory_qty("potion_hp_s") > 0 or inventory_qty("potion_mp_s") > 0:
		return
	add_item("potion_hp_s", qty)
	add_item("potion_mp_s", qty)


func grant_starter_equipment() -> void:
	## One common piece per equip slot so the guild-member menu can equip immediately.
	## Skips when the bag already holds any equippable gear.
	for e in inventory:
		var it := get_item(str(e.get("id", "")))
		if str(it.get("slot", "")) != "":
			return
	## Enough for the starting party, plus one spare weapon so the equip menu has a free piece.
	add_item("sword_basic", 4)
	add_item("staff_oak", 3)
	add_item("armor_leather", 6)
	add_item("ring_copper", 6)
	## Dress the starting party only, and only while a free copy remains.
	for m in members:
		if not bool(m.get("in_party", false)):
			continue
		var eq: Dictionary = m.get("equipment", {})
		if typeof(eq) != TYPE_DICTIONARY:
			eq = {"weapon": "", "armor": "", "accessory": ""}
		var job := str(m.get("job", "dps"))
		var weapon_id := "staff_oak" if job in ["mage", "healer"] else "sword_basic"
		if str(_normalize_equip_entry(eq.get("weapon", "")).get("id", "")) == "" and available_equip_qty(weapon_id, 0) > 0:
			eq["weapon"] = {"id": weapon_id, "enhance": 0}
		if str(_normalize_equip_entry(eq.get("armor", "")).get("id", "")) == "" and available_equip_qty("armor_leather", 0) > 0:
			eq["armor"] = {"id": "armor_leather", "enhance": 0}
		if str(_normalize_equip_entry(eq.get("accessory", "")).get("id", "")) == "" and available_equip_qty("ring_copper", 0) > 0:
			eq["accessory"] = {"id": "ring_copper", "enhance": 0}
		m["equipment"] = eq
	reconcile_equipment_ownership()


func inventory_entries_for_slot(slot: String) -> Array:
	## Bag rows whose catalog slot matches weapon/armor/accessory.
	var out: Array = []
	if slot == "":
		return out
	for e in inventory:
		var iid := str(e.get("id", ""))
		var item := get_item(iid)
		if str(item.get("slot", "")) != slot:
			continue
		out.append({
			"id": iid,
			"enhance": int(e.get("enhance", 0)),
			"qty": int(e.get("qty", 0)),
			"item": item,
		})
	return out


func add_item(item_id: String, qty: int = 1, enhance: int = 0, sockets: Array = []) -> void:
	if qty <= 0:
		return
	var sock: Array = sockets.duplicate() if typeof(sockets) == TYPE_ARRAY else []
	for e in inventory:
		if str(e.get("id", "")) != item_id:
			continue
		if int(e.get("enhance", 0)) != enhance:
			continue
		var esockets: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
		if not sockets_equal(esockets, sock):
			continue
		e["qty"] = int(e.get("qty", 0)) + qty
		state_changed.emit()
		return
	var entry := {"id": item_id, "qty": qty, "enhance": enhance}
	if not sock.is_empty():
		entry["sockets"] = sock
	inventory.append(entry)
	state_changed.emit()


func remove_item(item_id: String, qty: int = 1, enhance: int = 0, sockets = null) -> bool:
	if qty <= 0:
		return true
	for e in inventory:
		if str(e.get("id", "")) != item_id:
			continue
		if int(e.get("enhance", 0)) != enhance:
			continue
		var esockets: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
		if sockets != null and not sockets_equal(esockets, sockets):
			continue
		# When sockets filter omitted, prefer empty-socket stacks for enhance/consume paths.
		if sockets == null and not esockets.is_empty():
			continue
		var have: int = int(e.get("qty", 0))
		if have < qty:
			return false
		e["qty"] = have - qty
		if int(e["qty"]) <= 0:
			inventory.erase(e)
		state_changed.emit()
		return true
	# Fallback: allow removing a socketed stack when no empty stack matched.
	if sockets == null:
		for e2 in inventory:
			if str(e2.get("id", "")) != item_id:
				continue
			if int(e2.get("enhance", 0)) != enhance:
				continue
			var have2: int = int(e2.get("qty", 0))
			if have2 < qty:
				return false
			e2["qty"] = have2 - qty
			if int(e2["qty"]) <= 0:
				inventory.erase(e2)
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
		emit_message(tr("GAME_THAT_ITEM_DOESNT_EXIST"), true)
		return false
	if not remove_item(item_id, qty, enhance):
		emit_message(tr("GAME_NOT_ENOUGH_ITEMS_TO_SELL"), true)
		return false
	var unit := sell_price_of(item_id)
	# Enhanced gear sells slightly higher.
	if enhance > 0:
		unit = int(round(float(unit) * (1.0 + 0.08 * float(enhance))))
	var gained: int = unit * qty
	add_gold(gained)
	reconcile_equipment_ownership()
	var enh_txt := (" +%d" % enhance) if enhance > 0 else ""
	emit_message(tr("GAME_SOLD_X_G") % I18n.a([item.get("name"), enh_txt, qty, gained]))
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


func enhance_item(item_id: String, current_enhance: int = 0, sockets: Array = []) -> Dictionary:
	## Returns {ok, success, new_enhance, sockets, message}. Mutates inventory/gold on attempt.
	var result := {"ok": false, "success": false, "new_enhance": current_enhance, "sockets": sockets, "message": ""}
	var item := get_item(item_id)
	if item.is_empty() or not can_enhance_item(item_id):
		result["message"] = tr("GAME_THIS_ITEM_CANT_BE_ENHANCED")
		emit_message(result["message"], true)
		return result
	if current_enhance >= enhance_max_level():
		result["message"] = tr("GAME_ALREADY_AT_THE_MAXIMUM_ENHANCEMENT")
		emit_message(result["message"], true)
		return result
	var sock_filter = sockets if not sockets.is_empty() else null
	if inventory_qty(item_id, current_enhance, sock_filter) <= 0:
		result["message"] = tr("GAME_YOU_DONT_OWN_THAT_GEAR")
		emit_message(result["message"], true)
		return result
	var gold_cost := enhance_gold_cost(current_enhance)
	if gold < gold_cost:
		result["message"] = tr("GAME_NOT_ENOUGH_GOLD")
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
			result["message"] = tr("GAME_NOT_ENOUGH_ENHANCEMENT_MATERIALS")
			emit_message(result["message"], true)
			return result
	# Capture sockets from the stack we are about to consume.
	var preserved: Array = sockets.duplicate()
	if preserved.is_empty():
		for e in inventory:
			if str(e.get("id", "")) == item_id and int(e.get("enhance", 0)) == current_enhance:
				var es: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
				preserved = es.duplicate()
				break
	# Consume costs first.
	if not spend_gold(gold_cost):
		result["message"] = tr("GAME_NOT_ENOUGH_GOLD")
		return result
	for m2 in mats:
		var mid2 := str(m2.get("id", ""))
		var need2: int = int(m2.get("qty", 1))
		if inventory_qty(mid2) < need2 and m2.has("alt_id"):
			mid2 = str(m2.get("alt_id"))
			need2 = int(m2.get("alt_qty", need2))
		remove_item(mid2, need2, 0)
	if not remove_item(item_id, 1, current_enhance, sock_filter):
		# rollback gold roughly
		gold += gold_cost
		result["message"] = tr("GAME_COULDNT_TAKE_THE_GEAR")
		emit_message(result["message"], true)
		state_changed.emit()
		return result
	var rate := enhance_success_rate(current_enhance)
	var roll := randi() % 100
	var success: bool = roll < rate
	var new_level := current_enhance
	var fail_rule := str(enhance_cfg().get("failure_rule", "keep"))
	var out_sock := ensure_socket_array(item_id, new_level if success else current_enhance, preserved)
	if success:
		new_level = current_enhance + 1
		out_sock = ensure_socket_array(item_id, new_level, preserved)
		add_item(item_id, 1, new_level, out_sock)
		result["ok"] = true
		result["success"] = true
		result["new_enhance"] = new_level
		result["sockets"] = out_sock
		result["message"] = tr("GAME_ENHANCED") % I18n.a([item.get("name"), current_enhance, new_level])
		emit_message(result["message"])
	else:
		match fail_rule:
			"destroy":
				result["message"] = tr("GAME_ENHANCEMENT_FAILED_THE_GEAR_WAS_DESTROYED") % I18n.a(item.get("name"))
				out_sock = []
			"downgrade":
				new_level = maxi(0, current_enhance - 1)
				out_sock = ensure_socket_array(item_id, new_level, preserved)
				add_item(item_id, 1, new_level, out_sock)
				result["message"] = tr("GAME_ENHANCEMENT_FAILED") % I18n.a([item.get("name"), current_enhance, new_level])
			_:
				new_level = current_enhance
				out_sock = ensure_socket_array(item_id, new_level, preserved)
				add_item(item_id, 1, new_level, out_sock)
				result["message"] = tr("GAME_ENHANCEMENT_FAILED_LEVEL_KEPT") % I18n.a([item.get("name"), new_level])
		result["ok"] = true
		result["success"] = false
		result["new_enhance"] = new_level
		result["sockets"] = out_sock
		emit_message(result["message"], true)
	# Keep equipped copies in sync if this stack was equipped.
	_sync_equipment_enhance(item_id, current_enhance, new_level if success or fail_rule != "destroy" else -1, out_sock)
	save_game()
	state_changed.emit()
	return result


func socket_gem_into_item(item_id: String, enhance: int, sockets: Array, gem_id: String, slot_index: int = 0) -> Dictionary:
	## Embed a special stone into an equipment socket. Replaces existing gem (destroyed).
	var result := {"ok": false, "sockets": sockets, "message": ""}
	var item := get_item(item_id)
	if item.is_empty() or not can_enhance_item(item_id):
		result["message"] = tr("GAME_THIS_GEAR_CANT_BE_SOCKETED")
		emit_message(result["message"], true)
		return result
	var gem := get_socket_gem(gem_id)
	if gem.is_empty():
		result["message"] = tr("GAME_UNKNOWN_GEM")
		emit_message(result["message"], true)
		return result
	var equip_slot := str(item.get("slot", ""))
	var allowed: Array = gem.get("allowed_slots", []) if typeof(gem.get("allowed_slots", [])) == TYPE_ARRAY else []
	if not allowed.is_empty() and not allowed.has(equip_slot):
		result["message"] = tr("GAME_GEMS_DONT_FIT_THIS_GEAR_SLOT")
		emit_message(result["message"], true)
		return result
	var need_slots := socket_slot_count(item_id, enhance)
	if need_slots <= 0:
		result["message"] = tr("GAME_THIS_GEAR_HAS_NO_GEM_SOCKETS")
		emit_message(result["message"], true)
		return result
	if slot_index < 0 or slot_index >= need_slots:
		result["message"] = tr("GAME_INVALID_SOCKET")
		emit_message(result["message"], true)
		return result
	var cur := ensure_socket_array(item_id, enhance, sockets)
	if bool(gem.get("unique", false)):
		for s in cur:
			if str(s) == gem_id:
				result["message"] = tr("GAME_ONLY_ONE_OF_THE_SAME_RARE")
				emit_message(result["message"], true)
				return result
	if inventory_qty(item_id, enhance, sockets if not sockets.is_empty() else cur) <= 0 \
			and inventory_qty(item_id, enhance, null) <= 0:
		result["message"] = tr("GAME_YOU_DONT_OWN_THAT_GEAR")
		emit_message(result["message"], true)
		return result
	if inventory_qty(gem_id) < 1:
		result["message"] = tr("GAME_NOT_ENOUGH_GEMS")
		emit_message(result["message"], true)
		return result
	if gold < socket_gold_cost:
		result["message"] = tr("GAME_NOT_ENOUGH_GOLD")
		emit_message(result["message"], true)
		return result
	if not spend_gold(socket_gold_cost):
		result["message"] = tr("GAME_NOT_ENOUGH_GOLD")
		return result
	if not remove_item(gem_id, 1, 0):
		gold += socket_gold_cost
		result["message"] = tr("GAME_COULDNT_TAKE_THE_GEM")
		emit_message(result["message"], true)
		state_changed.emit()
		return result
	var filter = sockets if not sockets.is_empty() else null
	if not remove_item(item_id, 1, enhance, filter):
		add_item(gem_id, 1)
		gold += socket_gold_cost
		result["message"] = tr("GAME_COULDNT_TAKE_THE_GEAR_2")
		emit_message(result["message"], true)
		state_changed.emit()
		return result
	cur[slot_index] = gem_id
	add_item(item_id, 1, enhance, cur)
	_sync_equipment_sockets(item_id, enhance, cur)
	var summary := gem_effect_summary(gem_id, equip_slot)
	result["ok"] = true
	result["sockets"] = cur
	result["message"] = tr("GAME_SOCKETED_WITH") % I18n.a([item.get("name"), gem.get("name"), summary])
	emit_message(result["message"])
	save_game()
	state_changed.emit()
	return result


func open_equipment_socket(item_id: String, enhance: int, sockets: Array = []) -> Dictionary:
	## Spend mithril to open 1 socket on common gear (0 → 1). MVP: rarity still gates count;
	## commons stay 0 unless we temporarily treat as uncommon via inventory flag — skipped.
	## Reserved for future. Currently returns guidance.
	var result := {"ok": false, "message": tr("GAME_COMMON_GEAR_HAS_NO_SOCKETS_USE")}
	emit_message(result["message"], true)
	return result


func _sync_equipment_enhance(item_id: String, from_enhance: int, to_enhance: int, sockets: Array = []) -> void:
	## Move at most the copies that actually changed level. One enhanced sword must not
	## rewrite every member who happens to wear the same +0 blade.
	if to_enhance < 0:
		reconcile_equipment_ownership()
		return
	var owned_from := inventory_qty(item_id, from_enhance)
	var worn_from := equipped_copy_count(item_id, from_enhance)
	var moves := maxi(0, worn_from - owned_from)
	if from_enhance == to_enhance:
		moves = 0
	var ordered: Array = []
	for m in members:
		if typeof(m) == TYPE_DICTIONARY and bool(m.get("in_party", false)):
			ordered.append(m)
	for m2 in members:
		if typeof(m2) == TYPE_DICTIONARY and not bool(m2.get("in_party", false)):
			ordered.append(m2)
	for m3 in ordered:
		if moves <= 0:
			break
		var eq: Dictionary = m3.get("equipment", {}) if typeof(m3.get("equipment", {})) == TYPE_DICTIONARY else {}
		var changed := false
		for slot in ["weapon", "armor", "accessory"]:
			if moves <= 0:
				break
			var entry := _normalize_equip_entry(eq.get(slot, ""))
			if str(entry.get("id", "")) == item_id and int(entry.get("enhance", 0)) == from_enhance:
				eq[slot] = {"id": item_id, "enhance": to_enhance, "sockets": sockets}
				moves -= 1
				changed = true
		if changed:
			m3["equipment"] = eq
	reconcile_equipment_ownership()


func _sync_equipment_sockets(item_id: String, enhance: int, sockets: Array) -> void:
	for m in members:
		var eq: Dictionary = m.get("equipment", {})
		for slot in eq.keys():
			var entry = _normalize_equip_entry(eq[slot])
			if entry.get("id") == item_id and int(entry.get("enhance", 0)) == enhance:
				eq[slot] = {"id": item_id, "enhance": enhance, "sockets": sockets}
		m["equipment"] = eq


func _normalize_equip_entry(raw) -> Dictionary:
	if typeof(raw) == TYPE_DICTIONARY:
		var socks: Array = []
		if typeof(raw.get("sockets", null)) == TYPE_ARRAY:
			for s in raw.get("sockets", []):
				socks.append(str(s))
		return {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0)), "sockets": socks}
	var sid := str(raw) if raw != null else ""
	return {"id": sid, "enhance": 0, "sockets": []}


func spend_gold(amount: int) -> bool:
	if gold < amount:
		emit_message(tr("GAME_NOT_ENOUGH_GOLD"), true)
		return false
	gold -= amount
	_notify_duty_state_changed()
	return true


## Treatment is never refused: short of gold, the guild goes into debt. spend_gold() refuses everything else until then.
func _pay_infirmary(amount: int) -> void:
	gold -= amount
	_notify_duty_state_changed()


func add_gold(amount: int) -> void:
	gold += amount
	state_changed.emit()


## Fame the tutorial lends for recruiting. Never saved, and gone when the tutorial ends.
var tutorial_fame: int = 0


func fame_now() -> int:
	return reputation + tutorial_fame


func set_tutorial_fame(amount: int) -> void:
	if tutorial_fame != amount:
		tutorial_fame = amount
		state_changed.emit()


func can_recruit(adv_id: String) -> bool:
	if recruited_ids.has(adv_id) or not get_member_by_id(adv_id).is_empty():
		return false
	var adv := get_adventurer_by_id(adv_id)
	if adv.is_empty():
		return false
	return fame_now() >= adventurer_req_reputation(adv)


func get_adventurer_by_id(adv_id: String) -> Dictionary:
	if dismissed_members.has(adv_id):
		return _dismissed_adventurer(adv_id)
	for adv in adventurer_pool:
		if typeof(adv) == TYPE_DICTIONARY and str(adv.get("id", "")) == adv_id:
			return adv
	return {}


## Village ceiling is `req_reputation` (starting fame + one clear of each mission type).
## Lower-CP scouts need less fame: down to starting reputation in the first village,
## and down to the previous village ceiling later, so later towns stay gated.
func adventurer_req_reputation(adv: Dictionary) -> int:
	var base := int(adv.get("req_reputation", 0))
	if base <= 0 or adv.is_empty():
		return base
	var floor_rep := _village_reputation_floor(base)
	var bounds := _village_scout_cp_bounds(str(adv.get("village_id", "")))
	var lo := int(bounds.get("min", 0))
	var hi := int(bounds.get("max", 0))
	if hi <= lo:
		return base
	var cp := get_member_combat_power_value(adv)
	var t := clampf(float(cp - lo) / float(hi - lo), 0.0, 1.0)
	return int(round(float(floor_rep) + t * float(base - floor_rep)))


func _village_reputation_floor(ceiling: int) -> int:
	var floor_rep := int(balance.get("starting_reputation", 10))
	for other in adventurer_pool:
		if typeof(other) != TYPE_DICTIONARY:
			continue
		var req := int(other.get("req_reputation", 0))
		if req > floor_rep and req < ceiling:
			floor_rep = req
	return mini(ceiling, floor_rep)


func _village_scout_cp_bounds(village_id: String) -> Dictionary:
	var vid := village_id if village_id != "" else "elderwood"
	var lo := 0
	var hi := 0
	var found := false
	for other in adventurer_pool:
		if typeof(other) != TYPE_DICTIONARY:
			continue
		var other_vid := str(other.get("village_id", ""))
		if other_vid == "":
			other_vid = "elderwood"
		if other_vid != vid:
			continue
		var cp := get_member_combat_power_value(other)
		if not found:
			lo = cp
			hi = cp
			found = true
		else:
			lo = mini(lo, cp)
			hi = maxi(hi, cp)
	return {"min": lo, "max": hi}


func recruit_adventurer(adv: Dictionary) -> bool:
	var adv_id: String = str(adv.get("id", ""))
	if recruited_ids.has(adv_id) or not get_member_by_id(adv_id).is_empty():
		emit_message(tr("GAME_YOU_ALREADY_RECRUITED_THIS_ADVENTURER"), true)
		return false
	if members.size() >= int(balance.get("max_members", 50)):
		emit_message(tr("GAME_THE_GUILD_IS_FULL"), true)
		return false
	if dismissed_members.has(adv_id):
		adv = _dismissed_adventurer(adv_id)
	elif bool(adv.get("dismissed", false)):
		emit_message(tr("GAME_COULDNT_FIND_THAT_ADVENTURER_TO_REHIRE"), true)
		return false
	var need_rep := adventurer_req_reputation(adv)
	if fame_now() < need_rep:
		emit_message(tr("GAME_NOT_ENOUGH_FAME_NEED_HAVE") % [need_rep, fame_now()], true)
		return false
	if dismissed_members.has(adv_id):
		var restored: Dictionary = (dismissed_members[adv_id] as Dictionary).duplicate(true)
		restored["in_party"] = false
		restored["equipment"] = {"weapon": "", "armor": "", "accessory": ""}
		## Update the roster before spending, because spending notifies listeners.
		var rehire_fee := int(adv.get("contract", 0))
		if gold < rehire_fee:
			emit_message(tr("GAME_NOT_ENOUGH_GOLD"), true)
			return false
		gold -= rehire_fee
		dismissed_members.erase(adv_id)
		members.append(restored)
		recruited_ids.append(adv_id)
		ensure_open_party_slot()
		emit_message(tr("GAME_IS_BACK_IN_THE_GUILD") % I18n.a(str(restored.get("name", adv_id))))
		save_game()
		state_changed.emit()
		return true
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
	_apply_job_core_skills(m)
	var portrait := str(adv.get("portrait", ""))
	if portrait != "":
		m["portrait"] = portrait
	LookCatalogScript.apply(m)
	m["upkeep"] = int(adv.get("upkeep", 40))
	m["in_party"] = false
	## Grade is fixed at recruit (design v1.2); training/level-up must not change it.
	m["grade"] = grade
	members.append(m)
	recruited_ids.append(adv_id)
	ensure_open_party_slot()
	emit_message(tr("GAME_JOINED_THE_GUILD") % I18n.a(m["name"]))
	save_game()
	state_changed.emit()
	return true


func buy_item(item_id: String, qty: int = 1) -> bool:
	var item := get_item(item_id)
	if item.is_empty():
		emit_message(tr("GAME_THAT_ITEM_DOESNT_EXIST"), true)
		return false
	## Design v1.2: prices undecided → do not invent; refuse buy when price is null/missing.
	if item.get("price", null) == null:
		emit_message(tr("GAME_THIS_ITEM_HAS_NO_PRICE_YET"), true)
		return false
	if not item_available_in_shop(item):
		emit_message(tr("GAME_THIS_TOWNS_SHOP_DOESNT_CARRY_THAT"), true)
		return false
	var price: int = int(item.get("price", 0)) * qty
	if not spend_gold(price):
		return false
	add_item(item_id, qty)
	emit_message(tr("GAME_BOUGHT_X_G") % I18n.a([item.get("name"), qty, price]))
	save_game()
	return true


func equipped_copy_count(item_id: String, enhance: int = 0, except_member_id: String = "") -> int:
	## How many members currently wear this item at this enhance level.
	var worn := 0
	for m in members:
		if except_member_id != "" and str(m.get("id", "")) == except_member_id:
			continue
		var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			var entry := _normalize_equip_entry(eq.get(slot, ""))
			if str(entry.get("id", "")) == item_id and int(entry.get("enhance", 0)) == enhance:
				worn += 1
	return worn


func available_equip_qty(item_id: String, enhance: int = 0) -> int:
	## Copies still free to equip. Worn gear stays in the bag count, so subtract wearers.
	return maxi(0, inventory_qty(item_id, enhance) - equipped_copy_count(item_id, enhance))


func reconcile_equipment_ownership() -> void:
	## Old saves could put one copy on many members. Keep party wearers first, then unequip extras.
	var ordered: Array = []
	for m in members:
		if typeof(m) == TYPE_DICTIONARY and bool(m.get("in_party", false)):
			ordered.append(m)
	for m2 in members:
		if typeof(m2) == TYPE_DICTIONARY and not bool(m2.get("in_party", false)):
			ordered.append(m2)
	var kept := {}
	for m3 in ordered:
		var eq: Dictionary = m3.get("equipment", {}) if typeof(m3.get("equipment", {})) == TYPE_DICTIONARY else {}
		for slot in ["weapon", "armor", "accessory"]:
			var entry := _normalize_equip_entry(eq.get(slot, ""))
			var iid := str(entry.get("id", ""))
			if iid == "":
				eq[slot] = ""
				continue
			var enh := int(entry.get("enhance", 0))
			var key := "%s#%d" % [iid, enh]
			var owned := inventory_qty(iid, enh)
			var used := int(kept.get(key, 0))
			if used >= owned:
				eq[slot] = ""
			else:
				kept[key] = used + 1
				eq[slot] = entry
		m3["equipment"] = eq


## Empty when the member's level is high enough for the item.
func equip_level_block_reason(member_id: String, item_id: String) -> String:
	var need := int(get_item(item_id).get("req_level", 0))
	if int(get_member_by_id(member_id).get("level", 1)) >= need:
		return ""
	return tr("GAME_REQUIRES_LEVEL") % need


func equip_item(member_id: String, item_id: String, enhance: int = 0, sockets: Array = []) -> bool:
	var item := get_item(item_id)
	var slot: String = str(item.get("slot", ""))
	if slot == "":
		emit_message(tr("GAME_THIS_ITEM_CANT_BE_EQUIPPED"), true)
		return false
	var sock := ensure_socket_array(item_id, enhance, sockets)
	var filter = sock if not sock.is_empty() and sockets_signature(sock) != "" else null
	# Prefer exact socket match; fall back to any stack of this enhance.
	if inventory_qty(item_id, enhance, filter if filter != null else sockets) <= 0 \
			and inventory_qty(item_id, enhance) <= 0:
		emit_message(tr("GAME_YOU_DONT_OWN_THAT_GEAR"), true)
		return false
	var wearer := get_member_by_id(member_id)
	if wearer.is_empty():
		emit_message(tr("GAME_MEMBER_NOT_FOUND"), true)
		return false
	var worn_here := _normalize_equip_entry(
		(wearer.get("equipment", {}) as Dictionary).get(slot, "") if typeof(wearer.get("equipment", {})) == TYPE_DICTIONARY else ""
	)
	var already := str(worn_here.get("id", "")) == item_id and int(worn_here.get("enhance", 0)) == enhance
	## Gear already worn (older saves) stays. Only new equips are checked.
	var level_block := equip_level_block_reason(member_id, item_id)
	if not already and level_block != "":
		emit_message(level_block, true)
		return false
	if not already and available_equip_qty(item_id, enhance) <= 0:
		emit_message(tr("GAME_NO_LEFT_OTHER_MEMBERS_ARE_WEARING") % I18n.a(str(item.get("name", item_id))), true)
		return false
	# Pull sockets from inventory if caller passed empty.
	if sockets.is_empty():
		for e in inventory:
			if str(e.get("id", "")) == item_id and int(e.get("enhance", 0)) == enhance:
				var es: Array = e.get("sockets", []) if typeof(e.get("sockets", [])) == TYPE_ARRAY else []
				sock = ensure_socket_array(item_id, enhance, es)
				break
	for m in members:
		if m.get("id") == member_id:
			if typeof(m.get("equipment", null)) != TYPE_DICTIONARY:
				m["equipment"] = {"weapon": "", "armor": "", "accessory": ""}
			m["equipment"][slot] = {"id": item_id, "enhance": enhance, "sockets": sock}
			var enh := (" +%d" % enhance) if enhance > 0 else ""
			emit_message(tr("GAME_EQUIPPED") % I18n.a([m.get("name"), item.get("name"), enh]))
			var audio := get_node_or_null("/root/AudioManager")
			if audio and audio.has_method("play_equip"):
				audio.play_equip()
			state_changed.emit()
			save_game()
			return true
	emit_message(tr("GAME_MEMBER_NOT_FOUND"), true)
	return false


func train_member(_member_id: String) -> bool:
	emit_message(tr("GAME_ONLY_WHOLE_PARTIES_CAN_TRAIN_AT"), true)
	return false


func training_gold_cost_per_member() -> int:
	return maxi(1, int(balance.get("train_gold_cost", 300)))


func training_duration_min() -> int:
	return maxi(1, int(balance.get("train_duration_min", DUTY_MINUTES.get("train", 480))))


func party_training_cost(party_id: String) -> int:
	return training_gold_cost_per_member() * get_guild_party(party_id).size()


## Highest level training can reach in a village: a share of the next opponents' average level.
func training_level_cap(village_id: String = "") -> int:
	var foe := _next_fight_level(village_id)
	return maxi(1, int(round(float(foe * int(balance.get("train_cap_percent", 70))) / 100.0)))


## Average opponent level of the next village's guild war, or of the last castle siege after the last village.
func _next_fight_level(village_id: String) -> int:
	var vid := village_id if village_id != "" else current_village_town_id()
	var link := get_village_boss_link(vid)
	var castle := str(link.get("castle_id", ""))
	if castle == "":
		return max_member_level()
	var design := int(link.get("design_village", 0))
	for other in list_village_boss_links():
		if int(other.get("design_village", 0)) == design + 1:
			return GuildwarSetupScript.opponent_level(self, str(other.get("village_id", "")))
	var foes: Array = get_occupying_members(castle)
	foes.append(get_occupying_lord(castle))
	var total := 0
	for foe in foes:
		total += int(foe.get("level", 1))
	return int(round(float(total) / float(foes.size())))


## True when nobody in the party can gain training EXP in this village any more.
func is_party_training_capped(party_id: String, village_id: String = "") -> bool:
	var ids := get_guild_party(party_id)
	var cap := training_level_cap(village_id)
	for mid in ids:
		if int(get_member_by_id(str(mid)).get("level", 1)) < cap:
			return false
	return not ids.is_empty()


## The training ground holds one party at a time. "" when it is free.
func party_in_training() -> String:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) == TYPE_DICTIONARY and is_party_training(str(party.get("id", ""))):
			return str(party.get("id", ""))
	return ""


## Why the training ground cannot take this party now. "" when it can.
func training_block_reason(party_id: String, village_id: String = "") -> String:
	var pid := resolve_party_id(party_id)
	if is_party_training_capped(pid, village_id):
		return tr("COMMON_TRAINING_CAPPED")
	var user := party_in_training()
	if user != "" and user != pid:
		return tr("COMMON_TRAINING_BUSY") % I18n.a(guild_party_label(user))
	return ""


func _refuse_training(party_id: String, village_id: String = "") -> bool:
	var reason := training_block_reason(party_id, village_id)
	if reason != "":
		emit_message("%s: %s" % I18n.a([guild_party_label(party_id), reason]), true)
	return reason != ""


func is_party_training(party_id: String) -> bool:
	_ensure_guild_parties()
	var party := _party_by_id(resolve_party_id(party_id))
	if party.is_empty():
		return false
	if str(party.get("train_status", "")) == "running":
		return true
	return str(party.get("duty", "")) == "train" and str(party.get("duty_status", "")) == "running"


func party_training_total_min(party_id: String) -> int:
	var party := _party_by_id(resolve_party_id(party_id))
	if party.is_empty() or not is_party_training(party_id):
		return training_duration_min()
	if str(party.get("train_status", "")) == "running":
		return maxi(1, int(party.get("train_total_min", training_duration_min())))
	return maxi(1, int(party.get("duty_total_min", training_duration_min())))


func party_training_left_min(party_id: String) -> int:
	var party := _party_by_id(resolve_party_id(party_id))
	if party.is_empty() or not is_party_training(party_id):
		return 0
	if str(party.get("train_status", "")) == "running":
		return maxi(0, int(party.get("train_left_min", 0)))
	return maxi(0, int(party.get("duty_left_min", 0)))


func party_training_elapsed_min(party_id: String) -> int:
	if not is_party_training(party_id):
		return 0
	var total := party_training_total_min(party_id)
	var left := party_training_left_min(party_id)
	return clampi(total - left, 0, total)


func party_training_time_text(party_id: String) -> String:
	if not is_party_training(party_id):
		return ""
	return tr("GAME_TOTAL_ELAPSED_LEFT") % I18n.a([
		_format_game_minutes(party_training_total_min(party_id)),
		_format_game_minutes(party_training_elapsed_min(party_id)),
		_format_game_minutes(party_training_left_min(party_id)),
	])


func start_party_training(party_id: String) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if is_party_training(pid):
		emit_message(tr("GAME_IS_ALREADY_TRAINING") % I18n.a(guild_party_label(pid)), true)
		return false
	if str(party.get("duty_status", "")) == "running":
		emit_message(tr("GAME_IS_ON_DUTY_AND_CANT_TRAIN") % I18n.a(guild_party_label(pid)), true)
		return false
	if is_mine_party(pid):
		emit_message(tr("GAME_IS_AT_THE_MINE_AND_CANT") % I18n.a(guild_party_label(pid)), true)
		return false
	var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
	if ids.is_empty():
		emit_message(tr("GAME_AN_EMPTY_PARTY_CANT_TRAIN"), true)
		return false
	if _party_has_injured(ids):
		emit_message(tr("GAME_A_PARTY_WITH_INJURED_MEMBERS_CANT"), true)
		return false
	if _refuse_training(pid):
		return false
	var cost := party_training_cost(pid)
	if not spend_gold(cost):
		return false
	var duration := training_duration_min()
	party["train_status"] = "running"
	party["train_village"] = current_village_town_id()
	party["train_total_min"] = duration
	party["train_left_min"] = duration
	save_game()
	state_changed.emit()
	emit_message(tr("GAME_STARTED_TRAINING_COST_G_TIME") % I18n.a([
		guild_party_label(pid), cost, _format_game_minutes(duration)
	]))
	return true


## One finished training: a share of the current level's requirement, never past the level cap.
## Returns the EXP given.
func _train_member_once(m: Dictionary, cap: int) -> int:
	if m.is_empty():
		return 0
	var level := int(m.get("level", 1))
	if level >= mini(cap, max_member_level()):
		return 0
	var pay := maxi(1, int(round(float(exp_to_next_level(level)) * float(balance.get("train_exp_level_frac", 0.8)))))
	if level + 1 >= cap:
		pay = mini(pay, maxi(1, exp_to_next_level(level) - int(m.get("exp", 0))))
	_apply_member_exp(m, pay)
	return pay


func _complete_party_training(party: Dictionary) -> void:
	var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
	var cap := training_level_cap(str(party.get("train_village", "")))
	var trained := 0
	var leveled := 0
	for mid in ids:
		var m := get_member_by_id(str(mid))
		if m.is_empty():
			continue
		if bool(m.get("injured", false)):
			continue
		var level := int(m.get("level", 1))
		if _train_member_once(m, cap) > 0:
			trained += 1
		if int(m.get("level", 1)) > level:
			leveled += 1
	party["train_status"] = "idle"
	party["train_left_min"] = 0
	emit_message(tr("GAME_FINISHED_TRAINING_MEMBERS_LEVELED_UP") % I18n.a([
		guild_party_label(str(party.get("id", ""))), trained, leveled
	]))
	save_game()


func _tick_party_training() -> void:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		if str(party.get("train_status", "")) != "running":
			continue
		party["train_left_min"] = int(party.get("train_left_min", 0)) - 1
		if int(party["train_left_min"]) <= 0:
			_complete_party_training(party)


func _finish_loaded_party_training() -> void:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		if str(party.get("train_status", "")) == "running" and int(party.get("train_left_min", 0)) <= 0:
			_complete_party_training(party)


func heal_gold_cost() -> int:
	return maxi(1, int(balance.get("heal_gold_cost", 80)))


func list_injured_members() -> Array:
	var out: Array = []
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if bool(m.get("injured", false)):
			out.append(m)
	return out


func injured_count() -> int:
	return list_injured_members().size()


func heal_all_gold_cost() -> int:
	return injured_count() * heal_gold_cost()


func mark_member_injured(member_id: String, quiet: bool = false) -> bool:
	if member_id == "":
		return false
	for m in members:
		if str(m.get("id", "")) != member_id:
			continue
		if bool(m.get("injured", false)):
			return false
		m["injured"] = true
		if not quiet:
			emit_message(tr("GAME_WAS_INJURED") % I18n.a(str(m.get("name", member_id))))
			state_changed.emit()
			save_game()
		return true
	return false


## Back on its feet in the middle of an expedition (lord skill). The battle saves later.
func clear_member_injured(member_id: String) -> void:
	var m := get_member_by_id(member_id)
	if not m.is_empty():
		m["injured"] = false


## Batch-mark injured (combat/siege defeat). One save + summary message.
func mark_members_injured(member_ids: Array, reason: String = "") -> int:
	var marked: Array[String] = []
	var seen: Dictionary = {}
	for raw in member_ids:
		var mid := str(raw)
		if mid == "" or seen.has(mid):
			continue
		seen[mid] = true
		if mark_member_injured(mid, true):
			var m := get_member_by_id(mid)
			marked.append(str(m.get("name", mid)))
	return _report_injured(marked, reason)


## Same message for members already marked while the battle ran.
func report_members_injured(member_ids: Array, reason: String = "") -> int:
	var names: Array[String] = []
	for mid in member_ids:
		names.append(str(get_member_by_id(str(mid)).get("name", mid)))
	return _report_injured(names, reason)


func _report_injured(marked: Array[String], reason: String) -> int:
	if marked.is_empty():
		return 0
	var msg := tr("GAME_INJURED_TREAT_THEM_AT_THE_INFIRMARY") % [I18n.join(", ", marked)]
	if reason != "":
		msg = "%s · %s" % I18n.a([reason, msg])
	emit_message(msg)
	state_changed.emit()
	save_game()
	return marked.size()


func heal_member(member_id: String) -> bool:
	var cost: int = heal_gold_cost()
	for m in members:
		if m.get("id") == member_id:
			if not m.get("injured", false):
				emit_message(tr("GAME_NO_TREATMENT_NEEDED"), true)
				return false
			_pay_infirmary(cost)
			m["injured"] = false
			emit_message(tr("GAME_RECOVERED_G") % I18n.a([m["name"], cost]))
			save_game()
			state_changed.emit()
			return true
	emit_message(tr("GAME_MEMBER_NOT_FOUND"), true)
	return false


func heal_all_injured() -> bool:
	var injured := list_injured_members()
	if injured.is_empty():
		emit_message(tr("GAME_NO_INJURED_MEMBERS_TO_TREAT"), true)
		return false
	var cost := injured.size() * heal_gold_cost()
	_pay_infirmary(cost)
	var names: Array[String] = []
	for m in injured:
		m["injured"] = false
		names.append(str(m.get("name", m.get("id", ""))))
	emit_message(tr("GAME_EVERYONE_RECOVERED_G") % [I18n.join(", ", names), cost])
	save_game()
	state_changed.emit()
	return true


func mission_max_clears() -> int:
	return clampi(int(quest_file.get("max_clears_per_village", 5)), 1, 99)


func mission_clear_count(quest_id: String, village_id: String = "") -> int:
	var aq := get_active_quest(quest_id, village_id)
	if aq.is_empty():
		return 0
	return clampi(int(aq.get("clear_count", 0)), 0, mission_max_clears())


func can_replay_mission(quest_id: String, village_id: String = "") -> bool:
	var aq := get_active_quest(quest_id, village_id)
	if aq.is_empty():
		return false
	if str(aq.get("status", "")) != "completed":
		return false
	return int(aq.get("clear_count", 0)) < mission_max_clears()


func accept_quest(quest_id: String) -> bool:
	var vid := current_village_town_id()
	if vid == "":
		vid = "elderwood"
	var existing := get_active_quest(quest_id, vid)
	if not existing.is_empty():
		if can_replay_mission(quest_id, vid):
			return restart_mission(quest_id, vid)
		emit_message(tr("GAME_YOU_ALREADY_ACCEPTED_THIS_QUEST_IN") % I18n.a(vid), true)
		return false
	for q in quest_catalog:
		if q.get("id") == quest_id:
			var aq: Dictionary = localize_quest_for_village(q, vid)
			aq["status"] = "active"
			aq["village_id"] = vid
			aq["instance_key"] = "%s::%s" % [vid, quest_id]
			aq["clear_count"] = 0
			aq["mission_run"] = _build_mission_run(aq, 0)
			_village_quest_list(vid).append(aq)
			_sync_active_quests_flat()
			emit_message(tr("GAME_QUEST_ACCEPTED_MISSION_MAP_READY_7") % I18n.a([
				aq.get("name"),
				vid,
				int(aq.get("mission_run", {}).get("enemy_level", 1)),
			]))
			state_changed.emit()
			save_game()
			return true
	emit_message(tr("GAME_QUEST_NOT_FOUND"), true)
	return false


## Re-open a completed mission after map reset (level already bumped for next run).
func restart_mission(quest_id: String, village_id: String = "") -> bool:
	var vid := village_id if village_id != "" else current_village_town_id()
	if vid == "":
		vid = "elderwood"
	var aq := get_active_quest(quest_id, vid)
	if aq.is_empty():
		emit_message(tr("GAME_YOU_HAVENT_COMPLETED_THAT_QUEST_IN"), true)
		return false
	var clears := int(aq.get("clear_count", 0))
	var max_c := mission_max_clears()
	if clears >= max_c:
		emit_message(tr("GAME_EACH_MISSION_CAN_BE_DONE_AT") % max_c, true)
		return false
	if str(aq.get("status", "")) != "completed":
		emit_message(tr("GAME_YOU_HAVENT_COMPLETED_THIS_MISSION_YET"), true)
		return false
	var run = aq.get("mission_run", {})
	if typeof(run) != TYPE_DICTIONARY or run.is_empty() or bool(run.get("completed", false)):
		run = _build_mission_run(aq, clears)
	aq["mission_run"] = run
	aq["status"] = "active"
	_write_active_quest(aq)
	emit_message(tr("GAME_MISSION_RETRY_ENEMY_LV") % I18n.a([
		aq.get("name"),
		int(run.get("enemy_level", 1)),
		clears + 1,
		max_c,
	]))
	state_changed.emit()
	save_game()
	return true


func get_quest_def(quest_id: String) -> Dictionary:
	for q in quest_catalog:
		if str(q.get("id", "")) == quest_id:
			return q
	return {}


## Catalog row localized for the current (or given) village — especially 퇴치 names/pools.
func localize_quest_for_village(quest_def: Dictionary, village_id: String = "") -> Dictionary:
	var vid := village_id if village_id != "" else current_village_town_id()
	var out: Dictionary = quest_def.duplicate(true)
	out["village_id"] = vid
	out["instance_key"] = "%s::%s" % [vid, str(out.get("id", ""))]
	if not bool(out.get("uses_village_exterminate", false)):
		return out
	var row: Dictionary = get_village_exterminate(vid)
	if row.is_empty():
		return out
	out["name"] = str(row.get("name", out.get("name", "지역 퇴치")))
	out["desc"] = str(row.get("desc", out.get("desc", "")))
	out["pool_bias"] = row.get("primary", []).duplicate()
	out["exterminate_region"] = str(row.get("region", ""))
	return out


func get_village_exterminate(village_id: String = "") -> Dictionary:
	var vid := village_id if village_id != "" else current_village_town_id()
	var table = quest_file.get("village_exterminate", {})
	if typeof(table) != TYPE_DICTIONARY:
		return {}
	var row = table.get(vid, {})
	return row if typeof(row) == TYPE_DICTIONARY else {}


func _quest_village_id(aq: Dictionary) -> String:
	var v := str(aq.get("village_id", ""))
	if v != "":
		return v
	var key := str(aq.get("instance_key", ""))
	if key.find("::") >= 0:
		return key.get_slice("::", 0)
	var run = aq.get("mission_run", {})
	if typeof(run) == TYPE_DICTIONARY:
		v = str(run.get("village_id", ""))
		if v != "":
			return v
	return ""


func _village_quest_list(village_id: String) -> Array:
	var vid := village_id if village_id != "" else "elderwood"
	if not village_quests.has(vid) or typeof(village_quests[vid]) != TYPE_ARRAY:
		village_quests[vid] = []
	return village_quests[vid]


func _sync_active_quests_flat() -> void:
	## Rebuild flat active_quests from village_quests (save / legacy readers).
	var flat: Array = []
	for vid in village_quests.keys():
		var rows = village_quests[vid]
		if typeof(rows) != TYPE_ARRAY:
			continue
		for q in rows:
			if typeof(q) == TYPE_DICTIONARY:
				flat.append(q)
	active_quests = flat


func _migrate_quests_into_village_map(raw: Array) -> void:
	village_quests = {}
	for q in raw:
		if typeof(q) != TYPE_DICTIONARY:
			continue
		var aq: Dictionary = (q as Dictionary).duplicate(true)
		var vid := _quest_village_id(aq)
		if vid == "":
			vid = "elderwood"
		aq["village_id"] = vid
		aq["instance_key"] = "%s::%s" % [vid, str(aq.get("id", ""))]
		var run = aq.get("mission_run", {})
		if typeof(run) == TYPE_DICTIONARY:
			run["village_id"] = vid
			aq["mission_run"] = run
		_village_quest_list(vid).append(aq)
	_sync_active_quests_flat()


## Active/completed quest instance for a catalog id in one village (independent progress).
func get_active_quest(quest_id: String, village_id: String = "") -> Dictionary:
	var vid := village_id
	if vid == "":
		if quest_id != "" and quest_id == active_mission_quest_id and active_mission_village_id != "":
			vid = active_mission_village_id
		else:
			vid = current_village_town_id()
	if vid == "":
		vid = "elderwood"
	for q in _village_quest_list(vid):
		if typeof(q) != TYPE_DICTIONARY:
			continue
		if str(q.get("id", "")) == quest_id:
			return q
	return {}


func count_village_quests(village_id: String = "", only_active: bool = true) -> int:
	var vid := village_id if village_id != "" else current_village_town_id()
	var n := 0
	for q in _village_quest_list(vid):
		if typeof(q) != TYPE_DICTIONARY:
			continue
		if only_active and str(q.get("status", "")) == "completed":
			continue
		n += 1
	return n


func count_other_village_quests(village_id: String = "") -> int:
	var vid := village_id if village_id != "" else current_village_town_id()
	var n := 0
	for other in village_quests.keys():
		if str(other) == vid:
			continue
		n += count_village_quests(str(other), true)
	return n


func get_mission_run(quest_id: String, village_id: String = "") -> Dictionary:
	var aq := get_active_quest(quest_id, village_id)
	var run = aq.get("mission_run", {})
	return run if typeof(run) == TYPE_DICTIONARY else {}


func mission_tile_count() -> int:
	return int(quest_file.get("tile_count", 7))


func _village_design_band(village_id: String = "") -> int:
	var vid := village_id if village_id != "" else current_village_town_id()
	var link := get_village_boss_link(vid)
	return clampi(int(link.get("design_village", 1)), 1, DESIGN_VILLAGE_MAX)


func _band_table_value(table_key: String, band: int, fallback: float) -> float:
	var table = quest_file.get(table_key, {})
	if typeof(table) != TYPE_DICTIONARY:
		return fallback
	if table.has(str(band)):
		return float(table[str(band)])
	return fallback


func mission_enemy_level_for(quest_def: Dictionary, village_id: String = "") -> int:
	## Quest rank (difficulty 1→4) ramps level inside the village hunt rec range.
	var vid := village_id if village_id != "" else current_village_town_id()
	var link := get_village_boss_link(vid)
	var hunt := get_hunt_def(str(link.get("hunt_id", "")))
	var lo := int(hunt.get("rec_level", 1))
	var hi := int(hunt.get("rec_level_max", lo))
	if hi < lo:
		hi = lo
	var diff := clampi(int(quest_def.get("difficulty", 1)), 1, 4)
	var t := _band_table_value("quest_level_t_by_difficulty", diff, float(diff - 1) / 3.0)
	t = clampf(t, 0.0, 1.0)
	return clampi(int(round(float(lo) + float(hi - lo) * t)), 1, max_member_level())


## Trash fights start at 3 and rise to 10 on the last trash tile. Boss tile uses minions.
func mission_enemy_count_for_tile(tile_index: int, tile_count: int = -1, boss_tile: bool = false) -> int:
	var tiles := tile_count if tile_count > 0 else mission_tile_count()
	if boss_tile or tile_index >= tiles:
		return clampi(int(quest_file.get("mission_boss_minions", 3)), 0, 10)
	var start_n := clampi(int(quest_file.get("mission_enemy_count_start", 3)), 1, 10)
	var max_n := clampi(int(quest_file.get("mission_enemy_count_max", 10)), start_n, 10)
	var last_trash := maxi(1, tiles - 1)
	if last_trash <= 1:
		return start_n
	var t := float(clampi(tile_index, 1, last_trash) - 1) / float(last_trash - 1)
	return clampi(int(round(float(start_n) + t * float(max_n - start_n))), start_n, max_n)


func _mission_roll_enemies(pool: Array, count: int) -> Array:
	var enemies: Array = []
	for _k in range(maxi(count, 0)):
		if pool.is_empty():
			enemies.append("slime")
		else:
			enemies.append(str(pool[randi() % pool.size()]))
	return enemies


## First clear stays normal. Later replays mix enhanced, then elite, on later tiles.
func mission_replay_mob_tier(level_bonus: int, tile: int, slot: int, pack_size: int) -> String:
	var bonus := clampi(level_bonus, 0, 8)
	if bonus <= 0 or pack_size <= 0:
		return "normal"
	var from_end := pack_size - 1 - clampi(slot, 0, pack_size - 1)
	if bonus >= 4 and tile >= 5 and from_end < 2:
		return "elite"
	if bonus >= 3 and tile >= 6 and from_end < 1:
		return "elite"
	if bonus >= 4 and tile >= 2:
		return "enhanced"
	if bonus >= 3 and tile >= 3 and (slot % 2 == 0):
		return "enhanced"
	if bonus >= 2 and tile >= 4 and (slot % 3 == 0):
		return "enhanced"
	if bonus >= 1 and tile >= 5 and from_end == 0:
		return "enhanced"
	return "normal"


## Mission boss tables are fixed. A village can make its mission boss hit harder than the same boss elsewhere.
## Replay clears raise HP/ATK/DEF with the same per-level curve as trash.
func scale_mission_boss_def(bdef: Dictionary, level_bonus: int) -> Dictionary:
	var out := bdef.duplicate(true)
	var hit := _band_table_value("mission_boss_damage_mult", _village_design_band(), 1.0)
	for key in ["atk", "matk"]:
		if out.has(key):
			out[key] = float(out[key]) * hit
	var bonus := maxi(0, level_bonus)
	if bonus <= 0 or out.is_empty():
		return out
	var b := float(bonus)
	out["hp"] = float(out.get("hp", 1000)) * (1.0 + 0.22 * b)
	out["atk"] = float(out.get("atk", 20)) * (1.0 + 0.12 * b)
	if out.has("matk"):
		out["matk"] = float(out.get("matk", 0)) * (1.0 + 0.12 * b)
	out["def"] = float(out.get("def", 8)) + 0.8 * b
	if out.has("mdef"):
		out["mdef"] = float(out.get("mdef", 0)) + 0.8 * b
	out["mission_replay_bonus"] = bonus
	return out


## Dungeon and hunt boss scaling (repeat clear level_bonus, plus deep floor boss_level_bonus in dungeons).
func scale_dungeon_boss_def(bdef: Dictionary, level_bonus: int) -> Dictionary:
	var out := bdef.duplicate(true)
	var bonus := maxi(0, level_bonus)
	if bonus <= 0 or out.is_empty():
		return out
	var b := float(bonus)
	out["hp"] = float(out.get("hp", 1000)) * (1.0 + 0.22 * b)
	out["atk"] = float(out.get("atk", 20)) * (1.0 + 0.12 * b)
	if out.has("matk"):
		out["matk"] = float(out.get("matk", 0)) * (1.0 + 0.12 * b)
	out["def"] = float(out.get("def", 8)) + 0.8 * b
	if out.has("mdef"):
		out["mdef"] = float(out.get("mdef", 0)) + 0.8 * b
	out["dungeon_boss_bonus"] = bonus
	return out


func _build_mission_run(quest_def: Dictionary, level_bonus: int = -1) -> Dictionary:
	var vid := str(quest_def.get("village_id", current_village_town_id()))
	if vid == "":
		vid = current_village_town_id()
	var band := _village_design_band(vid)
	var tiles := mission_tile_count()
	var pool: Array = _mission_enemy_pool(quest_def, vid)
	var diff := clampi(int(quest_def.get("difficulty", 1)), 1, 4)
	var score_kill := int(_band_table_value("score_per_kill_by_band", band, 10.0))
	var mult := _band_table_value("village_band_mult", band, 1.0)
	var bonus := level_bonus if level_bonus >= 0 else int(quest_def.get("clear_count", 0))
	var enemy_level := clampi(mission_enemy_level_for(quest_def, vid) + bonus, 1, max_member_level())
	var link := get_village_boss_link(vid)
	var boss_id := str(link.get("boss_id", ""))
	var tile_rows: Array = []
	for i in range(1, tiles + 1):
		var is_boss_tile := i == tiles and boss_id != ""
		var enemies: Array = _mission_roll_enemies(pool, mission_enemy_count_for_tile(i, tiles, is_boss_tile))
		var row := {
			"tile": i,
			"cleared": false,
			"enemies": enemies,
			"enemy_level": enemy_level,
			"name": "%d번째 구간" % i,
		}
		if is_boss_tile:
			row["boss_id"] = boss_id
			row["name"] = "%d번째 구간 (보스)" % i
		tile_rows.append(row)
	return {
		"quest_id": str(quest_def.get("id", "")),
		"quest_name": str(quest_def.get("name", "")),
		"village_id": vid,
		"design_village": band,
		"mission_type": str(quest_def.get("mission_type", "traverse")),
		"background": str(quest_def.get("background", "")),
		"difficulty": diff,
		"enemy_level": enemy_level,
		"level_bonus": bonus,
		"boss_id": boss_id,
		"current_tile": 1,
		"tile_count": tiles,
		"score": 0,
		"score_per_kill": score_kill,
		"reward_mult": mult,
		"base_gold": int(quest_def.get("gold", 0)),
		"base_reputation": int(quest_def.get("reputation", 0)),
		"tiles": tile_rows,
		"completed": false,
	}


func _mission_enemy_pool(quest_def: Dictionary, village_id: String) -> Array:
	var out: Array = []
	## 퇴치: village-specific primary monsters only (independent per village).
	if bool(quest_def.get("uses_village_exterminate", false)):
		var ex: Dictionary = get_village_exterminate(village_id)
		for mid in ex.get("primary", []):
			out.append(str(mid))
		for mid in quest_def.get("pool_bias", []):
			var s := str(mid)
			if s != "" and not out.has(s):
				out.append(s)
		if out.is_empty():
			out = ["slime", "wolf"]
		return out
	var link := get_village_boss_link(village_id)
	var hunt := get_hunt_def(str(link.get("hunt_id", "")))
	## Village missions stay inside that village hunt pool. Other-village bias
	## would pay EXP and levels that do not match this band.
	for mid in hunt.get("monster_pool", []):
		out.append(str(mid))
	if out.is_empty():
		out = ["slime", "wolf", "goblin"]
	return out


func ensure_mission_run(quest_id: String, village_id: String = "") -> Dictionary:
	var vid := village_id if village_id != "" else (
		active_mission_village_id if active_mission_village_id != "" else current_village_town_id()
	)
	var aq := get_active_quest(quest_id, vid)
	if aq.is_empty():
		return {}
	var run = aq.get("mission_run", {})
	if typeof(run) != TYPE_DICTIONARY or run.is_empty():
		run = _build_mission_run(aq, int(aq.get("clear_count", 0)))
		aq["mission_run"] = run
		_write_active_quest(aq)
		return run
	return _sync_mission_enemy_counts(aq)


## Bring an in-progress save up to the current trash ramp and boss minions.
func _sync_mission_enemy_counts(aq: Dictionary) -> Dictionary:
	var run = aq.get("mission_run", {})
	if typeof(run) != TYPE_DICTIONARY or run.is_empty():
		return {}
	var vid := str(run.get("village_id", aq.get("village_id", current_village_town_id())))
	if vid == "":
		vid = current_village_town_id()
	var pool: Array = _mission_enemy_pool(aq, vid)
	var tiles := int(run.get("tile_count", mission_tile_count()))
	var changed := false
	for t in run.get("tiles", []):
		if typeof(t) != TYPE_DICTIONARY:
			continue
		if bool(t.get("cleared", false)):
			continue
		var idx := int(t.get("tile", 0))
		var is_boss := str(t.get("boss_id", "")) != ""
		var want := mission_enemy_count_for_tile(idx, tiles, is_boss)
		var enemies: Array = t.get("enemies", [])
		if enemies.size() == want:
			continue
		while enemies.size() > want:
			enemies.pop_back()
		while enemies.size() < want:
			var rolled: Array = _mission_roll_enemies(pool, 1)
			enemies.append(str(rolled[0]) if not rolled.is_empty() else "slime")
		t["enemies"] = enemies
		changed = true
	if changed:
		aq["mission_run"] = run
		_write_active_quest(aq)
	return run


func _write_active_quest(updated: Dictionary) -> void:
	var qid := str(updated.get("id", ""))
	var vid := _quest_village_id(updated)
	if vid == "":
		vid = current_village_town_id()
	updated["village_id"] = vid
	updated["instance_key"] = "%s::%s" % [vid, qid]
	var rows: Array = _village_quest_list(vid)
	for i in range(rows.size()):
		if typeof(rows[i]) != TYPE_DICTIONARY:
			continue
		if str(rows[i].get("id", "")) == qid:
			rows[i] = updated
			village_quests[vid] = rows
			_sync_active_quests_flat()
			return
	rows.append(updated)
	village_quests[vid] = rows
	_sync_active_quests_flat()


func start_mission_combat(quest_id: String, village_id: String = "") -> Dictionary:
	var vid := village_id if village_id != "" else current_village_town_id()
	var aq := get_active_quest(quest_id, vid)
	if aq.is_empty():
		return {"ok": false, "reason": tr("COMMON_YOU_HAVE_NO_ACCEPTED_QUEST_IN")}
	if str(aq.get("status", "")) == "completed":
		return {"ok": false, "reason": tr("GAME_QUEST_ALREADY_COMPLETED")}
	var run := ensure_mission_run(quest_id, vid)
	if run.is_empty():
		return {"ok": false, "reason": tr("GAME_NO_MISSION_MAP")}
	if bool(run.get("completed", false)):
		return {"ok": false, "reason": tr("GAME_MISSION_ALREADY_COMPLETED")}
	var blocked := expedition_gate_reason()
	if blocked != "":
		return {"ok": false, "reason": blocked}
	active_mission_quest_id = quest_id
	active_mission_village_id = vid
	save_game()
	return {"ok": true, "quest_id": quest_id, "village_id": vid, "run": run}


func _mission_session_village() -> String:
	if active_mission_village_id != "":
		return active_mission_village_id
	return current_village_town_id()


func mission_current_tile_def(quest_id: String = "", village_id: String = "") -> Dictionary:
	var qid := quest_id if quest_id != "" else active_mission_quest_id
	var vid := village_id if village_id != "" else _mission_session_village()
	var run := get_mission_run(qid, vid)
	if run.is_empty():
		return {}
	var cur := int(run.get("current_tile", 1))
	for t in run.get("tiles", []):
		if int(t.get("tile", 0)) == cur:
			return t
	return {}


func mission_is_tile_cleared(quest_id: String = "", village_id: String = "") -> bool:
	var tile := mission_current_tile_def(quest_id, village_id)
	return bool(tile.get("cleared", false))


func mark_mission_tile_cleared(kills: int = 0) -> Dictionary:
	## Called on mission tile victory. Updates score + tile clear; may complete quest.
	if active_mission_quest_id == "":
		return {"ok": false}
	var vid := _mission_session_village()
	var aq := get_active_quest(active_mission_quest_id, vid)
	if aq.is_empty():
		return {"ok": false}
	var run: Dictionary = aq.get("mission_run", {})
	if typeof(run) != TYPE_DICTIONARY:
		return {"ok": false}
	var cur := int(run.get("current_tile", 1))
	var tiles: Array = run.get("tiles", [])
	for i in range(tiles.size()):
		if int(tiles[i].get("tile", 0)) != cur:
			continue
		if bool(tiles[i].get("cleared", false)):
			break
		tiles[i]["cleared"] = true
		if str(run.get("mission_type", "")) == "combat_score":
			var add := kills * int(run.get("score_per_kill", 10))
			run["score"] = int(run.get("score", 0)) + add
			emit_message(tr("GAME_MISSION_SCORE_TOTAL") % [add, int(run["score"])])
		break
	run["tiles"] = tiles
	aq["mission_run"] = run
	_write_active_quest(aq)
	save_game()
	state_changed.emit()
	return {"ok": true, "tile": cur, "score": int(run.get("score", 0)), "can_advance": cur < int(run.get("tile_count", 7))}


func mission_can_advance() -> bool:
	if active_mission_quest_id == "":
		return false
	var vid := _mission_session_village()
	var run := get_mission_run(active_mission_quest_id, vid)
	if run.is_empty() or bool(run.get("completed", false)):
		return false
	var cur := int(run.get("current_tile", 1))
	var max_t := int(run.get("tile_count", 7))
	if cur >= max_t:
		return false
	return mission_is_tile_cleared(active_mission_quest_id, vid)


func advance_mission_tile() -> bool:
	if not mission_can_advance():
		emit_message(tr("GAME_YOU_CANT_GO_TO_THE_NEXT"), true)
		return false
	var vid := _mission_session_village()
	var aq := get_active_quest(active_mission_quest_id, vid)
	var run: Dictionary = aq.get("mission_run", {})
	run["current_tile"] = int(run.get("current_tile", 1)) + 1
	aq["mission_run"] = run
	_write_active_quest(aq)
	save_game()
	state_changed.emit()
	emit_message(tr("GAME_MISSION_ADVANCE_TILE") % [int(run["current_tile"]), int(run.get("tile_count", 7))])
	return true


func complete_mission_if_ready() -> Dictionary:
	## Call after defeating the final-tile boss (or clearing the final tile).
	if active_mission_quest_id == "":
		return {"ok": false}
	var vid := _mission_session_village()
	var aq := get_active_quest(active_mission_quest_id, vid)
	if aq.is_empty():
		return {"ok": false}
	var run: Dictionary = aq.get("mission_run", {})
	if typeof(run) != TYPE_DICTIONARY:
		return {"ok": false}
	if bool(run.get("completed", false)) and str(aq.get("status", "")) == "completed":
		return {"ok": true, "already": true}
	var cur := int(run.get("current_tile", 1))
	var max_t := int(run.get("tile_count", 7))
	if cur < max_t or not mission_is_tile_cleared(active_mission_quest_id, vid):
		return {"ok": false, "reason": tr("GAME_YOU_HAVENT_DEFEATED_THE_FINAL_BOSS")}
	var final_tile := mission_current_tile_def(active_mission_quest_id, vid)
	var boss_id := str(final_tile.get("boss_id", run.get("boss_id", "")))
	var mult := float(run.get("reward_mult", 1.0))
	var gold_gain := int(round(float(run.get("base_gold", aq.get("gold", 0))) * mult))
	var rep_gain := int(round(float(run.get("base_reputation", aq.get("reputation", 0))) * mult))
	add_gold(gold_gain)
	reputation += rep_gain
	var completion_exp := grant_mission_completion(aq, run)
	var score := int(run.get("score", 0))
	var qname := str(aq.get("name", active_mission_quest_id))
	var clears := int(aq.get("clear_count", 0)) + 1
	var max_c := mission_max_clears()
	aq["clear_count"] = clears
	aq["status"] = "completed"
	## Reset the map for the next attempt (mobs +1 level). Locked after max clears.
	var next_run: Dictionary = _build_mission_run(aq, clears)
	if clears >= max_c:
		next_run["completed"] = true
	aq["mission_run"] = next_run
	_write_active_quest(aq)
	if str(run.get("mission_type", "")) == "combat_score":
		emit_message(tr("GAME_QUEST_COMPLETE_G_FAME_SCORE") % I18n.a([
			qname, gold_gain, rep_gain, score, clears, max_c,
		]))
	else:
		emit_message(tr("GAME_QUEST_COMPLETE_G_FAME") % I18n.a([
			qname, gold_gain, rep_gain, clears, max_c,
		]))
	active_mission_quest_id = ""
	active_mission_village_id = ""
	save_game()
	state_changed.emit()
	return {
		"ok": true,
		"gold": gold_gain,
		"reputation": rep_gain,
		"score": score,
		"clear_count": clears,
		"max_clears": max_c,
		"can_replay": clears < max_c,
		"quest_name": qname,
		"boss_id": boss_id,
		"enemy_level": int(run.get("enemy_level", 1)),
		"completion_exp": completion_exp,
	}


## Tutorial only: finishes an accepted mission without the battles and pays its clear rewards.
## Kill and boss rewards are left out, because nothing was fought.
func skip_mission_battles(quest_id: String) -> Dictionary:
	var vid := current_village_town_id()
	var aq := get_active_quest(quest_id, vid)
	if aq.is_empty() or str(aq.get("status", "")) == "completed":
		return {"ok": false}
	var run := ensure_mission_run(quest_id, vid)
	for tile in run.get("tiles", []):
		tile["cleared"] = true
	run["current_tile"] = int(run.get("tile_count", mission_tile_count()))
	aq["mission_run"] = run
	_write_active_quest(aq)
	active_mission_quest_id = quest_id
	active_mission_village_id = vid
	return complete_mission_if_ready()


func leave_mission_session() -> void:
	active_mission_quest_id = ""
	active_mission_village_id = ""
	save_game()


## Kept for smoke/validate scripts — gameplay uses mark_member_injured / defeat hooks.
func set_injured_for_test(member_id: String, value: bool = true) -> void:
	for m in members:
		if str(m.get("id", "")) != member_id:
			continue
		m["injured"] = value
		state_changed.emit()
		return


func emit_message(text: String, is_error: bool = false) -> void:
	text = I18n.t(text)
	message_log.push_front({"text": text, "error": is_error, "time": time_text()})
	if message_log.size() > 40:
		message_log.resize(40)
	message_emitted.emit(text, is_error)


## Automatic save into the slot being played.
func save_game() -> void:
	if _duty_batch:
		_duty_batch_save = true
		return
	save_to_slot(current_slot)


func save_to_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var data := {
		"save_version": SAVE_VERSION,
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
		"village_quests": village_quests,
		"recruited_ids": recruited_ids,
		"dismissed_members": dismissed_members,
		"dungeon_progress": dungeon_progress,
		"hunt_progress": hunt_progress,
		"bosses_cleared": bosses_cleared,
		"special_encounters_cleared": special_encounters_cleared,
		"castle_owners": castle_owners,
		"guildwar_wins": guildwar_wins,
		"castle_tax": castle_tax,
		"mana_stones": mana_stones,
		"lord_skills": lord_skills,
		"mine_workers": mine_workers,
		"castle_mine": castle_mine,
		"active_hunt_id": active_hunt_id,
		"active_mission_quest_id": active_mission_quest_id,
		"active_mission_village_id": active_mission_village_id,
		"guild_parties": guild_parties,
		"guild_party_list": guild_party_list,
		"expedition_party_kind": expedition_party_id,
		"expedition_party_id": expedition_party_id,
		"duty_reports": duty_reports,
		"selected_guild_member_id": selected_guild_member_id,
		"auto_move_enabled": auto_move_enabled,
		"combat_item_shortcuts": combat_item_shortcuts.duplicate(),
		"message_log": message_log,
	}
	if not _write_text(slot_path(slot), JSON.stringify(data, "\t")):
		push_error("Save failed")
		return false
	_save_index[str(slot)] = _slot_summary_of(data, int(Time.get_unix_time_from_system()))
	_write_save_index()
	has_save = true
	return true


# --- Save slots ---

func slot_path(slot: int) -> String:
	return "%s/slot_%02d.json" % [SAVE_DIR, slot]


func slot_exists(slot: int) -> bool:
	return _save_index.has(str(slot))


## Summary written with the save. Empty for an empty slot.
func slot_summary(slot: int) -> Dictionary:
	return _save_index.get(str(slot), {})


## 0 when every slot is used.
func first_empty_slot() -> int:
	for slot in range(1, SAVE_SLOT_COUNT + 1):
		if not slot_exists(slot):
			return slot
	return 0


## The slot saved last, or 0 when there is none.
func latest_slot() -> int:
	var best := 0
	for slot in range(1, SAVE_SLOT_COUNT + 1):
		if slot_exists(slot) and (best == 0 or int(slot_summary(slot).get("saved_at", 0)) > int(slot_summary(best).get("saved_at", 0))):
			best = slot
	return best


func _slot_summary_of(data: Dictionary, saved_at: int) -> Dictionary:
	if data.is_empty():
		return {"damaged": true, "saved_at": saved_at}
	var rows = data.get("members", [])
	return {
		"time_text": _format_time(str(data.get("season", "봄")), int(data.get("day", 1)), int(data.get("hour", 8)), int(data.get("minute", 0))),
		"member_count": rows.size() if typeof(rows) == TYPE_ARRAY else 0,
		"guild_level": int(data.get("guild_level", 1)),
		"saved_at": saved_at,
	}


func _read_save(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _write_text(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	var ok := f.get_error() == OK
	## Closing the file is also what makes the web build copy user:// to IndexedDB.
	f.close()
	return ok


func _write_save_index() -> void:
	if not _write_text(SAVE_INDEX_PATH, JSON.stringify({"slots": _save_index}, "\t")):
		push_error("Save index failed")


## Runs once at startup. Whole saves are read only when their summary is missing.
func _init_save_slots() -> void:
	_save_index = {}
	var stored: Variant = _read_save(SAVE_INDEX_PATH).get("slots", {}) if FileAccess.file_exists(SAVE_INDEX_PATH) else {}
	if typeof(stored) != TYPE_DICTIONARY:
		stored = {}
	var changed := false
	for slot in range(1, SAVE_SLOT_COUNT + 1):
		var row: Variant = stored.get(str(slot), null)
		var has_row := typeof(row) == TYPE_DICTIONARY
		if FileAccess.file_exists(slot_path(slot)):
			if not has_row:
				row = _slot_summary_of(_read_save(slot_path(slot)), int(FileAccess.get_modified_time(slot_path(slot))))
				changed = true
			_save_index[str(slot)] = row
		elif has_row:
			changed = true
	if changed:
		_write_save_index()
	_move_legacy_save()
	has_save = not _save_index.is_empty()


## The original is removed only after slot 1 reads back the same.
func _move_legacy_save() -> void:
	if slot_exists(1) or not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	var data := _read_save(LEGACY_SAVE_PATH)
	if data.is_empty():
		return
	var text := FileAccess.get_file_as_string(LEGACY_SAVE_PATH)
	var saved_at := int(FileAccess.get_modified_time(LEGACY_SAVE_PATH))
	if not _write_text(slot_path(1), text) or FileAccess.get_file_as_string(slot_path(1)) != text:
		push_error("Moving the old save failed")
		DirAccess.remove_absolute(slot_path(1))
		return
	_save_index["1"] = _slot_summary_of(data, saved_at)
	DirAccess.remove_absolute(LEGACY_SAVE_PATH)
	_write_save_index()


## Move an outdated save out of the way instead of deleting it.
func _set_aside_old_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("save_version", 1)) >= SAVE_VERSION:
		return
	if FileAccess.file_exists(OLD_SAVE_PATH):
		DirAccess.remove_absolute(OLD_SAVE_PATH)
	save_was_reset = DirAccess.rename_absolute(LEGACY_SAVE_PATH, OLD_SAVE_PATH) == OK


## Loads the slot being played unless another one is given, which then becomes the one being played.
func load_game(slot: int = 0) -> bool:
	if slot == 0:
		slot = current_slot
	if not FileAccess.file_exists(slot_path(slot)):
		emit_message(tr("GAME_NO_SAVE_DATA"), true)
		return false
	var data := _read_save(slot_path(slot))
	if data.is_empty():
		emit_message(tr("GAME_THE_SAVE_FILE_IS_DAMAGED"), true)
		return false
	if int(data.get("save_version", 1)) < SAVE_VERSION:
		emit_message(tr("GAME_SAVES_FROM_OLDER_VERSIONS_CANT_BE"), true)
		return false
	current_slot = slot
	gold = int(data.get("gold", 0))
	reputation = int(data.get("reputation", 0))
	guild_name = str(data.get("guild_name", "라이온하트"))
	guild_level = int(data.get("guild_level", 1))
	day = int(data.get("day", 1))
	season = str(data.get("season", "봄"))
	hour = int(data.get("hour", 8))
	minute = int(data.get("minute", 0))
	members = data.get("members", [])
	for m in members:
		if typeof(m) == TYPE_DICTIONARY:
			_apply_job_core_skills(m)
			LookCatalogScript.apply(m)
	inventory = data.get("inventory", [])
	_normalize_inventory_entries()
	reconcile_equipment_ownership()
	## Older saves had no siege gear / basic potions; grant starter packs once if empty.
	grant_starter_siege_weapons(3)
	grant_starter_basic_potions(3)
	recruited_ids = data.get("recruited_ids", [])
	dismissed_members = {}
	var saved_dismissed = data.get("dismissed_members", {})
	if typeof(saved_dismissed) == TYPE_DICTIONARY:
		for key in saved_dismissed.keys():
			var former = saved_dismissed[key]
			var fid := str(key)
			if typeof(former) == TYPE_DICTIONARY and fid != "" and get_member_by_id(fid).is_empty():
				dismissed_members[fid] = former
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
	castle_owners = data.get("castle_owners", {})
	if typeof(castle_owners) != TYPE_DICTIONARY:
		castle_owners = {}
	guildwar_wins = data.get("guildwar_wins", {})
	if typeof(guildwar_wins) != TYPE_DICTIONARY:
		guildwar_wins = {}
	castle_tax = data.get("castle_tax", {})
	if typeof(castle_tax) != TYPE_DICTIONARY:
		castle_tax = {}
	mana_stones = int(data.get("mana_stones", 0))
	lord_skills = LordSkillsScript.cleaned(data.get("lord_skills", {}), lord_level())
	var workers = data.get("mine_workers", [])
	mine_workers = workers if typeof(workers) == TYPE_ARRAY else []
	castle_mine = data.get("castle_mine", {})
	if typeof(castle_mine) != TYPE_DICTIONARY:
		castle_mine = {}
	_sync_mine_workers()
	active_hunt_id = str(data.get("active_hunt_id", ""))
	active_mission_quest_id = str(data.get("active_mission_quest_id", ""))
	active_mission_village_id = str(data.get("active_mission_village_id", ""))
	auto_move_enabled = bool(data.get("auto_move_enabled", false))
	_load_combat_item_shortcuts(data.get("combat_item_shortcuts", []))
	# Prefer village_quests map; migrate flat active_quests from older saves.
	var raw_map = data.get("village_quests", null)
	if typeof(raw_map) == TYPE_DICTIONARY and not raw_map.is_empty():
		village_quests = {}
		for vid in raw_map.keys():
			var rows = raw_map[vid]
			if typeof(rows) != TYPE_ARRAY:
				continue
			for q in rows:
				if typeof(q) != TYPE_DICTIONARY:
					continue
				var aq: Dictionary = (q as Dictionary).duplicate(true)
				aq["village_id"] = str(vid)
				aq["instance_key"] = "%s::%s" % [vid, str(aq.get("id", ""))]
				_village_quest_list(str(vid)).append(aq)
		_sync_active_quests_flat()
	else:
		var flat = data.get("active_quests", [])
		_migrate_quests_into_village_map(flat if typeof(flat) == TYPE_ARRAY else [])
	if active_mission_quest_id != "" and active_mission_village_id == "":
		var found: Dictionary = get_active_quest(active_mission_quest_id, current_village_town_id())
		if found.is_empty():
			for vid2 in village_quests.keys():
				found = get_active_quest(active_mission_quest_id, str(vid2))
				if not found.is_empty():
					active_mission_village_id = str(vid2)
					break
		else:
			active_mission_village_id = _quest_village_id(found)
	message_log = data.get("message_log", [])
	selected_guild_member_id = str(data.get("selected_guild_member_id", ""))
	_load_guild_parties(data)
	expedition_party_id = str(data.get("expedition_party_id", data.get("expedition_party_kind", "p1")))
	if _party_index(expedition_party_id) < 0:
		expedition_party_id = str(guild_party_list[0].get("id", "p1")) if not guild_party_list.is_empty() else "p1"
	expedition_party_kind = expedition_party_id
	var reports = data.get("duty_reports", [])
	duty_reports = reports if typeof(reports) == TYPE_ARRAY else []
	_finish_loaded_party_training()
	is_playing = true
	if debug_mode:
		_apply_debug_resources()
	emit_message(tr("GAME_GAME_LOADED"))
	state_changed.emit()
	return true


# --- Guild Hall parties (id references only) ---

const COMBAT_STANCES := ["aggressive", "defensive", "heal_focus", "retreat"]


func combat_stance_label(stance: String) -> String:
	match stance:
		"defensive":
			return tr("COMMON_DEFEND")
		"heal_focus":
			return tr("COMMON_HEAL_FIRST")
		"retreat":
			return tr("COMMON_RETREAT")
		_:
			return tr("COMMON_ATTACK")


func default_combat_stance(member: Dictionary) -> String:
	## Healers open a fight on heal priority unless the player chose otherwise.
	if str(member.get("job", "")) == "healer":
		return "heal_focus"
	return "aggressive"


func member_combat_stance(member_id: String) -> String:
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return "aggressive"
	var saved := str(m.get("combat_stance", ""))
	if COMBAT_STANCES.has(saved):
		return saved
	return default_combat_stance(m)


func set_member_combat_stance(member_id: String, stance: String) -> bool:
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return false
	var next := stance if COMBAT_STANCES.has(stance) else default_combat_stance(m)
	if str(m.get("combat_stance", "")) == next:
		return true
	m["combat_stance"] = next
	save_game()
	state_changed.emit()
	return true


## Tactic this party starts its hunts, dungeons and missions with.
func party_tactic(pid: String) -> String:
	return PartyTactics.valid(str(_party_by_id(pid).get("tactic", "")))


func set_party_tactic(pid: String, id: String) -> void:
	var party := _party_by_id(pid)
	if party.is_empty() or party_tactic(pid) == PartyTactics.valid(id):
		return
	party["tactic"] = PartyTactics.valid(id)
	save_game()


func get_member_by_id(member_id: String) -> Dictionary:
	for m in members:
		if str(m.get("id", "")) == member_id:
			return m
	return {}


func lord_level() -> int:
	return maxi(1, int(get_member_by_id("m_lord").get("level", 1)))


func lord_build() -> Dictionary:
	return LordSkillsScript.cleaned(lord_skills, lord_level())


## Keeps a tree the player confirmed. Ranks already confirmed only go down through a reset.
func set_lord_build(build: Dictionary) -> bool:
	if not LordSkillsScript.is_valid(build, lord_level()):
		return false
	var now := lord_build()
	for id in now.ranks:
		if LordSkillsScript.rank(build, id) < int(now.ranks[id]):
			return false
	if now.spec != "" and str(build.get("spec", "")) != now.spec:
		return false
	lord_skills = build.duplicate(true)
	save_game()
	emit_message(tr("LORD_TREE_SAVED"))
	state_changed.emit()
	return true


## Mana stones only come from a castle, so the reset is free until the guild has taken one.
func lord_reset_cost() -> int:
	return int(LordSkillsScript.data().get("reset_mana_stones", 10)) if _player_owns_any_castle() else 0


func reset_lord_build() -> bool:
	var cost := lord_reset_cost()
	if LordSkillsScript.spent(lord_build()) == 0:
		return false
	if mana_stones < cost:
		emit_message(tr("GAME_NOT_ENOUGH_MANA_STONES_NEED_HAVE") % [cost, mana_stones], true)
		return false
	mana_stones -= cost
	lord_skills = LordSkillsScript.empty_build()
	save_game()
	emit_message(tr("LORD_TREE_RESET_DONE"))
	state_changed.emit()
	return true


func get_guild_party(kind: String) -> Array:
	_ensure_guild_parties()
	var party := _party_by_id(resolve_party_id(kind))
	if party.is_empty():
		return []
	var ids = party.get("member_ids", [])
	return ids.duplicate() if typeof(ids) == TYPE_ARRAY else []


## member_ids remains the compact roster used by gameplay; formation_slots keeps gaps.
func _compact_party_slots(slots: Array) -> Array:
	var out: Array = []
	for mid in slots:
		if str(mid) != "":
			out.append(str(mid))
	return out


func _trim_party_slots(slots: Array) -> Array:
	var out: Array = []
	for mid in slots:
		out.append(str(mid))
	while not out.is_empty() and str(out.back()) == "":
		out.pop_back()
	return out


func _reconcile_party_slots(party: Dictionary, actual: Array) -> Array:
	var roster: Array = _compact_party_slots(actual)
	var stored = party.get("formation_slots", null)
	if typeof(stored) != TYPE_ARRAY:
		return roster
	var slots: Array = []
	var placed := {}
	for raw in stored:
		if slots.size() >= PARTY_SIZE_MAX:
			break
		var mid := str(raw)
		if mid != "" and roster.has(mid) and not placed.has(mid):
			slots.append(mid)
			placed[mid] = true
		else:
			slots.append("")
	for mid in roster:
		if placed.has(mid):
			continue
		var hole := slots.find("")
		if hole >= 0:
			slots[hole] = mid
		else:
			slots.append(mid)
		placed[mid] = true
	return _trim_party_slots(slots)


func _store_party_slots(party: Dictionary, slots: Array) -> void:
	var trimmed := _trim_party_slots(slots)
	if trimmed.has(""):
		party["formation_slots"] = trimmed
	else:
		party.erase("formation_slots")


func get_guild_party_slots(kind: String) -> Array:
	_ensure_guild_parties()
	var party := _party_by_id(resolve_party_id(kind))
	if party.is_empty():
		return []
	var ids = party.get("member_ids", [])
	return _reconcile_party_slots(party, ids if typeof(ids) == TYPE_ARRAY else [])


func resolve_party_id(kind: String) -> String:
	_ensure_guild_parties()
	if kind == "" or kind == "hunt":
		return expedition_party_id
	if _party_index(kind) >= 0:
		return kind
	if kind == "train":
		return _party_id_at(1)
	if kind == "defend":
		return _party_id_at(2)
	return kind


func list_guild_party_ids() -> Array:
	_ensure_guild_parties()
	var out: Array = []
	for party in guild_party_list:
		if typeof(party) == TYPE_DICTIONARY:
			out.append(str(party.get("id", "")))
	return out


## Hall background strip: strongest parties only, even when the roster forms many.
func list_hall_party_ids(limit: int = HALL_PARTY_STRIP_MAX) -> Array:
	_ensure_guild_parties()
	var rows: Array = []
	for i in guild_party_list.size():
		var party = guild_party_list[i]
		if typeof(party) != TYPE_DICTIONARY:
			continue
		var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
		var cp := int(compute_party_combat_power(ids).get("party_cp", 0))
		rows.append({"id": str(party.get("id", "")), "cp": cp, "index": i})
	rows.sort_custom(func(a, b):
		if int(a.get("cp", 0)) == int(b.get("cp", 0)):
			return int(a.get("index", 0)) < int(b.get("index", 0))
		return int(a.get("cp", 0)) > int(b.get("cp", 0))
	)
	var out: Array = []
	var cap := maxi(0, limit)
	for row in rows:
		if out.size() >= cap:
			break
		out.append(str(row.get("id", "")))
	return out


func unassigned_member_count() -> int:
	var n := 0
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if member_party_kind(str(m.get("id", ""))) == "":
			n += 1
	return n


func list_unassigned_members() -> Array:
	var out: Array = []
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if member_party_kind(str(m.get("id", ""))) == "":
			out.append(m)
	return out


func _sorted_unassigned_pool() -> Array:
	var pool: Array = list_unassigned_members()
	pool.sort_custom(func(a, b):
		var la := int(a.get("level", 1))
		var lb := int(b.get("level", 1))
		if la == lb:
			return get_member_combat_power_value(a) > get_member_combat_power_value(b)
		return la > lb
	)
	return pool


## Fill open seats on one party with members who are not in any party.
func fill_party_from_unassigned(party_id: String, announce: bool = true) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		if announce:
			emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if str(party.get("duty_status", "")) == "running" or is_party_training(pid):
		if announce:
			emit_message(tr("GAME_IS_ON_DUTY_SO_ITS_MEMBERS") % I18n.a(guild_party_label(pid)), true)
		return false
	var ids: Array = []
	var raw_ids = party.get("member_ids", [])
	if typeof(raw_ids) == TYPE_ARRAY:
		ids = raw_ids.duplicate()
	if ids.size() >= PARTY_SIZE_MAX:
		if announce:
			emit_message(tr("GAME_IS_FULL") % I18n.a(guild_party_label(pid)), true)
		return false
	var pool := _sorted_unassigned_pool()
	if pool.is_empty():
		if announce:
			emit_message(tr("GAME_NO_UNASSIGNED_MEMBERS"), true)
		return false
	var picked := _pick_balanced_ids(pool, PARTY_SIZE_MAX - ids.size())
	if picked.is_empty():
		if announce:
			emit_message(tr("GAME_NO_UNASSIGNED_MEMBERS"), true)
		return false
	var slots := _auto_fill_formation_slots(_reconcile_party_slots(party, ids), picked)
	if not set_guild_party(pid, slots, true, true):
		return false
	if announce:
		emit_message(tr("GAME_ADDED_UNASSIGNED_MEMBERS") % I18n.a([guild_party_label(pid), picked.size()]))
	return true


## Keep current assignments. Fill open seats, then form new parties from anyone still unassigned.
func assign_unassigned_members_to_parties(announce: bool = true) -> bool:
	_ensure_guild_parties()
	var pool := _sorted_unassigned_pool()
	if pool.is_empty():
		if announce:
			emit_message(tr("GAME_NO_UNASSIGNED_MEMBERS"), true)
		return false
	var placed := 0
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		if str(party.get("duty_status", "")) == "running" or is_party_training(str(party.get("id", ""))):
			continue
		var ids: Array = []
		var raw_ids = party.get("member_ids", [])
		if typeof(raw_ids) == TYPE_ARRAY:
			ids = _compact_party_slots(raw_ids)
		if ids.size() >= PARTY_SIZE_MAX or pool.is_empty():
			continue
		var picked := _pick_balanced_ids(pool, PARTY_SIZE_MAX - ids.size())
		if picked.is_empty():
			continue
		var slots := _auto_fill_formation_slots(_reconcile_party_slots(party, ids), picked)
		_store_auto_formation(party, slots)
		placed += picked.size()
	var created := 0
	while not pool.is_empty():
		var pid := create_guild_party(false)
		if pid == "":
			break
		var picked_new := _pick_balanced_ids(pool, PARTY_SIZE_MAX)
		if picked_new.is_empty():
			break
		var party_new := _party_by_id(pid)
		_store_auto_formation(party_new, _auto_formation_slots(picked_new))
		created += 1
		placed += picked_new.size()
	_sync_hunt_in_party_flags()
	ensure_open_party_slot()
	save_game()
	state_changed.emit()
	if announce:
		if not pool.is_empty():
			var open_id := party_id_with_open_slot()
			emit_message(tr("GAME_PLACED_MEMBERS_WHEN_FINISHES_ITS_DUTY") % I18n.a([placed, guild_party_label(open_id), pool.size()]), true)
		elif created > 0:
			emit_message(tr("GAME_PLACED_UNASSIGNED_MEMBERS_AND_MADE_PARTIES") % [placed, created])
		else:
			emit_message(tr("GAME_FILLED_EMPTY_SPOTS_WITH_UNASSIGNED_MEMBERS") % placed)
	return placed > 0


## Fill existing parties before creating new ones for unassigned members.
func assign_unassigned_to_new_parties(announce: bool = true) -> bool:
	return assign_unassigned_members_to_parties(announce)


## Stop a running delegated duty. Repeat stops with it. Assigned duty stays so it can start again.
func stop_party_duty(party_id: String) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if pid == expedition_party_id:
		emit_message(tr("GAME_THE_LORDS_PARTY_DUTY_CANT_BE"), true)
		return false
	if str(party.get("duty_status", "")) != "running":
		emit_message(tr("GAME_NO_DUTY_IN_PROGRESS"), true)
		return false
	party["duty_status"] = "idle"
	party["duty_left_min"] = 0
	party["duty_repeat"] = false
	save_game()
	state_changed.emit()
	emit_message(tr("GAME_STOPPED_ITS_DUTY") % I18n.a(guild_party_label(pid)))
	return true


func party_id_with_open_slot(exclude_id: String = "") -> String:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		var pid := str(party.get("id", ""))
		if pid == "" or pid == exclude_id:
			continue
		var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
		if _compact_party_slots(ids).size() < PARTY_SIZE_MAX:
			return pid
	return ""


func _next_party_id() -> String:
	var n := 1
	while _party_index("p%d" % n) >= 0:
		n += 1
	return "p%d" % n


func create_guild_party(announce: bool = true) -> String:
	_ensure_guild_parties()
	var open_id := party_id_with_open_slot()
	if open_id != "":
		if announce:
			emit_message(tr("COMMON_ISNT_FULL_YET_SO_YOU_CANT") % I18n.a(guild_party_label(open_id)), true)
		return ""
	var pid := _next_party_id()
	guild_party_list.append(_blank_party(pid))
	_refresh_legacy_party_mirror()
	save_game()
	state_changed.emit()
	if announce:
		emit_message(tr("GAME_CREATED") % I18n.a(guild_party_label(pid)))
	return pid


func _party_removal_block_reason(pid: String) -> String:
	if pid == "" or _party_index(pid) < 0:
		return ""
	var party := _party_by_id(pid)
	if str(party.get("duty_status", "")) == "running" or is_party_training(pid):
		return tr("GAME_IS_ON_DUTY_OR_TRAINING_TRY") % I18n.a(guild_party_label(pid))
	if is_mine_party(pid):
		return tr("GAME_IS_WORKING_AT_THE_MINE_RECALL") % I18n.a(guild_party_label(pid))
	return ""


func party_disband_block_reason(pid: String) -> String:
	_ensure_guild_parties()
	if pid == "" or _party_index(pid) < 0:
		return tr("GAME_PARTY_NOT_FOUND")
	return _party_removal_block_reason(pid)


## Remove a party and leave its members in the guild as unassigned members.
## The lord's expedition party stays as an empty slot so the lord can form it again.
func disband_guild_party(pid: String) -> bool:
	var reason := party_disband_block_reason(pid)
	if reason != "":
		emit_message(reason, true)
		return false
	var idx := _party_index(pid)
	var label := guild_party_label(pid)
	if pid == expedition_party_id:
		guild_party_list[idx] = _blank_party(pid)
	else:
		guild_party_list.remove_at(idx)
		## Party ids can be reused; keep old reports from attaching to a new party.
		for report in duty_reports:
			if typeof(report) == TYPE_DICTIONARY and str(report.get("party_id", "")) == pid:
				report["party_id"] = ""
	_sync_hunt_in_party_flags()
	_sync_mine_workers()
	guild_roster_removed.emit()
	emit_message(tr("GAME_DISBANDED_ITS_MEMBERS_ARE_ON_STANDBY") % I18n.a(label))
	save_game()
	state_changed.emit()
	return true


func member_dismiss_block_reason(member_id: String) -> String:
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return tr("GAME_MEMBER_NOT_FOUND")
	if str(m.get("job", "")) == "lord" or member_id == "m_lord":
		return tr("GAME_THE_LORD_CANT_BE_DISMISSED")
	return _party_removal_block_reason(member_party_kind(member_id))


func dismiss_guild_member(member_id: String) -> bool:
	var reason := member_dismiss_block_reason(member_id)
	if reason != "":
		emit_message(reason, true)
		return false
	var m := get_member_by_id(member_id)
	var former := m.duplicate(true)
	## Worn gear remains in the inventory; clearing the slots makes it available again.
	former["equipment"] = {"weapon": "", "armor": "", "accessory": ""}
	former["in_party"] = false
	dismissed_members[member_id] = former
	members.erase(m)
	recruited_ids.erase(member_id)
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		var ids: Array = party.get("member_ids", [])
		var kept: Array = []
		for raw in ids:
			if str(raw) != member_id:
				kept.append(str(raw))
		if kept.size() != ids.size():
			var slots := _reconcile_party_slots(party, ids)
			for i in slots.size():
				if str(slots[i]) == member_id:
					slots[i] = ""
			party["member_ids"] = kept
			_store_party_slots(party, slots)
	mine_workers.erase(member_id)
	if selected_guild_member_id == member_id:
		selected_guild_member_id = str(members[0].get("id", "")) if not members.is_empty() else ""
	_sync_hunt_in_party_flags()
	_sync_mine_workers()
	guild_roster_removed.emit()
	emit_message(tr("GAME_DISMISSED") % I18n.a(str(former.get("name", member_id))))
	save_game()
	state_changed.emit()
	return true


## When every party is full and recruits are still waiting, open the next party.
func ensure_open_party_slot() -> String:
	_ensure_guild_parties()
	if unassigned_member_count() <= 0:
		return ""
	var open_id := party_id_with_open_slot()
	if open_id != "":
		return open_id
	return create_guild_party(false)


func guild_party_label(kind: String) -> String:
	var pid := resolve_party_id(kind)
	var idx := _party_index(pid)
	if idx < 0:
		return tr("COMMON_STANDBY")
	if pid == expedition_party_id:
		return tr("GAME_LORDS_PARTY")
	return tr("GAME_PARTY") % (idx + 1)


func guild_party_purpose(kind: String) -> String:
	var party := _party_by_id(resolve_party_id(kind))
	if party.is_empty():
		return ""
	if str(party.get("id", "")) == expedition_party_id:
		return tr("GAME_EXPEDITION_LED_BY_THE_LORD")
	if is_party_training(str(party.get("id", ""))):
		return tr("GAME_TRAINING_AT_THE_GROUNDS")
	if is_mine_party(str(party.get("id", ""))):
		return tr("GAME_MINING")
	var duty := str(party.get("duty", ""))
	if duty == "":
		return tr("COMMON_NO_DUTY_SET")
	var text := "%s · %s" % I18n.a([duty_label(duty), duty_target_label(party)])
	if bool(party.get("duty_repeat", false)):
		text += tr("COMMON_REPEAT")
	return text


func duty_label(duty: String) -> String:
	match duty:
		"hunt":
			return tr("COMMON_HUNT")
		"mission":
			return tr("COMMON_MISSION")
		"dungeon":
			return tr("COMMON_DUNGEON")
		"train":
			return tr("COMMON_TRAINING")
		"defend":
			return tr("GAME_GUARD")
		"mine":
			return tr("COMMON_MINE")
		_:
			return tr("COMMON_STANDBY")


func member_party_kind(member_id: String) -> String:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		for mid in party.get("member_ids", []):
			if str(mid) == member_id:
				return str(party.get("id", ""))
	return ""


func save_guild_party_formation(kind: String, slots: Array) -> bool:
	return set_guild_party(kind, slots, true)


func set_guild_party(kind: String, ids: Array, formation_save: bool = false, open_party_if_needed: bool = false) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(kind)
	if pid == "" or _party_index(pid) < 0:
		if kind == "train" or kind == "defend" or kind.begins_with("p"):
			pid = _ensure_party_slot(kind)
		else:
			emit_message(tr("GAME_UNKNOWN_PARTY"), true)
			return false
	var party := _party_by_id(pid)
	if str(party.get("duty_status", "idle")) == "running" or is_party_training(pid):
		emit_message(tr("GAME_IS_ON_DUTY_SO_ITS_MEMBERS") % I18n.a(guild_party_label(pid)), true)
		return false
	var previous_slots := _reconcile_party_slots(party, party.get("member_ids", []))
	var cleaned: Array = []
	var explicit_slots: Array = []
	var seen := {}
	for raw in ids:
		var mid := str(raw)
		if formation_save and explicit_slots.size() >= PARTY_SIZE_MAX:
			break
		if mid == "" or seen.has(mid) or get_member_by_id(mid).is_empty():
			if formation_save:
				explicit_slots.append("")
			continue
		var other_id := member_party_kind(mid)
		if other_id != "" and other_id != pid:
			var other := _party_by_id(other_id)
			if str(other.get("duty_status", "")) == "running" or is_party_training(other_id):
				emit_message(tr("GAME_IS_ON_DUTY_WITH_ANOTHER_PARTY") % I18n.a(str(get_member_by_id(mid).get("name", mid))), true)
				return false
		seen[mid] = true
		cleaned.append(mid)
		if formation_save:
			explicit_slots.append(mid)
		if cleaned.size() >= PARTY_SIZE_MAX:
			break
	for other in guild_party_list:
		if typeof(other) != TYPE_DICTIONARY:
			continue
		if str(other.get("id", "")) == pid:
			continue
		var other_slots := _reconcile_party_slots(other, other.get("member_ids", []))
		var kept: Array = []
		for mid2 in other.get("member_ids", []):
			if not cleaned.has(str(mid2)):
				kept.append(str(mid2))
		if kept.size() != (other.get("member_ids", []) as Array).size():
			for j in other_slots.size():
				if cleaned.has(str(other_slots[j])):
					other_slots[j] = ""
			_store_party_slots(other, other_slots)
		other["member_ids"] = kept
	party["member_ids"] = cleaned
	if formation_save:
		_store_party_slots(party, explicit_slots)
	elif previous_slots.has(""):
		var previous := {"formation_slots": previous_slots}
		_store_party_slots(party, _reconcile_party_slots(previous, cleaned))
	else:
		party.erase("formation_slots")
	_sync_hunt_in_party_flags()
	if not formation_save or open_party_if_needed:
		ensure_open_party_slot()
	save_game()
	state_changed.emit()
	emit_message(tr("GAME_SAVED_MEMBERS") % I18n.a([guild_party_label(pid), cleaned.size()]))
	return true


func toggle_member_in_party(kind: String, member_id: String) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(kind)
	if pid == "" or get_member_by_id(member_id).is_empty():
		return false
	var current: Array = get_guild_party_slots(pid).duplicate()
	var sid := str(member_id)
	if current.has(sid):
		current[current.find(sid)] = ""
	else:
		if _compact_party_slots(current).size() >= PARTY_SIZE_MAX:
			emit_message(tr("COMMON_THE_PARTY_IS_FULL_MAX") % PARTY_SIZE_MAX, true)
			return false
		var hole := current.find("")
		if hole >= 0:
			current[hole] = sid
		else:
			current.append(sid)
	return set_guild_party(pid, current, true, true)


## Combat-derived preview — same formulas as CombatCharacter.setup_from_member,
## plus CP layer fields (equipment-aware). Crit/dodge use CP defaults until combat owns them.
func compute_combat_preview(member: Dictionary) -> Dictionary:
	var detail := compute_combat_power_detail(member)
	if detail.is_empty():
		return {}
	return {
		"hp": int(detail.get("hp", 0)),
		"mp": int(detail.get("mp", 0)),
		"mp_own": float(detail.get("mp_own", 0)),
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
	var mult := 1.0
	for slot_m in ["weapon", "armor", "accessory"]:
		var entry_m := _normalize_equip_entry(eq.get(slot_m, ""))
		var item_m := get_item(str(entry_m.get("id", "")))
		if item_m.has("hp_mp_mult"):
			mult = maxf(mult, float(item_m.get("hp_mp_mult", 1.0)))
	totals["hp_mp_mult"] = mult
	return totals


## The others in the party of the player's lord, whose mean stats the lord fights with.
func lord_party_mates() -> Array:
	var out: Array = []
	var party := member_party_kind("m_lord")
	if party == "":
		return out
	for mid in get_guild_party(party):
		var m := get_member_by_id(str(mid))
		if not m.is_empty() and str(m.get("job", "")) != "lord" and not is_mine_worker(str(mid)):
			out.append(m)
	return out


## MP left, for display. A full bar stays full when the party mean made it longer.
func shown_mp(member: Dictionary, preview: Dictionary) -> int:
	var full := float(preview.get("mp", 0))
	var left := float(member.get("mp", full))
	if is_equal_approx(left, float(preview.get("mp_own", full))):
		left = full
	return int(roundf(clampf(left, 0.0, full)))


## mates: used for a lord only. The player's lord takes its own party when none are given.
func compute_combat_power_detail(member: Dictionary, override_equip: Dictionary = {}, mates: Array = []) -> Dictionary:
	if member.is_empty():
		return {}
	var bal := _combat_balance if not _combat_balance.is_empty() else _read_json("res://data/combat/balance_combat.json")
	var bonus := get_equipment_bonuses(member, override_equip)
	return CombatPowerCalculatorScript.compute(member, bal, bonus, CombatPowerConfigScript.get_config(),
		lord_party_mates() if mates.is_empty() and str(member.get("id", "")) == "m_lord" else mates)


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
		emit_message(tr("GAME_THIS_SLOT_CANT_BE_UNEQUIPPED"), true)
		return false
	for m in members:
		if str(m.get("id", "")) != member_id:
			continue
		var eq: Dictionary = m.get("equipment", {})
		if typeof(eq) != TYPE_DICTIONARY:
			eq = {"weapon": "", "armor": "", "accessory": ""}
		var entry := _normalize_equip_entry(eq.get(slot, ""))
		if str(entry.get("id", "")) == "":
			emit_message(tr("GAME_NOTHING_IS_EQUIPPED_IN_THAT_SLOT"), true)
			return false
		eq[slot] = ""
		m["equipment"] = eq
		var slot_name := str({"weapon": tr("COMMON_WEAPON"), "armor": tr("COMMON_ARMOR"), "accessory": tr("COMMON_ACCESSORY")}.get(slot, slot))
		emit_message(tr("GAME_TOOK_OFF_THEIR_GEAR") % I18n.a([m.get("name"), slot_name]))
		state_changed.emit()
		save_game()
		return true
	emit_message(tr("GAME_MEMBER_NOT_FOUND"), true)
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
	if typeof(guild_party_list) != TYPE_ARRAY:
		guild_party_list = []
	if guild_party_list.is_empty():
		guild_party_list.append(_blank_party("p1"))
	if expedition_party_id == "" or _party_index(expedition_party_id) < 0:
		expedition_party_id = str(guild_party_list[0].get("id", "p1"))
	expedition_party_kind = expedition_party_id
	_refresh_legacy_party_mirror()


func _blank_party(pid: String) -> Dictionary:
	return {
		"id": pid,
		"member_ids": [],
		"tactic": PartyTactics.BALANCED,
		"duty": "",
		"duty_target": "",
		"duty_village": "",
		"duty_status": "idle",
		"duty_total_min": 0,
		"duty_left_min": 0,
		"duty_design": 1,
		"duty_rec_level": 1,
		"duty_repeat": false,
		"train_status": "idle",
		"train_village": "",
		"train_total_min": 0,
		"train_left_min": 0,
	}


func _party_index(pid: String) -> int:
	for i in guild_party_list.size():
		var party = guild_party_list[i]
		if typeof(party) == TYPE_DICTIONARY and str(party.get("id", "")) == pid:
			return i
	return -1


func _party_by_id(pid: String) -> Dictionary:
	var idx := _party_index(pid)
	if idx < 0:
		return {}
	var party = guild_party_list[idx]
	return party if typeof(party) == TYPE_DICTIONARY else {}


func _party_id_at(index: int) -> String:
	if index < 0 or index >= guild_party_list.size():
		return ""
	var party = guild_party_list[index]
	return str(party.get("id", "")) if typeof(party) == TYPE_DICTIONARY else ""


func _ensure_party_slot(kind: String) -> String:
	_ensure_guild_parties()
	if kind.begins_with("p") and _party_index(kind) < 0:
		guild_party_list.append(_blank_party(kind))
		return kind
	var want := 2 if kind == "train" else 3
	while guild_party_list.size() < want:
		guild_party_list.append(_blank_party("p%d" % (guild_party_list.size() + 1)))
	return _party_id_at(want - 1)


func _refresh_legacy_party_mirror() -> void:
	guild_parties = {"hunt": [], "train": [], "defend": []}
	var exp := _party_by_id(expedition_party_id)
	if not exp.is_empty():
		guild_parties["hunt"] = exp.get("member_ids", []).duplicate()
	if guild_party_list.size() > 1:
		guild_parties["train"] = guild_party_list[1].get("member_ids", []).duplicate()
	if guild_party_list.size() > 2:
		guild_parties["defend"] = guild_party_list[2].get("member_ids", []).duplicate()


func _seed_starting_parties() -> void:
	guild_party_list = []
	expedition_party_id = "p1"
	auto_form_all_parties(false)


func _load_guild_parties(raw) -> void:
	guild_party_list = []
	var data: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	var listed = data.get("guild_party_list", null)
	if typeof(listed) == TYPE_ARRAY and not listed.is_empty():
		var claimed := {}
		for entry in listed:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var pid := str(entry.get("id", ""))
			if pid == "":
				pid = "p%d" % (guild_party_list.size() + 1)
			var party := _blank_party(pid)
			for key in ["duty", "duty_target", "duty_village", "duty_status"]:
				party[key] = str(entry.get(key, party[key]))
			for key2 in ["duty_total_min", "duty_left_min", "duty_design", "duty_rec_level"]:
				party[key2] = int(entry.get(key2, party[key2]))
			party["duty_repeat"] = bool(entry.get("duty_repeat", false))
			party["tactic"] = PartyTactics.valid(str(entry.get("tactic", "")))
			party["train_status"] = str(entry.get("train_status", "idle"))
			party["train_village"] = str(entry.get("train_village", ""))
			party["train_total_min"] = int(entry.get("train_total_min", 0))
			party["train_left_min"] = int(entry.get("train_left_min", 0))
			if party["train_status"] != "running":
				party["train_status"] = "idle"
				party["train_left_min"] = 0
			var ids: Array = []
			for mid in entry.get("member_ids", []):
				var sid := str(mid)
				if sid == "" or claimed.has(sid) or get_member_by_id(sid).is_empty():
					continue
				claimed[sid] = true
				ids.append(sid)
				if ids.size() >= PARTY_SIZE_MAX:
					break
			if str(party.get("duty", "")) == "defend":
				## Retired defense duty: return saved parties to standby.
				party["duty"] = ""
				party["duty_target"] = ""
				party["duty_village"] = ""
				party["duty_status"] = "idle"
				party["duty_total_min"] = 0
				party["duty_left_min"] = 0
				party["duty_repeat"] = false
			party["member_ids"] = ids
			if typeof(entry.get("formation_slots", null)) == TYPE_ARRAY:
				party["formation_slots"] = (entry["formation_slots"] as Array).duplicate()
				_store_party_slots(party, _reconcile_party_slots(party, ids))
			guild_party_list.append(party)
	else:
		var legacy = data.get("guild_parties", data if data.has("hunt") else null)
		var buckets := {"hunt": [], "train": [], "defend": []}
		if typeof(legacy) == TYPE_DICTIONARY:
			for kind in GUILD_PARTY_KINDS:
				var src = legacy.get(kind, [])
				if typeof(src) != TYPE_ARRAY:
					continue
				for mid in src:
					var sid := str(mid)
					if get_member_by_id(sid).is_empty():
						continue
					var taken := false
					for other in GUILD_PARTY_KINDS:
						if buckets[other].has(sid):
							taken = true
							break
					if not taken:
						buckets[kind].append(sid)
		if buckets["hunt"].is_empty() and buckets["train"].is_empty() and buckets["defend"].is_empty():
			for m in members:
				if bool(m.get("in_party", false)):
					buckets["hunt"].append(str(m.get("id")))
		var order := ["hunt", "train", "defend"]
		for i in order.size():
			var ids2: Array = buckets[order[i]]
			if i > 0 and ids2.is_empty():
				continue
			var party2 := _blank_party("p%d" % (guild_party_list.size() + 1))
			party2["member_ids"] = ids2
			guild_party_list.append(party2)
	if guild_party_list.is_empty():
		guild_party_list.append(_blank_party("p1"))
	_ensure_guild_parties()
	_sync_hunt_in_party_flags()
	ensure_open_party_slot()
	if selected_guild_member_id == "" or get_member_by_id(selected_guild_member_id).is_empty():
		if not members.is_empty():
			selected_guild_member_id = str(members[0].get("id", ""))


func _sync_hunt_in_party_flags() -> void:
	_ensure_guild_parties()
	var hunt_set := {}
	for mid in get_guild_party(expedition_party_id):
		hunt_set[str(mid)] = true
	for m in members:
		m["in_party"] = hunt_set.has(str(m.get("id", "")))
	_refresh_legacy_party_mirror()


func auto_form_all_parties(announce: bool = true) -> bool:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) == TYPE_DICTIONARY and (str(party.get("duty_status", "")) == "running" or is_party_training(str(party.get("id", "")))):
			if announce:
				emit_message(tr("GAME_A_PARTY_IS_ON_DUTY_SO"), true)
			return false
	var lord_id := ""
	var pool: Array = []
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if bool(m.get("injured", false)):
			continue
		if str(m.get("job", "")) == "lord":
			lord_id = str(m.get("id", ""))
		else:
			pool.append(m)
	pool.sort_custom(func(a, b):
		var la := int(a.get("level", 1))
		var lb := int(b.get("level", 1))
		if la == lb:
			return get_member_combat_power_value(a) > get_member_combat_power_value(b)
		return la > lb
	)
	var formed: Array = []
	var first: Array = []
	if lord_id != "":
		first.append(lord_id)
	first.append_array(_pick_balanced_ids(pool, PARTY_SIZE_MAX - first.size()))
	formed.append(first)
	while pool.size() >= PARTY_DUTY_MIN:
		formed.append(_pick_balanced_ids(pool, PARTY_SIZE_MAX))
	guild_party_list = []
	for i in formed.size():
		var party := _blank_party("p%d" % (i + 1))
		_store_auto_formation(party, _auto_formation_slots(formed[i]))
		guild_party_list.append(party)
	if guild_party_list.is_empty():
		guild_party_list.append(_blank_party("p1"))
	expedition_party_id = "p1"
	expedition_party_kind = "p1"
	_sync_hunt_in_party_flags()
	ensure_open_party_slot()
	if announce:
		save_game()
		state_changed.emit()
		emit_message(tr("GAME_AUTO_SETUP_DONE_PARTIES") % guild_party_list.size())
	return true


## Shared front/back classification for auto formation and 진형 변경.
func formation_row_for_job(job: String) -> String:
	if job in FORMATION_FRONT_JOBS:
		return "front"
	if job in FORMATION_BACK_JOBS:
		return "back"
	return ""


func _store_auto_formation(party: Dictionary, slots: Array) -> void:
	party["member_ids"] = _compact_party_slots(slots)
	_store_party_slots(party, slots)


## Arrange selected members without changing who was selected.
func _auto_formation_slots(ids: Array) -> Array:
	return _auto_fill_formation_slots(["", "", "", "", ""], ids)


func _auto_fill_formation_slots(existing: Array, picked: Array) -> Array:
	var front: Array = []
	var healers: Array = []
	var back: Array = []
	var other: Array = []
	for raw in picked:
		var mid := str(raw)
		var job := str(get_member_by_id(mid).get("job", ""))
		var row := formation_row_for_job(job)
		if job == "lord":
			front.push_front(mid)
		elif row == "front":
			front.append(mid)
		elif job == "healer":
			healers.append(mid)
		elif row == "back":
			back.append(mid)
		else:
			other.append(mid)
	return _auto_place_formation_slots(existing.duplicate(), front, healers, back, other)


func _place_formation_member(slots: Array, mid: String, indices: Array) -> bool:
	for i in indices:
		if str(slots[i]) == "":
			slots[i] = mid
			return true
	return false


func _auto_place_formation_slots(slots: Array, front: Array, healers: Array, back: Array, other: Array) -> Array:
	while slots.size() < PARTY_SIZE_MAX:
		slots.append("")
	var overflow_healers: Array = []
	var overflow_back: Array = []
	var overflow_front: Array = []
	## Healers take back slots first, starting with back-left (slot 4).
	for mid in healers:
		if not _place_formation_member(slots, str(mid), [3, 4]):
			overflow_healers.append(mid)
	for mid in back:
		if not _place_formation_member(slots, str(mid), [3, 4]):
			overflow_back.append(mid)
	for mid in front:
		if not _place_formation_member(slots, str(mid), [0, 1, 2]):
			overflow_front.append(mid)
	for mid in overflow_front + overflow_back + other + overflow_healers:
		var row := formation_row_for_job(str(get_member_by_id(str(mid)).get("job", "")))
		var order: Array = [3, 4, 0, 1, 2] if row == "back" else [0, 1, 2, 3, 4]
		_place_formation_member(slots, str(mid), order)
	return _trim_party_slots(slots)


func _pick_balanced_ids(pool: Array, need: int) -> Array:
	var picked: Array = []
	if need <= 0:
		return picked
	for job in ["tank", "dps", "healer", "mage"]:
		if picked.size() >= need:
			break
		for i in pool.size():
			if str(pool[i].get("job", "")) == job:
				picked.append(str(pool[i].get("id", "")))
				pool.remove_at(i)
				break
	while picked.size() < need and not pool.is_empty():
		picked.append(str(pool[0].get("id", "")))
		pool.remove_at(0)
	return picked


func set_party_duty(party_id: String, duty: String, target: String = "", village_id: String = "") -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if pid == expedition_party_id:
		emit_message(tr("GAME_THE_LORD_LEADS_THE_LORDS_PARTY"), true)
		return false
	if str(party.get("duty_status", "")) == "running" or is_party_training(pid):
		emit_message(tr("GAME_YOU_CANT_CHANGE_THE_DUTY_OF"), true)
		return false
	if duty != "" and not PARTY_DUTIES.has(duty):
		emit_message(tr("GAME_UNKNOWN_DUTY"), true)
		return false
	var vid := village_id if village_id != "" else current_village_town_id()
	if duty == "train" and _refuse_training(pid, vid):
		return false
	if duty == "mission":
		if target == "" or get_active_quest(target, vid).is_empty():
			emit_message(tr("GAME_ONLY_QUESTS_ACCEPTED_IN_THIS_TOWN"), true)
			return false
	if duty == "hunt" or duty == "dungeon":
		var link := get_village_boss_link(vid)
		var expect := str(link.get("hunt_id" if duty == "hunt" else "dungeon_id", ""))
		if target == "":
			target = expect
		if target == "" or target != expect:
			emit_message(tr("GAME_ONLY_THIS_TOWNS_HUNTING_GROUND_AND"), true)
			return false
	party["duty"] = duty
	party["duty_target"] = target if duty != "" else ""
	party["duty_village"] = vid if duty != "" else ""
	party["duty_status"] = "idle"
	if duty == "":
		party["duty_repeat"] = false
	save_game()
	_notify_duty_state_changed()
	emit_message(tr("GAME_DUTY") % I18n.a([guild_party_label(pid), duty_label(duty) if duty != "" else tr("COMMON_STANDBY")]))
	return true


func set_party_duty_repeat(party_id: String, enabled: bool) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if pid == expedition_party_id:
		emit_message(tr("GAME_THE_LORDS_PARTY_CANT_TAKE_REPEATING"), true)
		return false
	if enabled and str(party.get("duty", "")) == "":
		emit_message(tr("GAME_SET_A_DUTY_FIRST"), true)
		return false
	party["duty_repeat"] = enabled
	save_game()
	state_changed.emit()
	if enabled:
		emit_message(tr("GAME_WILL_REPEAT_ITS_DUTY") % I18n.a(guild_party_label(pid)))
		var status := str(party.get("duty_status", ""))
		if status == "idle" or status == "done":
			if status == "done":
				party["duty_status"] = "idle"
			if not start_party_duty(pid):
				party["duty_repeat"] = false
				save_game()
				state_changed.emit()
				return false
	else:
		emit_message(tr("GAME_STOPPED_REPEATING") % I18n.a(guild_party_label(pid)))
	return true


func _party_has_injured(ids: Array) -> bool:
	for mid in ids:
		if bool(get_member_by_id(str(mid)).get("injured", false)):
			return true
	return false


func _stop_party_duty_repeat(party: Dictionary, reason: String) -> void:
	party["duty_repeat"] = false
	emit_message(tr("GAME_STOPPED_REPEATING_2") % I18n.a([
		guild_party_label(str(party.get("id", ""))), reason
	]), true)


func _continue_party_duty_if_repeating(party: Dictionary) -> void:
	if not bool(party.get("duty_repeat", false)):
		return
	var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
	if _party_has_injured(ids):
		_stop_party_duty_repeat(party, tr("GAME_INJURED_MEMBERS_NEED_TREATMENT_AT_THE"))
		save_game()
		return
	if str(party.get("duty", "")) == "train":
		var blocked := training_block_reason(str(party.get("id", "")), str(party.get("duty_village", "")))
		if blocked != "":
			_stop_party_duty_repeat(party, blocked)
			save_game()
			return
	party["duty_status"] = "idle"
	party["duty_left_min"] = 0
	if start_party_duty(str(party.get("id", ""))):
		return
	party["duty_status"] = "done"
	_stop_party_duty_repeat(party, tr("GAME_THE_NEXT_DUTY_CANT_START"))
	save_game()


func _notify_duty_state_changed() -> void:
	if _duty_batch:
		_duty_batch_changed = true
		return
	state_changed.emit()


func distribute_party_duties_evenly() -> bool:
	_ensure_guild_parties()
	var vid := current_village_town_id()
	var link := get_village_boss_link(vid)
	var hunt_id := str(link.get("hunt_id", ""))
	var dungeon_id := str(link.get("dungeon_id", ""))
	var missions: Array = mission_duty_choices(vid)
	var duties: Array = []
	for duty in EVEN_DUTY_CYCLE:
		if duty == "hunt" and hunt_id == "":
			continue
		if duty == "dungeon" and dungeon_id == "":
			continue
		if duty == "mission" and missions.is_empty():
			continue
		duties.append(duty)
	if duties.is_empty():
		emit_message(tr("GAME_NO_DUTY_TO_SHARE_OUT_CHECK"), true)
		return false
	if missions.is_empty() and EVEN_DUTY_CYCLE.has("mission"):
		emit_message(tr("GAME_NO_ACCEPTED_QUEST_SO_ONLY_TRAINING"))
	var eligible: Array = []
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		var pid := str(party.get("id", ""))
		if pid == "" or pid == expedition_party_id:
			continue
		if str(party.get("duty_status", "")) == "running" or is_party_training(pid):
			continue
		var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
		ids = _compact_party_slots(ids)
		if ids.size() < PARTY_DUTY_MIN or _party_has_injured(ids):
			continue
		eligible.append(pid)
	if eligible.is_empty():
		emit_message(tr("GAME_NO_DELEGATED_PARTY_TO_SHARE_DUTIES"), true)
		return false
	## The weakest party chooses first, so it gets the training ground if that is free and still helps.
	eligible.sort_custom(func(a, b):
		var gap := _party_avg_level(get_guild_party(a)) - _party_avg_level(get_guild_party(b))
		return gap < 0.0 if gap != 0.0 else str(a).naturalnocasecmp_to(str(b)) < 0)
	var weakest := str(eligible[0])
	var trains := party_in_training() == "" and gold >= party_training_cost(weakest) \
		and _party_avg_level(get_guild_party(weakest)) < float(training_level_cap(vid))
	duties.erase("train")
	var started := 0
	_duty_batch = true
	for i in eligible.size():
		var pid := str(eligible[i])
		var duty := "train"
		if i > 0 or not trains:
			if duties.is_empty():
				continue
			duty = str(duties[(i - int(trains)) % duties.size()])
		var target := ""
		match duty:
			"hunt":
				target = hunt_id
			"dungeon":
				target = dungeon_id
			"mission":
				var choice: Dictionary = missions[i % missions.size()]
				target = str(choice.get("id", ""))
			"train":
				target = "training"
		var party := _party_by_id(pid)
		if str(party.get("duty_status", "")) == "done":
			party["duty_status"] = "idle"
		if not set_party_duty(pid, duty, target, vid):
			continue
		party = _party_by_id(pid)
		party["duty_repeat"] = true
		if start_party_duty(pid):
			started += 1
		else:
			party["duty_repeat"] = false
	_duty_batch = false
	if _duty_batch_save:
		_duty_batch_save = false
		save_game()
	if _duty_batch_changed:
		_duty_batch_changed = false
		state_changed.emit()
	if started <= 0:
		emit_message(tr("GAME_COULDNT_START_SHARING_DUTIES"), true)
		return false
	emit_message(tr("GAME_TRAINING_HUNTS_MISSIONS_AND_DUNGEONS_ARE") % started)
	return true


## What a delegated duty takes, shown before it is assigned and used when it starts.
func party_duty_minutes(duty: String) -> int:
	return training_duration_min() if duty == "train" else int(DUTY_MINUTES.get(duty, 360))


func party_duty_gold(party_id: String, duty: String) -> int:
	return party_training_cost(party_id) if duty == "train" else 0


## Everything a delegated party could do next in this village:
## [{duty, target, label, block}], where block says why it cannot start now.
func party_duty_choices(party_id: String) -> Array:
	var vid := current_village_town_id()
	var link := get_village_boss_link(vid)
	var rows: Array = []
	for duty in PARTY_DUTIES:
		if duty == "mission":
			for quest in mission_duty_choices(vid):
				rows.append({"duty": duty, "target": str(quest.get("id", ""))})
			continue
		var target := "training" if duty == "train" else str(link.get("%s_id" % duty, ""))
		if target != "":
			rows.append({"duty": duty, "target": target})
	for row in rows:
		var bits: Array = [duty_label(row.duty), duty_target_label({"duty": row.duty, "duty_target": row.target, "duty_village": vid}),
			_format_game_minutes(party_duty_minutes(row.duty))]
		var cost := party_duty_gold(party_id, row.duty)
		if cost > 0:
			bits.append(tr("DUTY_GOLD") % str(cost))
		row["label"] = I18n.join(" · ", PackedStringArray(bits))
		row["block"] = party_duty_block_reason(party_id, row.duty, vid)
	return rows


## Why a delegated party cannot start this duty now. "" when it can.
func party_duty_block_reason(party_id: String, duty: String, village_id: String = "") -> String:
	var ids := get_guild_party(party_id)
	if ids.size() < PARTY_DUTY_MIN:
		return tr("GAME_A_DELEGATED_DUTY_NEEDS_AT_LEAST") % PARTY_DUTY_MIN
	if _party_has_injured(ids):
		return tr("GAME_A_PARTY_WITH_INJURED_MEMBERS_CANT_2")
	if is_mine_party(party_id):
		return tr("GAME_A_PARTY_AT_THE_MINE_CANT")
	if duty != "train":
		return ""
	if gold < party_duty_gold(party_id, duty):
		return tr("GAME_NOT_ENOUGH_GOLD")
	return training_block_reason(party_id, village_id)


func start_party_duty(party_id: String) -> bool:
	_ensure_guild_parties()
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty() or pid == expedition_party_id:
		emit_message(tr("GAME_ONLY_DELEGATED_PARTIES_CAN_START_DUTIES"), true)
		return false
	if str(party.get("duty_status", "")) == "running":
		emit_message(tr("GAME_ALREADY_ON_DUTY"), true)
		return false
	if is_mine_party(pid):
		emit_message(tr("GAME_A_PARTY_AT_THE_MINE_CANT"), true)
		return false
	if is_party_training(pid):
		emit_message(tr("GAME_A_PARTY_IN_TRAINING_CANT_START"), true)
		return false
	var duty := str(party.get("duty", ""))
	if duty == "":
		emit_message(tr("GAME_SET_A_DUTY_FIRST"), true)
		return false
	var ids: Array = party.get("member_ids", [])
	if ids.size() < PARTY_DUTY_MIN:
		emit_message(tr("GAME_A_DELEGATED_DUTY_NEEDS_AT_LEAST") % PARTY_DUTY_MIN, true)
		return false
	for mid in ids:
		var m := get_member_by_id(str(mid))
		if bool(m.get("injured", false)):
			emit_message(tr("GAME_A_PARTY_WITH_INJURED_MEMBERS_CANT_2"), true)
			return false
	if duty == "train":
		if _refuse_training(pid, str(party.get("duty_village", ""))):
			return false
		var cost := party_duty_gold(pid, duty)
		if not spend_gold(cost):
			return false
	var vid := str(party.get("duty_village", current_village_town_id()))
	var design := _village_design_band(vid)
	party["duty_design"] = design
	party["duty_rec_level"] = _duty_rec_level(duty, str(party.get("duty_target", "")), vid)
	party["duty_status"] = "running"
	party["duty_total_min"] = party_duty_minutes(duty)
	party["duty_left_min"] = int(party["duty_total_min"])
	save_game()
	_notify_duty_state_changed()
	emit_message(tr("GAME_STARTED_A_DUTY") % I18n.a([guild_party_label(pid), duty_label(duty)]))
	return true


func ack_party_duty(party_id: String) -> bool:
	var party := _party_by_id(resolve_party_id(party_id))
	if party.is_empty() or str(party.get("duty_status", "")) != "done":
		return false
	party["duty_status"] = "idle"
	party["duty_left_min"] = 0
	save_game()
	state_changed.emit()
	return true


func unread_duty_reports() -> Array:
	var out: Array = []
	for report in duty_reports:
		if typeof(report) != TYPE_DICTIONARY:
			continue
		if not bool(report.get("seen", false)):
			out.append(report)
	return out


func latest_duty_report(party_id: String = "") -> Dictionary:
	var pid := resolve_party_id(party_id) if party_id != "" else ""
	for report in duty_reports:
		if typeof(report) != TYPE_DICTIONARY:
			continue
		if pid == "" or str(report.get("party_id", "")) == pid:
			return report
	return {}


func mark_duty_report_seen(report_id: String) -> void:
	for report in duty_reports:
		if typeof(report) != TYPE_DICTIONARY:
			continue
		if str(report.get("id", "")) != report_id:
			continue
		report["seen"] = true
		save_game()
		state_changed.emit()
		return


func _grant_duty_items(duty: String, target: String, success: bool) -> Array:
	var gained: Array = []
	if not success:
		return gained
	var counts := {}
	if duty == "hunt":
		var hunt := get_hunt_def(target)
		var table: Dictionary = hunt.get("reward_table", {}) if typeof(hunt.get("reward_table", {})) == TYPE_DICTIONARY else {}
		var mats: Array = table.get("materials", []) if typeof(table.get("materials", [])) == TYPE_ARRAY else []
		var valid: Array = []
		for raw in mats:
			var mid := str(raw)
			if mid != "" and not get_item(mid).is_empty():
				valid.append(mid)
		for _i in 2:
			if valid.is_empty():
				break
			var picked := str(valid[randi() % valid.size()])
			counts[picked] = int(counts.get(picked, 0)) + 1
	elif duty == "dungeon":
		var dungeon := get_dungeon_def(target)
		var boss := get_boss_def(str(dungeon.get("boss_id", "")))
		var rewards: Dictionary = boss.get("rewards", {}) if typeof(boss.get("rewards", {})) == TYPE_DICTIONARY else {}
		for entry in rewards.get("materials", []):
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var mid := str(entry.get("id", ""))
			var qty := maxi(1, int(int(entry.get("qty", 1)) / 2))
			if mid == "" or get_item(mid).is_empty():
				continue
			counts[mid] = int(counts.get(mid, 0)) + qty
	for mid in counts.keys():
		var qty := int(counts[mid])
		if qty <= 0:
			continue
		add_item(str(mid), qty)
		var item := get_item(str(mid))
		gained.append({
			"id": str(mid),
			"name": str(item.get("name", mid)),
			"qty": qty,
		})
	return gained


func advance_game_minutes(amount: int) -> void:
	for _i in maxi(0, amount):
		_advance_game_minute()
	state_changed.emit()


func _advance_game_minute() -> void:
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
		_accrue_castle_tax_hour()
		_accrue_mine_hour()
	_tick_party_duties()
	_tick_party_training()


func _tick_party_duties() -> void:
	_ensure_guild_parties()
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		if str(party.get("duty_status", "")) != "running":
			continue
		party["duty_left_min"] = int(party.get("duty_left_min", 0)) - 1
		if int(party["duty_left_min"]) <= 0:
			_resolve_party_duty(party)


func duty_target_label(party: Dictionary) -> String:
	var duty := str(party.get("duty", ""))
	var target := str(party.get("duty_target", ""))
	var vid := str(party.get("duty_village", ""))
	match duty:
		"hunt":
			var hunt := get_hunt_def(target)
			return str(hunt.get("name", target if target != "" else tr("COMMON_HUNTING_GROUND")))
		"dungeon":
			var dungeon := get_dungeon_def(target)
			return str(dungeon.get("name", target if target != "" else tr("COMMON_DUNGEON")))
		"mission":
			var aq := get_active_quest(target, vid)
			return str(aq.get("name", target if target != "" else tr("COMMON_MISSION")))
		"train":
			return tr("COMMON_TRAINING_GROUND")
		"defend":
			return tr("GAME_GUILD_BASE")
		_:
			return tr("COMMON_STANDBY")


func duty_progress_text(party: Dictionary) -> String:
	var status := str(party.get("duty_status", "idle"))
	if status == "done":
		return tr("COMMON_DONE_SEE_RESULT")
	if status != "running":
		return tr("COMMON_STANDBY")
	var total := maxi(1, int(party.get("duty_total_min", 1)))
	var left := clampi(int(party.get("duty_left_min", 0)), 0, total)
	var done_frac := 1.0 - float(left) / float(total)
	match str(party.get("duty", "")):
		"mission":
			var tile := clampi(int(floor(done_frac * 7.0)) + 1, 1, 7)
			return tr("GAME_TILE_7") % tile
		"dungeon":
			var ddef := get_dungeon_def(str(party.get("duty_target", "")))
			var max_f := maxi(1, int(ddef.get("max_floor", 7)))
			var floor_n := clampi(int(floor(done_frac * float(max_f))) + 1, 1, max_f)
			return tr("GAME_FLOOR_N") % [floor_n, max_f]
		"hunt":
			return tr("GAME_HUNT_PROGRESS") % int(round(done_frac * 100.0))
		"train":
			return party_training_time_text(str(party.get("id", "")))
		"defend":
			return tr("GAME_ON_GUARD")
		_:
			return tr("COMMON_IN_PROGRESS")


func duty_remaining_text(party: Dictionary) -> String:
	if str(party.get("duty_status", "")) != "running":
		return ""
	return tr("GAME_LEFT") % I18n.a(_format_game_minutes(int(party.get("duty_left_min", 0))))


func _format_game_minutes(mins: int) -> String:
	var m := maxi(0, mins)
	var h := int(m / 60)
	var mm := m % 60
	if h <= 0:
		return tr("GAME_M") % mm
	if mm == 0:
		return tr("GAME_H") % h
	return tr("GAME_H_M") % [h, mm]


func party_status_rows() -> Array:
	_ensure_guild_parties()
	var rows: Array = []
	rows.append(_expedition_status_row())
	for party in guild_party_list:
		if typeof(party) != TYPE_DICTIONARY:
			continue
		var pid := str(party.get("id", ""))
		if pid == expedition_party_id:
			continue
		var ids: Array = party.get("member_ids", [])
		if ids.is_empty() and str(party.get("duty", "")) == "":
			continue
		var progress := duty_progress_text(party)
		var remaining := duty_remaining_text(party)
		var status := str(party.get("duty_status", "idle"))
		if is_party_training(pid) and str(party.get("train_status", "")) == "running":
			progress = party_training_time_text(pid)
			remaining = tr("GAME_LEFT_2") % I18n.a(_format_game_minutes(party_training_left_min(pid)))
			status = "running"
		rows.append({
			"party_id": pid,
			"label": guild_party_label(pid),
			"duty": str(party.get("duty", "")),
			"duty_label": duty_label(str(party.get("duty", ""))),
			"target": duty_target_label(party),
			"progress": progress,
			"remaining": remaining,
			"status": status,
			"count": ids.size(),
		})
	var standby := 0
	for m in members:
		if member_party_kind(str(m.get("id", ""))) == "":
			standby += 1
	if standby > 0:
		rows.append({
			"party_id": "",
			"label": tr("COMMON_STANDBY"),
			"duty": "",
			"duty_label": tr("COMMON_STANDBY"),
			"target": tr("COMMON_MEMBERS") % standby,
			"progress": tr("GAME_NO_PARTY"),
			"remaining": "",
			"status": "standby",
			"count": standby,
		})
	return rows


func _expedition_status_row() -> Dictionary:
	var progress := tr("GAME_IN_TOWN")
	var target := tr("GAME_READY_TO_GO")
	if active_mission_quest_id != "":
		var run := get_mission_run(active_mission_quest_id, active_mission_village_id)
		var aq := get_active_quest(active_mission_quest_id, active_mission_village_id)
		target = str(aq.get("name", tr("COMMON_MISSION")))
		progress = tr("GAME_TILE") % [int(run.get("current_tile", 1)), int(run.get("tile_count", 7))]
	elif active_hunt_id != "":
		var hunt := get_hunt_def(active_hunt_id)
		target = str(hunt.get("name", active_hunt_id))
		progress = tr("GAME_HUNTING")
	var remaining := ""
	var status := "expedition"
	if is_party_training(expedition_party_id):
		target = tr("COMMON_TRAINING_GROUND")
		progress = party_training_time_text(expedition_party_id)
		remaining = tr("GAME_LEFT_2") % I18n.a(_format_game_minutes(party_training_left_min(expedition_party_id)))
		status = "running"
	return {
		"party_id": expedition_party_id,
		"label": tr("GAME_LORDS_PARTY"),
		"duty": "expedition",
		"duty_label": tr("COMMON_LED_BY_LORD"),
		"target": target,
		"progress": progress,
		"remaining": remaining,
		"status": status,
		"count": get_guild_party(expedition_party_id).size(),
	}


func _duty_rec_level(duty: String, target: String, village_id: String) -> int:
	var summary := village_content_summary(village_id)
	if duty == "hunt":
		return int(summary.get("hunt_level_min", 1))
	if duty == "dungeon":
		return int(summary.get("dungeon_level", 1))
	if duty == "mission":
		var aq := get_active_quest(target, village_id)
		var run: Dictionary = aq.get("mission_run", {}) if typeof(aq.get("mission_run", {})) == TYPE_DICTIONARY else {}
		return int(run.get("enemy_level", 1))
	return 1


## Chance (0–1) that the running duty succeeds. The result roll and the info popup share it.
func party_duty_success_chance(party: Dictionary) -> float:
	if str(party.get("duty", "")) == "train":
		return 1.0
	var ids: Array = party.get("member_ids", [])
	var chance := 0.62 + (_party_avg_level(ids) - float(party.get("duty_rec_level", 1))) * 0.03
	if _party_has_job(ids, "healer"):
		chance += 0.08
	if _party_has_job(ids, "tank"):
		chance += 0.05
	return clampf(chance, 0.40, 0.92)


func _resolve_party_duty(party: Dictionary) -> void:
	var duty := str(party.get("duty", ""))
	var ids: Array = party.get("member_ids", [])
	var design := int(party.get("duty_design", 1))
	var chance := party_duty_success_chance(party)
	var success := true
	if duty_force_success == 0:
		success = false
	elif duty_force_success < 0:
		success = randf() <= chance
	var frac := 0.60 if success else 0.15
	var gold_frac := 0.50 if success else 0.12
	var row := leveling_village(design)
	var exp_gain := 0
	var gold_gain := 0
	var rep_gain := 0
	match duty:
		"hunt":
			exp_gain = int(round(float(row.get("hunt_path_target", 480)) * frac))
			gold_gain = int(round(float(50 + design * 25) * gold_frac))
		"mission":
			var aq := get_active_quest(str(party.get("duty_target", "")), str(party.get("duty_village", "")))
			var diff := str(int(aq.get("difficulty", 1)))
			var complete = row.get("mission_complete", {})
			var mission_exp := int(complete.get(diff, 24)) if typeof(complete) == TYPE_DICTIONARY else 24
			exp_gain = int(round(float(mission_exp + int(row.get("duty_mission_extra_exp", 80))) * frac))
			var mult := 1.0
			var bands = quest_file.get("village_band_mult", {})
			if typeof(bands) == TYPE_DICTIONARY:
				mult = float(bands.get(str(design), 1.0))
			gold_gain = int(round(float(aq.get("gold", 400)) * mult * gold_frac))
			rep_gain = int(round(float(aq.get("reputation", 8)) * mult * gold_frac))
		"dungeon":
			exp_gain = int(round(float(row.get("dungeon_complete", 300)) * frac))
			gold_gain = int(round(float(40 + design * 20) * gold_frac))
		"train":
			exp_gain = 0
		"defend":
			exp_gain = int(round(float(36 + design * 8) * (1.0 if success else 0.4)))
	var paid := 0
	var member_results: Array = []
	for mid in ids:
		var m := get_member_by_id(str(mid))
		if m.is_empty():
			continue
		var level_before := int(m.get("level", 1))
		var exp_before := int(m.get("exp", 0))
		var pay := 0
		if duty == "train":
			if not bool(m.get("injured", false)):
				pay = _train_member_once(m, training_level_cap(str(party.get("duty_village", ""))))
		else:
			pay = _member_content_exp(m, exp_gain, design, false)
			_apply_member_exp(m, pay)
		paid += 1
		var level_after := int(m.get("level", 1))
		member_results.append({
			"id": str(mid),
			"name": str(m.get("name", mid)),
			"job": str(m.get("job", "")),
			"portrait": str(m.get("portrait", "")),
			"level_before": level_before,
			"level_after": level_after,
			"exp_before": exp_before,
			"exp_after": int(m.get("exp", 0)),
			"exp_gained": pay,
			"exp_need_before": exp_to_next_level(level_before),
			"exp_to_next": exp_to_next_level(level_after),
			"injured": bool(m.get("injured", false)),
			"status": "부상" if bool(m.get("injured", false)) else "정상",
		})
	if gold_gain > 0:
		add_gold(gold_gain)
	if rep_gain > 0:
		reputation += rep_gain
	var items := _grant_duty_items(duty, str(party.get("duty_target", "")), success)
	var injured_name := ""
	if not success and duty != "train" and not ids.is_empty() and randf() < 0.45:
		var victim := str(ids[randi() % ids.size()])
		if mark_member_injured(victim, true):
			injured_name = str(get_member_by_id(victim).get("name", victim))
			for member_row in member_results:
				if typeof(member_row) == TYPE_DICTIONARY and str(member_row.get("id", "")) == victim:
					member_row["injured"] = true
					member_row["status"] = "부상"
	party["duty_status"] = "done"
	party["duty_left_min"] = 0
	var report := {
		"id": "r%d_%d" % [Time.get_ticks_msec(), duty_reports.size()],
		"party_id": str(party.get("id", "")),
		"party_label": guild_party_label(str(party.get("id", ""))),
		"duty": duty,
		"duty_label": duty_label(duty),
		"target": duty_target_label(party),
		"success": success,
		"gold": gold_gain,
		"reputation": rep_gain,
		"exp": exp_gain,
		"members": paid,
		"member_results": member_results,
		"items": items,
		"injured": injured_name,
		"seen": false,
		"time": time_text(),
	}
	duty_reports.push_front(report)
	if duty_reports.size() > 30:
		duty_reports.resize(30)
	var outcome := tr("COMMON_SUCCESS") if success else tr("COMMON_FAILURE")
	emit_message(tr("GAME_EXP_G_FAME") % I18n.a([
		guild_party_label(str(party.get("id", ""))), duty_label(duty), outcome, exp_gain, gold_gain, rep_gain
	]))
	save_game()
	_continue_party_duty_if_repeating(party)


func _party_avg_level(ids: Array) -> float:
	if ids.is_empty():
		return 1.0
	var total := 0
	var n := 0
	for mid in ids:
		var m := get_member_by_id(str(mid))
		if m.is_empty():
			continue
		total += int(m.get("level", 1))
		n += 1
	return float(total) / float(maxi(1, n))


func _party_has_job(ids: Array, job: String) -> bool:
	for mid in ids:
		if str(get_member_by_id(str(mid)).get("job", "")) == job:
			return true
	return false


func mission_duty_choices(village_id: String = "") -> Array:
	var vid := village_id if village_id != "" else current_village_town_id()
	var out: Array = []
	for q in _village_quest_list(vid):
		if typeof(q) != TYPE_DICTIONARY:
			continue
		out.append({"id": str(q.get("id", "")), "name": str(q.get("name", q.get("id", "")))})
	return out


# --- Dungeon vertical progression (separate from hunting-ground exploration) ---

func get_dungeon_def(dungeon_id: String) -> Dictionary:
	for d in dungeon_catalog.get("dungeons", []):
		if str(d.get("id", "")) == dungeon_id:
			return d
	return {}


func ensure_dungeon_progress(dungeon_id: String) -> Dictionary:
	if dungeon_progress.has(dungeon_id) and typeof(dungeon_progress[dungeon_id]) == TYPE_DICTIONARY:
		var existing: Dictionary = dungeon_progress[dungeon_id]
		if not existing.has("clear_count"):
			existing["clear_count"] = 0
		if not existing.has("level_bonus"):
			existing["level_bonus"] = int(existing.get("clear_count", 0))
		var def := get_dungeon_def(dungeon_id)
		if not def.is_empty():
			var max_f := maxi(1, int(def.get("max_floor", 1)))
			existing["current_floor"] = clampi(int(existing.get("current_floor", 1)), 1, max_f)
			existing["deepest_floor"] = clampi(int(existing.get("deepest_floor", 1)), 1, max_f)
			# Save compatibility: if an older B3 save already cleared a floor that is now a mid-boss floor, sync mid_boss_defeated.
			var cleared_arr: Array = existing.get("cleared", [])
			var bf: Dictionary = def.get("boss_floors", {})
			for fk in bf.keys():
				if str(bf[fk].get("type", "")) == "mid":
					var fi := int(fk)
					if cleared_arr.has(fi) or cleared_arr.has(float(fi)) or cleared_arr.has(str(fi)):
						existing["mid_boss_defeated"] = true
		return existing
	var fresh := {
		"current_floor": 1,
		"deepest_floor": 1,
		"visited": [1],
		"cleared": [],
		"floors": {},
		"mid_boss_defeated": false,
		"final_boss_defeated": false,
		"clear_count": 0,
		"level_bonus": 0,
		"run_exp": 0,
	}
	dungeon_progress[dungeon_id] = fresh
	return fresh


func dungeon_level_bonus(dungeon_id: String) -> int:
	if dungeon_id == "":
		return 0
	return clampi(int(ensure_dungeon_progress(dungeon_id).get("level_bonus", 0)), 0, 99)


func hunt_level_bonus(hunt_id: String = "") -> int:
	var hid := hunt_id if hunt_id != "" else active_hunt_id
	if hid == "":
		return 0
	var prog = hunt_progress.get(hid, {})
	if typeof(prog) != TYPE_DICTIONARY:
		return 0
	return clampi(int(prog.get("level_bonus", 0)), 0, 99)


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
	if debug_mode:
		var def := get_dungeon_def(dungeon_id)
		var max_f := int(def.get("max_floor", 1))
		return floor >= 1 and floor <= maxi(max_f, 1)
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
	if debug_mode:
		return true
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
		emit_message(tr("GAME_FLOOR_IS_STILL_LOCKED") % floor, true)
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


func mark_dungeon_floor_cleared(dungeon_id: String, floor: int, kills: int = 0) -> Dictionary:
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
	var bid := str(floor_def.get("boss_id", ""))
	if bid == "":
		var bf: Dictionary = get_dungeon_def(dungeon_id).get("boss_floors", {})
		bid = str(bf.get(str(floor), {}).get("boss_id", ""))
	if bid != "":
		bosses_cleared[bid] = true
	var dname := str(get_dungeon_def(dungeon_id).get("name", dungeon_id))
	var result := {
		"ok": true,
		"floor": floor,
		"boss": boss,
		"final_reset": false,
		"clear_count": int(prog.get("clear_count", 0)),
		"level_bonus": int(prog.get("level_bonus", 0)),
	}
	if boss == "final":
		## Final boss clear → bump mob levels and reset the whole dungeon map.
		var clears := int(prog.get("clear_count", 0)) + 1
		prog["clear_count"] = clears
		prog["level_bonus"] = clears
		prog["final_boss_defeated"] = true
		prog["mid_boss_defeated"] = false
		prog["cleared"] = []
		prog["floors"] = {}
		prog["current_floor"] = 1
		prog["visited"] = [1]
		prog["deepest_floor"] = 1
		var complete_exp := grant_dungeon_completion(dungeon_id)
		result["completion_exp"] = complete_exp
		prog["run_exp"] = 0
		result["final_reset"] = true
		result["clear_count"] = clears
		result["level_bonus"] = clears
		emit_message(tr("COMMON_FINAL_BOSS_DEFEATED_MAP_RESET_NEXT") % I18n.a([dname, clears]))
	else:
		emit_message(tr("GAME_F_CLEARED") % I18n.a([dname, floor]))
	dungeon_progress[dungeon_id] = prog
	save_game()
	state_changed.emit()
	return result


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
	## clear_count / level_bonus persist across regenerations (boss clears bump them).
	var def := get_hunt_def(hunt_id)
	if def.is_empty():
		emit_message(tr("GAME_HUNTING_GROUND_DATA_NOT_FOUND"), true)
		return {}
	active_hunt_id = hunt_id
	var prog: Dictionary = hunt_progress.get(hunt_id, {}) if typeof(hunt_progress.get(hunt_id, null)) == TYPE_DICTIONARY else {}
	var has_map := prog.has("map") and typeof(prog.get("map")) == TYPE_DICTIONARY and not (prog.get("map") as Dictionary).is_empty()
	var pending_reset := bool(prog.get("pending_map_reset", false))
	if force_new or not has_map or pending_reset:
		var seed_v: int = MazeGenerator.fresh_seed()
		var map: Dictionary = MazeGenerator.generate(def, seed_v)
		var kept_clears := int(prog.get("clear_count", 0))
		var kept_bonus := int(prog.get("level_bonus", kept_clears))
		var kept_goal := bool(prog.get("goal_boss_cleared", false))
		prog = {
			"map": map,
			"seed": seed_v,
			"runs": int(prog.get("runs", 0)) + 1,
			## Persist unlock for special encounters after at least one goal clear.
			"goal_boss_cleared": kept_goal,
			"clear_count": kept_clears,
			"level_bonus": kept_bonus,
			"pending_spawn_at_start": false,
			"pending_map_reset": false,
			"run_exp": 0,
			"exp_paid": 0,
		}
		hunt_progress[hunt_id] = prog
		save_game()
		state_changed.emit()
		var notes: PackedStringArray = []
		if debug_mode: ## The map seed only helps to replay a map while testing.
			notes.append("seed %d" % seed_v)
		if kept_bonus > 0:
			notes.append(tr("GAME_ENEMY_LV") % kept_bonus)
		var note := "" if notes.is_empty() else " (%s)" % " · ".join(notes)
		emit_message(tr("GAME_EXPLORING") % I18n.a([str(def.get("name", hunt_id)), note]))
		return map
	# Resume existing map (cleared rooms + layout kept).
	var map_resume: Dictionary = prog.get("map", {})
	var need_start := spawn_at_start or bool(prog.get("pending_spawn_at_start", false))
	if need_start:
		_reset_map_to_start_room(map_resume)
		prog["map"] = map_resume
		prog["pending_spawn_at_start"] = false
		prog["run_exp"] = 0
		prog["exp_paid"] = 0
		hunt_progress[hunt_id] = prog
		save_game()
		emit_message(tr("GAME_EXPLORING_FROM_THE_ENTRANCE") % I18n.a(str(def.get("name", hunt_id))))
	else:
		emit_message(tr("GAME_CONTINUING_THE_EXPLORATION_OF") % I18n.a(str(def.get("name", hunt_id))))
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
## If a goal boss was just cleared, regenerates the map for the next run (level bonus kept).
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
		if bool(prog.get("pending_map_reset", false)):
			## Boss clear queued a full map wipe — regenerate now so next entry is fresh.
			var def := get_hunt_def(hid)
			if not def.is_empty():
				var seed_v: int = MazeGenerator.fresh_seed()
				var map_new: Dictionary = MazeGenerator.generate(def, seed_v)
				prog["map"] = map_new
				prog["seed"] = seed_v
				prog["runs"] = int(prog.get("runs", 0)) + 1
				prog["pending_map_reset"] = false
				prog["pending_spawn_at_start"] = false
				hunt_progress[hid] = prog
				active_hunt_id = ""
				save_game()
				state_changed.emit()
				return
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


func mark_hunt_room_cleared(room_id: String = "") -> Dictionary:
	var map := get_active_hunt_map()
	if map.is_empty():
		return {"ok": false}
	var rid := room_id if room_id != "" else str(map.get("current_room_id", ""))
	var rooms: Dictionary = map.get("rooms", {})
	if not rooms.has(rid):
		return {"ok": false}
	rooms[rid]["cleared"] = true
	rooms[rid]["discovered"] = true
	MazeGenerator._discover_adjacent(map, rid)
	var result := {
		"ok": true,
		"room_id": rid,
		"goal_boss": false,
		"clear_count": 0,
		"level_bonus": 0,
		"map_reset_pending": false,
	}
	# Maze goal boss clear stays on hunt_progress only (not dungeon_progress).
	var kind := str(rooms[rid].get("boss_kind", ""))
	if bool(rooms[rid].get("boss_flag", false)) or kind == MazeGenerator.BOSS_KIND_HUNT_GOAL:
		var prog: Dictionary = hunt_progress.get(active_hunt_id, {})
		if typeof(prog) != TYPE_DICTIONARY:
			prog = {}
		var clears := int(prog.get("clear_count", 0)) + 1
		prog["goal_boss_cleared"] = true
		prog["clear_count"] = clears
		prog["level_bonus"] = clears
		prog["pending_map_reset"] = true
		prog["map"] = map
		hunt_progress[active_hunt_id] = prog
		var hdef := get_hunt_def(active_hunt_id)
		var bid := str(hdef.get("boss_id", ""))
		if bid != "":
			bosses_cleared[bid] = true
		result["goal_boss"] = true
		result["clear_count"] = clears
		result["level_bonus"] = clears
		result["map_reset_pending"] = true
		result["completion_exp"] = grant_hunt_completion(active_hunt_id)
		emit_message(tr("GAME_CLEARED_TARGET_BOSS_MAP_RESET_NEXT") % I18n.a([
			str(rooms[rid].get("name", rid)), clears,
		]))
	else:
		emit_message(tr("GAME_CLEARED") % I18n.a(str(rooms[rid].get("name", rid))))
	_store_active_map(map)
	return result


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
		emit_message(tr("GAME_YOU_CANT_MOVE_TO_THAT_ROOM"), true)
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
	emit_message(tr("GAME_MOVED_TO") % I18n.a(str(rooms[target_id].get("name", target_id))))
	return true


func combat_item_shortcut(index: int) -> String:
	if index < 0 or index >= combat_item_shortcuts.size():
		return ""
	return str(combat_item_shortcuts[index])


func set_combat_item_shortcut(index: int, item_id: String) -> void:
	if index < 0 or index >= 10:
		return
	while combat_item_shortcuts.size() < 10:
		combat_item_shortcuts.append("")
	combat_item_shortcuts[index] = item_id
	save_game()


func _load_combat_item_shortcuts(raw) -> void:
	combat_item_shortcuts = ["", "", "", "", "", "", "", "", "", ""]
	if typeof(raw) != TYPE_ARRAY:
		return
	for i in mini(10, raw.size()):
		combat_item_shortcuts[i] = str(raw[i])


func set_auto_move_enabled(on: bool) -> void:
	auto_move_enabled = on
	emit_message(tr("GAME_AUTO_MOVE") % I18n.a((tr("GAME_ON") if on else tr("GAME_OFF"))))
	state_changed.emit()
	save_game()


func toggle_auto_move() -> bool:
	set_auto_move_enabled(not auto_move_enabled)
	return auto_move_enabled


## Next one-step room toward the nearest uncleared fight (BFS). Empty if none.
func hunt_next_auto_move_room() -> String:
	var map := get_active_hunt_map()
	if map.is_empty():
		return ""
	var rooms: Dictionary = map.get("rooms", {})
	var cur := str(map.get("current_room_id", ""))
	if cur == "" or not rooms.has(cur):
		return ""
	if not bool(rooms[cur].get("cleared", false)):
		return ""
	## Prefer an uncleared neighbour first (sequential clear).
	for nid in hunt_connected_room_ids(cur):
		if not hunt_can_move_to(str(nid)):
			continue
		if not bool(rooms[str(nid)].get("cleared", false)):
			return str(nid)
	## Otherwise BFS to the nearest uncleared room and take the first hop.
	var queue: Array = [cur]
	var parent: Dictionary = {cur: ""}
	var qi := 0
	var target := ""
	while qi < queue.size():
		var node: String = str(queue[qi])
		qi += 1
		if node != cur and rooms.has(node) and not bool(rooms[node].get("cleared", false)):
			target = node
			break
		for nid2 in hunt_connected_room_ids(node):
			var s := str(nid2)
			if parent.has(s) or not rooms.has(s):
				continue
			## Only expand through rooms we can legally reach when standing on `node`.
			## From `cur`, hunt_can_move_to applies; from later nodes, require discovered
			## (clearing discovers neighbours, so paths stay walkable).
			if node == cur:
				if not hunt_can_move_to(s):
					continue
			elif not bool(rooms[s].get("discovered", false)):
				continue
			parent[s] = node
			queue.append(s)
	if target == "":
		return ""
	## Walk parent links back to get the first step from cur.
	var step := target
	while str(parent.get(step, "")) != cur and str(parent.get(step, "")) != "":
		step = str(parent[step])
	if not hunt_can_move_to(step):
		return ""
	return step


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


func current_village_town_id() -> String:
	## Town the player is currently visiting (world-map travel / home default).
	if get_tree() == null:
		return "elderwood"
	return str(get_tree().root.get_meta("village_town_id", "elderwood"))


## Every village but the starting one opens by winning its guild war. Debug mode opens all without recording a win.
func is_village_open(village_id: String) -> bool:
	return debug_mode or is_village_won(village_id)


## The starting village, or one whose guild war is won. Ignores debug mode.
func is_village_won(village_id: String) -> bool:
	var link := get_village_boss_link(village_id)
	return int(link.get("design_village", 0)) <= 1 or bool(guildwar_wins.get(village_id, false))


func village_lock_reason(village_id: String) -> String:
	if is_village_open(village_id):
		return ""
	return tr("GAME_WIN_THE_GUILD_WAR_TO_ENTER") % I18n.a(str(get_village_boss_link(village_id).get("village_name_ko", village_id)))


func mark_guildwar_won(village_id: String) -> void:
	guildwar_wins[village_id] = true
	save_game()
	state_changed.emit()


func village_content_summary(village_id: String) -> Dictionary:
	## Hunt band = design doc §4. Dungeon level = design doc §5.2 boss level.
	var link := get_village_boss_link(village_id)
	var hunt := get_hunt_def(str(link.get("hunt_id", "")))
	var dungeon := get_dungeon_def(str(link.get("dungeon_id", "")))
	var hid := str(hunt.get("id", ""))
	var did := str(dungeon.get("id", ""))
	var h_bonus := hunt_level_bonus(hid) if hid != "" else 0
	var d_bonus := dungeon_level_bonus(did) if did != "" else 0
	var hmin := int(hunt.get("rec_level", 0)) + h_bonus
	var hmax := int(hunt.get("rec_level_max", int(hunt.get("rec_level", 0)))) + h_bonus
	var dlv := int(dungeon.get("boss_level", 0)) + d_bonus
	return {
		"ok": not link.is_empty() and not hunt.is_empty() and not dungeon.is_empty(),
		"open": bool(link.get("open", false)),
		"link": link,
		"village_name_ko": str(link.get("village_name_ko", village_id)),
		"castle_id": str(link.get("castle_id", "")),
		"castle_name_ko": str(link.get("castle_name_ko", "")),
		"hunt_id": hid,
		"hunt_name": str(hunt.get("name", "")),
		"hunt_level_min": hmin,
		"hunt_level_max": hmax,
		"hunt_level_bonus": h_bonus,
		"hunt_clear_count": int((hunt_progress.get(hid, {}) if typeof(hunt_progress.get(hid, null)) == TYPE_DICTIONARY else {}).get("clear_count", 0)),
		"dungeon_id": did,
		"dungeon_name": str(dungeon.get("name", "")),
		"dungeon_max_floor": int(dungeon.get("max_floor", 7)),
		"dungeon_level": dlv,
		"dungeon_level_bonus": d_bonus,
		"dungeon_clear_count": int(ensure_dungeon_progress(did).get("clear_count", 0)) if did != "" else 0,
		"boss_id": str(link.get("boss_id", "")),
		"design_village": int(link.get("design_village", 0)),
	}


func plan_village_entry(village_id: String, kind: String) -> Dictionary:
	## Resolve hunt or dungeon entry without changing the scene.
	var summary := village_content_summary(village_id)
	if summary.get("link", {}).is_empty():
		return {"ok": false, "reason": tr("COMMON_NO_LINKED_TOWN_DATA")}
	if not debug_mode and not bool(summary.get("open", false)):
		return {"ok": false, "reason": tr("COMMON_THIS_PLACE_ISNT_OPEN_YET")}
	var blocked := expedition_gate_reason()
	if blocked != "":
		return {"ok": false, "reason": blocked}
	if kind == "hunt":
		if str(summary.get("hunt_id", "")) == "":
			return {"ok": false, "reason": tr("GAME_NO_HUNTING_GROUND")}
		return {
			"ok": true,
			"kind": "hunt",
			"hunt_id": str(summary.get("hunt_id", "")),
			"boss_id": str(summary.get("boss_id", "")),
			"design_village": int(summary.get("design_village", 0)),
		}
	if kind == "dungeon":
		if str(summary.get("dungeon_id", "")) == "":
			return {"ok": false, "reason": tr("GAME_NO_DUNGEON")}
		return {
			"ok": true,
			"kind": "dungeon",
			"dungeon_id": str(summary.get("dungeon_id", "")),
			"boss_id": str(summary.get("boss_id", "")),
			"dungeon_level": int(summary.get("dungeon_level", 0)),
			"design_village": int(summary.get("design_village", 0)),
		}
	return {"ok": false, "reason": tr("GAME_UNKNOWN_ENTRY")}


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


func _load_occupying_guilds() -> void:
	occupying_guilds.clear()
	var root := _read_json("res://data/world/occupying_guilds.json")
	for raw in root.get("guilds", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var castle_id := str(raw.get("castle_id", ""))
		if castle_id == "":
			continue
		var lord = raw.get("lord", {})
		if typeof(lord) == TYPE_DICTIONARY:
			LookCatalogScript.apply(lord)
		var roster = raw.get("members", [])
		if typeof(roster) == TYPE_ARRAY:
			for row in roster:
				if typeof(row) == TYPE_DICTIONARY:
					LookCatalogScript.apply(row)
		occupying_guilds[castle_id] = raw


func get_occupying_guild(castle_id: String) -> Dictionary:
	if occupying_guilds.is_empty():
		_load_occupying_guilds()
	var guild = occupying_guilds.get(castle_id, {})
	return guild if typeof(guild) == TYPE_DICTIONARY else {}


func get_occupying_guild_name(castle_id: String) -> String:
	return str(get_occupying_guild(castle_id).get("guild_name", ""))


func get_occupying_lord(castle_id: String) -> Dictionary:
	var lord = get_occupying_guild(castle_id).get("lord", {})
	return lord if typeof(lord) == TYPE_DICTIONARY else {}


func get_occupying_members(castle_id: String) -> Array:
	var members_raw = get_occupying_guild(castle_id).get("members", [])
	if typeof(members_raw) != TYPE_ARRAY:
		return []
	var out: Array = []
	for raw in members_raw:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		if str(raw.get("job", "")) == "lord":
			continue
		out.append(raw)
	return out


func _load_world_maps() -> void:
	worlds_catalog = _read_json("res://data/world/worlds.json")
	world_maps.clear()
	world_maps["human"] = world_map_data if not world_map_data.is_empty() else _read_json("res://data/world/world_map_markers.json")
	for world in worlds_catalog.get("worlds", []):
		if typeof(world) != TYPE_DICTIONARY:
			continue
		var wid := str(world.get("id", ""))
		var path := str(world.get("markers", ""))
		if wid == "" or path == "":
			continue
		world_maps[wid] = _read_json(path)


func list_worlds() -> Array:
	if world_maps.is_empty():
		_load_world_maps()
	var worlds = worlds_catalog.get("worlds", [])
	return worlds if typeof(worlds) == TYPE_ARRAY else []


func world_def(world_id: String) -> Dictionary:
	for world in list_worlds():
		if typeof(world) == TYPE_DICTIONARY and str(world.get("id", "")) == world_id:
			return world
	return {}


func world_map_for(world_id: String) -> Dictionary:
	if world_maps.is_empty():
		_load_world_maps()
	var data = world_maps.get(world_id, {})
	return data if typeof(data) == TYPE_DICTIONARY else {}


func find_world_marker(marker_id: String) -> Dictionary:
	if world_maps.is_empty():
		_load_world_maps()
	for wid in world_maps.keys():
		var data: Dictionary = world_map_for(str(wid))
		for m in data.get("markers", []):
			if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == marker_id:
				var out: Dictionary = m.duplicate(true)
				out["world_id"] = str(wid)
				return out
	return {}


func world_id_for_village(village_id: String) -> String:
	var marker := find_world_marker(village_id)
	var wid := str(marker.get("world_id", ""))
	return wid if wid != "" else "human"


## The first world is always open. Each later one opens when every castle of the world before it is taken.
func is_world_unlocked(world_id: String) -> bool:
	var before := ""
	for world in list_worlds():
		if str(world.get("id", "")) == world_id:
			break
		before = str(world.get("id", ""))
	if before == "":
		return true
	for m in world_map_for(before).get("markers", []):
		if str(m.get("kind", "")) == "castle" and not player_owns_castle(str(m.get("id", ""))):
			return false
	return true


func home_village_for_world(world_id: String) -> String:
	var data := world_map_for(world_id)
	var home := str(data.get("home_marker_id", ""))
	if home != "":
		return home
	var world := world_def(world_id)
	return str(world.get("home_marker_id", "elderwood"))


func get_castle_marker(castle_id: String) -> Dictionary:
	var marker := find_world_marker(castle_id)
	if str(marker.get("kind", "")) == "castle":
		return marker
	return {}


func list_castle_siege_bosses(castle_id: String) -> Array:
	var marker := get_castle_marker(castle_id)
	var bosses = marker.get("bosses", [])
	if typeof(bosses) != TYPE_ARRAY:
		return []
	return bosses


func next_siege_boss_id(castle_id: String) -> String:
	for b in list_castle_siege_bosses(castle_id):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var bid := str(b.get("id", ""))
		if bid == "":
			continue
		if not is_boss_cleared(bid):
			return bid
	return ""


func get_castle_owner(castle_id: String) -> String:
	var owner_id := str(castle_owners.get(castle_id, "ai"))
	if owner_id == "":
		return "ai"
	return owner_id


func set_castle_owner(castle_id: String, owner_id: String) -> void:
	if castle_id == "":
		return
	castle_owners[castle_id] = owner_id if owner_id != "" else "ai"
	if str(castle_owners[castle_id]) == "player":
		_ensure_castle_tax(castle_id)
		_ensure_castle_mine(castle_id)
	save_game()
	state_changed.emit()


func player_owns_castle(castle_id: String) -> bool:
	return get_castle_owner(castle_id) == "player"


## Owned castles, or any castle in debug mode. Ownership itself never changes here.
func can_enter_castle(castle_id: String) -> bool:
	return debug_mode or player_owns_castle(castle_id)


func castle_owner_display_name(castle_id: String) -> String:
	if player_owns_castle(castle_id):
		return guild_name
	var gname := get_occupying_guild_name(castle_id)
	return gname if gname != "" else tr("GAME_AI_GARRISON_GUILD")


## Sum of personal CP over the guild holding the castle, its lord included.
func castle_guild_total_cp(castle_id: String) -> int:
	var roster: Array = members
	if not player_owns_castle(castle_id):
		roster = get_occupying_members(castle_id)
		roster.append(get_occupying_lord(castle_id))
	var mates: Array = roster.filter(func(m): return str(m.get("job", "")) != "lord")
	var total := 0
	for m in roster:
		total += int(compute_combat_power_detail(m, {}, [] if str(m.get("id", "")) == "m_lord" else mates).get("cp", 0))
	return total


func capture_castle(castle_id: String) -> void:
	## Siege victory: the castle now belongs to the player guild and taxes its three villages.
	if castle_id == "":
		return
	var already := player_owns_castle(castle_id)
	set_castle_owner(castle_id, "player")
	if not already:
		var cname := str(get_castle_marker(castle_id).get("name_ko", castle_id))
		emit_message(tr("GAME_CAPTURED_IT_NOW_BELONGS_TO") % I18n.a([cname, guild_name]))


func list_castle_villages(castle_id: String) -> Array:
	var out: Array = []
	if castle_id == "":
		return out
	for link in list_village_boss_links():
		if typeof(link) != TYPE_DICTIONARY:
			continue
		if str(link.get("castle_id", "")) != castle_id:
			continue
		out.append(link)
	return out


func village_tax_per_hour(village_id: String) -> int:
	var link := get_village_boss_link(village_id)
	var design := clampi(int(link.get("design_village", 1)), 1, DESIGN_VILLAGE_MAX)
	return 20 + design * 4


func _ensure_castle_tax(castle_id: String) -> void:
	if castle_id == "":
		return
	var row: Dictionary = castle_tax.get(castle_id, {})
	if typeof(row) != TYPE_DICTIONARY:
		row = {}
	var villages: Dictionary = row.get("villages", {})
	if typeof(villages) != TYPE_DICTIONARY:
		villages = {}
	for link in list_castle_villages(castle_id):
		var vid := str(link.get("village_id", ""))
		if vid == "":
			continue
		if not villages.has(vid) or typeof(villages[vid]) != TYPE_DICTIONARY:
			villages[vid] = {
				"pending": 0,
				"window": 0,
				"hour_rate": village_tax_per_hour(vid),
				"name_ko": str(link.get("village_name_ko", vid)),
			}
		else:
			var vrow: Dictionary = villages[vid]
			vrow["hour_rate"] = village_tax_per_hour(vid)
			vrow["name_ko"] = str(link.get("village_name_ko", vid))
			villages[vid] = vrow
	row["villages"] = villages
	row["pending"] = int(row.get("pending", 0))
	row["window_gold"] = int(row.get("window_gold", 0))
	row["last_collect"] = str(row.get("last_collect", ""))
	castle_tax[castle_id] = row


func _accrue_castle_tax_hour() -> void:
	for castle_id in castle_owners.keys():
		if str(castle_owners[castle_id]) != "player":
			continue
		_ensure_castle_tax(str(castle_id))
		var row: Dictionary = castle_tax[castle_id]
		var villages: Dictionary = row.get("villages", {})
		var added := 0
		for vid in villages.keys():
			var vrow: Dictionary = villages[vid]
			var rate := int(vrow.get("hour_rate", village_tax_per_hour(str(vid))))
			vrow["pending"] = int(vrow.get("pending", 0)) + rate
			vrow["window"] = int(vrow.get("window", 0)) + rate
			villages[vid] = vrow
			added += rate
		row["villages"] = villages
		row["pending"] = int(row.get("pending", 0)) + added
		row["window_gold"] = int(row.get("window_gold", 0)) + added
		castle_tax[castle_id] = row


func castle_tax_summary(castle_id: String) -> Dictionary:
	if not player_owns_castle(castle_id):
		return {"ok": false, "reason": tr("GAME_YOU_HAVENT_CAPTURED_THIS_CASTLE_YET"), "pending": 0, "villages": []}
	_ensure_castle_tax(castle_id)
	var row: Dictionary = castle_tax.get(castle_id, {})
	var villages_out: Array = []
	var villages: Dictionary = row.get("villages", {})
	for link in list_castle_villages(castle_id):
		var vid := str(link.get("village_id", ""))
		var vrow: Dictionary = villages.get(vid, {})
		villages_out.append({
			"village_id": vid,
			"name_ko": str(vrow.get("name_ko", link.get("village_name_ko", vid))),
			"hour_rate": int(vrow.get("hour_rate", village_tax_per_hour(vid))),
			"pending": int(vrow.get("pending", 0)),
			"window": int(vrow.get("window", 0)),
		})
	return {
		"ok": true,
		"castle_id": castle_id,
		"pending": int(row.get("pending", 0)),
		"window_gold": int(row.get("window_gold", 0)),
		"last_collect": str(row.get("last_collect", "")),
		"villages": villages_out,
	}


func collect_castle_tax(castle_id: String) -> Dictionary:
	var summary := castle_tax_summary(castle_id)
	if not bool(summary.get("ok", false)):
		return summary
	var pending := int(summary.get("pending", 0))
	if pending <= 0:
		return {"ok": false, "reason": tr("GAME_NO_TAX_TO_COLLECT"), "gold": 0}
	gold += pending
	var row: Dictionary = castle_tax.get(castle_id, {})
	var villages: Dictionary = row.get("villages", {})
	for vid in villages.keys():
		var vrow: Dictionary = villages[vid]
		vrow["pending"] = 0
		vrow["window"] = 0
		villages[vid] = vrow
	row["villages"] = villages
	row["pending"] = 0
	row["window_gold"] = 0
	row["last_collect"] = time_text()
	castle_tax[castle_id] = row
	save_game()
	state_changed.emit()
	emit_message(tr("GAME_COLLECTED_G_IN_TAX") % pending)
	return {"ok": true, "gold": pending}


func sync_castle_ownership_from_bosses(castle_id: String) -> bool:
	## If every siege boss is cleared, grant the castle to the player. Returns true when owned.
	if castle_id == "" or list_castle_siege_bosses(castle_id).is_empty():
		return get_castle_owner(castle_id) == "player"
	if next_siege_boss_id(castle_id) != "":
		return get_castle_owner(castle_id) == "player"
	if get_castle_owner(castle_id) != "player":
		capture_castle(castle_id)
	return true


func can_start_siege_combat(castle_id: String, boss_id: String = "") -> Dictionary:
	var marker := get_castle_marker(castle_id)
	if marker.is_empty():
		return {"ok": false, "reason": tr("GAME_NO_CASTLE_DATA"), "boss_id": ""}
	var next_id := boss_id if boss_id != "" else next_siege_boss_id(castle_id)
	if next_id == "":
		return {"ok": false, "reason": tr("GAME_NO_DEFENDING_BOSS_LEFT_TO_FIGHT"), "boss_id": ""}
	var allowed := false
	for b in list_castle_siege_bosses(castle_id):
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == next_id:
			allowed = true
			break
	if not allowed:
		return {"ok": false, "reason": tr("GAME_THAT_ISNT_THIS_CASTLES_DEFENDING_BOSS"), "boss_id": next_id}
	if get_boss_def(next_id).is_empty():
		return {"ok": false, "reason": tr("GAME_NO_BOSS_DATA"), "boss_id": next_id}
	return {"ok": true, "reason": "", "boss_id": next_id, "castle_id": castle_id}


func can_start_special_encounter(encounter_id: String) -> Dictionary:
	## Returns {ok:bool, reason:String, boss:Dictionary}
	var bdef := get_boss_for_special_encounter(encounter_id)
	if bdef.is_empty():
		return {"ok": false, "reason": tr("GAME_NO_ENCOUNTER_DATA"), "boss": {}}
	if debug_mode:
		return {"ok": true, "reason": "", "boss": bdef}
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
			return {"ok": false, "reason": tr("GAME_CLEAR_A_TIER_HUNTING_GROUND_FIRST") % need_tier, "boss": bdef}
	var req: Array = spawn.get("requires_boss_cleared", [])
	for rid in req:
		if not is_boss_cleared(str(rid)):
			return {"ok": false, "reason": tr("GAME_DEFEAT_FIRST") % I18n.a(str(rid)), "boss": bdef}
	return {"ok": true, "reason": "", "boss": bdef}


func mark_special_encounter_cleared(encounter_id: String) -> void:
	special_encounters_cleared[encounter_id] = true
	var bdef := get_boss_for_special_encounter(encounter_id)
	if not bdef.is_empty():
		bosses_cleared[str(bdef.get("id"))] = true
	save_game()
	state_changed.emit()


func max_member_level() -> int:
	return int(leveling.get("max_level", 1000))


func exp_to_next_level(level: int) -> int:
	if level >= max_member_level():
		return 0
	var base := int(leveling.get("exp_base", 100))
	var step := int(leveling.get("exp_per_level", 20))
	return base + step * (maxi(level, 1) - 1)


func _apply_member_exp(m: Dictionary, amount: int) -> void:
	if amount <= 0 or m.is_empty():
		return
	var cap := max_member_level()
	var level := int(m.get("level", 1))
	if level >= cap:
		m["level"] = cap
		m["exp"] = 0
		return
	m["exp"] = int(m.get("exp", 0)) + amount
	while level < cap:
		var need := exp_to_next_level(level)
		if need <= 0 or int(m["exp"]) < need:
			break
		m["exp"] = int(m["exp"]) - need
		level += 1
		emit_message(tr("GAME_LEVELED_UP_LV") % I18n.a([str(m.get("name", "")), level]))
	m["level"] = level
	if level >= cap:
		m["exp"] = 0


func leveling_village(design_village: int) -> Dictionary:
	var villages = leveling.get("villages", {})
	if typeof(villages) != TYPE_DICTIONARY:
		return {}
	var row = villages.get(str(clampi(design_village, 1, DESIGN_VILLAGE_MAX)), {})
	return row if typeof(row) == TYPE_DICTIONARY else {}


func design_village_for_hunt(hunt_id: String) -> int:
	for link in list_village_boss_links():
		if str(link.get("hunt_id", "")) == hunt_id:
			return clampi(int(link.get("design_village", 1)), 1, DESIGN_VILLAGE_MAX)
	return 1


func design_village_for_dungeon(dungeon_id: String) -> int:
	var ddef := get_dungeon_def(dungeon_id)
	if int(ddef.get("design_village", 0)) > 0:
		return clampi(int(ddef.get("design_village", 1)), 1, DESIGN_VILLAGE_MAX)
	for link in list_village_boss_links():
		if str(link.get("dungeon_id", "")) == dungeon_id:
			return clampi(int(link.get("design_village", 1)), 1, DESIGN_VILLAGE_MAX)
	return 1


func begin_combat_exp_context(kind: String, design_village: int, replay: bool = false) -> void:
	combat_exp_context = {
		"kind": kind,
		"design_village": clampi(design_village, 1, DESIGN_VILLAGE_MAX),
		"replay": replay,
	}


func monster_kill_exp(enemy_id: String) -> int:
	var kind := str(combat_exp_context.get("kind", ""))
	var design := int(combat_exp_context.get("design_village", 0))
	var row := leveling_village(design) if design > 0 else {}
	var elite := enemy_id.begins_with("elite_")
	if not row.is_empty() and (kind == "mission" or kind == "dungeon"):
		return int(row.get("elite_exp" if elite else "kill_exp", 4))
	if not row.is_empty() and kind == "hunt":
		return int(row.get("hunt_elite_exp" if elite else "hunt_kill_exp", 4))
	return -1


func content_boss_exp() -> int:
	var kind := str(combat_exp_context.get("kind", ""))
	var row := leveling_village(int(combat_exp_context.get("design_village", 0)))
	if row.is_empty():
		return -1
	match kind:
		"mission":
			return int(row.get("mission_boss_exp", -1))
		"hunt":
			return int(row.get("hunt_boss_exp", -1))
		"dungeon":
			return int(row.get("dungeon_boss_exp", -1))
		_:
			return -1


func expedition_member_ids() -> Array:
	_ensure_guild_parties()
	var ids: Array = get_guild_party(expedition_party_id).duplicate()
	if ids.is_empty():
		for m in members:
			if bool(m.get("in_party", false)):
				ids.append(str(m.get("id", "")))
	return ids


func expedition_members() -> Array:
	var out: Array = []
	for mid in expedition_member_ids():
		if is_mine_worker(str(mid)):
			continue
		var m := get_member_by_id(str(mid))
		if not m.is_empty():
			out.append(m)
	return out


## Called when an expedition's battle scene opens. Injured members stay behind and earn nothing.
func begin_expedition_roster() -> void:
	expedition_absent.clear()
	for m in expedition_members():
		if bool(m.get("injured", false)):
			expedition_absent.append(str(m.get("id", "")))


## Why the lord's expedition party cannot enter a hunt, mission or dungeon now. "" when it can.
func expedition_gate_reason() -> String:
	if is_party_training(expedition_party_id):
		return tr("COMMON_THE_LORDS_PARTY_IS_TRAINING")
	if _all_injured(expedition_member_ids()):
		return tr("GAME_EVERYONE_IS_INJURED")
	return ""


func _all_injured(ids: Array) -> bool:
	for mid in ids:
		if not bool(get_member_by_id(str(mid)).get("injured", false)):
			return false
	return not ids.is_empty()


func combat_party_members() -> Array:
	var kind := str(combat_exp_context.get("kind", ""))
	if kind == "mission" or kind == "hunt" or kind == "dungeon":
		var party := expedition_members().filter(func(m): return not expedition_absent.has(str(m.get("id", ""))))
		if not party.is_empty():
			return party
	var fallback: Array = []
	for m in members:
		if bool(m.get("in_party", false)) and not is_mine_worker(str(m.get("id", ""))):
			fallback.append(m)
	return fallback


## Roster number, so a party keeps one name whether or not it is the one heading out.
func party_number_label(party_id: String) -> String:
	return tr("COMMON_PARTY_2") % (_party_index(party_id) + 1)


## Why a party cannot head out now. "" when it can.
func expedition_block_reason(party_id: String) -> String:
	if get_guild_party(party_id).is_empty():
		return tr("GAME_EMPTY_PARTY")
	if is_party_training(party_id):
		return tr("COMMON_TRAINING_2")
	if str(_party_by_id(party_id).get("duty_status", "")) == "running":
		return tr("COMMON_ON_DUTY")
	if is_mine_party(party_id):
		return tr("GAME_MINING_2")
	if _all_injured(get_guild_party(party_id)):
		return tr("GUILDWAR_ALL_INJURED")
	return ""


func set_expedition_party(party_id: String) -> bool:
	_ensure_guild_parties()
	if _party_index(party_id) < 0 or expedition_block_reason(party_id) != "":
		return false
	expedition_party_id = party_id
	expedition_party_kind = party_id
	_sync_hunt_in_party_flags()
	save_game()
	state_changed.emit()
	return true


func cycle_expedition_party() -> String:
	_ensure_guild_parties()
	var ids := list_guild_party_ids()
	if ids.is_empty():
		return expedition_party_id
	var start := ids.find(expedition_party_id)
	if start < 0:
		start = 0
	for step in range(1, ids.size() + 1):
		var pid: String = str(ids[(start + step) % ids.size()])
		if set_expedition_party(pid):
			return pid
	return expedition_party_id


func expedition_party_caption() -> String:
	var ids := expedition_member_ids()
	return tr("GAME_EXPEDITION_PARTY_MEMBERS") % I18n.a([party_number_label(expedition_party_id), ids.size()])


func guild_level_anchor() -> int:
	_ensure_guild_parties()
	var roster := {}
	for pid in list_guild_party_ids():
		for mid in get_guild_party(str(pid)):
			roster[str(mid)] = true
	var levels: Array = []
	for m in members:
		var mid := str(m.get("id", ""))
		if str(m.get("job", "")) == "lord" or roster.has(mid):
			levels.append(int(m.get("level", 1)))
	if levels.is_empty():
		return 1
	levels.sort()
	return int(levels[int(levels.size() / 2)])


func _member_content_exp(m: Dictionary, amount: int, design_village: int, replay: bool) -> int:
	var pay := amount
	if replay:
		pay = int(round(float(pay) * float(leveling.get("replay_exp_frac", 0.5))))
	var row := leveling_village(design_village)
	var band_max := int(row.get("band_max", 100))
	if int(m.get("level", 1)) >= band_max:
		pay = int(round(float(pay) * float(leveling.get("band_cap_exp_frac", 0.2))))
	return maxi(pay, 0)


func _hunt_progress_dict(hunt_id: String) -> Dictionary:
	var prog = hunt_progress.get(hunt_id, {})
	if typeof(prog) != TYPE_DICTIONARY:
		prog = {}
		hunt_progress[hunt_id] = prog
	return prog


func _clamp_hunt_run_exp(hunt_id: String, amount: int) -> int:
	var design := design_village_for_hunt(hunt_id)
	var row := leveling_village(design)
	var target := int(row.get("hunt_path_target", 0))
	var extra := float(leveling.get("hunt_extra_exp_frac", 0.4))
	var cap := int(round(float(target) * (1.0 + extra)))
	var prog := _hunt_progress_dict(hunt_id)
	var used := int(prog.get("run_exp", 0))
	var grant := amount
	if cap > 0:
		grant = mini(amount, maxi(cap - used, 0))
	prog["run_exp"] = used + grant
	hunt_progress[hunt_id] = prog
	return grant


func _note_content_paid(amount: int) -> void:
	if amount <= 0:
		return
	var kind := str(combat_exp_context.get("kind", ""))
	if kind == "hunt" and active_hunt_id != "":
		var prog := _hunt_progress_dict(active_hunt_id)
		prog["exp_paid"] = int(prog.get("exp_paid", 0)) + amount
		hunt_progress[active_hunt_id] = prog
	elif kind == "mission" and active_mission_quest_id != "":
		var vid := _mission_session_village()
		var aq := get_active_quest(active_mission_quest_id, vid)
		var run: Dictionary = aq.get("mission_run", {})
		if typeof(run) == TYPE_DICTIONARY:
			run["exp_paid"] = int(run.get("exp_paid", 0)) + amount
			aq["mission_run"] = run
			_write_active_quest(aq)
	elif kind == "dungeon":
		var did := str(combat_exp_context.get("dungeon_id", ""))
		if did == "":
			return
		var prog := ensure_dungeon_progress(did)
		prog["run_exp"] = int(prog.get("run_exp", 0)) + amount


func _grant_content_exp(amount: int, catchup_source: bool) -> int:
	var kind := str(combat_exp_context.get("kind", ""))
	var design := int(combat_exp_context.get("design_village", 1))
	var replay := bool(combat_exp_context.get("replay", false)) and kind == "mission"
	var base := amount
	if kind == "hunt" and active_hunt_id != "":
		base = _clamp_hunt_run_exp(active_hunt_id, base)
	if base <= 0:
		return 0
	if not catchup_source:
		_note_content_paid(base)
	var idset := {}
	for mid in expedition_member_ids():
		idset[str(mid)] = true
	for m in members:
		if not idset.has(str(m.get("id", ""))) or expedition_absent.has(str(m.get("id", ""))):
			continue
		_apply_member_exp(m, _member_content_exp(m, base, design, replay))
	return base


func _grant_catchup_exp(clear_amount: int, design_village: int) -> void:
	if clear_amount <= 0:
		return
	var anchor := guild_level_anchor()
	var gap := int(leveling.get("catchup_gap", 3))
	var frac := float(leveling.get("catchup_exp_frac", 0.4))
	var pay_base := int(round(float(clear_amount) * frac))
	if pay_base <= 0:
		return
	var idset := {}
	for mid in expedition_member_ids():
		idset[str(mid)] = true
	var paid := 0
	for m in members:
		var mid := str(m.get("id", ""))
		if idset.has(mid):
			continue
		if anchor - int(m.get("level", 1)) < gap:
			continue
		_apply_member_exp(m, _member_content_exp(m, pay_base, design_village, false))
		paid += 1
	if paid > 0:
		emit_message(tr("GAME_MEMBERS_LAGGING_BEHIND_GOT_CATCH_UP") % paid)


func _mission_complete_exp(design_village: int, difficulty: int) -> int:
	var table = leveling_village(design_village).get("mission_complete", {})
	return int(table.get(str(difficulty), 0)) if typeof(table) == TYPE_DICTIONARY else 0


## Clear EXP per expedition member, for the quest board. Kill and boss EXP are separate.
## Members already at the town's level cap get less (band_cap_exp_frac).
func mission_clear_exp(quest_def: Dictionary, village_id: String, replay: bool) -> int:
	var amount := _mission_complete_exp(_village_design_band(village_id), int(quest_def.get("difficulty", 1)))
	return int(round(float(amount) * float(leveling.get("replay_exp_frac", 0.5)))) if replay else amount


func grant_mission_completion(aq: Dictionary, run: Dictionary) -> int:
	var vid := str(run.get("village_id", aq.get("village_id", "")))
	var design := _village_design_band(vid)
	var amount := _mission_complete_exp(design, int(run.get("difficulty", aq.get("difficulty", 1))))
	var replay := int(aq.get("clear_count", 0)) > 0
	begin_combat_exp_context("mission", design, replay)
	active_mission_quest_id = str(aq.get("id", active_mission_quest_id))
	active_mission_village_id = vid
	var granted := _grant_content_exp(amount, false)
	var paid := int(run.get("exp_paid", 0))
	## _grant_content_exp wrote exp_paid onto the live quest run, not this local copy.
	var live := get_mission_run(str(aq.get("id", "")), vid)
	if not live.is_empty():
		paid = int(live.get("exp_paid", paid))
	_grant_catchup_exp(paid, design)
	state_changed.emit()
	return granted


func grant_hunt_completion(hunt_id: String) -> int:
	var design := design_village_for_hunt(hunt_id)
	begin_combat_exp_context("hunt", design, false)
	active_hunt_id = hunt_id
	var row := leveling_village(design)
	var granted := _grant_content_exp(int(row.get("hunt_complete", 0)), false)
	var prog := _hunt_progress_dict(hunt_id)
	_grant_catchup_exp(int(prog.get("exp_paid", 0)), design)
	state_changed.emit()
	return granted


func grant_dungeon_completion(dungeon_id: String) -> int:
	var design := design_village_for_dungeon(dungeon_id)
	begin_combat_exp_context("dungeon", design, false)
	combat_exp_context["dungeon_id"] = dungeon_id
	var row := leveling_village(design)
	var granted := _grant_content_exp(int(row.get("dungeon_complete", 0)), false)
	var prog := ensure_dungeon_progress(dungeon_id)
	_grant_catchup_exp(int(prog.get("run_exp", 0)), design)
	state_changed.emit()
	return granted


func grant_party_exp(amount: int) -> void:
	if amount <= 0:
		return
	var kind := str(combat_exp_context.get("kind", ""))
	if kind == "mission" or kind == "hunt" or kind == "dungeon":
		_grant_content_exp(amount, false)
	else:
		for m in members:
			if not bool(m.get("in_party", false)):
				continue
			_apply_member_exp(m, amount)
	state_changed.emit()


func is_debug_mode() -> bool:
	return debug_mode


func set_debug_mode(enabled: bool) -> void:
	debug_mode = enabled
	if debug_mode:
		_apply_debug_resources()
		if is_playing:
			save_game()
	state_changed.emit()


func _apply_debug_resources() -> void:
	gold = maxi(gold, DEBUG_GOLD)
	reputation = maxi(reputation, DEBUG_REPUTATION)
	for item in _read_json("res://data/items.json").get("items", []):
		var iid := str(item.get("id", ""))
		if iid != "":
			add_item(iid, DEBUG_ITEM_QTY - inventory_qty(iid))


func can_enter_lair(lair_id: String) -> Dictionary:
	var marker := find_world_marker(lair_id)
	if marker.is_empty() or str(marker.get("kind", "")) != "lair":
		return {"ok": false, "reason": tr("GAME_NO_LAIR_DATA")}
	if not debug_mode:
		var need_lv := int(marker.get("entry_level", 100))
		var anchor := guild_level_anchor()
		if anchor < need_lv:
			return {"ok": false, "reason": tr("GAME_REQUIRES_LEVEL_NOW") % [need_lv, anchor]}
		var castle_id := str(marker.get("requires_castle", ""))
		if castle_id != "" and get_castle_owner(castle_id) != "player":
			return {"ok": false, "reason": tr("GAME_ENTER_AFTER_CAPTURING_ABYSSAL")}
	var dungeon_id := str(marker.get("dungeon_id", ""))
	if dungeon_id == "" or get_dungeon_def(dungeon_id).is_empty():
		return {"ok": false, "reason": tr("GAME_NO_SOUTHERN_VOLCANO_DUNGEON_DATA")}
	return {"ok": true, "dungeon_id": dungeon_id, "boss_id": str(marker.get("boss_id", "")), "lair_id": lair_id}


func _boss_reward_block(bdef: Dictionary, boss_id: String) -> Dictionary:
	var rewards: Dictionary = bdef.get("rewards", {})
	var already := is_boss_cleared(boss_id)
	if already and typeof(rewards.get("repeat", null)) == TYPE_DICTIONARY:
		return rewards.get("repeat", {})
	if (not already) and typeof(rewards.get("first_clear", null)) == TYPE_DICTIONARY:
		return rewards.get("first_clear", {})
	return rewards


func grant_boss_rewards(boss_id: String) -> Dictionary:
	var bdef := get_boss_def(boss_id)
	var summary := {"gold": 0, "exp": 0, "items": {}, "first_clear": false}
	if bdef.is_empty():
		return summary
	var first := not is_boss_cleared(boss_id)
	var rewards: Dictionary = _boss_reward_block(bdef, boss_id)
	var gmin := int(rewards.get("gold_min", 50))
	var gmax := int(rewards.get("gold_max", maxi(gmin, 80)))
	var gold_gain := randi_range(gmin, gmax)
	var exp_gain := int(rewards.get("exp", 100))
	var override_exp := content_boss_exp()
	if override_exp >= 0:
		exp_gain = override_exp
	add_gold(gold_gain)
	grant_party_exp(exp_gain)
	var items_out := {}
	var grant_rows: Array = []
	for entry in rewards.get("materials", []):
		grant_rows.append(entry)
	for entry in rewards.get("items", []):
		grant_rows.append(entry)
	for entry in grant_rows:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var mid := str(entry.get("id", ""))
		var qty := int(entry.get("qty", 1))
		if mid == "" or qty <= 0:
			continue
		# Only grant catalog items — never invent craft recipes / overwrite smith.
		if get_item(mid).is_empty():
			continue
		add_item(mid, qty)
		items_out[mid] = int(items_out.get(mid, 0)) + qty
	bosses_cleared[boss_id] = true
	summary["gold"] = gold_gain
	summary["exp"] = exp_gain
	summary["items"] = items_out
	summary["first_clear"] = first
	var tag := tr("GAME_FIRST_KILL") if first and typeof(bdef.get("rewards", {}).get("first_clear", null)) == TYPE_DICTIONARY else tr("GAME_KILL")
	emit_message(tr("GAME_REWARD_G") % I18n.a([str(bdef.get("name", boss_id)), tag, gold_gain]))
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
		if e.has("sockets") and typeof(e.get("sockets")) != TYPE_ARRAY:
			e["sockets"] = []
		elif e.has("sockets"):
			var cleaned: Array = []
			for s in e.get("sockets", []):
				cleaned.append(str(s))
			e["sockets"] = cleaned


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


func _player_owns_any_castle() -> bool:
	for cid in castle_owners.keys():
		if str(castle_owners[cid]) == "player":
			return true
	return false


func castle_mine_max() -> int:
	return CASTLE_MINE_MAX


func current_mine_castle_id() -> String:
	var cid := ""
	if is_inside_tree():
		cid = str(get_tree().root.get_meta("castle_town_id", ""))
	if cid != "" and player_owns_castle(cid):
		return cid
	return _first_owned_castle_id()


func _first_owned_castle_id() -> String:
	for cid in castle_owners.keys():
		if str(castle_owners[cid]) == "player":
			return str(cid)
	return ""


func _ensure_castle_mine(castle_id: String) -> Dictionary:
	if castle_id == "":
		return {}
	var row: Dictionary = castle_mine.get(castle_id, {})
	if typeof(row) != TYPE_DICTIONARY:
		row = {}
	if not row.has("remaining"):
		row["remaining"] = CASTLE_MINE_MAX
	row["remaining"] = clampi(int(row.get("remaining", CASTLE_MINE_MAX)), 0, CASTLE_MINE_MAX)
	var parties = row.get("parties", [])
	if typeof(parties) != TYPE_ARRAY:
		parties = []
	row["parties"] = parties
	var workers = row.get("workers", [])
	if typeof(workers) != TYPE_ARRAY:
		workers = []
	row["workers"] = workers
	castle_mine[castle_id] = row
	return row


func castle_mine_remaining(castle_id: String = "") -> int:
	if castle_id == "":
		castle_id = current_mine_castle_id()
	if castle_id == "" or not player_owns_castle(castle_id):
		return 0
	return int(_ensure_castle_mine(castle_id).get("remaining", 0))


func mine_parties_at(castle_id: String) -> Array:
	_sync_mine_workers()
	if castle_id == "" or not player_owns_castle(castle_id):
		return []
	return (_ensure_castle_mine(castle_id).get("parties", []) as Array).duplicate()


func mine_workers_at(castle_id: String) -> Array:
	_sync_mine_workers()
	var out: Array = []
	for pid in mine_parties_at(castle_id):
		for mid in get_guild_party(str(pid)):
			var sid := str(mid)
			if sid != "" and not out.has(sid):
				out.append(sid)
	return out


func mine_yield_per_hour(castle_id: String = "") -> int:
	_sync_mine_workers()
	if castle_id == "":
		castle_id = current_mine_castle_id()
	if castle_id == "":
		return 0
	return mini(mine_parties_at(castle_id).size(), castle_mine_remaining(castle_id))


func _party_has_members(party_id: String) -> bool:
	return not get_guild_party(party_id).is_empty()


func _sync_mine_workers() -> void:
	_ensure_guild_parties()
	var used: Dictionary = {}
	for cid in castle_mine.keys():
		var id := str(cid)
		var row := _ensure_castle_mine(id)
		var cleaned: Array = []
		for raw in row.get("parties", []):
			var pid := str(raw)
			if pid == "" or cleaned.has(pid) or used.has(pid):
				continue
			if not _party_has_members(pid):
				continue
			cleaned.append(pid)
			used[pid] = id
		for raw_mid in row.get("workers", []):
			var pid2 := member_party_kind(str(raw_mid))
			if pid2 == "" or cleaned.has(pid2) or used.has(pid2):
				continue
			if not _party_has_members(pid2):
				continue
			cleaned.append(pid2)
			used[pid2] = id
		row["parties"] = cleaned
		row["workers"] = []
		castle_mine[id] = row
	for raw in mine_workers:
		var pid := member_party_kind(str(raw))
		if pid == "" or used.has(pid) or not _party_has_members(pid):
			continue
		var home := _first_owned_castle_id()
		if home == "":
			break
		var row := _ensure_castle_mine(home)
		var parties: Array = row.get("parties", [])
		parties.append(pid)
		row["parties"] = parties
		castle_mine[home] = row
		used[pid] = home
	var kept: Array = []
	for pid in used.keys():
		for mid in get_guild_party(str(pid)):
			var sid := str(mid)
			if sid != "" and not kept.has(sid):
				kept.append(sid)
	mine_workers = kept


func is_mine_party(party_id: String) -> bool:
	_sync_mine_workers()
	var pid := resolve_party_id(party_id)
	for cid in castle_mine.keys():
		var row: Dictionary = castle_mine.get(cid, {})
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var parties = row.get("parties", [])
		if typeof(parties) == TYPE_ARRAY and parties.has(pid):
			return true
	return false


func is_mine_party_at(party_id: String, castle_id: String) -> bool:
	return mine_parties_at(castle_id).has(resolve_party_id(party_id))


func is_mine_worker(member_id: String) -> bool:
	_sync_mine_workers()
	return mine_workers.has(member_id)


func is_mine_worker_at(member_id: String, castle_id: String) -> bool:
	return mine_workers_at(castle_id).has(member_id)


func toggle_mine_worker(member_id: String, castle_id: String = "") -> bool:
	var pid := member_party_kind(member_id)
	if pid == "":
		emit_message(tr("GAME_ONLY_MEMBERS_IN_A_PARTY_CAN"), true)
		return false
	return toggle_mine_party(pid, castle_id)


func toggle_mine_party(party_id: String, castle_id: String = "") -> bool:
	if not _player_owns_any_castle():
		emit_message(tr("GAME_YOU_NEED_A_CAPTURED_CASTLE_TO"), true)
		return false
	if castle_id == "":
		castle_id = current_mine_castle_id()
	if castle_id == "" or not player_owns_castle(castle_id):
		emit_message(tr("COMMON_YOU_CAN_ONLY_RUN_THE_MINE"), true)
		return false
	var pid := resolve_party_id(party_id)
	var party := _party_by_id(pid)
	if party.is_empty():
		emit_message(tr("GAME_PARTY_NOT_FOUND"), true)
		return false
	if not _party_has_members(pid):
		emit_message(tr("GAME_AN_EMPTY_PARTY_CANT_BE_SENT"), true)
		return false
	if (str(party.get("duty_status", "")) == "running" or is_party_training(pid)) and not is_mine_party(pid):
		emit_message(tr("GAME_HAS_ANOTHER_DUTY_AND_CANT_GO") % I18n.a(guild_party_label(pid)), true)
		return false
	_sync_mine_workers()
	var row := _ensure_castle_mine(castle_id)
	var parties: Array = row.get("parties", [])
	if parties.has(pid):
		parties.erase(pid)
		row["parties"] = parties
		castle_mine[castle_id] = row
		_sync_mine_workers()
		emit_message(tr("GAME_IS_BACK_FROM_THE_MINE") % I18n.a(guild_party_label(pid)))
		save_game()
		state_changed.emit()
		return true
	if castle_mine_remaining(castle_id) <= 0:
		emit_message(tr("GAME_THIS_CASTLES_MINE_HAS_RUN_OUT"), true)
		return false
	for cid in castle_mine.keys():
		var other_id := str(cid)
		if other_id == castle_id:
			continue
		var other: Dictionary = _ensure_castle_mine(other_id)
		var other_parties: Array = other.get("parties", [])
		if other_parties.has(pid):
			other_parties.erase(pid)
			other["parties"] = other_parties
			castle_mine[other_id] = other
	parties.append(pid)
	row["parties"] = parties
	castle_mine[castle_id] = row
	_sync_mine_workers()
	emit_message(tr("GAME_HOLDS_OFF_MONSTERS_AND_MINES_MANA") % I18n.a(guild_party_label(pid)))
	save_game()
	state_changed.emit()
	return true


func _accrue_mine_hour() -> void:
	if not _player_owns_any_castle():
		return
	_sync_mine_workers()
	var total := 0
	var depleted: Array = []
	for cid in castle_owners.keys():
		if str(castle_owners[cid]) != "player":
			continue
		var id := str(cid)
		var row := _ensure_castle_mine(id)
		var n := mine_parties_at(id).size()
		var rem := int(row.get("remaining", 0))
		var gained := mini(n, rem)
		if gained <= 0:
			continue
		row["remaining"] = rem - gained
		castle_mine[id] = row
		total += gained
		if int(row["remaining"]) <= 0:
			depleted.append(id)
	if total <= 0:
		return
	mana_stones += total
	save_game()
	emit_message(tr("GAME_MINED_MANA_STONES_HAVE") % [total, mana_stones])
	for id in depleted:
		var cname := str(get_castle_marker(str(id)).get("name_ko", id))
		emit_message(tr("GAME_THE_MINE_HAS_RUN_OUT_OF") % I18n.a(cname))


func workshop_recipes() -> Array:
	return [
		{"id": "potion_grade_up", "cost": 8},
		{"id": "sword_heaven", "cost": 20},
		{"id": "staff_red", "cost": 18},
		{"id": "shield_summon", "cost": 16},
		{"id": "cloak_charm", "cost": 16},
		{"id": "ring_berserk", "cost": 14},
	]


func craft_workshop_item(item_id: String) -> bool:
	if not _player_owns_any_castle():
		emit_message(tr("GAME_CRAFTING_IS_ONLY_POSSIBLE_AT_THE"), true)
		return false
	var cost := -1
	for row in workshop_recipes():
		if str(row.get("id", "")) == item_id:
			cost = int(row.get("cost", 0))
			break
	if cost < 0:
		emit_message(tr("GAME_THAT_CANT_BE_CRAFTED"), true)
		return false
	if mana_stones < cost:
		emit_message(tr("GAME_NOT_ENOUGH_MANA_STONES_NEED_HAVE") % [cost, mana_stones], true)
		return false
	mana_stones -= cost
	add_item(item_id, 1)
	var item := get_item(item_id)
	emit_message(tr("GAME_CRAFTED_MANA_STONES") % I18n.a([str(item.get("name", item_id)), cost]))
	save_game()
	state_changed.emit()
	return true


func next_grade(grade: String) -> String:
	var order := ["D", "C", "B", "A", "S"]
	var g := MemberStatCalculatorScript.normalize_grade(grade)
	var idx := order.find(g)
	if idx < 0 or idx >= order.size() - 1:
		return ""
	return str(order[idx + 1])


func use_warehouse_item(member_id: String, item_id: String) -> bool:
	## Out-of-combat use from the warehouse. Grade potions raise a member's grade.
	## Battle consumables stay assigned to hunt, dungeon, mission, and siege.
	var item := get_item(item_id)
	if item.is_empty():
		emit_message(tr("GAME_ITEM_NOT_FOUND"), true)
		return false
	if inventory_qty(item_id) <= 0:
		emit_message(tr("GAME_YOU_DONT_OWN_THAT_ITEM"), true)
		return false
	if bool(item.get("grade_up", false)) or item_id == "potion_grade_up":
		return drink_grade_potion(member_id)
	if int(item.get("revive_hp_percent", 0)) > 0:
		return _use_revive_potion(member_id, item)
	if str(item.get("category", "")) == "consumable":
		emit_message(tr("GAME_IS_FOR_HUNTS_DUNGEONS_MISSIONS_AND") % I18n.a(str(item.get("name", item_id))), true)
		return false
	emit_message(tr("GAME_THAT_ITEM_CANT_BE_USED"), true)
	return false


## Outside battle it clears the injury, like the infirmary.
func _use_revive_potion(member_id: String, item: Dictionary) -> bool:
	var m := get_member_by_id(member_id)
	if not bool(m.get("injured", false)):
		emit_message(tr("GAME_NO_TREATMENT_NEEDED"), true)
		return false
	if not remove_item(str(item.id), 1):
		return false
	m["injured"] = false
	emit_message(tr("GAME_USED_ON_RECOVERED") % I18n.a([str(item.name), str(m.get("name", member_id))]))
	save_game()
	state_changed.emit()
	return true


func drink_grade_potion(member_id: String) -> bool:
	if inventory_qty("potion_grade_up") <= 0:
		emit_message(tr("GAME_YOU_HAVE_NO_RANK_UP_POTION"), true)
		return false
	var m := get_member_by_id(member_id)
	if m.is_empty():
		return false
	var cur := MemberStatCalculatorScript.normalize_grade(m.get("grade", m.get("rarity", "C")))
	var nxt := next_grade(cur)
	if nxt == "":
		emit_message(tr("GAME_IS_ALREADY_AT_THE_HIGHEST_RANK") % I18n.a(str(m.get("name", member_id))), true)
		return false
	if not remove_item("potion_grade_up", 1):
		return false
	m["grade"] = nxt
	emit_message(tr("GAME_ROSE_IN_RANK_TO") % I18n.a([str(m.get("name", member_id)), cur, nxt]))
	save_game()
	state_changed.emit()
	return true


func workshop_equipment_bonuses(member: Dictionary) -> Dictionary:
	## Stat lines from crafted workshop gear only. Siege base stats stay unchanged otherwise.
	var totals := {"atk": 0.0, "matk": 0.0, "def": 0.0, "mdef": 0.0, "hp": 0.0, "mp": 0.0, "crit": 0.0}
	var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
	for slot in ["weapon", "armor", "accessory"]:
		var entry := _normalize_equip_entry(eq.get(slot, ""))
		var item := get_item(str(entry.get("id", "")))
		if item.is_empty() or item.get("shop", true) != false:
			continue
		for key in totals.keys():
			totals[key] = float(totals[key]) + float(item.get(key, 0))
	return totals


func equipment_effects(member: Dictionary) -> Dictionary:
	var out := {
		"drain_hp": 0.0,
		"drain_mp": 0.0,
		"bonus_crit": 0.0,
		"mp_cost_mult": 1.0,
		"cast_heal": 0.0,
		"summon_on_hit": false,
		"charm_chance": 0.0,
		"charm_sec": 0.0,
		"hp_mp_mult": 1.0,
		"summon_attack_chance": 0.0,
		"summon_attack_sec": 0.0,
		"summon_attack_item": "",
	}
	var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
	for slot in ["weapon", "armor", "accessory"]:
		var entry := _normalize_equip_entry(eq.get(slot, ""))
		var item := get_item(str(entry.get("id", "")))
		if item.is_empty():
			continue
		out["drain_hp"] = float(out["drain_hp"]) + float(item.get("drain_hp", 0))
		out["drain_mp"] = float(out["drain_mp"]) + float(item.get("drain_mp", 0))
		out["bonus_crit"] = maxf(float(out["bonus_crit"]), float(item.get("bonus_crit", 0)))
		if item.has("mp_cost_mult"):
			out["mp_cost_mult"] = minf(float(out["mp_cost_mult"]), float(item.get("mp_cost_mult", 1.0)))
		out["cast_heal"] = float(out["cast_heal"]) + float(item.get("cast_heal", 0))
		if bool(item.get("summon_on_hit", false)):
			out["summon_on_hit"] = true
		out["charm_chance"] = maxf(float(out["charm_chance"]), float(item.get("charm_chance", 0)))
		out["charm_sec"] = maxf(float(out["charm_sec"]), float(item.get("charm_sec", 0)))
		if item.has("hp_mp_mult"):
			out["hp_mp_mult"] = maxf(float(out["hp_mp_mult"]), float(item.get("hp_mp_mult", 1.0)))
		var proc_chance := float(item.get("summon_attack_chance", 0.0))
		if proc_chance > float(out["summon_attack_chance"]):
			out["summon_attack_chance"] = proc_chance
			out["summon_attack_sec"] = float(item.get("summon_attack_sec", 0.0))
			out["summon_attack_item"] = str(item.get("summon_attack_item", ""))
	return out


func player_member_by_id(member_id: String) -> Dictionary:
	return get_member_by_id(member_id)

