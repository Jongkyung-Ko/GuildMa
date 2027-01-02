extends Node

## Spawns hunt actors for the siege and keeps them on one gate each.

const I18n = preload("res://scripts/core/i18n.gd")
const ItemRules := preload("res://scripts/combat/siege_item_rules.gd")
const FighterScript := preload("res://scripts/ui/siege_fighter.gd")
const EngineScript := preload("res://scripts/ui/siege_engine.gd")
const LordCommandScript := preload("res://scripts/combat/lord_command.gd")
const LordSkillsScript := preload("res://scripts/core/lord_skills.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")
const BreachFxScript := preload("res://scripts/ui/siege_gate_breach_fx.gd")
const ZoneOverlay := preload("res://scripts/ui/siege_zone_overlay.gd")
## Full painted statue and plinth, including the head above the plinth.
const STATUE_ART_RECT := Rect2(2042, 1172, 200, 322)
const BALANCE_PATH := "res://data/combat/balance_combat.json"
## Door icons sit on the painted gate passages while HP holds.
const GATE_HOUSE_POS := Zones.GATE_CENTER
const GATE_DOOR_TEX := "res://assets/icons/siege/gate_door.png"

signal gate_breached(gate: String)

var battle = null
var actors: Node = null
## "rear": command from behind and buff allies. "attack": fight enemy members directly.
var lord_policy: String = "rear"
var fighters: Dictionary = {}
var death_revision: int = 0
var commands: Dictionary = {}
var buffs: Dictionary = {}
var fighting: bool = false
var _balance: Dictionary = {}
var _ctx = null
## gate -> {attacker, victim, until_msec}
var _threats: Dictionary = {}
var _doors: Dictionary = {}
var _engines: Array = []
## Item summons stay off the gate roster so they do not consume deploy slots.
var _summons: Dictionary = {}
var _summon_seq: int = 0
var _def_lord_retarget_t: float = 0.0
## gate -> Array of fighters. Rebuilt only when roster or gate assignment changes.
var _gate_cache: Dictionary = {}
var _gate_cache_dirty: bool = true
var _peers_cache: Dictionary = {}
var _peers_linked: Array = []
var _peers_linked_ready: bool = false
var _peers_physics: int = -1
var _peers_process: int = -1
var _peers_breach: int = -1
var _peers_count: int = -1
var _attack_stamp: int = -1
var _attack_cache: Dictionary = {}
var _door_sig: Dictionary = {}
## Gates whose collapse effect has already been announced this battle.
var _breach_announced: Dictionary = {}
var view_rect := Rect2():
	set(value):
		view_rect = value
		has_view = value.size.x > 1.0
		live_rect = value.grow(OFFSCREEN_MARGIN)
## Fighters outside this area run without idle animation. The margin covers tall sprites and effects.
const OFFSCREEN_MARGIN := 220.0
var live_rect := Rect2().grow(OFFSCREEN_MARGIN)
var has_view: bool = false
var zoom_controls_rect := Rect2()
var _plate_sig := ""
var show_nameplates: bool = true
var show_hp_bars: bool = true
## Automatic layouts run 12.5 times per second; direct calls remain immediate.
const NAMEPLATE_INTERVAL_USEC := 80000
var _plate_layout_usec: int = -1
var _plate_layout_count: int = -1
var _damage_obstacles: Array = []
var _damage_plates: Array = []
var _damage_physics: int = -1
var _damage_process: int = -1
var _damage_dirty: bool = true
var _damage_widths: Dictionary = {}
var _extended_name_candidates: Dictionary = {}
## Per physics tick, crowd separation may move a fighter at most this far.
## The 76px body gap is reached over several ticks instead of one snap.
const SEP_STEP := 2.5
const EffectsScript := preload("res://scripts/ui/siege_effects.gd")
const FIELD_SEPARATION_ITERS := 3
const SEPARATION_INTERVAL := 1.0 / 30.0
const SYNC_INTERVAL := 0.1
var effects = null
var speech = null
var _separation_elapsed: float = 0.0
var _separation_scale: float = 1.0
var _sep_grid: Dictionary = {}
## Performance mode: auto, on, or off. Only decorative effects are reduced.
var performance_mode: String = "auto"
var reduced_effects: bool = false
var _perf_elapsed: float = 0.0
var _perf_frames: int = 0
var _perf_slow: float = 0.0
var _perf_fast: float = 0.0
var stagger_reserves: bool = false
var _reserve_frame: int = -1
var _reserve_spawned: int = 0
var _sync_elapsed: float = 0.0
var _sync_ready: bool = false
var _sync_battle = null
var _sync_lanes: Array = []
var _sync_fighters: Array = []
var _sync_state: Array = []
var _sync_death: int = -1
var _sync_revision: int = 0
var _sync_saved_revision: int = -1
## gate/engine id -> last dust msec (throttle overlapping puffs).
var _dust_at: Dictionary = {}
## Finished hit puffs waiting for reuse.
var _dust_free: Array = []
## A puff grows to about this far from its center.
const DUST_REACH := 320.0
var _tower_collapsed: bool = false
var lord_commands: Dictionary = {} ## side → lord_command.gd
var _fallen_defenders: Array = [] ## [{unit, gate}] in the order they fell.
var _revive_seq: int = 0


func setup(p_battle, p_actors: Node) -> void:
	battle = p_battle
	actors = p_actors
	_sync_ready = false
	_tower_collapsed = false
	if effects == null:
		effects = EffectsScript.new()
		effects.name = "SiegeEffects"
		effects.field = self
		add_child(effects)
	_balance = _read_balance()
	_ensure_doors()
	## Run after fighter movement so one field pass can separate the crowd.
	process_physics_priority = 64
	RenderingServer.frame_pre_draw.connect(_guard_nameplates)


func set_context(fighter) -> void:
	_ctx = fighter


func is_combat_active() -> bool:
	return fighting


func get_combat_speed() -> float:
	return 1.0


func get_def_mitigation() -> float:
	return float(_balance.get("def_mitigation", 0.5))


## Dozens of fighters at four places: only the ones on screen are heard, quieter and further apart.
func skill_target_rules() -> Dictionary:
	return {"z": 41, "sound_gap": 500, "volume": 0.45, "crowded": true, "light": reduced_effects} ## Above names, below the side panels' pop-ups.


func sees_fighter(f) -> bool:
	return not has_view or view_rect.grow(60.0).has_point(f.position)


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
	if gate == Zones.TOWER:
		return any_gate_breached()
	return float(battle.gate_hp.get(gate, 1.0)) <= 0.0


func any_gate_breached() -> bool:
	if battle == null:
		return false
	if battle.has_method("any_gate_breached"):
		return bool(battle.any_gate_breached())
	return false


func tower_hp() -> float:
	if battle == null:
		return 0.0
	return float(battle.tower_hp)


func command_of(gate: String) -> String:
	if battle != null and gate == str(battle.TOWER):
		for g in battle.GATES:
			var cmd := str(commands.get(g, "방어"))
			if cmd == "성문 돌파" or cmd == "공격":
				return cmd
		return "방어"
	return str(commands.get(gate, "방어"))


func _lord_supports(fighter) -> bool:
	## Gate aura stays on that gate. A lord at the keep covers the interior fight.
	if battle == null || fighter == null or lord_policy != "rear":
		return false
	if battle.has_method("is_lord_dead") and bool(battle.is_lord_dead()):
		return false
	var lord = fighters.get("lord")
	if lord != null and is_instance_valid(lord) and bool(lord.is_dead):
		return false
	if str(battle.lord_gate) == str(fighter.gate_id):
		return true
	if str(battle.lord_gate) != str(battle.TOWER):
		return false
	if str(fighter.siege_side) == "lord":
		return true
	return Zones.in_interior_link(fighter.position) or bool(fighter.get("_hitting_tower"))


func _def_lord_supports(fighter) -> bool:
	if battle == null or fighter == null or not battle.is_def_lord_alive():
		return false
	if str(battle.def_lord_gate) == str(fighter.gate_id):
		return true
	if str(battle.def_lord_gate) != str(battle.TOWER):
		return false
	return Zones.is_tower(str(fighter.gate_id)) or bool(fighter.get("supporting_tower"))


func attack_mul_for(fighter) -> float:
	return _attack_mul(fighter, _aura_for(fighter))


func taken_mul_for(fighter) -> float:
	return _taken_mul(fighter, _aura_for(fighter))


func _aura_for(fighter) -> bool:
	return _def_lord_supports(fighter) if fighter.siege_side == "def" else _lord_supports(fighter)


func apply_lane_multipliers(fighter) -> void:
	## Both multipliers read the same lord aura, so check it once.
	var aura := _aura_for(fighter)
	fighter._lane_attack = _attack_mul(fighter, aura)
	fighter._lane_taken = _taken_mul(fighter, aura)


func _attack_mul(fighter, aura: bool) -> float:
	var mul := 1.0
	if str(fighter.siege_side) == "def":
		## Defending lord aura: reinforce the gate they stand on.
		if aura:
			mul *= 1.2
		return mul
	if bool(buffs.get("atk", {}).get("active", false)):
		mul *= 1.15
	if aura:
		mul *= 1.25
	return mul


func _taken_mul(fighter, aura: bool) -> float:
	var taken := 1.0
	if str(fighter.siege_side) == "def":
		if aura:
			taken *= 0.88
		return taken
	if bool(buffs.get("def", {}).get("active", false)):
		taken *= 0.9
	if aura:
		taken *= 0.85
	## Siege tower (and similar) engines lower ally damage taken on that gate.
	for eng in _engines:
		if eng == null or not is_instance_valid(eng):
			continue
		if str(eng.gate_id) != str(fighter.gate_id):
			continue
		if float(eng.ally_mit) < 0.999:
			taken *= float(eng.ally_mit)
	return taken


func damage_gate(gate: String, raw: float, by_lord: bool = false) -> void:
	if battle == null or raw <= 0.0:
		return
	if float(battle.gate_hp.get(gate, 0.0)) <= 0.0:
		return
	var cmd := command_of(gate)
	if not by_lord and cmd != "공격" and cmd != "성문 돌파":
		return
	var mul := 1.35 if cmd == "성문 돌파" else 1.0
	if str(battle.lord_gate) == gate and lord_policy == "rear":
		mul *= 1.2
	if bool(buffs.get("rally", {}).get("active", false)):
		mul *= 1.08
	var mitigated := _mitigate_gate_damage(raw * mul)
	battle.gate_hp[gate] = maxf(0.0, float(battle.gate_hp[gate]) - mitigated)
	_refresh_door(gate)
	var door = _doors.get(gate)
	if door != null and is_instance_valid(door):
		CombatFx.spawn_number(door, door.global_position + Vector2(0, -40), int(round(mitigated)), "damage")
	spawn_structure_dust(Zones.gate_center(gate), "gate:%s" % gate)


func _mitigate_gate_damage(raw: float) -> float:
	## Same shape as SkillCatalog.mitigate: max(1, raw - def * mit).
	var gate_def := 10.0
	if battle != null:
		gate_def = float(battle.GATE_DEF)
	var mit := get_def_mitigation()
	return maxf(1.0, raw - gate_def * mit)


func damage_tower(raw: float) -> void:
	if battle == null or raw <= 0.0:
		return
	if not any_gate_breached():
		return
	if float(battle.tower_hp) <= 0.0:
		return
	var cmd := "공격"
	## Use the strongest open-gate order so 성문 돌파 still speeds the keep.
	for gate in battle.GATES:
		if not is_breached(str(gate)):
			continue
		var gate_cmd := command_of(str(gate))
		if gate_cmd == "성문 돌파":
			cmd = gate_cmd
			break
		if gate_cmd == "공격":
			cmd = gate_cmd
	if cmd != "공격" and cmd != "성문 돌파":
		return
	var mul := 1.35 if cmd == "성문 돌파" else 1.0
	if lord_policy == "rear" and (str(battle.lord_gate) == str(battle.TOWER) or is_breached(str(battle.lord_gate))):
		mul *= 1.2
	if bool(buffs.get("rally", {}).get("active", false)):
		mul *= 1.08
	var tower_def := 10.0
	if battle != null:
		tower_def = float(battle.TOWER_DEF)
	var mitigated := maxf(1.0, raw * mul - tower_def * get_def_mitigation())
	var before := float(battle.tower_hp)
	battle.tower_hp = maxf(0.0, before - mitigated)
	var aim := Zones.TOWER_CENTER + Vector2(0, -24)
	spawn_structure_dust(aim, "tower")
	if actors != null and is_instance_valid(actors):
		var world := aim
		if actors is CanvasItem:
			world = (actors as CanvasItem).get_global_transform() * aim
		CombatFx.spawn_number(actors, world, int(round(mitigated)), "damage")
	if before > 0.0 and float(battle.tower_hp) <= 0.0 and not _tower_collapsed:
		_tower_collapsed = true
		spawn_structure_breach(Zones.TOWER_CENTER)


