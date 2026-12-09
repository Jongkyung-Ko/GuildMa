extends RefCounted
class_name SiegeBattle

## Siege deployment + simultaneous gate battles on the castle map.
## Defenders reuse existing guild member stats. Combat stays on the map (no separate scene).

const GATES := ["서문", "중문", "동문"]
const MAX_PER_GATE := 10
const ENEMY_GUILD := "아이언월"
const GATE_HP_MAX := 120.0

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
var log_line: String = ""


func setup() -> void:
	attackers = {"서문": [], "중문": [], "동문": []}
	defenders = {"서문": [], "중문": [], "동문": []}
	gate_hp = {"서문": GATE_HP_MAX, "중문": GATE_HP_MAX, "동문": GATE_HP_MAX}
	_load_roster()
	_spawn_defenders()
	log_line = "수성 길드 %s — 각 성문 안쪽 10명 (AI 방어)" % ENEMY_GUILD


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
	for raw in src:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = raw
		if str(m.get("job", "")) == "lord":
			lord = m
			continue
		roster.append(m)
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


func _spawn_defenders() -> void:
	if roster.is_empty():
		return
	var n := 0
	for gate in GATES:
		for i in range(MAX_PER_GATE):
			var src: Dictionary = roster[n % roster.size()]
			n += 1
			var unit := _make_unit(src, "def_%s_%d" % [gate, i], "def")
			defenders[gate].append(unit)


func _make_unit(src: Dictionary, uid: String, faction: String) -> Dictionary:
	var cp := _cp_of(src)
	var hp := 90 + int(src.get("level", 1)) * 18 + int(cp / 25.0)
	return {
		"uid": uid,
		"source_id": str(src.get("id", uid)),
		"name": str(src.get("name", "용병")),
		"job": str(src.get("job", "dps")),
		"level": int(src.get("level", 1)),
		"cp": cp,
		"hp": float(hp),
		"max_hp": float(hp),
		"faction": faction,
		"portrait": _portrait_of(src),
	}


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


func gate_state(gate: String, command: String) -> String:
	if float(gate_hp.get(gate, 0)) <= 0.0:
		return "돌파"
	if attackers[gate].size() > 0 and (command == "공격" or command == "성문 돌파"):
		return "공격 중"
	return "정상"


func tick(dt: float, commands: Dictionary, buffs: Dictionary) -> void:
	var atk_mul := 1.15 if bool(buffs.get("atk", {}).get("active", false)) else 1.0
	var def_mul := 0.9 if bool(buffs.get("def", {}).get("active", false)) else 1.0
	var rally := 1.08 if bool(buffs.get("rally", {}).get("active", false)) else 1.0
	for gate in GATES:
		var cmd := str(commands.get(gate, "방어"))
		if float(gate_hp[gate]) > 0.0:
			if attackers[gate].size() > 0 and (cmd == "공격" or cmd == "성문 돌파"):
				var breach := 1.35 if cmd == "성문 돌파" else 1.0
				var lord_bonus := 1.2 if lord_gate == gate else 1.0
				gate_hp[gate] = maxf(0.0, float(gate_hp[gate]) - dt * 6.0 * breach * lord_bonus * rally * attackers[gate].size() / 4.0)
			continue
		_melee(gate, dt, atk_mul, def_mul, lord_gate == gate)


func _melee(gate: String, dt: float, atk_mul: float, def_mul: float, lord_here: bool) -> void:
	var atk_live := _living(attackers[gate])
	var def_live := _living(defenders[gate])
	if atk_live.is_empty() or def_live.is_empty():
		return
	var lord_mul := 1.25 if lord_here else 1.0
	var atk_dps := 0.0
	for u in atk_live:
		atk_dps += maxf(4.0, float(u.get("cp", 80)) / 40.0)
	atk_dps *= atk_mul * lord_mul
	var def_dps := 0.0
	for u in def_live:
		def_dps += maxf(4.0, float(u.get("cp", 80)) / 40.0)
	def_dps *= def_mul
	_hurt_lowest(def_live, atk_dps * dt)
	_hurt_lowest(atk_live, def_dps * dt * (0.85 if lord_here else 1.0))


func _living(units: Array) -> Array:
	var out: Array = []
	for u in units:
		if float(u.get("hp", 0)) > 0.0:
			out.append(u)
	return out


func _hurt_lowest(units: Array, amount: float) -> void:
	if units.is_empty() or amount <= 0.0:
		return
	var target: Dictionary = units[0]
	for u in units:
		if float(u.get("hp", 0)) < float(target.get("hp", 0)):
			target = u
	target["hp"] = maxf(0.0, float(target.get("hp", 0)) - amount)


func slot_pos(gate: String, faction: String, index: int) -> Vector2:
	var base: Vector2 = ANCHOR.get(gate, Vector2(2144, 1552))
	var side := 1.0 if faction == "def" else -1.0
	var col := index % 5
	var row := int(index / 5)
	return base + Vector2(side * (120.0 + float(row) * 70.0), (float(col) - 2.0) * 56.0)


func lord_pos() -> Vector2:
	var base: Vector2 = ANCHOR.get(lord_gate, Vector2(2144, 1552))
	return base + Vector2(0, -90)


func nearest_gate(plate: Vector2, max_dist: float = 220.0) -> String:
	var best := ""
	var best_d := max_dist
	for gate in GATES:
		var d: float = plate.distance_to(ANCHOR[gate])
		if d < best_d:
			best_d = d
			best = gate
	return best
