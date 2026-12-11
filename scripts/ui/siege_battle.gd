extends RefCounted
class_name SiegeBattle

## Siege deployment + simultaneous gate battles on the castle map.
## Defenders reuse existing guild member stats. Combat stays on the map (no separate scene).

const GATES := ["서문", "중문", "동문"]
const MAX_PER_GATE := 10
const ENEMY_GUILD := "아이언월"
## ~100s under ~10 early DPS/mage swingers (atk floor after GATE_DEF).
const GATE_HP_MAX := 800.0
const GATE_DEF := 10.0
## Capture every gate before this clock runs out.
const TIME_LIMIT_SEC := 600.0
const DEF_ARCHERS_PER_GATE := 3
## Defending guild roster size (matches top-bar 수비군 / 50).
const DEF_FORCE_CAP := 50

const ANCHOR := {
	"서문": Vector2(560, 1240),
	"중문": Vector2(1960, 2160),
	"동문": Vector2(3360, 1240),
}

var attackers: Dictionary = {}
var defenders: Dictionary = {}
var gate_hp: Dictionary = {}
var lord_gate: String = "중문"
var roster: Array = []
var lord: Dictionary = {}
## Enemy guild lord — fights with defenders and reinforces threatened gates.
var def_lord: Dictionary = {}
var def_lord_gate: String = "중문"
## Full defending guild (50). Unused entries are auto-deployed as reinforcements.
var def_guild: Array = []
## source_id → true once spent (deployed or fallen).
var def_spent: Dictionary = {}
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
	defenders = {"서문": [], "중문": [], "동문": []}
	gate_hp = {"서문": GATE_HP_MAX, "중문": GATE_HP_MAX, "동문": GATE_HP_MAX}
	incapacitated = {}
	def_spent = {}
	def_guild = []
	def_lord = {}
	def_lord_gate = "중문"
	elapsed_sec = 0.0
	started = false
	clock_paused = false
	outcome = ""
	outcome_reason = ""
	_load_roster()
	_build_def_guild()
	_spawn_defenders()
	_spawn_def_lord()
	log_line = "수성 길드 %s — 길드원 %d명 · 성문당 %d명+궁수 %d · 제한 %d분" % [
		ENEMY_GUILD, DEF_FORCE_CAP, MAX_PER_GATE, DEF_ARCHERS_PER_GATE, int(TIME_LIMIT_SEC / 60.0)
	]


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


func _build_def_guild() -> void:
	## 50 Iron Wall members with a balanced job mix for auto-reinforce.
	def_guild.clear()
	var jobs := ["tank", "dps", "healer", "mage"]
	var names := [
		"카론", "드레이크", "미레", "볼트", "세라프", "고른", "닐", "파에",
		"루크", "이리스", "브란", "셀레", "오닉스", "타냐", "케인", "리엔",
		"볼드", "시온", "마크", "엘라", "크롬", "다프네", "헥터", "유나",
		"가르", "노바", "핀", "제이드", "로맨", "아리", "스톤", "벨라",
		"큐리", "라이트", "도른", "메아", "잭", "루나", "한스", "티아",
		"클레이", "소피", "레이", "니나", "월프", "에바", "콜트", "미유",
		"카엘", "린",
	]
	for i in range(DEF_FORCE_CAP):
		var job := str(jobs[i % jobs.size()])
		var nm := str(names[i % names.size()])
		if i >= names.size():
			nm = "%s%d" % [nm, int(i / names.size()) + 1]
		def_guild.append({
			"id": "iron_%02d" % i,
			"name": nm,
			"job": job,
			"level": 3 + (i % 5),
			"portrait": _portrait_of({"job": job}),
		})


