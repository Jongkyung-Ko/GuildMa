extends RefCounted
class_name SiegeBattle

## Siege deployment + simultaneous gate battles on the castle map.
## Defenders reuse existing guild member stats. Combat stays on the map (no separate scene).

const I18n = preload("res://scripts/core/i18n.gd")
const GATES := ["서문", "중문", "동문"]
const TOWER := "탑"
const MAX_PER_GATE := 10
const MAX_TOWER := 10
## Fallback when a castle has no occupying-guild row.
const ENEMY_GUILD_FALLBACK := "아이언월"
var ENEMY_GUILD: String = ENEMY_GUILD_FALLBACK
var castle_id: String = ""
## Gate job mix from occupying-guild design: tank 2 / healer 2 / mage 2 / dps 4.
const GATE_JOB_QUOTA := {"tank": 2, "healer": 2, "mage": 2, "dps": 4}
## Eldria fallback when a castle row has no level band.
const FALLBACK_SIEGE_LEVEL := 36
## Unbuffed C-grade DPS chip at the castle level, times 4 swingers for ~80s.
const GATE_SWINGERS := 4.0
const GATE_SWING_ASPD := 1.2
const GATE_TARGET_SEC := 80.0
const TOWER_HP_MULT := 3.0
var GATE_HP_MAX := 1850.0
var TOWER_HP_MAX := 5550.0
const GATE_DEF := 10.0
const TOWER_DEF := 10.0
## Break one gate and the keep before this clock runs out.
const TIME_LIMIT_SEC := 600.0
const DEF_ARCHERS_PER_GATE := 3
var siege_level: int = FALLBACK_SIEGE_LEVEL

const Zones := preload("res://scripts/ui/siege_zones.gd")
## Same painted passages as the lane mouths.
const ANCHOR := Zones.GATE_CENTER

var attackers: Dictionary = {}
var defenders: Dictionary = {}
## Occupying guild members still inside the castle, waiting to fill a fallen gate slot.
var occupying_reserves: Array = []
var _reserve_seq: int = 0
var gate_hp: Dictionary = {}
var tower_hp: float = 5550.0
var lord_gate: String = "중문"
var roster: Array = []
var lord: Dictionary = {}
## Enemy guild lord — fights with defenders and reinforces threatened gates.
var def_lord: Dictionary = {}
var def_lord_gate: String = "중문"
## source_id → snapshot. HP 0 this siege → stays 빈사; cannot redeploy.
var incapacitated: Dictionary = {}
var log_line: String = ""
var elapsed_sec: float = 0.0
var started: bool = false
## True while settings (or similar) overlays the live siege.
var clock_paused: bool = false
## "" | "win" | "lose"
var outcome: String = ""
var outcome_reason: String = ""


func setup() -> void:
	attackers = {"서문": [], "중문": [], "동문": []}
	defenders = {"서문": [], "중문": [], "동문": [], TOWER: []}
	occupying_reserves = []
	_reserve_seq = 0
	incapacitated = {}
	def_lord = {}
	def_lord_gate = "중문"
	elapsed_sec = 0.0
	started = false
	clock_paused = false
	outcome = ""
	outcome_reason = ""
	_load_roster()
	_bind_occupying_guild()
	_apply_structure_hp()
	_spawn_defenders()
	_spawn_def_lord()
	log_line = tr("SIEGE_DEFENDING_GUILD_BREAK_A_GATE_THEN") % I18n.a([
		ENEMY_GUILD, occupying_reserves.size(), int(TIME_LIMIT_SEC / 60.0)
	])


static func gate_chip_for_level(level: int) -> float:
	## Same door chip a C-grade DPS lands after GATE_DEF.
	var atk := 28.0 + 2.0 * float(maxi(level, 1) - 1)
	return maxf(1.0, atk * 0.1 - GATE_DEF * 0.5)


static func gate_hp_for_level(level: int) -> float:
	var raw := GATE_TARGET_SEC * GATE_SWINGERS * GATE_SWING_ASPD * gate_chip_for_level(level)
	return roundf(raw / 50.0) * 50.0