func report_hit(victim, attacker) -> void:
	if victim == null or attacker == null:
		return
	if not is_instance_valid(victim) or not is_instance_valid(attacker):
		return
	var gate := str(victim.gate_id)
	_threats[gate] = {
		"attacker": attacker,
		"victim": victim,
		"until": Time.get_ticks_msec() + 4000,
	}
	# Same-gate allies peel onto the unit that just swung.
	for ally in fighters_on(gate):
		if ally == null or not is_instance_valid(ally) or ally.is_dead:
			continue
		if str(ally.siege_side) != str(victim.siege_side):
			continue
		if ally == victim:
			continue
		if ally.has_method("call_assist"):
			ally.call_assist(attacker)


func threat_for(gate: String, asker):
	var info: Dictionary = _threats.get(gate, {})
	if info.is_empty():
		return null
	if int(info.get("until", 0)) < Time.get_ticks_msec():
		_threats.erase(gate)
		return null
	var attacker = info.get("attacker")
	var victim = info.get("victim")
	if attacker == null or not is_instance_valid(attacker) or attacker.is_dead:
		return null
	# Prefer threats against the asker's own side.
	if asker != null and is_instance_valid(asker) and victim != null and is_instance_valid(victim):
		if str(victim.siege_side) != str(asker.siege_side):
			return null
	return attacker


func is_gate_under_attack(gate: String) -> bool:
	var stamp := Engine.get_physics_frames()
	if stamp != _attack_stamp:
		_attack_stamp = stamp
		_attack_cache.clear()
	if _attack_cache.has(gate):
		return bool(_attack_cache[gate])
	var hit := _compute_gate_under_attack(gate)
	_attack_cache[gate] = hit
	return hit


func _compute_gate_under_attack(gate: String) -> bool:
	if not fighting:
		return false
	if is_breached(gate):
		return true
	for f in fighters_on(gate):
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) == "atk" or str(f.siege_side) == "lord":
			if bool(f._hitting_gate):
				return true
			var ch := Zones.chamber(gate, f.position)
			if ch == "mouth" or ch == "out":
				return true
	return false


func hp_totals(gate: String) -> Dictionary:
	## Live HP sum for our guild (atk+lord) and the enemy guild (def) on one gate.
	if battle != null and gate == str(battle.TOWER):
		return _tower_hp_totals()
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


func _tower_hp_totals() -> Dictionary:
	var atk_hp := 0.0
	var atk_max := 0.0
	var def_hp := 0.0
	var def_max := 0.0
	var atk_n := 0
	var def_n := 0
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		var here: bool = Zones.in_interior_link(f.position) or Zones.is_tower(str(f.gate_id)) or bool(f.get("supporting_tower"))
		if not here:
			continue
		if str(f.siege_side) == "def":
			def_hp += float(f.hp)
			def_max += float(f.hp_max)
			def_n += 1
		else:
			atk_hp += float(f.hp)
			atk_max += float(f.hp_max)
			atk_n += 1
	if battle != null and def_n == 0:
		for u in battle.defenders.get(battle.TOWER, []):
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
	if _gate_cache_dirty:
		_rebuild_gate_cache()
	var cached: Array = _gate_cache.get(gate, [])
	return cached


func breach_mask() -> int:
	var mask := 0
	if battle != null:
		var bit := 1
		for gate in battle.gate_hp:
			if float(battle.gate_hp[gate]) <= 0.0:
				mask |= bit
			bit <<= 1
	return mask


func combat_peers(fighter) -> Array:
	## Same-lane units, plus anyone who has walked into the keep after a breach.
	## Units with the same gate and connection state share one list for the tick.
	if fighter == null or not is_instance_valid(fighter):
		return []
	var physics := Engine.get_physics_frames()
	var process := Engine.get_process_frames()
	var mask := breach_mask()
	if physics != _peers_physics or process != _peers_process or mask != _peers_breach or _gate_cache_dirty or fighters.size() != _peers_count:
		_peers_cache.clear()
		_peers_linked.clear()
		_peers_linked_ready = false
		_peers_physics = physics
		_peers_process = process
		_peers_breach = mask
		_peers_count = fighters.size()
	var gate := str(fighter.gate_id)
	var linked: bool = any_gate_breached() and (
		Zones.is_tower(gate)
		or bool(fighter.get("supporting_tower"))
		or Zones.in_interior_link(fighter.position)
		or is_breached(gate)
	)
	var slot := 1 if linked else 0
	var by_gate: Array = _peers_cache.get(gate, [])
	if by_gate.is_empty():
		by_gate = [null, null]
		_peers_cache[gate] = by_gate
	if by_gate[slot] != null:
		return by_gate[slot]
	var seen: Dictionary = {}
	var out: Array = []
	for other in fighters_on(gate):
		if other == null or not is_instance_valid(other):
			continue
		seen[other.get_instance_id()] = true
		out.append(other)
	if linked:
		if not _peers_linked_ready:
			for other in fighters.values():
				if other == null or not is_instance_valid(other):
					continue
				var other_linked: bool = (
					Zones.is_tower(str(other.gate_id))
					or bool(other.get("supporting_tower"))
					or Zones.in_interior_link(other.position)
					or (is_breached(str(other.gate_id)) and str(other.siege_side) != "def")
				)
				if other_linked:
					_peers_linked.append(other)
			_peers_linked_ready = true
		for other in _peers_linked:
			if not seen.has(other.get_instance_id()):
				out.append(other)
	by_gate[slot] = out
	return out


func _rebuild_gate_cache() -> void:
	_gate_cache.clear()
	for f in fighters.values():
		if f == null or not is_instance_valid(f):
			continue
		var gate := str(f.gate_id)
		if not _gate_cache.has(gate):
			_gate_cache[gate] = []
		(_gate_cache[gate] as Array).append(f)
	_gate_cache_dirty = false


func _invalidate_gate_cache() -> void:
	_gate_cache_dirty = true
	_peers_physics = -1
	_sync_revision += 1


func update_offscreen_visuals() -> void:
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or not (f is FighterScript) or f.is_dead:
			continue
		## Fighters that were and stay on screen have nothing to update.
		if f._offscreen_visuals or (has_view and not live_rect.has_point(f.position)):
			f.update_offscreen_visuals()


func _physics_process(delta: float) -> void:
	_tick_summons(delta)
	_separation_elapsed += delta
	if _separation_elapsed + 0.000001 >= SEPARATION_INTERVAL:
		## Preserve separation speed while running half as many passes.
		_separation_scale = clampf(_separation_elapsed * float(Engine.physics_ticks_per_second), 1.0, 2.0)
		_separation_elapsed = maxf(0.0, _separation_elapsed - SEPARATION_INTERVAL)
		if _separation_elapsed >= SEPARATION_INTERVAL:
			_separation_elapsed = 0.0
		separate_fighters()
		_separation_scale = 1.0


const SEP_CELL := 100.0
## Half of the neighboring cells, so each pair is visited once.
const SEP_NEIGHBORS := [Vector2i(0, 0), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]


func separate_fighters() -> void:
	## One crowd pass per physics tick. Pairs open toward the body gap, then each
	## fighter keeps at most SEP_STEP of that correction so a crowd does not snap.
	if _gate_cache_dirty:
		_rebuild_gate_cache()
	## Positions are worked on as plain values. A node is moved once, after the pass:
	## moving it for every pair would also move all of its sprites and labels each time.
	var units: Array = []
	var at := PackedVector2Array()
	var gates: Array = []
	var lanes: Array = []
	var interior: Array[bool] = []
	var breached := any_gate_breached()
	for gate in _gate_cache.keys():
		for f in _gate_cache[gate]:
			if f == null or not is_instance_valid(f) or bool(f.is_dead):
				continue
			units.append(f)
			at.append(f.position)
			gates.append(f.gate_id)
			lanes.append(f._allowed())
			interior.append(breached and (
				Zones.in_interior_link(f.position)
				or Zones.is_tower(str(f.gate_id))
				or bool(f.get("supporting_tower"))
			))
	var count := units.size()
	if count < 1 or (count < 2 and _engine_blocks.is_empty()):
		return
	var before := at.duplicate()
	var gap: float = FighterScript.BODY_GAP
	var gap_sq := gap * gap
	var center_inside: Rect2 = Zones.of("중문").inside
	var cell_size := maxf(SEP_CELL, gap)
	var grid: Dictionary = _sep_grid
	var cells: Array[Vector2i] = []
	cells.resize(count)
	for _iter in FIELD_SEPARATION_ITERS:
		for bucket in grid.values():
			(bucket as Array).clear()
		for i in count:
			var p := at[i]
			var cell := Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))
			cells[i] = cell
			var bucket = grid.get(cell)
			if bucket != null:
				bucket.append(i)
			else:
				grid[cell] = [i]
		var moved := false
		for i in count:
			var cell := cells[i]
			for offset in SEP_NEIGHBORS:
				var neighbors = grid.get(cell + offset)
				if neighbors == null:
					continue
				for j in neighbors:
					if offset == Vector2i.ZERO and j <= i:
						continue
					var lo: int = i if i < j else j
					var hi: int = j if i < j else i
					var away := at[lo] - at[hi]
					if absf(away.x) >= 78.0 or absf(away.y) >= 96.0:
						continue
					var dist_sq := away.length_squared()
					if dist_sq >= gap_sq and (away.x * away.x) / (78.0 * 78.0) + (away.y * away.y) / (96.0 * 96.0) >= 1.0:
						continue
					## Units from different gates share the plaza once a door is open.
					if gates[lo] != gates[hi] and not (interior[lo] and interior[hi]):
						continue
					## Tower sprites are taller than they are wide; separate them vertically as well.
					if (
						(center_inside.has_point(at[lo]) or Zones.in_interior_link(at[lo]))
						and (center_inside.has_point(at[hi]) or Zones.in_interior_link(at[hi]))
					):
						var radii := Vector2(78.0, 96.0)
						var normalized := away / radii
						var length := normalized.length()
						if length >= 1.0:
							continue
						if length < 0.001:
							normalized = Vector2(1.0, 0.0) if _spawned_before(units[lo], units[hi]) else Vector2(-1.0, 0.0)
							length = 0.0
						var correction := normalized.normalized() * (1.0 - length) * radii
						var lo_start := at[lo]
						at[lo] = Zones.clamp_point(lo_start + correction * 0.5, lanes[lo])
						at[hi] = Zones.clamp_point(at[hi] - (correction - (at[lo] - lo_start)), lanes[hi])
						moved = true
						continue
					if dist_sq >= gap_sq:
						continue
					var dist := sqrt(dist_sq)
					if dist < 0.05:
						var sign := 1.0 if units[lo]._crowd_index() >= units[hi]._crowd_index() else -1.0
						away = Vector2(sign, sign * 0.65)
						dist = away.length()
					var dir := away / dist
					var need := gap - dist
					var lo_before := at[lo]
					at[lo] = Zones.clamp_point(lo_before + dir * (need * 0.5), lanes[lo])
					var shifted := at[lo].distance_to(lo_before)
					var rest := maxf(0.0, need * 0.5 + (need * 0.5 - shifted))
					at[hi] = Zones.clamp_point(at[hi] - dir * rest, lanes[hi])
					moved = true
		## Engines stand still, so the character makes all of the room.
		if not _engine_blocks.is_empty():
			for i in count:
				var free := clear_of_engines(at[i], lanes[i])
				if free != at[i]:
					at[i] = free
					moved = true
		if not moved:
			break
	## Each fighter keeps only a short step of the correction, so a crowd does not snap.
	for i in count:
		var start := before[i]
		var moved_by := at[i] - start
		var dist := moved_by.length()
		if dist > 0.001:
			var limit := 6.0 if Zones.in_interior_link(start) or center_inside.has_point(start) else SEP_STEP
			## The interior previously received both a gate pass and a shared pass.
			if interior[i]:
				limit *= 2.0
			if not _engine_blocks.is_empty() and clear_of_engines(start, lanes[i]) != start:
				limit = maxf(limit, 6.0)
			limit *= _separation_scale
			if dist > limit:
				at[i] = Zones.clamp_point(start + moved_by * (limit / dist), lanes[i])
		if at[i] != start:
			units[i].position = at[i]


func _spawned_before(a, b) -> bool:
	return a.get_instance_id() < b.get_instance_id()


func living_allies() -> Array:
	var out: Array = []
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) == "def":
			continue
		out.append(f)
	return out