func _spawn_defenders() -> void:
	if def_guild.is_empty():
		_build_def_guild()
	var cursor := 0
	for gate in GATES:
		## Balanced opening squad: cycle jobs from the 50-member guild.
		for i in range(MAX_PER_GATE):
			var src: Dictionary = _take_def_member_by_job(_preferred_open_job(i), cursor)
			cursor += 1
			if src.is_empty():
				src = _take_any_def_member()
			if src.is_empty():
				break
			var unit := _make_unit(src, "def_%s_%s" % [gate, str(src.get("id", i))], "def")
			defenders[gate].append(unit)
		for a in range(DEF_ARCHERS_PER_GATE):
			var archer := _make_unit(_unnamed_archer(a), "def_%s_archer_%d" % [gate, a], "def")
			## Archers are garrison extras — not counted against the 50 guild roster.
			defenders[gate].append(archer)


func _preferred_open_job(index: int) -> String:
	match index % 4:
		0:
			return "tank"
		1:
			return "dps"
		2:
			return "healer"
		_:
			return "mage"


func _take_def_member_by_job(job: String, _hint: int = 0) -> Dictionary:
	for src in def_guild:
		var sid := str(src.get("id", ""))
		if sid == "" or def_spent.has(sid):
			continue
		if str(src.get("job", "")) != job:
			continue
		def_spent[sid] = true
		return src
	return {}


func _take_any_def_member() -> Dictionary:
	for src in def_guild:
		var sid := str(src.get("id", ""))
		if sid == "" or def_spent.has(sid):
			continue
		def_spent[sid] = true
		return src
	return {}


func def_reserve_count() -> int:
	var n := 0
	for src in def_guild:
		var sid := str(src.get("id", ""))
		if sid != "" and not def_spent.has(sid):
			n += 1
	return n


func living_defenders_on(gate: String) -> Array:
	var out: Array = []
	if not defenders.has(gate):
		return out
	for u in defenders[gate]:
		if float(u.get("hp", 0.0)) > 0.0:
			out.append(u)
	return out


func living_attackers_on(gate: String) -> Array:
	var out: Array = []
	if not attackers.has(gate):
		return out
	for u in attackers[gate]:
		if float(u.get("hp", 0.0)) > 0.0:
			out.append(u)
	return out


func def_job_counts_on(gate: String) -> Dictionary:
	var counts := {"tank": 0, "dps": 0, "healer": 0, "mage": 0}
	for u in living_defenders_on(gate):
		var job := str(u.get("job", "dps"))
		if counts.has(job):
			counts[job] = int(counts[job]) + 1
	return counts


func _pick_balanced_def_job(gate: String) -> String:
	var counts := def_job_counts_on(gate)
	var best := "dps"
	var best_n := 999
	for job in ["tank", "healer", "dps", "mage"]:
		var n := int(counts.get(job, 0))
		if n < best_n:
			best_n = n
			best = job
	return best


func pull_def_reinforce(gate: String, reason: String = "") -> Dictionary:
	## Immediate replacement from the remaining Iron Wall guild roster.
	if not defenders.has(gate) or outcome != "":
		return {}
	var living := living_defenders_on(gate).size()
	var cap := MAX_PER_GATE + DEF_ARCHERS_PER_GATE
	if living >= cap:
		return {}
	var job := _pick_balanced_def_job(gate)
	var src := _take_def_member_by_job(job)
	if src.is_empty():
		src = _take_any_def_member()
	if src.is_empty():
		return {}
	var unit := _make_unit(src, "def_%s_%s_%d" % [gate, str(src.get("id", "")), Time.get_ticks_msec() % 100000], "def")
	defenders[gate].append(unit)
	var why := reason if reason != "" else "보충"
	log_line = "%s 수비 투입 — %s (%s) · 예비 %d" % [gate, str(src.get("name", "")), job, def_reserve_count()]
	if why != "":
		log_line = "%s [%s]" % [log_line, why]
	return unit