func _apply_structure_hp() -> void:
	siege_level = _castle_siege_level()
	GATE_HP_MAX = gate_hp_for_level(siege_level)
	TOWER_HP_MAX = GATE_HP_MAX * TOWER_HP_MULT
	gate_hp = {"서문": GATE_HP_MAX, "중문": GATE_HP_MAX, "동문": GATE_HP_MAX}
	tower_hp = TOWER_HP_MAX


func _castle_siege_level() -> int:
	var gs := _game_state()
	if gs != null and castle_id != "" and gs.has_method("get_occupying_guild"):
		var guild: Dictionary = gs.call("get_occupying_guild", castle_id)
		var lv := int(guild.get("level_max", 0))
		if lv > 0:
			return lv
	return FALLBACK_SIEGE_LEVEL


func _game_state() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/GameState")


func _load_roster() -> void:
	roster.clear()
	lord = {}
	var gs := _game_state()
	var src: Array = []
	if gs != null and gs.get("members") is Array and (gs.members as Array).size() > 0:
		src = gs.members
	else:
		src = _fallback_members()
	var seen: Dictionary = {}
	for raw in src:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = raw
		var mid := str(m.get("id", m.get("name", "")))
		seen[mid] = true
		if str(m.get("job", "")) == "lord":
			lord = m
			continue
		roster.append(m)
	## Pad with draft guildmates so the 3×5 status grid can fill to 15.
	if roster.size() < 15:
		for raw in _fallback_members():
			if roster.size() >= 15:
				break
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var m2: Dictionary = raw
			var mid2 := str(m2.get("id", m2.get("name", "")))
			if seen.has(mid2):
				continue
			if str(m2.get("job", "")) == "lord":
				if lord.is_empty():
					lord = m2
				continue
			seen[mid2] = true
			roster.append(m2)
	if lord.is_empty():
		lord = {"id": "m_lord", "name": "아렌", "job": "lord", "level": 1}
	## Remove the death marker written to the guild member by older versions.
	if lord.has("hp") and float(lord["hp"]) <= 0.0:
		lord.erase("hp")
	## Each siege tracks its own lord health without changing the saved guild member.
	lord = lord.duplicate()
	lord.erase("hp")


func _fallback_members() -> Array:
	var rows := [
		["m_lord", "아렌", "lord", 5],
		["m_tank", "가렌", "tank", 4],
		["m_dps", "리사", "dps", 4],
		["m_healer", "세이라", "healer", 3],
		["m_mage", "카이", "mage", 3],
		["m_bram", "브람", "tank", 3],
		["m_nera", "네라", "dps", 3],
		["m_mira", "미라", "healer", 2],
		["m_ysolde", "이솔데", "mage", 2],
		["m_hilda", "힐다", "tank", 2],
		["m_voss", "보스", "dps", 2],
		["m_lune", "루네", "healer", 2],
		["m_quill", "퀼", "mage", 2],
		["m_orin", "오린", "tank", 1],
		["m_soren", "소렌", "dps", 1],
		["m_theo", "테오", "healer", 1],
		["m_nia", "니아", "mage", 1],
	]
	var out: Array = []
	for row in rows:
		out.append({
			"id": row[0],
			"name": row[1],
			"job": row[2],
			"level": row[3],
		})
	return out


func _bind_occupying_guild() -> void:
	castle_id = ""
	ENEMY_GUILD = ENEMY_GUILD_FALLBACK
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		castle_id = str(tree.root.get_meta("siege_castle_id", ""))
	var gs := _game_state()
	if gs != null and castle_id != "" and gs.has_method("get_occupying_guild_name"):
		var gname := str(gs.call("get_occupying_guild_name", castle_id))
		if gname != "":
			ENEMY_GUILD = gname


func _occupying_members() -> Array:
	var gs := _game_state()
	if gs == null or castle_id == "" or not gs.has_method("get_occupying_members"):
		return []
	var rows = gs.call("get_occupying_members", castle_id)
	return rows if typeof(rows) == TYPE_ARRAY else []


func _spawn_defenders() -> void:
	var occupying := _occupying_members()
	if occupying.size() >= MAX_PER_GATE * GATES.size():
		_spawn_occupying_defenders(occupying)
	else:
		_spawn_mirrored_defenders()
	var archer_lv := _defender_archer_level()
	for gate in GATES:
		for a in range(DEF_ARCHERS_PER_GATE):
			var archer := _make_unit(_unnamed_archer(a, archer_lv), "def_%s_archer_%d" % [gate, a], "def")
			defenders[gate].append(archer)


