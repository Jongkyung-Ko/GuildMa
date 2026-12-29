extends Node2D

## Guild war battle: two guilds of up to three parties on a grass plain.
## Owns party orders, the opponent lord's decisions, and the outcome.

signal finished(outcome: String, reason: String)
signal orders_changed

const FighterScript := preload("res://scripts/guildwar/guildwar_fighter.gd")
const ORDERS := ["front", "support", "rear"]
const PARTY_COLORS := [Color(1.0, 0.82, 0.3), Color(0.4, 0.75, 1.0), Color(0.6, 0.95, 0.5)]

var rect := Rect2(40, 150, 1200, 380)
var fighters: Array = []
var orders := {"atk": [], "def": []}
var policies := {"atk": "rear", "def": "rear"}
var fighting := false
var outcome := ""
var outcome_reason := ""
var speed := 1.0
var elapsed := 0.0
var speech = null

var _rules: Dictionary = {}
var _balance: Dictionary = {}
var _ctx = null
var _think := 0.0
var _grass: Array = []


func setup(player_parties: Array, enemy_parties: Array, p_rect: Rect2) -> void:
	_rules = GuildwarSetup.rules()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat/balance_combat.json"))
	_balance = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	rect = p_rect
	process_physics_priority = 64
	_seed_grass()
	_spawn_guild("atk", player_parties)
	_spawn_guild("def", enemy_parties)
	orders.atk = _opening_orders(player_parties.size())
	orders.def = _opening_orders(enemy_parties.size())
	for f in fighters:
		f.position = post_for(f)
		f.reset_physics_interpolation()


## The lord's party opens in the rear when another party can hold the front.
func _opening_orders(count: int) -> Array:
	match count:
		1:
			return ["front"]
		2:
			return ["support", "front"]
	return ["rear", "front", "support"]


func _spawn_guild(side: String, parties: Array) -> void:
	for p in range(parties.size()):
		var row: Array = parties[p].get("members", [])
		for i in range(row.size()):
			var src: Dictionary = row[i]
			var f = FighterScript.new()
			f.siege_side = side
			f.party = p
			f.spot = i
			f.field = self
			add_child(f)
			f.bind_manager(self)
			f.setup_from_member(src, _balance)
			if side == "atk":
				_apply_gear(f, src)
			f.commit_base_stats()
			if f.is_ranged():
				f.attack_range = maxf(f.attack_range, 230.0)
			else:
				f.attack_range = maxf(f.attack_range, 62.0)
			f.dress()
			fighters.append(f)


func _apply_gear(f, src: Dictionary) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var member: Dictionary = gs.get_member_by_id(str(src.get("id", "")))
	if member.is_empty():
		return
	var bonus: Dictionary = gs.workshop_equipment_bonuses(member)
	f.hp_max += float(bonus.get("hp", 0))
	f.mp_max += float(bonus.get("mp", 0))
	f.atk += float(bonus.get("atk", 0))
	f.matk += float(bonus.get("matk", 0))
	f.defense += float(bonus.get("def", 0))
	f.mdef += float(bonus.get("mdef", 0))
	f.crit_chance += float(bonus.get("crit", 0)) / 100.0
	f.apply_gear_effects(gs.equipment_effects(member))
	f.hp = f.hp_max
	f.mp = f.mp_max


func begin() -> void:
	fighting = true
	if speech != null:
		speech.say_common("encounter_start")


# --- Manager interface used by CombatCharacter ---

func set_context(f) -> void:
	_ctx = f


func is_combat_active() -> bool:
	return fighting


func get_combat_speed() -> float:
	return speed


func get_def_mitigation() -> float:
	return float(_balance.get("def_mitigation", 0.5))


func get_party_stance() -> String:
	return "aggressive"


func get_allies() -> Array:
	return living(_ctx.siege_side) if _ctx != null and is_instance_valid(_ctx) else []


func get_enemies() -> Array:
	return living(other_side(_ctx.siege_side)) if _ctx != null and is_instance_valid(_ctx) else []


func get_opponents(_team) -> Array:
	return get_enemies()


func get_bark_director():
	return speech


# --- Queries ---

static func other_side(side: String) -> String:
	return "def" if side == "atk" else "atk"


func living(side: String, party: int = -1) -> Array:
	var out: Array = []
	for f in fighters:
		if f.siege_side == side and not f.is_dead and (party < 0 or f.party == party):
			out.append(f)
	return out


func lord_of(side: String):
	for f in fighters:
		if f.siege_side == side and f.is_lord():
			return f
	return null


func order_of(side: String, party: int) -> String:
	var row: Array = orders[side]
	return str(row[party]) if party >= 0 and party < row.size() else "front"


func lord_policy(side: String) -> String:
	return str(policies[side])


func heal_mult() -> float:
	return float(_rules.get("heal_mult", 0.5))