func use_bag_item(item_id: String) -> Dictionary:
	## Siege tray: potions restore allies; siege engines deploy and tick damage;
	## attack elixirs buff living allies.
	if GameState == null:
		return {"ok": false, "reason": tr("COMMON_NO_SUCH_ITEM")}
	var item: Dictionary = GameState.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "reason": tr("COMMON_NO_SUCH_ITEM")}
	if GameState.inventory_qty(item_id) <= 0:
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var name := str(item.get("name", item_id))
	var cat := str(item.get("category", ""))
	var heal_amt := float(item.get("heal", 0))
	var mp_amt := float(item.get("heal_mp", 0))
	var buff_atk := float(item.get("buff_atk", 0))
	var party := bool(item.get("heal_party", false))
	if cat == "siege":
		return _deploy_siege_engine(item)
	if ItemRules.is_blocked(item):
		return {"ok": false, "reason": ItemRules.BLOCKED_MESSAGE}
	var summon_role := str(item.get("summon_role", ""))
	if summon_role != "":
		return _use_party_summon(item)
	var party_buff := str(item.get("party_buff", ""))
	if party_buff != "":
		return _use_party_buff(item)
	if buff_atk > 0.0 and heal_amt <= 0.0 and mp_amt <= 0.0:
		var allies := living_allies()
		if allies.is_empty():
			return {"ok": false, "reason": tr("SIEGE_NO_ALLY_TO_BUFF")}
		if not GameState.remove_item(item_id, 1):
			return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
		for a0 in allies:
			a0.atk = float(a0.atk) + buff_atk
			a0._base_atk = float(a0.get("_base_atk", a0.atk - buff_atk)) + buff_atk
			a0.note_effect("attack_flat", int(buff_atk))
		return {
			"ok": true,
			"message": tr("SIEGE_USED_ALLIES_ATTACK_LEFT") % I18n.a([
				name, int(buff_atk), int(GameState.inventory_qty(item_id))
			]),
		}
	if heal_amt <= 0.0 and mp_amt <= 0.0:
		return {"ok": false, "reason": tr("SIEGE_THIS_ITEM_CANT_BE_USED_IN")}
	var heal_targets: Array = []
	var mp_targets: Array = []
	if heal_amt > 0.0:
		if party:
			for a in living_allies():
				if float(a.hp) < float(a.hp_max):
					heal_targets.append(a)
		else:
			var one = _most_wounded_ally()
			if one != null:
				heal_targets = [one]
		if heal_targets.is_empty():
			return {"ok": false, "reason": tr("COMMON_NO_ALLY_NEEDS_HEALING")}
	if mp_amt > 0.0:
		if party:
			for a2 in living_allies():
				if float(a2.mp_max) > 0.0 and float(a2.mp) < float(a2.mp_max):
					mp_targets.append(a2)
		else:
			var one_mp = _lowest_mp_ally()
			if one_mp != null:
				mp_targets = [one_mp]
		if mp_targets.is_empty():
			return {"ok": false, "reason": tr("COMMON_NO_ALLY_NEEDS_MANA")}
	if not GameState.remove_item(item_id, 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var bits: Array = []
	if not heal_targets.is_empty():
		for tgt in heal_targets:
			_apply_full_heal(tgt, heal_amt)
		if party:
			bits.append(tr("SIEGE_ALL_ALLIES_HP") % int(heal_amt))
		else:
			bits.append("%s HP +%d" % I18n.a([str(heal_targets[0].display_name), int(heal_amt)]))
	if not mp_targets.is_empty():
		for tgt2 in mp_targets:
			if tgt2.has_method("receive_mp"):
				var before_mp: float = tgt2.mp
				tgt2.receive_mp(mp_amt)
				tgt2.note_effect("mana", int(round(tgt2.mp - before_mp)))
		if party:
			bits.append(tr("SIEGE_ALL_ALLIES_MP") % int(mp_amt))
		else:
			bits.append("%s MP +%d" % I18n.a([str(mp_targets[0].display_name), int(mp_amt)]))
	return {
		"ok": true,
		"message": tr("SIEGE_USED_LEFT") % I18n.a([
			name, " / ".join(bits), int(GameState.inventory_qty(item_id))
		]),
	}


func _party_level_factor() -> float:
	var total := 0
	var n := 0
	if GameState != null and GameState.has_method("combat_party_members"):
		for m in GameState.combat_party_members():
			if typeof(m) != TYPE_DICTIONARY:
				continue
			total += int(m.get("level", 1))
			n += 1
	var level := 1 if n <= 0 else int(round(float(total) / float(n)))
	return 1.0 + 0.12 * float(maxi(level, 1) - 1)


func _lord_gate() -> String:
	if battle == null:
		return "중문"
	var gate := str(battle.lord_gate)
	return gate if gate != "" else "중문"


func _at_keep(fighter) -> bool:
	if fighter == null or not is_instance_valid(fighter):
		return false
	return (
		Zones.is_tower(str(fighter.gate_id))
		or bool(fighter.get("supporting_tower"))
		or Zones.in_interior_link(fighter.position)
	)


func _living_defenders_on(gate: String) -> Array:
	var out: Array = []
	var pool: Array = fighters.values() if battle != null and gate == str(battle.TOWER) else fighters_on(gate)
	for f in pool:
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if str(f.siege_side) != "def":
			continue
		if battle != null and gate == str(battle.TOWER) and not _at_keep(f):
			continue
		out.append(f)
	return out


func _living_allies_on(gate: String) -> Array:
	var out: Array = []
	var pool: Array = fighters.values() if battle != null and gate == str(battle.TOWER) else fighters_on(gate)
	for f in pool:
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if str(f.siege_side) == "def":
			continue
		if battle != null and gate == str(battle.TOWER) and not _at_keep(f) and str(f.siege_side) != "lord":
			continue
		out.append(f)
	return out


func _use_party_buff(item: Dictionary) -> Dictionary:
	var item_id := str(item.get("id", ""))
	var name := str(item.get("name", item_id))
	var kind := str(item.get("party_buff", ""))
	var sec := float(item.get("buff_sec", 10))
	var gate := _lord_gate()
	var allies := _living_allies_on(gate)
	if allies.is_empty():
		return {"ok": false, "reason": tr("SIEGE_NO_ALLY_AT_CAN_RECEIVE_THE") % I18n.a(Zones.display_name(gate))}
	var spec := {}
	match kind:
		"invuln":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0, "invuln": true}
		"atk_x2":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0}
		"def_x2":
			spec = {"def_bonus": 1.0, "mdef_bonus": 1.0}
		_:
			return {"ok": false, "reason": tr("SIEGE_THIS_ITEM_CANT_BE_USED_IN")}
	if not GameState.remove_item(item_id, 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	for ally in allies:
		if ally.has_method("apply_item_buff"):
			ally.apply_item_buff("item_%s" % kind, sec, spec)
		if ally.has_method("_apply_lane_buffs"):
			ally._apply_lane_buffs()
	return {
		"ok": true,
		"message": tr("SIEGE_USED_ALLIES_S_LEFT") % I18n.a([
			name, gate, allies.size(), sec, int(GameState.inventory_qty(item_id))
		]),
	}


func _summon_kind(item: Dictionary) -> String:
	var kind := str(item.get("summon_kind", ""))
	return kind if kind != "" else str(item.get("id", ""))


func _living_summon(kind: String):
	for uid in _summons.keys():
		var fighter = fighters.get(uid)
		if fighter == null or not is_instance_valid(fighter) or bool(fighter.is_dead):
			continue
		var live_kind := str(fighter.get("summon_kind"))
		if live_kind == "":
			live_kind = str(fighter.get("summon_item_id"))
		if live_kind == kind or str(fighter.get("summon_item_id")) == kind:
			return fighter
	return null


func _use_party_summon(item: Dictionary) -> Dictionary:
	if battle == null or actors == null:
		return {"ok": false, "reason": tr("COMMON_THE_BATTLEFIELD_ISNT_READY")}
	var item_id := str(item.get("id", ""))
	var name := str(item.get("name", item_id))
	if _living_summon(_summon_kind(item)) != null:
		return {"ok": false, "reason": tr("COMMON_ALREADY_SUMMONED")}
	if not GameState.remove_item(item_id, 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var gate := str(battle.lord_gate)
	if gate == "":
		gate = "중문"
	_summon_seq += 1
	var uid := "summon_%s_%d" % [item_id, _summon_seq]
	var factor := _party_level_factor()
	var data := {
		"id": item_id,
		"summon_item_id": item_id,
		"summon_kind": _summon_kind(item),
		"name": name,
		"job": str(item.get("summon_job", "dps")),
		"sub_job": str(item.get("summon_sub_job", "")),
		"sprite_dir": str(item.get("summon_sprite_dir", "")),
		"sprite": str(item.get("summon_sprite", "")),
		"hp": float(item.get("summon_hp", 80)) * factor,
		"mp": float(item.get("summon_mp", 0)),
		"atk": float(item.get("summon_atk", 10)) * factor,
		"matk": float(item.get("summon_matk", 0)) * factor,
		"def": float(item.get("summon_def", 2)) * factor,
		"mdef": float(item.get("summon_mdef", item.get("summon_def", 2))) * factor,
		"move": float(item.get("summon_move", 110)),
		"attack_range": float(item.get("summon_range", 40)),
		"attack_interval": float(item.get("summon_interval", 1.0)),
		"summon_sec": float(item.get("summon_sec", -1.0)),
	}
	if float(item.get("summon_sec", 0)) <= 0.0:
		data["summon_sec"] = -1.0
	var unit := {
		"uid": uid,
		"source_id": "",
		"name": name,
		"job": str(data.get("job", "dps")),
		"summon": true,
		"summon_data": data,
		"hp": float(data.get("hp", 80)),
		"max_hp": float(data.get("hp", 80)),
	}
	var index := _summons.size()
	var fighter = _spawn_summon(uid, unit, gate, index)
	fighters[uid] = fighter
	_summons[uid] = {"unit": unit, "gate": gate, "index": index}
	_invalidate_gate_cache()
	var hold := float(data.get("summon_sec", -1.0))
	var message := tr("SIEGE_LEFT") % I18n.a([name, Zones.display_name(gate), int(GameState.inventory_qty(item_id))])
	if hold > 0.0:
		message = tr("SIEGE_LASTS_S_LEFT") % I18n.a([name, Zones.display_name(gate), hold, int(GameState.inventory_qty(item_id))])
	return {"ok": true, "message": message}


func _spawn_summon(uid: String, unit: Dictionary, gate: String, index: int):
	var fighter = FighterScript.new()
	fighter.name = "Fighter_%s" % uid
	fighter.gate_id = gate
	fighter.siege_side = str(unit.get("side", "atk"))
	fighter.field = self
	actors.add_child(fighter)
	fighter.bind_manager(self)
	var data: Dictionary = unit.get("summon_data", {})
	fighter.setup_summon(data, _balance)
	fighter.commit_base_stats()
	if fighter.move_speed < 90.0:
		fighter.move_speed = 140.0
		fighter._base_move_speed = 140.0
	if str(fighter.job) == "dps" and str(fighter.sub_job) == "archer":
		fighter.attack_range = maxf(fighter.attack_range * 2.2, 220.0)
	elif str(fighter.job) == "mage":
		fighter.attack_range = maxf(fighter.attack_range * 1.9, 180.0)
	else:
		fighter.attack_range = maxf(fighter.attack_range * 1.6, 78.0)
	var spec := {"unit": unit, "gate": gate, "side": fighter.siege_side, "index": index, "uid": uid}
	fighter.home = Zones.clamp_point(_home(spec), fighter._allowed())
	fighter.position = fighter.home
	fighter.reset_physics_interpolation()
	var guild := "아이언월"
	if battle != null:
		guild = str(battle.ENEMY_GUILD)
	fighter.mark_identity(guild)
	return fighter


func _tick_summons(delta: float) -> void:
	var expired: Array = []
	for uid in _summons.keys():
		var fighter = fighters.get(uid)
		if fighter == null or not is_instance_valid(fighter) or bool(fighter.is_dead):
			continue
		var left := float(fighter.get("summon_time_left"))
		if left < 0.0:
			continue
		left -= delta
		fighter.summon_time_left = left
		if left <= 0.0:
			expired.append(fighter)
	for who in expired:
		if who != null and is_instance_valid(who) and who.has_method("_die"):
			who._die()


func _deploy_siege_engine(item: Dictionary) -> Dictionary:
	if battle == null or actors == null:
		return {"ok": false, "reason": tr("COMMON_THE_BATTLEFIELD_ISNT_READY")}
	var item_id := str(item.get("id", ""))
	var name := str(item.get("name", item_id))
	if float(item.get("atk", 0)) <= 0.0 and float(item.get("ally_damage_taken_mult", 1.0)) >= 0.999:
		return {"ok": false, "reason": tr("SIEGE_THIS_ITEM_CANT_BE_USED_IN")}
	## One live copy of each engine. Wait until its timer ends before calling another.
	if _has_active_engine(item_id):
		return {
			"ok": false,
			"reason": tr("SIEGE_IS_STILL_RUNNING_WAIT_UNTIL_IT") % I18n.a(name),
		}
	var gate := str(battle.lord_gate)
	if gate == "":
		gate = "중문"
	if not GameState.remove_item(item_id, 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var eng = EngineScript.new()
	eng.name = "SiegeEngine_%s_%d" % [item_id, Time.get_ticks_msec() % 100000]
	actors.add_child(eng)
	eng.position = _engine_spawn_point(gate)
	eng.reset_physics_interpolation()
	eng.setup(self, gate, item)
	eng.finished.connect(_on_engine_finished)
	_engines.append(eng)
	_refresh_engine_blocks()
	## Immediate first pulse so use feedback is visible right away.
	eng._fire()
	if eng.shots_left > 0:
		eng.shots_left -= 1
	var bits: Array = []
	if eng.hit_gate:
		bits.append(tr("SIEGE_ATTACKS_THE") % I18n.a(Zones.display_name(gate)))
	if eng.hit_foes:
		bits.append(tr("SIEGE_ATTACKS_ENEMY_TROOPS"))
	if eng.ally_mit < 0.999:
		bits.append(tr("SIEGE_LESS_DAMAGE_TO_ALLIES"))
	return {
		"ok": true,
		"message": tr("SIEGE_PLACED_S_LEFT") % I18n.a([
			name, " · ".join(bits), eng.ttl, int(GameState.inventory_qty(item_id))
		]),
	}


func _engine_spawn_point(gate: String) -> Vector2:
	## First berth without an engine, preferring one where nobody is standing.
	var fallback := Vector2.INF
	for spot in Zones.engine_berths(gate):
		var taken := false
		for eng in active_engines():
			if (eng.position as Vector2).distance_to(spot) < 60.0:
				taken = true
				break
		if taken:
			continue
		if fallback == Vector2.INF:
			fallback = spot
		var block := Zones.engine_block(spot)
		var occupied := false
		for f in fighters.values():
			if f != null and is_instance_valid(f) and not bool(f.is_dead) and block.has_point(f.position):
				occupied = true
				break
		if not occupied:
			return spot
	return fallback if fallback != Vector2.INF else Zones.engine_front(gate)


## Ground kept clear of characters. Engines parked in one column share one block, so
## nobody tries to squeeze between them.
var _engine_blocks: Array[Rect2] = []


func _refresh_engine_blocks() -> void:
	_engine_blocks.clear()
	for eng in active_engines():
		var block := Zones.engine_block(eng.position)
		var i := 0
		while i < _engine_blocks.size():
			if _engine_blocks[i].intersects(block):
				block = block.merge(_engine_blocks[i])
				_engine_blocks.remove_at(i)
				i = 0
			else:
				i += 1
		_engine_blocks.append(block)


func clear_of_engines(point: Vector2, lanes: Array) -> Vector2:
	## Nearest place beside the engines that is still inside the fighter's lane.
	for block in _engine_blocks:
		if not block.has_point(point):
			continue
		var best := point
		var best_d := INF
		for q in [
			Vector2(block.position.x - 1.0, point.y), Vector2(block.end.x + 1.0, point.y),
			Vector2(point.x, block.position.y - 1.0), Vector2(point.x, block.end.y + 1.0),
		]:
			var d := point.distance_squared_to(q)
			if d < best_d and Zones.contains(lanes, q):
				best_d = d
				best = q
		return best
	return point


func around_engines(from: Vector2, goal: Vector2, lanes: Array) -> Vector2:
	## Next point to walk to so that the way to the goal goes around parked engines.
	if _engine_blocks.is_empty():
		return goal
	var dest := clear_of_engines(goal, lanes)
	var hit := Rect2()
	var hit_d := INF
	for block in _engine_blocks:
		if block.has_point(from) or not _crosses(block, from, dest):
			continue
		var d := from.distance_squared_to(from.clamp(block.position, block.end))
		if d < hit_d:
			hit_d = d
			hit = block
	if hit_d == INF:
		return dest
	var edge := hit.grow(6.0)
	var best := dest
	var best_len := INF
	for corner in [edge.position, Vector2(edge.end.x, edge.position.y), edge.end, Vector2(edge.position.x, edge.end.y)]:
		if _crosses(hit, from, corner) or not Zones.contains(lanes, corner):
			continue
		var length := from.distance_to(corner) + (corner as Vector2).distance_to(dest)
		## The far corner can be hidden behind the block again; count the extra side.
		if _crosses(hit, corner, dest):
			length += minf(hit.size.x, hit.size.y)
		if from.distance_to(corner) > 8.0 and length < best_len:
			best_len = length
			best = corner
	return best


static func _crosses(block: Rect2, from: Vector2, to: Vector2) -> bool:
	if block.has_point(from) or block.has_point(to):
		return true
	var a := block.position
	var c := block.end
	return (
		Geometry2D.segment_intersects_segment(from, to, a, c) != null
		or Geometry2D.segment_intersects_segment(from, to, Vector2(c.x, a.y), Vector2(a.x, c.y)) != null
	)


func apply_engine_gate_damage(gate: String, raw: float) -> void:
	if battle == null or raw <= 0.0:
		return
	if float(battle.gate_hp.get(gate, 0.0)) <= 0.0:
		return
	## Scale engine damage against structures with the castle's gate HP.
	var base_hp: float = battle.gate_hp_for_level(battle.FALLBACK_SIEGE_LEVEL)
	var scale_factor: float = float(battle.GATE_HP_MAX) / maxf(base_hp, 1.0)
	var mitigated := _mitigate_gate_damage(raw) * scale_factor
	battle.gate_hp[gate] = maxf(0.0, float(battle.gate_hp[gate]) - mitigated)
	_refresh_door(gate)
	var door = _doors.get(gate)
	if door != null and is_instance_valid(door):
		if effects != null and is_instance_valid(effects):
			effects.show_number(door, door.global_position + Vector2(0, -40), int(round(mitigated)), "damage", true)
		else:
			CombatFx.spawn_number(door, door.global_position + Vector2(0, -40), int(round(mitigated)), "damage")
	spawn_structure_dust(Zones.gate_center(gate), "gate:%s" % gate)


func apply_engine_foe_damage(gate: String, raw: float, aoe: bool, pellets: int) -> void:
	if raw <= 0.0:
		return
	var foes: Array = []
	for f in fighters_on(gate):
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) != "def":
			continue
		foes.append(f)
	if foes.is_empty():
		return
	if aoe:
		for f2 in foes:
			_hit_foe_with_engine(f2, raw)
		return
	## Focus fire: hit up to pellet_count nearest / first defenders.
	var n := mini(maxi(pellets, 1), foes.size())
	for i in range(n):
		_hit_foe_with_engine(foes[i], raw)


func _hit_foe_with_engine(foe, raw: float) -> void:
	if foe == null or not is_instance_valid(foe) or foe.is_dead:
		return
	if foe.has_method("take_damage"):
		foe.take_damage(raw, null, {"ranged": true, "siege_engine": true})
	else:
		foe.hp = maxf(0.0, float(foe.hp) - raw)


func _on_engine_finished(eng) -> void:
	_engines.erase(eng)
	_refresh_engine_blocks()


func _has_active_engine(item_id: String) -> bool:
	for eng in _engines:
		if eng == null or not is_instance_valid(eng):
			continue
		if str(eng.item_id) == item_id:
			return true
	return false


func active_engines() -> Array:
	var out: Array = []
	for eng in _engines:
		if eng != null and is_instance_valid(eng) and not bool(eng.get("is_dead")):
			out.append(eng)
	return out


func engines_on(gate: String) -> Array:
	var out: Array = []
	for eng in _engines:
		if eng == null or not is_instance_valid(eng):
			continue
		if bool(eng.get("is_dead")):
			continue
		if str(eng.gate_id) != gate:
			continue
		if eng.has_method("is_attackable") and not bool(eng.is_attackable()):
			continue
		out.append(eng)
	return out


func spawn_structure_dust(pos: Vector2, key: String = "") -> void:
	if actors == null:
		return
	if key != "":
		var now := Time.get_ticks_msec()
		if int(_dust_at.get(key, 0)) + 110 > now:
			return
		_dust_at[key] = now
	if view_rect.size.x > 1.0 and not view_rect.grow(DUST_REACH).has_point(pos):
		return
	var fx: Node2D = null
	while fx == null and not _dust_free.is_empty():
		var idle = _dust_free.pop_back()
		if is_instance_valid(idle) and not idle.is_queued_for_deletion():
			fx = idle
	if fx != null:
		fx.restart()
		## Newer puffs draw above older ones, as when each hit added a node.
		actors.move_child(fx, -1)
	else:
		fx = BreachFxScript.new()
		fx.mode = "dust"
		fx.pool = _dust_free
		fx.name = "HitDust_%d" % Time.get_ticks_msec()
		actors.add_child(fx)
	fx.position = pos
	fx.scale = Vector2(1.55, 1.55)
	fx.z_as_relative = false
	fx.z_index = 45


func spawn_structure_breach(pos: Vector2) -> void:
	if actors == null:
		return
	var fx: Node2D = BreachFxScript.new()
	fx.mode = "breach"
	fx.name = "EngineBreachFx_%d" % Time.get_ticks_msec()
	actors.add_child(fx)
	fx.position = pos
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("gate_breach", 1.0)


func _most_wounded_ally():
	var best = null
	var best_ratio := 1.0
	for a in living_allies():
		var mx := float(a.hp_max)
		if mx <= 0.0 or float(a.hp) >= mx:
			continue
		var ratio := float(a.hp) / mx
		if best == null or ratio < best_ratio:
			best = a
			best_ratio = ratio
	return best


func _lowest_mp_ally():
	var best = null
	var best_missing := 0.0
	for a in living_allies():
		var mx := float(a.mp_max)
		if mx <= 0.0:
			continue
		var missing := mx - float(a.mp)
		if missing <= 0.0:
			continue
		if best == null or missing > best_missing:
			best = a
			best_missing = missing
	return best


func _apply_full_heal(fighter, amount: float) -> void:
	## Bag potions restore the listed amount (not the half-heal combat rule).
	if fighter == null or not is_instance_valid(fighter) or fighter.is_dead:
		return
	var before := float(fighter.hp)
	fighter.hp = minf(float(fighter.hp_max), before + amount)
	var gained := float(fighter.hp) - before
	fighter._note_hp(before)
	if fighter.get("_hp_bar") != null:
		fighter._hp_bar.value = fighter.hp
	if fighter.has_signal("hp_changed"):
		fighter.hp_changed.emit(fighter.hp, fighter.hp_max)
	if gained > 0.0:
		var parent_node: Node = fighter.get_parent()
		if effects != null and is_instance_valid(effects):
			effects.show_number(fighter, fighter.global_position, int(round(gained)), "heal", true)
		else:
			CombatFx.spawn_number(
				parent_node if parent_node else fighter,
				fighter.global_position,
				int(round(gained)),
				"heal"
			)


# --- Lord skills (lord_command.gd) ---

func start_lord_commands() -> void:
	sync()
	for side in ["atk", "def"]:
		if lord_commands.has(side) or lord_actor(side) == null:
			continue
		var level := maxi(1, int(lord_actor(side).source_member.get("level", 1)))
		var build: Dictionary = GameState.lord_build() if side == "atk" else LordSkillsScript.opponent_build(str(battle.castle_id), level)
		var command = LordCommandScript.new()
		command.setup(self, side, build, level, side == "atk")
		add_child(command)
		lord_commands[side] = command
	for command in lord_commands.values():
		command.begin()


func lord_actor(side: String):
	return fighters.get("lord" if side == "atk" else "def_lord")


func _on_side(f, side: String) -> bool:
	return (str(f.siege_side) == "def") == (side == "def")


## Everyone alive on a side, at any gate.
func lord_troop(side: String) -> Array:
	return fighters.values().filter(func(f): return f != null and is_instance_valid(f) and not f.is_dead and _on_side(f, side))


func _gate_of_lord(side: String) -> String:
	return _lord_gate() if side == "atk" else str(battle.def_lord_gate)


## Every lord skill, auras included, works only at the gate the lord stands at.
func lord_reach(side: String) -> Array:
	var gate := _gate_of_lord(side)
	var out := _living_allies_on(gate) if side == "atk" else _living_defenders_on(gate)
	var who = lord_actor(side)
	if who != null and is_instance_valid(who) and not who.is_dead and not out.has(who):
		out.append(who)
	return out


func lord_foes(side: String) -> Array:
	var gate := _gate_of_lord(side)
	return _living_defenders_on(gate) if side == "atk" else _living_allies_on(gate)


func lord_mates(side: String) -> Array:
	return lord_troop(side).filter(func(f): return str(f.job) != "lord" and not f.is_summon).map(func(f): return f.source_member)


func note_fallen(fighter) -> void:
	if str(fighter.siege_side) != "def" or str(fighter.job) == "lord" or fighter.is_summon:
		return
	for uid in fighters:
		if fighters[uid] == fighter:
			for gate in battle.defenders:
				for u in battle.defenders[gate]:
					if str(u.get("uid", "")) == str(uid):
						_fallen_defenders.append({"unit": u, "gate": gate})
						return


## Only those who fell at the lord's gate. Members whose place a reserve has taken stay down.
func lord_fallen(side: String, _radius: float = INF) -> Array:
	var gate := _gate_of_lord(side)
	if side == "def":
		return _fallen_defenders.filter(func(e): return str(e.gate) == gate)
	var out: Array = []
	for sid in battle.incapacitated:
		var snap: Dictionary = battle.incapacitated[sid]
		if not bool(snap.get("replaced", false)) and str(snap.get("gate", "")) == gate:
			out.append(sid)
	return out


func _forget_fighter(uid: String) -> void:
	var old = fighters.get(uid)
	if old != null and is_instance_valid(old):
		old.queue_free()
	fighters.erase(uid)
	_invalidate_gate_cache()


func lord_revive(side: String, entry, frac: float):
	var uid := ""
	if entry is String and entry == "lord":
		uid = "lord" if side == "atk" else "def_lord"
		_forget_fighter(uid)
		if side == "def":
			battle.def_lord["hp"] = maxf(1.0, float(battle.def_lord.get("max_hp", 1.0)))
	elif side == "def":
		_fallen_defenders.erase(entry)
		_revive_seq += 1
		var unit: Dictionary = entry.unit.duplicate()
		_drop_unit_by_uid(str(unit.uid))
		_forget_fighter(str(unit.uid))
		uid = "back_%d" % _revive_seq
		unit["uid"] = uid
		unit["hp"] = maxf(1.0, float(unit.get("max_hp", 1.0)))
		battle.defenders[entry.gate].append(unit)
	else:
		for key in fighters.keys():
			var f = fighters[key]
			if f != null and is_instance_valid(f) and f.is_dead and str(f.source_member.get("id", "")) == str(entry):
				_forget_fighter(str(key))
		uid = battle.revive(str(entry))
		if uid == "":
			return null
	sync()
	var who = fighters.get(uid)
	if who == null:
		return null
	for command in lord_commands.values():
		command._watch_troop() ## Stats first, then the share of them.
	who.hp = maxf(1.0, who.hp_max * frac)
	who.mp = who.mp_max * frac
	who._hp_bar.value = who.hp
	who.hp_changed.emit(who.hp, who.hp_max)
	return who


func lord_lost(side: String) -> void:
	if side == "atk":
		_forget_fighter("lord")
		battle.mark_lord_defeated()
	else:
		battle.mark_def_lord_defeated()


## Castle lords count as bosses here, on both sides.
func lord_is_boss(foe) -> bool:
	return str(foe.job) == "lord"


## Closed gates stop lord skills like every other attack, also those falling on the keep.
func lord_can_strike(lord, foe, from_afar: bool) -> bool:
	if str(lord.siege_side) != "def" and _at_keep(foe) and not any_gate_breached():
		return false
	return not foe._blocked_by_closed_gate(lord, {"magic": from_afar})


func lord_heal_mult() -> float:
	return 0.5 ## The same half as siege_fighter.receive_heal.


## Royal soldiers fight at the gate the lord stands at.
func lord_summon(side: String, data: Dictionary, _index: int):
	if battle == null or actors == null:
		return null
	_summon_seq += 1
	var uid := "%s_%d" % [data.id, _summon_seq]
	var unit := {
		"uid": uid, "source_id": "", "name": str(data.name), "job": str(data.job), "side": side,
		"summon": true, "summon_data": data, "hp": float(data.hp), "max_hp": float(data.hp),
	}
	var gate := _gate_of_lord(side)
	var fighter = _spawn_summon(uid, unit, gate, _summons.size())
	fighters[uid] = fighter
	_summons[uid] = {"unit": unit, "gate": gate, "index": _summons.size()}
	_invalidate_gate_cache()
	return fighter


func lord_dismiss(who) -> void:
	who._die()


func lord_step(lord, point: Vector2) -> void:
	lord.position = Zones.clamp_point(point, lord._allowed())


func sync() -> void:
	_sync_full()
	if battle != null and actors != null:
		_save_sync_snapshot()


func _sync_full() -> void:
	if battle == null or actors == null:
		return
	_ensure_doors()
	if battle.has_method("reinforce_defenders"):
		battle.reinforce_defenders()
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
		_refresh_door(gate)
	var ti := 0
	for u in battle.defenders.get(battle.TOWER, []):
		want[str(u.get("uid", ""))] = {"unit": u, "gate": str(battle.TOWER), "side": "def", "index": ti}
		ti += 1
	want["lord"] = {"unit": battle.lord, "gate": str(battle.lord_gate), "side": "lord", "index": 0}
	if battle.has_method("is_def_lord_alive") and bool(battle.is_def_lord_alive()):
		want["def_lord"] = {
			"unit": battle.def_lord,
			"gate": str(battle.def_lord_gate),
			"side": "def",
			"index": 0,
		}
	var dead_summons: Array = []
	for summon_uid in _summons.keys():
		var rec: Dictionary = _summons[summon_uid]
		var kept = fighters.get(summon_uid)
		if kept == null or not is_instance_valid(kept):
			dead_summons.append(summon_uid)
			continue
		want[str(summon_uid)] = {
			"unit": rec.get("unit", {}),
			"gate": str(rec.get("gate", battle.lord_gate)),
			"side": str(rec.get("unit", {}).get("side", "atk")),
			"index": int(rec.get("index", 0)),
		}
	for gone_uid in dead_summons:
		_summons.erase(gone_uid)
	var stale: Array = []
	for uid in fighters.keys():
		if not want.has(uid) or fighters[uid] == null or not is_instance_valid(fighters[uid]):
			stale.append(uid)
	for uid in stale:
		var gone = fighters[uid]
		if gone != null and is_instance_valid(gone):
			gone.queue_free()
		fighters.erase(uid)
		_invalidate_gate_cache()
	for uid in want.keys():
		var spec: Dictionary = want[uid]
		var fighter = fighters.get(uid)
		if fighter == null or not is_instance_valid(fighter):
			fighter = _spawn(str(uid), spec)
			fighters[uid] = fighter
			_invalidate_gate_cache()
		elif str(fighter.gate_id) != str(spec.gate):
			fighter.gate_id = str(spec.gate)
			_invalidate_gate_cache()
			fighter.home = Zones.clamp_point(_home(spec), fighter._allowed())
			fighter.position = fighter.home
			fighter.reset_physics_interpolation()
		var unit: Dictionary = spec.unit
		if not unit.is_empty() and str(spec.side) != "lord":
			unit["hp"] = float(fighter.hp)
			unit["max_hp"] = float(fighter.hp_max)
			unit["pos"] = fighter.position
			if str(uid) == "def_lord" and typeof(battle.def_lord) == TYPE_DICTIONARY:
				battle.def_lord["hp"] = float(fighter.hp)
				battle.def_lord["max_hp"] = float(fighter.hp_max)
			## Lock guild attackers as 빈사 as soon as HP hits 0 (before vanish FX ends).
			if bool(fighter.is_dead) and str(spec.side) == "atk" and not bool(unit.get("summon", false)):
				var sid := str(unit.get("source_id", ""))
				if sid != "" and battle.has_method("mark_incapacitated"):
					battle.mark_incapacitated(sid, unit)
	_update_sync_nameplates()


func _update_sync_nameplates() -> void:
	if not show_nameplates and not show_hp_bars:
		return
	var now := Time.get_ticks_usec()
	if (
		_plate_layout_usec < 0
		or now - _plate_layout_usec >= NAMEPLATE_INTERVAL_USEC
		or _plate_layout_count != fighters.size()
	):
		if _nameplates_dirty():
			layout_nameplates()


func _sync_lane(index: int) -> Array:
	if index < 6:
		var gate = battle.GATES[index / 2]
		return battle.defenders[gate] if index % 2 == 0 else battle.attackers[gate]
	return battle.defenders.get(battle.TOWER, [])


func _save_sync_snapshot() -> void:
	_sync_elapsed = 0.0
	_sync_battle = battle
	_sync_death = death_revision
	_sync_saved_revision = _sync_revision
	for i in 7:
		var lane := _sync_lane(i)
		if _sync_lanes.size() <= i:
			_sync_lanes.append(lane.duplicate())
		else:
			var saved: Array = _sync_lanes[i]
			saved.assign(lane)
	_sync_fighters.clear()
	for f in fighters.values():
		_sync_fighters.append(f)
	_sync_state = [
		battle.lord, str(battle.lord_gate), battle.def_lord, str(battle.def_lord_gate),
		bool(battle.is_def_lord_alive()) if battle.has_method("is_def_lord_alive") else false,
		_summons.size(),
	]
	_sync_ready = true


func _sync_changed() -> bool:
	if not _sync_ready or not is_same(_sync_battle, battle):
		return true
	if _sync_death != death_revision or _sync_saved_revision != _sync_revision:
		return true
	if not is_same(_sync_state[0], battle.lord) or str(_sync_state[1]) != str(battle.lord_gate):
		return true
	if not is_same(_sync_state[2], battle.def_lord) or str(_sync_state[3]) != str(battle.def_lord_gate):
		return true
	var def_alive := bool(battle.is_def_lord_alive()) if battle.has_method("is_def_lord_alive") else false
	if bool(_sync_state[4]) != def_alive or int(_sync_state[5]) != _summons.size():
		return true
	if _sync_fighters.size() != fighters.size():
		return true
	for i in 7:
		var lane := _sync_lane(i)
		var saved: Array = _sync_lanes[i]
		if lane.size() != saved.size():
			return true
		for j in lane.size():
			if not is_same(lane[j], saved[j]):
				return true
	for f in _sync_fighters:
		if f == null or not is_instance_valid(f):
			return true
	return false


func sync_frame(delta: float) -> void:
	## Reconcile the roster immediately when it changes; copy health and positions at 10 Hz.
	if battle == null or actors == null:
		return
	_sync_elapsed += delta
	if battle.has_method("reinforce_defenders"):
		battle.reinforce_defenders()
	if _sync_elapsed >= SYNC_INTERVAL or _sync_changed():
		sync()
		return
	for gate in battle.GATES:
		_refresh_door(gate)
	_update_sync_nameplates()


func set_performance_mode(mode: String) -> void:
	performance_mode = mode if mode in ["auto", "on", "off"] else "auto"
	_perf_elapsed = 0.0
	_perf_frames = 0
	_perf_slow = 0.0
	_perf_fast = 0.0
	if performance_mode == "on":
		_set_reduced_effects(true)
	elif performance_mode == "off":
		_set_reduced_effects(false)


func _set_reduced_effects(value: bool) -> void:
	if reduced_effects == value:
		return
	reduced_effects = value
	if effects != null and is_instance_valid(effects) and value:
		effects.trim()
	for f in fighters.values():
		if f != null and is_instance_valid(f) and f is FighterScript and not f.is_dead:
			f._sync_party_buff_fx()


func sample_performance(delta: float) -> void:
	if performance_mode != "auto" or not fighting:
		return
	if delta <= 0.0:
		return
	_perf_elapsed += delta
	_perf_frames += 1
	if _perf_elapsed < 1.0:
		return
	var fps := float(_perf_frames) / _perf_elapsed
	var window := _perf_elapsed
	_perf_elapsed = 0.0
	_perf_frames = 0
	if not reduced_effects:
		_perf_slow = _perf_slow + window if fps < 40.0 else 0.0
		if _perf_slow >= 2.0:
			_perf_slow = 0.0
			_set_reduced_effects(true)
	else:
		_perf_fast = _perf_fast + window if fps >= 55.0 else 0.0
		if _perf_fast >= 5.0:
			_perf_fast = 0.0
			_set_reduced_effects(false)


func _nameplates_dirty() -> bool:
	if battle == null:
		return false
	var bits: PackedStringArray = []
	bits.append("%d:%d:%d:%d" % [
		int(round(view_rect.position.x)),
		int(round(view_rect.position.y)),
		int(round(view_rect.size.x)),
		int(round(view_rect.size.y)),
	])
	if _gate_cache_dirty:
		_rebuild_gate_cache()
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		## Relayout only after a fighter moves about 2px, or the camera view changes.
		bits.append("%d:%d:%d" % [f.get_instance_id(), int(f.position.x / 2.0), int(f.position.y / 2.0)])
	var sig := "|".join(bits)
	if sig == _plate_sig:
		return false
	_plate_sig = sig
	return true


func _at_keep_for_plates(fighter) -> bool:
	if fighter == null or not is_instance_valid(fighter):
		return false
	if Zones.is_tower(str(fighter.gate_id)):
		return true
	if bool(fighter.get("supporting_tower")):
		return true
	return Zones.in_interior_link(fighter.position)


func _nameplate_units(gate: String) -> Array:
	## Keep-side labels share one pass so garrison, support, and breach attackers
	## do not stack on top of each other.
	var units: Array = []
	if battle == null:
		return units
	if Zones.is_tower(gate):
		for f in fighters.values():
			if f == null or not is_instance_valid(f) or bool(f.is_dead):
				continue
			if _at_keep_for_plates(f):
				units.append(f)
		return units
	for f in fighters_on(gate):
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if _at_keep_for_plates(f):
			continue
		units.append(f)
	return units


func set_overhead_display(names: bool, health: bool) -> void:
	show_nameplates = names
	show_hp_bars = health
	_plate_sig = ""
	_damage_dirty = true
	for f in fighters.values():
		if f == null or not is_instance_valid(f):
			continue
		if f.get("_name_label") != null:
			f._name_label.visible = false
		if f.get("_hp_bar") != null:
			f._hp_bar.visible = false
		if f is FighterScript:
			f._has_previous_name_offset = false
	if show_nameplates or show_hp_bars:
		layout_nameplates()


func _overhead_width(fighter) -> float:
	if not show_nameplates and show_hp_bars:
		return 60.0
	return _name_width(fighter)


func _overhead_height() -> float:
	return 10.0 if not show_nameplates and show_hp_bars else 32.0


func layout_nameplates() -> void:
	## Place each name and HP bar near its fighter, inside the fighter's own area.
	if battle == null:
		return
	if not show_nameplates and not show_hp_bars:
		return
	_plate_layout_usec = Time.get_ticks_usec()
	_plate_layout_count = fighters.size()
	_damage_dirty = true
	var lanes: Array = battle.GATES.duplicate()
	lanes.append(str(battle.TOWER))
	var chrome_all: Array = []
	for key in _doors.keys():
		var chrome := _gate_chrome_rect(str(key))
		if chrome.size.x > 0.0:
			chrome_all.append(chrome.grow(4.0))
	## Zone captions are drawn at the upper-left corner of each camp.
	var zone_font := ThemeDB.fallback_font
	if zone_font != null:
		for g in Zones.gates():
			for key in ["outside", "inside"]:
				chrome_all.append(ZoneOverlay.camp_caption_rect(str(g), key))
	if zoom_controls_rect.size.x > 0.0:
		chrome_all.append(zoom_controls_rect)
	var statue := STATUE_ART_RECT
	var placed: Array = []
	var all_bodies: Dictionary = {}
	for other in fighters.values():
		if other != null and is_instance_valid(other) and not bool(other.is_dead):
			all_bodies[other] = _body_rect(other)
	var has_view := view_rect.size.x > 1.0
	for gate in lanes:
		var units: Array = _nameplate_units(str(gate))
		units.sort_custom(func(a, b):
			if absf(a.position.y - b.position.y) > 1.0:
				return a.position.y < b.position.y
			return a.position.x < b.position.x
		)
		for i in units.size():
			var f = units[i]
			var body_in_view := not has_view or view_rect.grow(12.0).has_point(f.position)
			if f.get("_name_label") != null:
				f._name_label.visible = body_in_view and show_nameplates
			if f.get("_hp_bar") != null:
				f._hp_bar.visible = body_in_view and show_hp_bars
			if not (f is FighterScript) or not body_in_view:
				continue
			var width := _overhead_width(f)
			var overhead_height := _overhead_height()
			var area := Zones.display_area(str(f.gate_id), f.position)
			var base_shift := _name_shift_into_view(f)
			var side := width * 0.5 + 40.0
			var candidates: Array = [
				Vector2(0, -96),
				Vector2(0, 18),
				Vector2(-side * 0.5, -96),
				Vector2(side * 0.5, -96),
				Vector2(-side * 0.5, 18),
				Vector2(side * 0.5, 18),
				Vector2(0, -126),
				Vector2(-side, -50),
				Vector2(side, -50),
				Vector2(0, 48),
				Vector2(-side, -126),
				Vector2(side, -126),
				Vector2(0, -156),
				Vector2(-side, 18),
				Vector2(side, 18),
				Vector2(-side, -16),
				Vector2(side, -16),
			]
			## All candidate labels, including a reused previous label, fit in this area.
			var reach_x := width * 1.5 + 100.0
			if f._has_previous_name_offset:
				reach_x = maxf(reach_x, absf(f._previous_name_offset.x) + width * 0.5 + 1.0)
			var search_area := Rect2(f.position + Vector2(-reach_x, -201.0), Vector2(reach_x * 2.0, 352.0))
			var hard: Array = [statue]
			for c in chrome_all:
				if (c as Rect2).grow(500.0).has_point(f.position) and search_area.intersects(c):
					hard.append(c)
			for prev in placed:
				if (prev as Rect2).get_center().distance_squared_to(f.position) < 650.0 * 650.0 and search_area.intersects(prev):
					hard.append(prev)
			var bodies: Array = []
			for other in all_bodies:
				if other != f and (other.position as Vector2).distance_squared_to(f.position) < 500.0 * 500.0:
					if search_area.intersects(all_bodies[other]):
						bodies.append(all_bodies[other])

			var chosen := Vector2(base_shift, -96)
			var chosen_rect := Rect2()
			var best_hit := INF
			var clean := false
			if f._has_previous_name_offset:
				var previous: Vector2 = f._previous_name_offset
				var previous_rect := Rect2(f.position + Vector2(previous.x - width * 0.5, previous.y - 2.0), Vector2(width, overhead_height))
				var reusable := not area.is_empty() and Zones.rect_in_display_area(area, previous_rect)
				if reusable and has_view and not view_rect.encloses(previous_rect):
					reusable = false
				if reusable:
					for c in hard:
						if previous_rect.intersects(c):
							reusable = false
							break
				if reusable:
					for body in bodies:
						if previous_rect.intersects(body):
							reusable = false
							break
				if reusable:
					chosen = previous
					chosen_rect = previous_rect
					best_hit = 0.0
					clean = true
			for pass_index in 2:
				if clean or area.is_empty():
					break
				if pass_index == 1:
					if clean or best_hit < 2000.0:
						break
					## Search farther around a crowded fighter for a free nameplate position.
					if _extended_name_candidates.has(width):
						candidates = _extended_name_candidates[width]
					else:
						candidates = []
						for y in [-96.0, -130.0, 18.0, -164.0, 52.0, -62.0, -28.0, 86.0, -198.0, 120.0]:
							for x in [0.0, -width * 0.5, width * 0.5, -width - 8.0, width + 8.0]:
								candidates.append(Vector2(x, y))
						candidates.sort_custom(func(a: Vector2, b: Vector2):
							return (a + Vector2(0, 50)).length_squared() < (b + Vector2(0, 50)).length_squared()
						)
						if _extended_name_candidates.size() >= 256:
							_extended_name_candidates.clear()
						_extended_name_candidates[width] = candidates
				for ci in candidates.size():
					var off: Vector2 = candidates[ci]
					if pass_index == 0:
						off.x += base_shift
					var rect := Rect2(f.position + Vector2(off.x - width * 0.5, off.y - 2.0), Vector2(width, overhead_height))
					if has_view and not view_rect.encloses(rect):
						continue
					var blocked := false
					for c in hard:
						if rect.intersects(c):
							blocked = true
							break
					if blocked or not Zones.rect_in_display_area(area, rect):
						continue
					var collision := 0.0
					for body in bodies:
						if rect.intersects(body):
							collision += 2000.0 + rect.intersection(body).get_area()
					var penalty := float(ci) * 8.0
					if pass_index == 1:
						penalty = 150.0 + (off + Vector2(0, 50)).length() * 2.0
					var hit_area := penalty + collision
					if hit_area < best_hit:
						best_hit = hit_area
						chosen = off
						chosen_rect = rect
					if collision <= 0.0:
						clean = true
						break
			f.set_name_offset(chosen)
			## Temporarily hide a label only when every nearby position would overlap
			## another label, a boundary, or a character. It returns when space opens.
			var show_label := best_hit < INF and clean
			if f.get("_name_label") != null:
				f._name_label.visible = show_label and show_nameplates
			if f.get("_hp_bar") != null:
				f._hp_bar.visible = show_label and show_hp_bars
			f._has_previous_name_offset = show_label
			if show_label:
				f._previous_name_offset = chosen
				placed.append(chosen_rect.grow(2.0))


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_guard_nameplates):
		RenderingServer.frame_pre_draw.disconnect(_guard_nameplates)


func _guard_nameplates() -> void:
	## Movement after layout must not leave a label across a zone or another label.
	if not show_nameplates and not show_hp_bars:
		return
	var visible_rects: Array = []
	var obstacles: Array = [STATUE_ART_RECT]
	for key in _doors:
		var chrome := _gate_chrome_rect(str(key))
		if chrome.size.x > 0.0:
			obstacles.append(chrome)
	for g in Zones.gates():
		for key in ["outside", "inside"]:
			obstacles.append(ZoneOverlay.camp_caption_rect(str(g), key))
	if zoom_controls_rect.size.x > 0.0:
		obstacles.append(zoom_controls_rect)
	var bodies: Array = []
	var body_positions: Array[Vector2] = []
	var body_ids: Array = []
	for other in fighters.values():
		if other == null or not is_instance_valid(other) or bool(other.is_dead):
			continue
		bodies.append(_body_rect(other))
		body_positions.append(other.position)
		body_ids.append(other)
	_damage_dirty = true
	for f in fighters.values():
		if f == null or not is_instance_valid(f) or bool(f.is_dead) or not (f is FighterScript):
			continue
		var label = f._name_label
		if label == null:
			continue
		var bar_visible: bool = show_hp_bars and f._hp_bar != null and f._hp_bar.visible
		if not label.visible and not bar_visible:
			continue
		var width := _overhead_width(f)
		var rect := Rect2(
			f.position + Vector2(label.position.x + 110.0 - width * 0.5, label.position.y - 2.0),
			Vector2(width, _overhead_height())
		)
		var area := Zones.display_area(str(f.gate_id), f.position)
		var invalid := area.is_empty() or not Zones.rect_in_display_area(area, rect)
		if view_rect.size.x > 1.0 and not view_rect.encloses(rect):
			invalid = true
		if not invalid:
			for obstacle in obstacles:
				if rect.intersects(obstacle):
					invalid = true
					break
		if not invalid:
			for i in bodies.size():
				if body_ids[i] == f:
					continue
				if rect.intersects(bodies[i]) and body_positions[i].distance_squared_to(f.position) < 500.0 * 500.0:
					invalid = true
					break
		if not invalid:
			for prev in visible_rects:
				if rect.intersects(prev):
					invalid = true
					break
		if invalid:
			label.visible = false
			if f._hp_bar != null:
				f._hp_bar.visible = false
			_plate_sig = ""
		else:
			visible_rects.append(rect)


func place_damage_number(number: Node2D, text: String, font_size: int) -> void:
	## Keep floating combat numbers from covering names, health displays, or the statue.
	if actors == null or not is_instance_valid(actors):
		return
	var transform: Transform2D = (actors as CanvasItem).get_global_transform()
	var local: Vector2 = transform.affine_inverse() * number.global_position
	if view_rect.size.x > 1.0 and not view_rect.grow(40.0).has_point(local):
		return
	var font: Font = ThemeDB.fallback_font
	var physics := Engine.get_physics_frames()
	var process := Engine.get_process_frames()
	if _damage_dirty or physics != _damage_physics or process != _damage_process:
		_damage_dirty = false
		_damage_physics = physics
		_damage_process = process
		_damage_obstacles = [STATUE_ART_RECT]
		for key in _doors:
			var chrome := _gate_chrome_rect(str(key))
			if chrome.size.x > 0.0:
				_damage_obstacles.append(chrome)
		_damage_plates = []
		if show_nameplates or show_hp_bars:
			for f in fighters.values():
				if f == null or not is_instance_valid(f) or bool(f.is_dead) or not (f is FighterScript):
					continue
				var label = f._name_label
				if label == null:
					continue
				var bar_visible: bool = show_hp_bars and f._hp_bar != null and f._hp_bar.visible
				if not label.visible and not bar_visible:
					continue
				var w := _overhead_width(f)
				_damage_plates.append([
					f.position,
					Rect2(f.position + Vector2(label.position.x + 110.0 - w * 0.5, label.position.y - 2.0), Vector2(w, _overhead_height()))
				])
	var width_key := "%d:%d:%s" % [font.get_instance_id(), font_size, text]
	var width := 0.0
	if _damage_widths.has(width_key):
		width = float(_damage_widths[width_key])
	else:
		if _damage_widths.size() >= 512:
			_damage_widths.clear()
		width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_damage_widths[width_key] = width
	var blocked: Array = _damage_obstacles.duplicate()
	for plate in _damage_plates:
		if (plate[0] as Vector2).distance_squared_to(local) <= 400.0 * 400.0:
			blocked.append(plate[1])
	for offset in [Vector2.ZERO, Vector2(0, 28), Vector2(36, 0), Vector2(-36, 0), Vector2(0, -28), Vector2(36, 32), Vector2(-36, 32), Vector2(0, 56)]:
		var candidate: Vector2 = local + offset
		var rect := Rect2(candidate + Vector2(-12, -font_size - 2), Vector2(width + 8, font_size + 8))
		var clear := true
		for obstacle in blocked:
			if rect.intersects(obstacle):
				clear = false
				break
		if clear:
			number.global_position = transform * candidate
			number.visible = true
			return
	number.visible = false


func _name_width(fighter) -> float:
	var label = fighter.get("_name_label")
	if label == null:
		return 220.0
	var raw := str(label.text)
	if fighter is FighterScript and fighter._cached_name_width >= 0.0 and fighter._cached_name_text == raw and fighter._cached_name_lang == I18n.current():
		return fighter._cached_name_width
	var font: Font = label.get_theme_font("font")
	if font == null:
		return 220.0
	var fs: int = label.get_theme_font_size("font_size")
	var measured := maxf(60.0, font.get_string_size(I18n.t(raw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0)
	if fighter is FighterScript:
		fighter._cached_name_width = measured
		fighter._cached_name_text = raw
		fighter._cached_name_lang = I18n.current()
	return measured


func _name_shift_into_view(fighter) -> float:
	if view_rect.size.x <= 1.0:
		return 0.0
	var left: float = fighter.position.x - 110.0
	var shift := 0.0
	if left < view_rect.position.x + 6.0:
		shift = (view_rect.position.x + 6.0) - left
	elif left + 220.0 > view_rect.end.x - 6.0:
		shift = (view_rect.end.x - 6.0 - 220.0) - left
	## A long shift parks the name on empty ground beside a body that is barely in view.
	return clampf(shift, -48.0, 48.0)


func _body_rect(fighter) -> Rect2:
	return Rect2(fighter.position + Vector2(-34.0, -72.0), Vector2(68.0, 88.0))


func _gate_chrome_rect(gate: String) -> Rect2:
	## HP chip and label sit above the door. Nameplates should step off that box.
	var door = _doors.get(gate)
	if door == null or not is_instance_valid(door):
		return Rect2()
	var chip: Control = door.get_node_or_null("HpChip") as Control
	if chip == null or not chip.visible:
		return Rect2()
	return Rect2(door.position + chip.position, chip.size)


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


func set_lord_policy(policy: String) -> bool:
	if policy != "attack" and policy != "rear":
		return false
	if battle != null and (str(battle.outcome) != "" or bool(battle.is_lord_dead())):
		return false
	var lord = fighters.get("lord")
	if lord != null and is_instance_valid(lord) and bool(lord.is_dead):
		return false
	lord_policy = policy
	if lord != null and is_instance_valid(lord):
		lord.cancel_lord_attack()
		lord.home = Zones.clamp_point(_home({"gate": str(lord.gate_id), "side": "lord", "index": 0}), lord._allowed())
	for f in fighters.values():
		if f != null and is_instance_valid(f) and not bool(f.is_dead):
			f._apply_lane_buffs()
	return true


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
	_invalidate_gate_cache()
	lord.siege_side = "lord"
	if lord_policy == "rear":
		var support: Dictionary = lord.rear_support_position()
		if not support.is_empty():
			spot = support["position"]
	if lord.has_method("appear_at"):
		lord.appear_at(spot)
	else:
		lord.home = spot
		lord.position = spot
		lord.reset_physics_interpolation()


func teleport_def_lord(gate: String) -> void:
	if battle == null or not battle.is_def_lord_alive():
		return
	var ok := gate == str(battle.TOWER)
	for g in battle.GATES:
		if str(g) == gate:
			ok = true
			break
	if not ok:
		return
	battle.def_lord_gate = gate
	var spec := {
		"gate": gate,
		"side": "def",
		"index": 0,
		"uid": "def_lord",
		"unit": battle.def_lord,
	}
	var spot: Vector2 = _home(spec)
	var lord = fighters.get("def_lord")
	if lord == null or not is_instance_valid(lord):
		sync()
		lord = fighters.get("def_lord")
	if lord == null or not is_instance_valid(lord):
		return
	lord.gate_id = gate
	_invalidate_gate_cache()
	lord.siege_side = "def"
	if lord.has_method("appear_at"):
		lord.appear_at(spot)
	else:
		lord.home = spot
		lord.position = spot
		lord.reset_physics_interpolation()


func lord_position() -> Vector2:
	var lord = fighters.get("lord")
	if lord != null and is_instance_valid(lord):
		return lord.position
	if battle != null:
		return battle.lord_pos()
	return Vector2.ZERO


func def_lord_position() -> Vector2:
	var lord = fighters.get("def_lord")
	if lord != null and is_instance_valid(lord):
		return lord.position
	if battle != null and battle.has_method("def_lord_pos"):
		return battle.def_lord_pos()
	return Vector2.ZERO


func tick_def_lord(delta: float) -> void:
	## Auto-reinforce the gate under the heaviest pressure.
	if not fighting or battle == null or not battle.is_def_lord_alive():
		return
	_def_lord_retarget_t = maxf(0.0, _def_lord_retarget_t - delta)
	if _def_lord_retarget_t > 0.0:
		return
	_def_lord_retarget_t = 2.4
	var best := str(battle.def_lord_gate)
	var best_score := -999.0
	for gate in battle.GATES:
		var score := 0.0
		if is_gate_under_attack(gate):
			score += 6.0
		var totals: Dictionary = hp_totals(gate)
		score += float(totals.get("atk_n", 0)) * 1.8
		score += (1.0 - clampf(float(battle.gate_hp.get(gate, 1.0)) / float(battle.GATE_HP_MAX), 0.0, 1.0)) * 4.0
		if float(battle.gate_hp.get(gate, 0.0)) <= 0.0:
			score -= 3.0
		if str(gate) == str(battle.def_lord_gate):
			score += 0.5
		if score > best_score:
			best_score = score
			best = str(gate)
	if any_gate_breached() and float(battle.tower_hp) > 0.0 and float(battle.tower_hp) < float(battle.TOWER_HP_MAX) - 0.5:
		## Once the tower itself is damaged, the defending lord prioritizes it.
		best = str(battle.TOWER)
	if best != "" and best != str(battle.def_lord_gate):
		teleport_def_lord(best)


func tick_tower_support(_delta: float) -> void:
	## Gate defenders walk to the keep after a breach, leaving two at a live gate.
	if battle == null:
		return
	var threatened := false
	if fighting and any_gate_breached() and float(battle.tower_hp) > 0.0:
		if float(battle.tower_hp) < float(battle.TOWER_HP_MAX) - 0.5:
			threatened = true
		for f in fighters.values():
			if f == null or not is_instance_valid(f) or bool(f.is_dead):
				continue
			if str(f.siege_side) != "def" and Zones.in_interior_link(f.position):
				threatened = true
				break
	if threatened and battle.has_method("send_reserves_to_tower") and not battle.occupying_reserves.is_empty():
		if stagger_reserves:
			var frame := Engine.get_process_frames()
			if frame != _reserve_frame:
				_reserve_frame = frame
				_reserve_spawned = 0
			var available := 2 - _reserve_spawned
			if available > 0:
				var sent := int(battle.send_reserves_to_tower(available))
				_reserve_spawned += sent
				if sent > 0:
					sync()
		elif battle.send_reserves_to_tower() > 0:
			sync()
	## Garrison already occupies the inner ring (slots 0–9). Supporters take the outer ranks.
	var slot := 10
	for gate in battle.GATES:
		var living: Array = []
		for f in fighters_on(str(gate)):
			if f == null or not is_instance_valid(f) or bool(f.is_dead):
				continue
			if str(f.siege_side) != "def":
				continue
			if f == fighters.get("def_lord"):
				continue
			living.append(f)
		var keep_home := 0
		if not is_breached(str(gate)):
			keep_home = mini(2, living.size())
		var send := 0
		if threatened:
			send = maxi(0, living.size() - keep_home)
		var sent := 0
		for f in living:
			var should_support := threatened and sent < send
			if should_support:
				sent += 1
			if bool(f.supporting_tower) == should_support:
				if should_support:
					slot += 1
				continue
			f.supporting_tower = should_support
			f._allow_flags = -1
			if should_support:
				f.home = Zones.tower_slot(slot)
				slot += 1
			else:
				var idx := living.find(f)
				f.home = Zones.clamp_point(Zones.defender_slot(str(gate), maxi(idx, 0)), f._allowed())


func retire_fighter(fighter) -> void:
	## Called after siege death FX finishes — drop battle data and free the node.
	if fighter == null or not is_instance_valid(fighter):
		return
	var uid := ""
	for k in fighters.keys():
		if fighters[k] == fighter:
			uid = str(k)
			break
	if uid != "":
		fighters.erase(uid)
		_summons.erase(uid)
		_invalidate_gate_cache()
	var side: String = {"lord": "atk", "def_lord": "def"}.get(uid, "")
	if lord_commands.has(side) and lord_commands[side].holds_defeat():
		## The last command may bring the lord back. Until then the spot stays empty.
		if side == "atk":
			fighters[uid] = fighter
			fighter.visible = false
		else:
			fighter.queue_free()
		return
	if battle != null and uid == "lord":
		# Keep lord data but mark defeated so counts stay honest.
		if battle.has_method("mark_lord_defeated"):
			battle.mark_lord_defeated()
		elif typeof(battle.lord) == TYPE_DICTIONARY:
			battle.lord["hp"] = 0.0
	elif battle != null and uid == "def_lord":
		if battle.has_method("mark_def_lord_defeated"):
			battle.mark_def_lord_defeated()
		elif typeof(battle.def_lord) == TYPE_DICTIONARY:
			battle.def_lord["hp"] = 0.0
	elif battle != null and uid != "":
		_drop_unit_by_uid(uid)
	if is_instance_valid(fighter):
		fighter.queue_free()


func _drop_unit_by_uid(uid: String) -> void:
	if battle == null:
		return
	## Guild attackers who hit 0 HP stay 빈사 for the rest of this siege.
	var fallen: Dictionary = {}
	for gate in battle.GATES:
		for u in battle.attackers[gate]:
			if str(u.get("uid", "")) == uid:
				fallen = u
				break
		if not fallen.is_empty():
			break
	if not fallen.is_empty():
		var sid := str(fallen.get("source_id", ""))
		if sid != "" and battle.has_method("mark_incapacitated"):
			battle.mark_incapacitated(sid, fallen)
	for gate in battle.GATES:
		battle.attackers[gate] = _without_uid(battle.attackers[gate], uid)
		battle.defenders[gate] = _without_uid(battle.defenders[gate], uid)
	if battle.defenders.has(battle.TOWER):
		battle.defenders[battle.TOWER] = _without_uid(battle.defenders[battle.TOWER], uid)
	if battle.has_method("reinforce_defenders"):
		battle.reinforce_defenders()


func _without_uid(units: Array, uid: String) -> Array:
	var kept: Array = []
	for u in units:
		if str(u.get("uid", "")) == uid:
			continue
		kept.append(u)
	return kept


func _spawn(uid: String, spec: Dictionary):
	var unit: Dictionary = spec.unit
	if bool(unit.get("summon", false)):
		return _spawn_summon(str(uid), unit, str(spec.get("gate", "중문")), int(spec.get("index", 0)))
	var src: Dictionary = unit.get("source", unit)
	if typeof(src) != TYPE_DICTIONARY or src.is_empty():
		src = unit
	# Merge unit fields (sub_job / sprite) so unnamed archers keep bow kit.
	if typeof(src) == TYPE_DICTIONARY:
		var merged: Dictionary = src.duplicate(true)
		for k in unit.keys():
			if k == "source":
				continue
			if not merged.has(k) or merged[k] == null or str(merged[k]) == "":
				merged[k] = unit[k]
		src = merged
	var fighter = FighterScript.new()
	fighter.name = "Fighter_%s" % uid
	fighter.gate_id = str(spec.gate)
	fighter.siege_side = str(spec.side)
	fighter.field = self
	actors.add_child(fighter)
	fighter.bind_manager(self)
	fighter.setup_from_member(src, _balance)
	_apply_player_workshop_gear(fighter, src)
	fighter.commit_base_stats()
	if fighter.move_speed < 90.0:
		fighter.move_speed = 140.0
		fighter._base_move_speed = 140.0
	if str(fighter.job) == "dps" and str(fighter.sub_job) == "archer":
		fighter.attack_range = maxf(fighter.attack_range * 2.2, 220.0)
	elif str(fighter.job) == "mage":
		fighter.attack_range = maxf(fighter.attack_range * 1.9, 180.0)
	else:
		fighter.attack_range = maxf(fighter.attack_range * 1.6, 78.0)
	fighter.home = Zones.clamp_point(_home(spec), fighter._allowed())
	fighter.position = fighter.home
	fighter.reset_physics_interpolation()
	var guild := "아이언월"
	if battle != null:
		guild = str(battle.ENEMY_GUILD)
	fighter.mark_identity(guild)
	return fighter


func _apply_player_workshop_gear(fighter, src: Dictionary) -> void:
	## Siege already uses member base stats. Workshop gear adds its own stats and effects.
	if GameState == null or fighter == null:
		return
	var mid := str(src.get("id", src.get("source_id", "")))
	var member: Dictionary = GameState.get_member_by_id(mid)
	if member.is_empty():
		return
	var bonus: Dictionary = GameState.workshop_equipment_bonuses(member)
	fighter.hp_max += float(bonus.get("hp", 0))
	fighter.hp = fighter.hp_max
	fighter.mp_max += float(bonus.get("mp", 0))
	fighter.mp = fighter.mp_max
	fighter.atk += float(bonus.get("atk", 0))
	fighter.matk += float(bonus.get("matk", 0))
	fighter.defense += float(bonus.get("def", 0))
	fighter.mdef += float(bonus.get("mdef", 0))
	fighter.crit_chance += float(bonus.get("crit", 0)) / 100.0
	if fighter.has_method("apply_gear_effects"):
		fighter.apply_gear_effects(GameState.equipment_effects(member))
	fighter.hp = fighter.hp_max
	fighter.mp = fighter.mp_max


func spawn_shield_goblin(owner) -> void:
	if owner == null or not is_instance_valid(owner) or bool(owner.get("is_dead")):
		return
	var owner_id := str(owner.get("member_id"))
	var living := 0
	for uid in fighters.keys():
		var f = fighters[uid]
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if str(f.get("summon_item_id")) == "shield_goblin" and str(f.get_meta("shield_owner", "")) == owner_id:
			living += 1
	if living >= 3:
		return
	var item: Dictionary = GameState.get_item("summon_goblin") if GameState else {}
	var factor := _party_level_factor()
	_summon_seq += 1
	var uid := "shield_goblin_%d" % _summon_seq
	var data := {
		"id": "shield_goblin",
		"summon_item_id": "shield_goblin",
		"name": "소환 고블린",
		"job": "dps",
		"sprite": "goblin",
		"hp": float(item.get("summon_hp", 96)) * factor,
		"mp": 0.0,
		"atk": float(item.get("summon_atk", 15)) * factor,
		"matk": 0.0,
		"def": float(item.get("summon_def", 4)) * factor,
		"mdef": float(item.get("summon_def", 4)) * factor,
		"move": 110.0,
		"attack_range": 42.0,
		"attack_interval": 0.95,
		"summon_sec": -1.0,
	}
	var unit := {
		"uid": uid,
		"source_id": "",
		"name": "소환 고블린",
		"job": "dps",
		"summon": true,
		"summon_data": data,
		"hp": float(data.get("hp", 96)),
		"max_hp": float(data.get("hp", 96)),
	}
	var gate := str(owner.get("gate_id"))
	if gate == "":
		gate = "중문"
	var fighter = _spawn_summon(uid, unit, gate, _summons.size())
	if fighter != null:
		fighter.set_meta("shield_owner", owner_id)
	fighters[uid] = fighter
	_summons[uid] = {"unit": unit, "gate": gate, "index": _summons.size()}
	_invalidate_gate_cache()


func proc_gear_summon(owner, summon_item_id: String, duration: float) -> void:
	## Weapon proc (Demon King blade): one timed summon per wielder. A re-proc while it
	## is alive refreshes its timer instead of adding a second one.
	if owner == null or not is_instance_valid(owner) or bool(owner.get("is_dead")):
		return
	if battle == null or actors == null or str(battle.outcome) != "":
		return
	var owner_id := str(owner.get("member_id"))
	var hold := duration if duration > 0.0 else 15.0
	for uid in fighters.keys():
		var f = fighters[uid]
		if f == null or not is_instance_valid(f) or bool(f.is_dead):
			continue
		if f.has_meta("gear_summon_owner") and str(f.get_meta("gear_summon_owner")) == owner_id and str(f.get("summon_item_id")) == summon_item_id:
			f.summon_time_left = hold
			return
	var item: Dictionary = GameState.get_item(summon_item_id) if GameState else {}
	if item.is_empty():
		return
	var factor := _party_level_factor()
	_summon_seq += 1
	var uid := "gear_%s_%d" % [summon_item_id, _summon_seq]
	var data := {
		"id": summon_item_id,
		"summon_item_id": summon_item_id,
		"summon_kind": _summon_kind(item),
		"name": "마왕" if summon_item_id == "summon_demon_king" else str(item.get("name", "소환")),
		"job": str(item.get("summon_job", "dps")),
		"sub_job": str(item.get("summon_sub_job", "")),
		"sprite_dir": str(item.get("summon_sprite_dir", "")),
		"sprite": str(item.get("summon_sprite", "")),
		"hp": float(item.get("summon_hp", 80)) * factor,
		"mp": float(item.get("summon_mp", 0)),
		"atk": float(item.get("summon_atk", 10)) * factor,
		"matk": float(item.get("summon_matk", 0)) * factor,
		"def": float(item.get("summon_def", 2)) * factor,
		"mdef": float(item.get("summon_mdef", item.get("summon_def", 2))) * factor,
		"move": float(item.get("summon_move", 110)),
		"attack_range": float(item.get("summon_range", 40)),
		"attack_interval": float(item.get("summon_interval", 1.0)),
		"summon_sec": hold,
	}
	var unit := {
		"uid": uid,
		"source_id": "",
		"name": str(data["name"]),
		"job": str(data.get("job", "dps")),
		"summon": true,
		"summon_data": data,
		"hp": float(data.get("hp", 80)),
		"max_hp": float(data.get("hp", 80)),
	}
	var gate := str(owner.get("gate_id"))
	if gate == "":
		gate = "중문"
	var fighter = _spawn_summon(uid, unit, gate, _summons.size())
	if fighter != null:
		fighter.set_meta("gear_summon_owner", owner_id)
	fighters[uid] = fighter
	_summons[uid] = {"unit": unit, "gate": gate, "index": _summons.size()}
	_invalidate_gate_cache()


func _ensure_doors() -> void:
	if battle == null or actors == null:
		return
	for gate in battle.GATES:
		if _doors.has(gate) and is_instance_valid(_doors[gate]):
			continue
		var door := Control.new()
		door.name = "GateDoor_%s" % gate
		door.mouse_filter = Control.MOUSE_FILTER_IGNORE
		door.z_index = 6
		actors.add_child(door)
		## Door icons sit on the painted gate passages.
		var center: Vector2 = GATE_HOUSE_POS.get(gate, Zones.gate_center(gate))
		door.position = center
		var plank := TextureRect.new()
		plank.name = "Plank"
		plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(GATE_DOOR_TEX):
			plank.texture = load(GATE_DOOR_TEX) as Texture2D
		plank.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plank.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		plank.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		## E/W passages are wider than the mid arch, so the closed door reads larger.
		var plank_sz := Vector2(148, 148) if gate != "중문" else Vector2(110, 110)
		plank.size = plank_sz
		plank.position = -plank_sz * 0.5
		door.add_child(plank)
		## HP chrome sits in plate/world space; size for readability at zoom≈1.
		var chip := ColorRect.new()
		chip.name = "HpChip"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.z_as_relative = false
		chip.z_index = 22
		chip.size = Vector2(260, 78)
		## 서문/동문 chips sit above the lane. 중문 sits west of the arch so the
		## keep and its garrison stay clear of the center-gate HP plate.
		var chip_pos := Vector2(-130, -560)
		var bar_pos := Vector2(-110, -510)
		var label_pos := Vector2(-120, -558)
		if gate == "중문":
			chip_pos = Vector2(-430, -54)
			bar_pos = Vector2(-410, -4)
			label_pos = Vector2(-420, -52)
		chip.position = chip_pos
		chip.color = Color(0.04, 0.05, 0.08, 0.72)
		door.add_child(chip)
		var bar_bg := ColorRect.new()
		bar_bg.name = "HpBg"
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.z_as_relative = false
		bar_bg.z_index = 22
		bar_bg.size = Vector2(220, 22)
		bar_bg.position = bar_pos
		bar_bg.color = Color(0.06, 0.06, 0.08, 0.95)
		door.add_child(bar_bg)
		var bar := ColorRect.new()
		bar.name = "HpFill"
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.z_as_relative = false
		bar.z_index = 22
		bar.size = Vector2(220, 22)
		bar.position = bar_pos
		bar.color = Color(0.95, 0.78, 0.28, 0.98)
		door.add_child(bar)
		var lbl := Label.new()
		lbl.name = "HpLabel"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.z_as_relative = false
		lbl.z_index = 22
		lbl.position = label_pos
		lbl.size = Vector2(240, 44)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 36)
		lbl.add_theme_color_override("font_color", Color(1, 0.96, 0.78))
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.98))
		lbl.add_theme_constant_override("outline_size", 8)
		door.add_child(lbl)
		_doors[gate] = door
		_refresh_door(gate)