func _spawn_occupying_defenders(members: Array) -> void:
	## 50-member guild: each member stands on at most one gate. 10 per gate by job quota.
	var pools := {"tank": [], "healer": [], "mage": [], "dps": []}
	for raw in members:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var job := str(raw.get("job", "dps"))
		if not pools.has(job):
			job = "dps"
		pools[job].append(raw)
	for gate in GATES:
		var slot := 0
		for job in ["tank", "healer", "mage", "dps"]:
			var need := int(GATE_JOB_QUOTA.get(job, 0))
			for _i in range(need):
				if pools[job].is_empty():
					break
				var src: Dictionary = pools[job].pop_front()
				defenders[gate].append(_make_unit(src, "def_%s_%d" % [gate, slot], "def"))
				slot += 1
		while slot < MAX_PER_GATE:
			var filled := false
			for job in ["dps", "tank", "healer", "mage"]:
				if pools[job].is_empty():
					continue
				var extra: Dictionary = pools[job].pop_front()
				defenders[gate].append(_make_unit(extra, "def_%s_%d" % [gate, slot], "def"))
				slot += 1
				filled = true
				break
			if not filled:
				break
	_fill_tower_from_pools(pools)
	## Remaining occupying members stay inside and refill the tower, then a gate.
	for job in ["tank", "healer", "mage", "dps"]:
		for leftover in pools[job]:
			if typeof(leftover) == TYPE_DICTIONARY:
				occupying_reserves.append(leftover)


func _fill_tower_from_pools(pools: Dictionary) -> void:
	## Keep garrison uses the same job mix as a gate.
	var slot := 0
	for job in ["tank", "healer", "mage", "dps"]:
		var need := int(GATE_JOB_QUOTA.get(job, 0))
		for _i in range(need):
			if pools[job].is_empty():
				break
			var src: Dictionary = pools[job].pop_front()
			defenders[TOWER].append(_make_unit(src, "def_tower_%d" % slot, "def"))
			slot += 1
	while slot < MAX_TOWER:
		var filled := false
		for job in ["dps", "tank", "healer", "mage"]:
			if pools[job].is_empty():
				continue
			var extra: Dictionary = pools[job].pop_front()
			defenders[TOWER].append(_make_unit(extra, "def_tower_%d" % slot, "def"))
			slot += 1
			filled = true
			break
		if not filled:
			break


func named_defender_count(gate: String) -> int:
	var n := 0
	if not defenders.has(gate):
		return 0
	for u in defenders[gate]:
		if float(u.get("hp", 0.0)) <= 0.0:
			continue
		if str(u.get("name", "")) == "무명 궁수":
			continue
		n += 1
	return n


func reinforce_defenders() -> void:
	## Reserves refill the keep first, then empty named gate slots.
	while named_defender_count(TOWER) < MAX_TOWER and not occupying_reserves.is_empty():
		var tower_src: Dictionary = occupying_reserves.pop_front()
		_reserve_seq += 1
		defenders[TOWER].append(_make_unit(tower_src, "def_reserve_%d" % _reserve_seq, "def"))
	for gate in GATES:
		while named_defender_count(gate) < MAX_PER_GATE and not occupying_reserves.is_empty():
			var src: Dictionary = occupying_reserves.pop_front()
			_reserve_seq += 1
			defenders[gate].append(_make_unit(src, "def_reserve_%d" % _reserve_seq, "def"))


var _tower_reserve_cursor: int = 0


func send_reserves_to_tower(limit: int = -1) -> int:
	## Remaining reserves join the tower defense through a breached gate's inner road.
	var open_gates: Array = []
	for gate in GATES:
		if float(gate_hp.get(gate, 0.0)) <= 0.0:
			open_gates.append(gate)
	if open_gates.is_empty() or tower_hp <= 0.0:
		return 0
	var count := 0
	while not occupying_reserves.is_empty() and (limit < 0 or count < limit):
		var src: Dictionary = occupying_reserves.pop_front()
		_reserve_seq += 1
		var gate = open_gates[(count if limit < 0 else _tower_reserve_cursor) % open_gates.size()]
		_tower_reserve_cursor += 1
		var unit := _make_unit(src, "def_reserve_%d" % _reserve_seq, "def")
		unit["tower_reserve"] = true
		defenders[gate].append(unit)
		count += 1
	return count


