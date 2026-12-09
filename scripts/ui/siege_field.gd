extends Node

## Spawns hunt actors for the siege and keeps them on one gate each.

const FighterScript := preload("res://scripts/ui/siege_fighter.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")
const BALANCE_PATH := "res://data/combat/balance_combat.json"

var battle = null
var actors: Node = null
var fighters: Dictionary = {}
var commands: Dictionary = {}
var buffs: Dictionary = {}
var fighting: bool = false
var _balance: Dictionary = {}
var _ctx = null


func setup(p_battle, p_actors: Node) -> void:
	battle = p_battle
	actors = p_actors
	_balance = _read_balance()


func set_context(fighter) -> void:
	_ctx = fighter


func is_combat_active() -> bool:
	return fighting


func get_combat_speed() -> float:
	return 1.0


func get_def_mitigation() -> float:
	return float(_balance.get("def_mitigation", 0.5))


func get_party_stance() -> String:
	return "aggressive"


func get_allies() -> Array:
	if _ctx != null and _ctx.has_method("friends"):
		return _ctx.friends()
	return []


func get_enemies() -> Array:
	if _ctx != null and _ctx.has_method("foes"):
		return _ctx.foes()
	return []


func get_opponents(_team) -> Array:
	return get_enemies()


func is_breached(gate: String) -> bool:
	if battle == null:
		return false
	return float(battle.gate_hp.get(gate, 1.0)) <= 0.0


func command_of(gate: String) -> String:
	return str(commands.get(gate, "방어"))


func attack_mul_for(fighter) -> float:
	var mul := 1.0
	if str(fighter.siege_side) == "def":
		return mul
	if bool(buffs.get("atk", {}).get("active", false)):
		mul *= 1.15
	if battle != null and str(battle.lord_gate) == str(fighter.gate_id):
		mul *= 1.25
	return mul


func taken_mul_for(fighter) -> float:
	var taken := 1.0
	if str(fighter.siege_side) == "def":
		return taken
	if bool(buffs.get("def", {}).get("active", false)):
		taken *= 0.9
	if battle != null and str(battle.lord_gate) == str(fighter.gate_id):
		taken *= 0.85
	return taken


func damage_gate(gate: String, raw: float) -> void:
	if battle == null or raw <= 0.0:
		return
	if float(battle.gate_hp.get(gate, 0.0)) <= 0.0:
		return
	var cmd := command_of(gate)
	if cmd != "공격" and cmd != "성문 돌파":
		return
	var mul := 1.35 if cmd == "성문 돌파" else 1.0
	if str(battle.lord_gate) == gate:
		mul *= 1.2
	if bool(buffs.get("rally", {}).get("active", false)):
		mul *= 1.08
	battle.gate_hp[gate] = maxf(0.0, float(battle.gate_hp[gate]) - raw * mul)


func hp_totals(gate: String) -> Dictionary:
	## Live HP sum for our guild (atk+lord) and the enemy guild (def) on one gate.
	var atk_hp := 0.0
	var atk_max := 0.0
	var def_hp := 0.0
	var def_max := 0.0
	var atk_n := 0
	var def_n := 0
	for f in fighters_on(gate):
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) == "def":
			def_hp += float(f.hp)
			def_max += float(f.hp_max)
			def_n += 1
		else:
			atk_hp += float(f.hp)
			atk_max += float(f.hp_max)
			atk_n += 1
	if battle != null and (atk_n == 0 or def_n == 0):
		# Before fighters spawn, fall back to unit dictionaries.
		if atk_n == 0:
			for u in battle.attackers.get(gate, []):
				atk_hp += float(u.get("hp", 0))
				atk_max += float(u.get("max_hp", u.get("hp", 0)))
				atk_n += 1
			var lord = fighters.get("lord")
			if str(battle.lord_gate) == gate and (lord == null or not is_instance_valid(lord)):
				pass
		if def_n == 0:
			for u in battle.defenders.get(gate, []):
				def_hp += float(u.get("hp", 0))
				def_max += float(u.get("max_hp", u.get("hp", 0)))
				def_n += 1
	return {
		"atk_hp": atk_hp,
		"atk_max": atk_max,
		"def_hp": def_hp,
		"def_max": def_max,
		"atk_n": atk_n,
		"def_n": def_n,
	}


func fighters_on(gate: String) -> Array:
	var out: Array = []
	for f in fighters.values():
		if f == null or not is_instance_valid(f):
			continue
		if str(f.gate_id) == gate:
			out.append(f)
	return out