func needs_def_reinforce(gate: String) -> bool:
	## Losing the lane or a slot freed by a fall → pull a balanced reserve.
	if def_reserve_count() <= 0:
		return false
	var defs := living_defenders_on(gate).size()
	var atks := living_attackers_on(gate).size()
	var cap := MAX_PER_GATE + DEF_ARCHERS_PER_GATE
	if defs >= cap:
		return false
	if defs < MAX_PER_GATE:
		return true
	if atks > defs:
		return true
	var hp := float(gate_hp.get(gate, GATE_HP_MAX))
	if hp < GATE_HP_MAX * 0.55 and defs < atks + 2:
		return true
	return false


func force_alive_attackers() -> int:
	var n := 0
	for gate in GATES:
		n += living_attackers_on(gate).size()
	if not is_lord_dead() and not lord.is_empty():
		n += 1
	n += reserve_count()
	return mini(n, force_cap())


func force_alive_defenders() -> int:
	var n := 0
	for gate in GATES:
		for u in living_defenders_on(gate):
			## Count guild + archer bodies on the field.
			n += 1
	if is_def_lord_alive():
		n += 1
	n += def_reserve_count()
	return mini(n, DEF_FORCE_CAP)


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
	log_line = "%s 군주가 쓰러졌습니다" % ENEMY_GUILD


func _unnamed_archer(index: int) -> Dictionary:
	return {
		"id": "def_archer_%d" % index,
		"name": "무명 궁수",
		"job": "dps",
		"sub_job": "archer",
		"level": 3,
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
		return "알 수 없는 성문"
	var src := _find_roster(source_id)
	if src.is_empty():
		return "길드원을 찾을 수 없습니다"
	if is_incapacitated(source_id):
		return "%s — 빈사 상태라 이번 공성전에 다시 출전할 수 없습니다" % str(src.get("name", ""))
	var current := gate_of(source_id)
	if current == gate:
		_remove_attacker(source_id)
		log_line = "%s 배치 해제" % str(src.get("name", ""))
		return ""
	if current != "":
		_remove_attacker(source_id)
	if attackers[gate].size() >= MAX_PER_GATE:
		return "%s 배치가 가득 찼습니다 (최대 %d)" % [gate, MAX_PER_GATE]
	attackers[gate].append(_make_unit(src, "atk_%s_%s" % [gate, source_id], "atk"))
	log_line = "%s → %s 배치 (%d/%d)" % [str(src.get("name", "")), gate, attackers[gate].size(), MAX_PER_GATE]
	return ""


func is_incapacitated(source_id: String) -> bool:
	return source_id != "" and incapacitated.has(source_id)


func mark_incapacitated(source_id: String, info: Dictionary = {}) -> void:
	## HP 0 this siege → 빈사 until the siege ends. No revive / redeploy.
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
	incapacitated[source_id] = {
		"id": source_id,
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
	log_line = "%s 빈사 — 이번 공성전에서 재출전 불가" % name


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
		if used.has(mid) or is_incapacitated(mid):
			continue
		n += 1
	return n


func force_cap() -> int:
	return 50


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


func is_lord_dead() -> bool:
	if lord.is_empty():
		return false
	return float(lord.get("hp", 1.0)) <= 0.0


func mark_lord_defeated() -> void:
	if typeof(lord) == TYPE_DICTIONARY:
		lord["hp"] = 0.0
	_set_outcome("lose", "군주가 전사해 공성전이 패배했습니다.")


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
		_set_outcome("lose", "군주가 전사해 공성전이 패배했습니다.")
		return
	if all_gates_breached():
		_set_outcome("win", "제한 시간 안에 모든 성문을 점령했습니다.")
		return
	if elapsed_sec >= TIME_LIMIT_SEC:
		_set_outcome("lose", "제한 시간 10분이 지나 공성전이 패배했습니다.")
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
	var base: Vector2 = ANCHOR.get(lord_gate, Vector2(2144, 1552))
	return base + Vector2(0, -90)


func def_lord_pos() -> Vector2:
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
	return best