func living_castle_defenders() -> int:
	## Guild members still inside + unnamed archers + defending lord.
	var n := occupying_reserves.size()
	for gate in GATES:
		n += living_count(defenders.get(gate, []))
	n += living_count(defenders.get(TOWER, []))
	if is_def_lord_alive():
		n += 1
	return n


func all_castle_defenders_defeated() -> bool:
	return living_castle_defenders() <= 0


func _spawn_mirrored_defenders() -> void:
	if roster.is_empty():
		return
	var n := 0
	for gate in GATES:
		for i in range(MAX_PER_GATE):
			var src: Dictionary = roster[n % roster.size()]
			n += 1
			var unit := _make_unit(src, "def_%s_%d" % [gate, i], "def")
			defenders[gate].append(unit)
	for i in range(MAX_TOWER):
		var tower_src: Dictionary = roster[n % roster.size()]
		n += 1
		defenders[TOWER].append(_make_unit(tower_src, "def_tower_%d" % i, "def"))


func _defender_archer_level() -> int:
	var gs := _game_state()
	if gs != null and castle_id != "" and gs.has_method("get_occupying_guild"):
		var guild: Dictionary = gs.call("get_occupying_guild", castle_id)
		var lv := int(guild.get("level_min", 0))
		if lv > 0:
			return lv
	return 3


func _spawn_def_lord() -> void:
	## Fortress lord for the defending guild — supports whichever gate is pressed.
	def_lord_gate = "중문"
	var src := {
		"id": "enemy_lord",
		"name": "카론",
		"job": "lord",
		"level": 7,
		"portrait": "res://assets/sprites/characters/portrait_lord.png",
	}
	var gs := _game_state()
	if gs != null and castle_id != "" and gs.has_method("get_occupying_lord"):
		var lord: Dictionary = gs.call("get_occupying_lord", castle_id)
		if not lord.is_empty():
			src = lord.duplicate(true)
	def_lord = _make_unit(src, "def_lord", "def")
	## Tougher than a normal mirror unit so the lord can hold a lane.
	var hp := float(def_lord.get("hp", 200.0)) * 1.85
	def_lord["hp"] = hp
	def_lord["max_hp"] = hp
	def_lord["cp"] = maxi(int(def_lord.get("cp", 0)), 320)


func is_def_lord_alive() -> bool:
	if def_lord.is_empty():
		return false
	return float(def_lord.get("hp", 0.0)) > 0.0


func mark_def_lord_defeated() -> void:
	if typeof(def_lord) == TYPE_DICTIONARY:
		def_lord["hp"] = 0.0
	log_line = tr("SIEGE_THE_LORD_OF_HAS_FALLEN") % I18n.a(ENEMY_GUILD)


func _unnamed_archer(index: int, level: int = 3) -> Dictionary:
	return {
		"id": "def_archer_%d" % index,
		"name": "무명 궁수",
		"job": "dps",
		"sub_job": "archer",
		"level": maxi(1, level),
		"sprite_dir": "res://assets/sprites/characters/motion_drafts/dps_soren",
		"portrait": "res://assets/sprites/characters/portrait_drafts/portrait_dps_soren.png",
	}


func _make_unit(src: Dictionary, uid: String, faction: String) -> Dictionary:
	var cp := _cp_of(src)
	var level := int(src.get("level", 1))
	var job := str(src.get("job", "dps"))
	var hp := 90 + level * 18 + int(cp / 25.0)
	var mp := _mp_of(job, level)
	return {
		"uid": uid,
		"source_id": str(src.get("id", uid)),
		"name": str(src.get("name", "용병")),
		"job": job,
		"level": level,
		"cp": cp,
		"hp": float(hp),
		"max_hp": float(hp),
		"mp": float(mp),
		"max_mp": float(mp),
		"faction": faction,
		"portrait": _portrait_of(src),
		"source": src,
	}


func _mp_of(job: String, level: int) -> int:
	var base := 40 + level * 12
	match job:
		"mage":
			return int(base * 1.55)
		"healer":
			return int(base * 1.35)
		"lord":
			return int(base * 1.1)
		"tank":
			return int(base * 0.75)
		_:
			return base