func _refresh_door(gate: String) -> void:
	var door = _doors.get(gate)
	if door == null or not is_instance_valid(door) or battle == null:
		return
	var hp := float(battle.gate_hp.get(gate, 0.0))
	var sig := "%d:%d" % [int(round(hp)), 1 if hp <= 0.0 else 0]
	if str(_door_sig.get(gate, "")) == sig:
		return
	_door_sig[gate] = sig
	var mx := float(battle.GATE_HP_MAX)
	var ratio := 0.0 if mx <= 0.0 else clampf(hp / mx, 0.0, 1.0)
	var breached := hp <= 0.0
	## Hide the door icon after breach so the collapsed gate art shows through.
	door.visible = not breached
	if breached and not bool(_breach_announced.get(gate, false)):
		_breach_announced[gate] = true
		gate_breached.emit(gate)
	var fill: ColorRect = door.get_node_or_null("HpFill") as ColorRect
	if fill:
		fill.size.x = 220.0 * ratio
		fill.color = Color(0.95, 0.78, 0.28, 0.98) if ratio > 0.35 else Color(0.92, 0.32, 0.28, 0.98)
	var lbl: Label = door.get_node_or_null("HpLabel") as Label
	if lbl:
		lbl.text = "%d / %d" % [int(round(hp)), int(round(mx))]
	var plank: CanvasItem = door.get_node_or_null("Plank") as CanvasItem
	if plank:
		plank.modulate = Color(1, 1, 1, 0.35 + 0.65 * ratio)
	## HP chrome only while the door still holds.
	for chrome_name in ["HpChip", "HpBg", "HpFill", "HpLabel"]:
		var chrome: CanvasItem = door.get_node_or_null(chrome_name) as CanvasItem
		if chrome:
			chrome.visible = not breached