func sync() -> void:
	if battle == null or actors == null:
		return
	var want: Dictionary = {}
	for gate in battle.GATES:
		var di := 0
		for u in battle.defenders[gate]:
			want[str(u.get("uid", ""))] = {"unit": u, "gate": gate, "side": "def", "index": di}
			di += 1
		var ai := 0
		for u in battle.attackers[gate]:
			want[str(u.get("uid", ""))] = {"unit": u, "gate": gate, "side": "atk", "index": ai}
			ai += 1
	want["lord"] = {"unit": battle.lord, "gate": str(battle.lord_gate), "side": "lord", "index": 0}
	var stale: Array = []
	for uid in fighters.keys():
		if not want.has(uid) or fighters[uid] == null or not is_instance_valid(fighters[uid]):
			stale.append(uid)
	for uid in stale:
		var gone = fighters[uid]
		if gone != null and is_instance_valid(gone):
			gone.queue_free()
		fighters.erase(uid)
	for uid in want.keys():
		var spec: Dictionary = want[uid]
		var fighter = fighters.get(uid)
		if fighter == null or not is_instance_valid(fighter):
			fighter = _spawn(str(uid), spec)
			fighters[uid] = fighter
		elif str(fighter.gate_id) != str(spec.gate):
			fighter.gate_id = str(spec.gate)
			fighter.home = _home(spec)
			fighter.position = fighter.home
		var unit: Dictionary = spec.unit
		if not unit.is_empty() and str(spec.side) != "lord":
			unit["hp"] = float(fighter.hp)
			unit["max_hp"] = float(fighter.hp_max)
			unit["pos"] = fighter.position


func average(faction: String) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if faction == "def" and str(f.siege_side) != "def":
			continue
		if faction == "atk" and str(f.siege_side) == "def":
			continue
		if faction == "atk" and str(f.siege_side) == "lord":
			continue
		sum += f.position
		n += 1
	if n == 0 and battle != null:
		return battle.ANCHOR["중문"]
	return sum / float(n)


func teleport_lord(gate: String) -> void:
	if battle == null:
		return
	battle.lord_gate = gate
	var spec := {"gate": gate, "side": "lord", "index": 0}
	var spot: Vector2 = _home(spec)
	var lord = fighters.get("lord")
	if lord == null or not is_instance_valid(lord):
		sync()
		lord = fighters.get("lord")
	if lord == null or not is_instance_valid(lord):
		return
	lord.gate_id = gate
	lord.siege_side = "lord"
	if lord.has_method("appear_at"):
		lord.appear_at(spot)
	else:
		lord.home = spot
		lord.position = spot


func lord_position() -> Vector2:
	var lord = fighters.get("lord")
	if lord != null and is_instance_valid(lord):
		return lord.position
	if battle != null:
		return battle.lord_pos()
	return Vector2.ZERO


func _spawn(uid: String, spec: Dictionary):
	var unit: Dictionary = spec.unit
	var src: Dictionary = unit.get("source", unit)
	if typeof(src) != TYPE_DICTIONARY or src.is_empty():
		src = unit
	var fighter = FighterScript.new()
	fighter.name = "Fighter_%s" % uid
	fighter.gate_id = str(spec.gate)
	fighter.siege_side = str(spec.side)
	fighter.field = self
	actors.add_child(fighter)
	fighter.bind_manager(self)
	fighter.setup_from_member(src, _balance)
	fighter.commit_base_stats()
	if fighter.move_speed < 90.0:
		fighter.move_speed = 140.0
	fighter.attack_range = maxf(fighter.attack_range * 1.6, 78.0)
	fighter.home = _home(spec)
	fighter.position = fighter.home
	var guild := "아이언월"
	if battle != null:
		guild = str(battle.ENEMY_GUILD)
	fighter.mark_identity(guild)
	return fighter


func _home(spec: Dictionary) -> Vector2:
	var gate := str(spec.gate)
	var side := str(spec.side)
	var index := int(spec.index)
	var z: Dictionary = Zones.of(gate)
	if side == "def":
		return Zones.slot(z.inside, index)
	if side == "lord":
		return Zones.lord_appear(gate)
	return Zones.slot(z.outside, index)


func _read_balance() -> Dictionary:
	if not FileAccess.file_exists(BALANCE_PATH):
		return {}
	var f := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