func _portrait_of(src: Dictionary) -> String:
	var given := str(src.get("portrait", ""))
	if given != "" and (ResourceLoader.exists(given) or FileAccess.file_exists(given)):
		return given
	var by_id := {
		"m_lord": "res://assets/sprites/characters/party_detail/portrait_lord_aren.png",
		"m_tank": "res://assets/sprites/characters/party_detail/portrait_tank_garen.png",
		"m_dps": "res://assets/sprites/characters/party_detail/portrait_dps_risa.png",
		"m_healer": "res://assets/sprites/characters/party_detail/portrait_healer_seira.png",
		"m_mage": "res://assets/sprites/characters/party_detail/portrait_mage_kai.png",
	}
	var id := str(src.get("id", ""))
	if by_id.has(id):
		return str(by_id[id])
	match str(src.get("job", "")):
		"lord":
			return "res://assets/sprites/characters/portrait_lord.png"
		"tank":
			return "res://assets/sprites/characters/portrait_tank.png"
		"healer":
			return "res://assets/sprites/characters/portrait_healer.png"
		"mage":
			return "res://assets/sprites/characters/portrait_mage.png"
		_:
			return "res://assets/sprites/characters/portrait_dps.png"


func _cp_of(src: Dictionary) -> int:
	var gs := _game_state()
	if gs != null and gs.has_method("get_member_combat_power_value"):
		var v := int(gs.call("get_member_combat_power_value", src))
		if v > 0:
			return v
	return 80 + int(src.get("level", 1)) * 35


func gate_of(source_id: String) -> String:
	for gate in GATES:
		for u in attackers[gate]:
			if str(u.get("source_id", "")) == source_id:
				return gate
	return ""


func deploy(gate: String, source_id: String) -> String:
	if not attackers.has(gate):
		return tr("SIEGE_UNKNOWN_GATE")
	var src := _find_roster(source_id)
	if src.is_empty():
		return tr("SIEGE_MEMBER_NOT_FOUND")
	if is_incapacitated(source_id):
		return tr("SIEGE_KNOCKED_OUT_CANT_REJOIN_THIS_SIEGE") % I18n.a(str(src.get("name", "")))
	var gs := _game_state()
	if gs != null and gs.has_method("is_mine_worker") and bool(gs.call("is_mine_worker", source_id)):
		return tr("SIEGE_AT_THE_MINE_CANT_JOIN_THIS") % I18n.a(str(src.get("name", "")))
	var current := gate_of(source_id)
	if current == gate:
		_remove_attacker(source_id)
		log_line = tr("SIEGE_WITHDRAWN") % I18n.a(str(src.get("name", "")))
		return ""
	if current != "":
		_remove_attacker(source_id)
	elif participant_count() >= force_cap():
		return tr("SIEGE_THE_FORCE_IS_FULL_MAX") % force_cap()
	if attackers[gate].size() >= MAX_PER_GATE:
		return tr("SIEGE_IS_FULL_MAX") % I18n.a([SiegeZones.display_name(gate), MAX_PER_GATE])
	attackers[gate].append(_make_unit(src, "atk_%s_%s" % [gate, source_id], "atk"))
	log_line = tr("SIEGE_PLACED") % I18n.a([str(src.get("name", "")), SiegeZones.display_name(gate), attackers[gate].size(), MAX_PER_GATE])
	return ""


func auto_deploy() -> String:
	## Fill empty gate slots. Each gate gets tank, healer, mage, then dps first,
	## then the remaining roster by combat power, spread across the three gates.
	## Members already placed stay where they are. 빈사 members are skipped.
	const ROLE_ORDER := ["tank", "healer", "mage", "dps"]
	var placed := 0
	for role in ROLE_ORDER:
		while true:
			var pick := _best_unassigned(role)
			if pick == "":
				break
			var gate := _gate_needing(role)
			if gate == "":
				break
			if deploy(gate, pick) != "":
				break
			placed += 1
	while true:
		var pick := _best_unassigned("")
		if pick == "":
			break
		var gate := _gate_with_room()
		if gate == "":
			break
		if deploy(gate, pick) != "":
			break
		placed += 1
	if placed <= 0:
		if reserve_count() <= 0:
			return tr("SIEGE_NO_MEMBERS_LEFT_TO_PLACE")
		return tr("SIEGE_THE_GATES_ARE_FULL")
	return tr("SIEGE_AUTO_PLACED_TANKS_HEALERS_MAGES_AND") % placed