func support_leash() -> float:
	return float(_rules.get("support_leash", 260.0))


## Living members' HP over their full HP. 0 when the party is gone.
func party_hp(side: String, party: int) -> float:
	var now := 0.0
	var full := 0.0
	for f in living(side, party):
		now += f.hp
		full += f.hp_max
	return now / full if full > 0.0 else 0.0


func clamp_point(p: Vector2) -> Vector2:
	return p.clamp(rect.position, rect.end)


## X of the front line for one guild. Falls back to its opening line.
func front_x(side: String) -> float:
	var dir := 1.0 if side == "atk" else -1.0
	var sum := 0.0
	var n := 0
	for f in living(side):
		if order_of(side, f.party) == "front" and not f.is_ranged() and not f.is_lord():
			sum += f.position.x
			n += 1
	if n == 0 or not fighting:
		return rect.get_center().x - dir * 170.0
	return sum / float(n)


## Standing place for the current order.
func post_for(f) -> Vector2:
	var side: String = f.siege_side
	var dir: float = f.side_dir()
	var order := order_of(side, f.party)
	if f.is_lord():
		order = "front" if lord_policy(side) == "attack" else "rear"
	var back := 0.0
	if order == "support":
		back = float(_rules.get("support_gap", 120.0))
	elif order == "rear":
		back = float(_rules.get("rear_gap", 230.0))
	if f.is_ranged() and order != "rear":
		back += 70.0
	elif f.is_ranged():
		## Rear archers and mages stay just close enough to keep shooting.
		back -= 60.0
	if f.is_lord() and order == "rear":
		back += 60.0
	var rows := 5.0
	var y := rect.position.y + rect.size.y * (float(f.spot) + 0.5) / rows
	y += (float(f.party) - 1.0) * 18.0
	return clamp_point(Vector2(front_x(side) - dir * back, y))


func pick_foe(f):
	if f._taunt_target != null and is_instance_valid(f._taunt_target) and not f._taunt_target.is_dead:
		return f._taunt_target
	var best = null
	var best_d := INF
	for foe in living(other_side(f.siege_side)):
		var d: float = f.position.distance_to(foe.position)
		if d < best_d:
			best_d = d
			best = foe
	return best


func most_hurt_friend(f):
	var best = null
	var worst := float(_rules.get("heal_below", 0.85))
	for a in living(f.siege_side):
		var r: float = a.hp_ratio()
		if r < worst:
			worst = r
			best = a
	return best


# --- Orders ---

## "" when done, "retreat" when the order would pull every living party back.
func give_order(side: String, party: int, order: String, force: bool = false) -> String:
	if not ORDERS.has(order) or party < 0 or party >= orders[side].size() or outcome != "":
		return "invalid"
	if order_of(side, party) == order or living(side, party).is_empty():
		return ""
	var was := order_of(side, party)
	if order == "rear" and _others_in_rear(side, party):
		if not force:
			return "retreat"
		orders[side][party] = order
		orders_changed.emit()
		rout(side)
		return ""
	orders[side][party] = order
	orders_changed.emit()
	if side == "atk" and speech != null:
		var line := "to_%s" % order
		if order == "front" and was == "support":
			line = "support_to_front"
		speech.say_lord("lord_order", line, {"party": party_name(party), "other": party_name(_front_party(side, party))})
	elif side == "def" and order == "rear" and speech != null:
		speech.report_enemy_party_back(party)
	return ""


func order_all_front(side: String) -> void:
	for p in range(orders[side].size()):
		orders[side][p] = "front"
	orders_changed.emit()
	if side == "atk" and speech != null:
		speech.say_lord("lord_order", "all_front", {})


func set_lord_policy(side: String, policy: String) -> void:
	if not ["attack", "rear"].has(policy) or policies[side] == policy or outcome != "":
		return
	policies[side] = policy
	orders_changed.emit()
	if side == "atk" and speech != null:
		speech.say_policy("to_front" if policy == "attack" else "to_rear")


func _others_in_rear(side: String, party: int) -> bool:
	for p in range(orders[side].size()):
		if p != party and not living(side, p).is_empty() and order_of(side, p) != "rear":
			return false
	return true


func _front_party(side: String, skip: int) -> int:
	for p in range(orders[side].size()):
		if p != skip and order_of(side, p) == "front":
			return p
	return 1 if skip == 0 else 0


static func party_name(party: int) -> String:
	return "%d파티" % (party + 1)


func rout(side: String) -> void:
	if side == "atk":
		_finish("retreat", "모든 파티가 퇴각했습니다.")
	else:
		_finish("victory", "상대 길드가 퇴각했습니다.")


# --- Events ---

func on_hurt(f) -> void:
	if speech != null and f.siege_side == "atk":
		speech.on_member_hurt(f)