func _home(spec: Dictionary) -> Vector2:
	var gate := str(spec.gate)
	var side := str(spec.side)
	var index := int(spec.index)
	var unit = spec.get("unit", {})
	var is_def_lord := str(spec.get("uid", "")) == "def_lord"
	if typeof(unit) == TYPE_DICTIONARY and str(unit.get("uid", "")) == "def_lord":
		is_def_lord = true
	if is_def_lord:
		return Zones.def_lord_appear(gate)
	if side == "lord" and lord_policy == "rear":
		if Zones.is_tower(gate):
			return Zones.clamp_point(Zones.TOWER_CENTER + Vector2(0, 350), [Zones.TOWER_RECT])
		var front := Zones.lord_appear(gate)
		var back := Vector2.ZERO
		match gate:
			"서문":
				back = Vector2(-380, 0)
			"동문":
				back = Vector2(380, 0)
			"중문":
				## On the road, between the two halves of the engine rows.
				back = Vector2(0, 360)
		return Zones.clamp_point(front + back, [Zones.of(gate).outside])
	if Zones.is_tower(gate):
		return Zones.tower_slot(index)
	if side == "def" and bool(spec.get("support", false)):
		return Zones.tower_slot(index)
	if side == "def":
		return Zones.defender_slot(gate, index)
	if side == "lord":
		return Zones.lord_appear(gate)
	return Zones.attacker_slot(gate, index)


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