func _best_unassigned(job: String) -> String:
	var used := deployed_source_ids()
	var best_id := ""
	var best_cp := -1
	for m in roster:
		var mid := str(m.get("id", ""))
		if mid == "" or used.has(mid) or is_incapacitated(mid) or _is_mining(mid):
			continue
		if job != "" and str(m.get("job", "")) != job:
			continue
		var cp := _cp_of(m)
		if cp > best_cp:
			best_cp = cp
			best_id = mid
	return best_id


func _gate_needing(job: String) -> String:
	var best := ""
	var best_count := 999
	var best_total := 999
	for gate in GATES:
		if attackers[gate].size() >= MAX_PER_GATE:
			continue
		var n := int(job_deployed_counts(gate).get(job, 0))
		var total: int = attackers[gate].size()
		## Same role count: send the next member to the thinner gate.
		if n < best_count or (n == best_count and total < best_total):
			best_count = n
			best_total = total
			best = gate
	return best


func _gate_with_room() -> String:
	var best := ""
	var best_n := 999
	for gate in GATES:
		var n: int = attackers[gate].size()
		if n >= MAX_PER_GATE:
			continue
		if n < best_n:
			best_n = n
			best = gate
	return best


func is_incapacitated(source_id: String) -> bool:
	return source_id != "" and incapacitated.has(source_id)


func _is_mining(source_id: String) -> bool:
	var gs := _game_state()
	return gs != null and gs.has_method("is_mine_worker") and bool(gs.call("is_mine_worker", source_id))


func mark_incapacitated(source_id: String, info: Dictionary = {}) -> void:
	## HP 0 this siege → 빈사 until the siege ends. Only a lord skill brings one back, see revive().
	if source_id == "" or source_id == "lord":
		return
	var src := _find_roster(source_id)
	if src.is_empty() and info.is_empty() and not incapacitated.has(source_id):
		return
	var snap: Dictionary = incapacitated.get(source_id, {}) if incapacitated.has(source_id) else {}
	if snap.is_empty():
		snap = {}
	var name := str(info.get("name", src.get("name", snap.get("name", source_id))))
	var job := str(info.get("job", src.get("job", snap.get("job", "dps"))))
	var level := int(info.get("level", src.get("level", snap.get("level", 1))))
	var max_hp := int(info.get("max_hp", snap.get("max_hp", 1)))
	if max_hp <= 0:
		max_hp = 1
	var cp := int(info.get("cp", snap.get("cp", _cp_of(src) if not src.is_empty() else 0)))
	var portrait := str(info.get("portrait", src.get("portrait", snap.get("portrait", ""))))
	if portrait == "" and not src.is_empty():
		portrait = _portrait_of(src)
	var fallen_gate := str(info.get("gate", snap.get("gate", "")))
	if fallen_gate == "":
		fallen_gate = gate_of(source_id)
	if fallen_gate == "":
		for g in GATES:
			for deployed in attackers[g]:
				if str(deployed.get("source_id", "")) == source_id:
					fallen_gate = str(g)
					break
			if fallen_gate != "":
				break
	incapacitated[source_id] = {
		"id": source_id,
		"gate": fallen_gate,
		"name": name,
		"job": job,
		"level": level,
		"hp": 0,
		"max_hp": max_hp,
		"mp": int(info.get("mp", 0)),
		"max_mp": int(info.get("max_mp", snap.get("max_mp", 0))),
		"cp": cp,
		"portrait": portrait,
		"state": "빈사",
	}
	log_line = tr("SIEGE_IS_DOWN_CANT_REJOIN_THIS_SIEGE") % I18n.a(name)