func on_fallen(f) -> void:
	if outcome != "":
		return
	if f.is_lord():
		if f.siege_side == "atk":
			_finish("defeat", "군주가 빈사 상태가 되었습니다.")
		else:
			_finish("victory", "상대 군주를 쓰러뜨렸습니다.")
		return
	if living(f.siege_side).is_empty():
		if f.siege_side == "atk":
			_finish("defeat", "길드원이 모두 쓰러졌습니다.")
		else:
			_finish("victory", "상대 길드를 전멸시켰습니다.")
		return
	if speech != null:
		speech.on_member_fallen(f)


func fallen_ids(side: String) -> Array:
	var out: Array = []
	for f in fighters:
		if f.siege_side == side and f.is_dead:
			out.append(f.member_id)
	return out


func _finish(kind: String, reason: String) -> void:
	if outcome != "":
		return
	outcome = kind
	outcome_reason = reason
	fighting = false
	if speech != null:
		if kind == "victory":
			speech.say_common("victory")
		elif kind == "retreat":
			speech.say_lord("lord_order", "retreat_all", {})
	finished.emit(kind, reason)


func _physics_process(delta: float) -> void:
	if fighting:
		var dt := delta * speed
		elapsed += dt
		_think += dt
		_separate()
		if _think >= float(_rules.get("ai", {}).get("think_sec", 2.0)):
			_think = 0.0
			_enemy_lord_think()
	queue_redraw()


## The opponent rotates parties like the player: tired front out, fresh party in.
func _enemy_lord_think() -> void:
	var ai: Dictionary = _rules.get("ai", {})
	var alive: Array = []
	for p in range(orders.def.size()):
		if not living("def", p).is_empty():
			alive.append(p)
	var best := -1
	var spent := true
	for p in alive:
		if party_hp("def", p) >= float(ai.get("rout_hp", 0.2)):
			spent = false
		if best < 0 or party_hp("def", p) > party_hp("def", best):
			best = p
	if alive.is_empty():
		return
	if spent:
		rout("def")
		return
	## Someone always holds the front, and the fittest party takes it over first.
	var holds := false
	for p in alive:
		holds = holds or order_of("def", p) == "front"
	if not holds:
		give_order("def", best, "front")
	for p in alive:
		var hp := party_hp("def", p)
		match order_of("def", p):
			"front":
				if p != best and hp < float(ai.get("pull_back_hp", 0.45)):
					give_order("def", best, "front")
					give_order("def", p, "rear")
			"rear":
				if p != 0 and hp >= float(ai.get("return_hp", 0.75)):
					give_order("def", p, "support")
			"support":
				if hp < float(ai.get("pull_back_hp", 0.45)):
					give_order("def", p, "rear")


func _separate() -> void:
	var gap := float(_rules.get("body_gap", 40.0))
	var all := living("atk") + living("def")
	for i in range(all.size()):
		for j in range(i + 1, all.size()):
			var a = all[i]
			var b = all[j]
			var d: Vector2 = b.position - a.position
			var dist := d.length()
			if dist >= gap:
				continue
			var push := (d / dist if dist > 0.5 else Vector2(0, 1 if (i + j) % 2 == 0 else -1)) * minf((gap - dist) * 0.5, 2.5)
			a.position = clamp_point(a.position - push)
			b.position = clamp_point(b.position + push)


# --- Drawing: grass plain and party rings under the feet ---

func _seed_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_grass.clear()
	for i in range(420):
		_grass.append({
			"p": Vector2(rng.randf(), rng.randf()), "k": rng.randi_range(0, 9),
			"s": rng.randf_range(0.7, 1.4),
		})


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, get_viewport_rect().size)
	draw_rect(area, Color(0.36, 0.56, 0.27))
	for i in range(0, int(area.size.x / 160.0) + 1, 2):
		draw_rect(Rect2(i * 160.0, 0, 160.0, area.size.y), Color(0.39, 0.60, 0.29))
	for g in _grass:
		var p: Vector2 = g.p * area.size
		var s: float = g.s
		if g.k < 2:
			draw_circle(p, 26.0 * s, Color(0.31, 0.50, 0.24, 0.35))
		elif g.k == 9:
			draw_circle(p, 2.6 * s, Color(0.98, 0.94, 0.72))
		else:
			var c := Color(0.27, 0.46, 0.20)
			draw_line(p, p + Vector2(-4, -9) * s, c, 2.0)
			draw_line(p, p + Vector2(0, -11) * s, c, 2.0)
			draw_line(p, p + Vector2(4, -9) * s, c, 2.0)
	for f in fighters:
		if f.is_dead:
			continue
		var tone: Color = PARTY_COLORS[f.party % 3] if f.siege_side == "atk" else Color(0.95, 0.3, 0.25)
		draw_set_transform(f.position + Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 22.0, Color(tone.r, tone.g, tone.b, 0.32))
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 28, tone, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