## A lord skill brings one fallen member back to the same gate. Returns the new unit id, or "".
func revive(source_id: String) -> String:
	if not is_incapacitated(source_id):
		return ""
	var snap: Dictionary = incapacitated[source_id]
	var gate := str(snap.get("gate", ""))
	var src := _find_roster(source_id)
	_remove_attacker(source_id)
	if src.is_empty() or not attackers.has(gate) or attackers[gate].size() >= MAX_PER_GATE:
		return ""
	incapacitated.erase(source_id)
	var uid := "atk_%s_%s_back" % [gate, source_id]
	attackers[gate].append(_make_unit(src, uid, "atk"))
	return uid


func _remove_attacker(source_id: String) -> void:
	for gate in GATES:
		var kept: Array = []
		for u in attackers[gate]:
			if str(u.get("source_id", "")) != source_id:
				kept.append(u)
		attackers[gate] = kept


func _find_roster(source_id: String) -> Dictionary:
	for m in roster:
		if str(m.get("id", "")) == source_id:
			return m
	return {}


func living_count(units: Array) -> int:
	var n := 0
	for u in units:
		if float(u.get("hp", 0)) > 0.0:
			n += 1
	return n


func deployed_source_ids() -> Dictionary:
	var used: Dictionary = {}
	for gate in GATES:
		for u in attackers[gate]:
			var sid := str(u.get("source_id", ""))
			if sid != "":
				used[sid] = gate
	return used


func reserve_count() -> int:
	## Deployable reserves only — 빈사 members are out for this siege.
	var used := deployed_source_ids()
	var n := 0
	for m in roster:
		var mid := str(m.get("id", ""))
		if used.has(mid) or is_incapacitated(mid) or _is_mining(mid):
			continue
		n += 1
	return n


func force_cap() -> int:
	return 50


func participant_ids() -> Dictionary:
	## Unique guild attackers who have entered this siege (on the field or 빈사).
	var ids: Dictionary = {}
	for sid in deployed_source_ids().keys():
		ids[str(sid)] = true
	for sid in incapacitated.keys():
		ids[str(sid)] = true
	return ids


func participant_count() -> int:
	return participant_ids().size()


func pick_replacement(fallen_id: String) -> String:
	## Same job, highest CP. If none, any unused member by CP.
	if not is_incapacitated(fallen_id):
		return ""
	if bool(incapacitated[fallen_id].get("replaced", false)):
		return ""
	if participant_count() >= force_cap():
		return ""
	var job := str(incapacitated[fallen_id].get("job", ""))
	var pick := _best_unassigned(job)
	if pick == "":
		pick = _best_unassigned("")
	return pick


func can_replace_incapacitated(fallen_id: String) -> bool:
	return pick_replacement(fallen_id) != ""


func replace_incapacitated(fallen_id: String) -> String:
	## Swap a 빈사 attacker for a reserve. Fallen stays 빈사; replacement takes the gate slot.
	if not is_incapacitated(fallen_id):
		return tr("SIEGE_THIS_MEMBER_ISNT_KNOCKED_OUT")
	var snap: Dictionary = incapacitated[fallen_id]
	if bool(snap.get("replaced", false)):
		return tr("SIEGE_ALREADY_REPLACED")
	var pick := pick_replacement(fallen_id)
	if pick == "":
		if participant_count() >= force_cap():
			return tr("SIEGE_THE_FORCE_IS_FULL_MAX") % force_cap()
		return tr("SIEGE_NO_RESERVE_MEMBER_TO_SWAP_IN")
	var gate := str(snap.get("gate", ""))
	if not attackers.has(gate):
		gate = _gate_with_room()
	if gate == "":
		return tr("SIEGE_NO_GATE_TO_PLACE_AT")
	_remove_attacker(fallen_id)
	var err := deploy(gate, pick)
	if err != "":
		return err
	var src := _find_roster(pick)
	var how := tr("SIEGE_SAME_JOB") if str(src.get("job", "")) == str(snap.get("job", "")) else tr("SIEGE_BY_CP")
	incapacitated[fallen_id]["replaced"] = true
	log_line = tr("SIEGE_DOWN_SWAPPED_IN") % I18n.a([
		str(snap.get("name", "")),
		str(src.get("name", pick)),
		how,
		gate,
	])
	return ""


func job_deployed_counts(gate: String) -> Dictionary:
	## Living attackers at a gate, grouped by job.
	var counts := {"tank": 0, "dps": 0, "healer": 0, "mage": 0}
	if not attackers.has(gate):
		return counts
	for u in attackers[gate]:
		if float(u.get("hp", 0)) <= 0.0:
			continue
		var job := str(u.get("job", ""))
		if counts.has(job):
			counts[job] = int(counts[job]) + 1
	return counts


func gate_state(gate: String, command: String) -> String:
	if float(gate_hp.get(gate, 0)) <= 0.0:
		return "돌파"
	if attackers[gate].size() > 0 and (command == "공격" or command == "성문 돌파"):
		return "공격 중"
	return "정상"


func begin_clock() -> void:
	if outcome != "":
		return
	started = true
	elapsed_sec = 0.0


func remaining_sec() -> float:
	return maxf(0.0, TIME_LIMIT_SEC - elapsed_sec)


func time_text() -> String:
	var left := int(ceil(remaining_sec()))
	var m := int(left / 60)
	var s := left % 60
	return "%d:%02d" % [m, s]


func all_gates_breached() -> bool:
	for gate in GATES:
		if float(gate_hp.get(gate, 0.0)) > 0.0:
			return false
	return true


func any_gate_breached() -> bool:
	for gate in GATES:
		if float(gate_hp.get(gate, 0.0)) <= 0.0:
			return true
	return false


func tower_standing() -> bool:
	return tower_hp > 0.0


func is_lord_dead() -> bool:
	if lord.is_empty():
		return false
	return float(lord.get("hp", 1.0)) <= 0.0


func mark_lord_defeated() -> void:
	if typeof(lord) == TYPE_DICTIONARY:
		lord["hp"] = 0.0
	_set_outcome("lose", tr("SIEGE_YOUR_LORD_FELL_THE_SIEGE_IS"))


func _set_outcome(kind: String, reason: String) -> void:
	if outcome != "":
		return
	outcome = kind
	outcome_reason = reason
	started = false
	log_line = reason


func tick(dt: float, _commands: Dictionary = {}, _buffs: Dictionary = {}) -> void:
	## Damage is dealt by siege fighters (hunt actors). Clock + win/lose rules live here.
	if outcome != "" or not started or clock_paused:
		return
	elapsed_sec += maxf(0.0, dt)
	if is_lord_dead():
		_set_outcome("lose", tr("SIEGE_YOUR_LORD_FELL_THE_SIEGE_IS"))
		return
	reinforce_defenders()
	if any_gate_breached() and not tower_standing():
		_set_outcome("win", tr("SIEGE_YOU_BROKE_THE_GATE_AND_DESTROYED"))
		return
	if elapsed_sec >= TIME_LIMIT_SEC:
		_set_outcome("lose", tr("SIEGE_THE_10_MINUTE_LIMIT_RAN_OUT"))
		return


func _living(units: Array) -> Array:
	var out: Array = []
	for u in units:
		if float(u.get("hp", 0)) > 0.0:
			out.append(u)
	return out


func slot_pos(gate: String, faction: String, index: int) -> Vector2:
	var base: Vector2 = ANCHOR.get(gate, Vector2(2144, 1552))
	var side := 1.0 if faction == "def" else -1.0
	var col := index % 5
	var row := int(index / 5)
	return base + Vector2(side * (120.0 + float(row) * 70.0), (float(col) - 2.0) * 56.0)


func lord_pos() -> Vector2:
	if lord_gate == TOWER:
		return Zones.TOWER_CENTER + Vector2(0, 150)
	var base: Vector2 = ANCHOR.get(lord_gate, Vector2(2144, 1552))
	return base + Vector2(0, -90)


func def_lord_pos() -> Vector2:
	if def_lord_gate == TOWER:
		return Zones.TOWER_CENTER + Vector2(0, -150)
	var base: Vector2 = ANCHOR.get(def_lord_gate, Vector2(2144, 1552))
	return base + Vector2(0, 90)


func nearest_gate(plate: Vector2, max_dist: float = 220.0) -> String:
	var best := ""
	var best_d := max_dist
	for gate in GATES:
		var d: float = plate.distance_to(ANCHOR[gate])
		if d < best_d:
			best_d = d
			best = gate
	var tower_d: float = plate.distance_to(Zones.TOWER_CENTER)
	if tower_d < best_d and tower_d <= max_dist + 80.0:
		return TOWER
	return best
