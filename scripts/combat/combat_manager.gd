extends Node2D

## Combat orchestrator: party + hunt/dungeon encounters, wave fill, boss kits, rewards.

const I18n = preload("res://scripts/core/i18n.gd")
const SiegeItemRules := preload("res://scripts/combat/siege_item_rules.gd")

enum Phase { FIGHTING, PAUSED, VICTORY, DEFEAT }

## Party-wide tactics (D3). Auto-combat stays on; these only remint AI priorities.
const STANCE_AGGRESSIVE := "aggressive"
const STANCE_DEFENSIVE := "defensive"
const STANCE_HEAL_FOCUS := "heal_focus"
const STANCE_RETREAT := "retreat"
const STANCE_ORDER := [
	STANCE_AGGRESSIVE,
	STANCE_DEFENSIVE,
	STANCE_HEAL_FOCUS,
	STANCE_RETREAT,
]

const BALANCE_PATH := "res://data/combat/balance_combat.json"
const ENEMIES_PATH := "res://data/combat/enemies.json"

const LORD_SCRIPT := preload("res://scripts/combat/player_lord_actor.gd")
const ALLY_SCRIPT := preload("res://scripts/combat/party_member_actor.gd")
const ENEMY_SCRIPT := preload("res://scripts/combat/enemy_base.gd")
const BOSS_SCRIPT := preload("res://scripts/combat/boss_actor.gd")
const MonsterStatCalculatorScript = preload("res://scripts/combat/monster_stat_calculator.gd")
const LordCommandScript := preload("res://scripts/combat/lord_command.gd")
const BarkDirectorScript := preload("res://scripts/combat/combat_bark_director.gd")

var balance: Dictionary = {}
var enemy_catalog: Dictionary = {}
var last_bomb_burst_count: int = 0
var phase: Phase = Phase.FIGHTING
var _allies: Array = []
var _new_downed: Array = [] ## Members who went down in this battle.
var _enemies: Array = []
var _log_lines: PackedStringArray = PackedStringArray()
var _camera: Camera2D
var _shake_t: float = 0.0
var _shake_amp: float = 0.0
var _hit_stop_t: float = 0.0
var _cam_home: Vector2 = Vector2(640, 360)
## Dungeon vertical mode (empty = hunt / phase test combat). Separate from hunt maze.
var dungeon_id: String = ""
var dungeon_floor: int = 0
var _floor_cleared_reported: bool = false
## Mid/final boss clear: auto-move must not start the next fight.
var _dungeon_boss_hold: bool = false
## Final boss clear: this run is over. Map reset is for the next entry only.
var _dungeon_run_finished: bool = false
## Hunting-ground maze run id (empty = legacy phase test or dungeon).
var hunt_id: String = ""
var _hunt_clear_reported: bool = false
## Special named encounter (vorak_rift / morgana_sanctum) — not maze/dungeon floor.
var special_encounter_id: String = ""
## Linear quest mission (7-tile). Separate from hunt maze / dungeon floors.
var mission_quest_id: String = ""
var _mission_tile_reported: bool = false
## Castle siege boss fight (sequential defenders from world-map castles).
var siege_castle_id: String = ""
var siege_boss_id: String = ""
var _siege_victory_reported: bool = false
var _spawn_queue: Array = []
var _respawn_timer: float = 0.0
var _active_boss: Node = null
var _rewards_granted: bool = false
var _kill_gold: int = 0
var _kill_exp: int = 0
var _kill_items: Dictionary = {}
## Last hunt/mission fight payout. Empty until a fight that shows the summary ends.
var _battle_result: Dictionary = {}
var _battle_result_dismissed: bool = true
var _last_reward_gold: int = 0
var _last_reward_exp: int = 0
var _last_reward_items: Dictionary = {}
var _last_reward_before: Dictionary = {}
## Auto-move countdown after victory (real seconds). <0 = inactive.
var _auto_move_t: float = -1.0
const AUTO_MOVE_DELAY_SEC := 3.0
## Combat playback speed (1 → 2 → 4 → 1). Default 1x. Independent of Engine.time_scale (hit-stop).
var combat_speed: float = 1.0
const HIT_FEEL_PATH := "res://data/combat/hit_feel.json"
var _since_end: float = 0.0 ## Seconds since the fight ended.
var hit_feel: Dictionary = {} ## Strength of every hit reaction, shared by all actors.
const HIT_STOP_MAX_FRAME_SEC := 0.04 ## Under 25 fps hits no longer pause the battle.
var _last_frame_sec: float = 0.0
const COMBAT_SPEED_STEPS := [1.0, 2.0, 4.0]
## Active party stance. Default aggressive per combat plan §3-3.
var party_stance: String = STANCE_AGGRESSIVE
## Party tactic the player picked, and the one in force (balanced while the party cannot use it).
var chosen_tactic: String = PartyTactics.BALANCED
var party_tactic: String = PartyTactics.BALANCED
var tank_met_enemy: bool = false ## tank_push: the others may pass once the tank has met the enemy.
var _tactic_mark: CombatCharacter = null ## The one enemy everyone hits under focus_low.
## Per-ally stance overrides (member_id → stance). Cleared when party stance is applied.
var ally_stances: Dictionary = {}
## Ally selected for personal stance chips.
var selected_ally: Node = null
## Focus-fire target for attack roles. Cleared on death / room travel / clear.
var focus_enemy: Node = null
var _retreat_t: float = 0.0
const FOCUS_PICK_RADIUS := 56.0
const ALLY_PICK_RADIUS := 56.0

@onready var _battlefield: Node2D = $Battlefield
@onready var _ally_root: Node2D = $Battlefield/Allies
@onready var _enemy_root: Node2D = $Battlefield/Enemies
@onready var _ui: CanvasLayer = $UILayer
var _barks: Node = null
var lord_command: Node = null ## Null when the lord is not in this party.


func _ready() -> void:
	balance = _read_json(BALANCE_PATH)
	hit_feel = _read_json(HIT_FEEL_PATH)
	SpriteFactory.warm_hunt_impacts()
	enemy_catalog = _read_json(ENEMIES_PATH)
	dungeon_id = str(get_tree().root.get_meta("dungeon_id", ""))
	dungeon_floor = int(get_tree().root.get_meta("dungeon_floor", 0))
	hunt_id = str(get_tree().root.get_meta("hunt_id", ""))
	special_encounter_id = str(get_tree().root.get_meta("special_encounter_id", ""))
	mission_quest_id = str(get_tree().root.get_meta("mission_quest_id", ""))
	siege_castle_id = str(get_tree().root.get_meta("siege_castle_id", ""))
	siege_boss_id = str(get_tree().root.get_meta("siege_boss_id", ""))
	_ensure_game_state()
	var fresh_hunt_entry := false
	if mission_quest_id != "":
		var mvid := str(get_tree().root.get_meta("mission_village_id", ""))
		if mvid == "":
			mvid = GameState.current_village_town_id()
		GameState.active_mission_quest_id = mission_quest_id
		GameState.active_mission_village_id = mvid
		GameState.ensure_mission_run(mission_quest_id, mvid)
	elif hunt_id != "" and dungeon_id == "" and special_encounter_id == "" and siege_boss_id == "":
		var force_new := bool(get_tree().root.get_meta("hunt_force_new", false))
		# Town→hunt / re-entry always requests entrance spawn (not mid-maze resume).
		var spawn_at_start := bool(get_tree().root.get_meta("hunt_spawn_at_start", true))
		fresh_hunt_entry = spawn_at_start
		GameState.start_hunt_run(hunt_id, force_new, spawn_at_start)
		get_tree().root.set_meta("hunt_force_new", false)
		get_tree().root.set_meta("hunt_spawn_at_start", false)
	_begin_exp_context()
	_build_ground()
	_setup_camera()
	_spawn_party()
	_spawn_enemies()
	_start_lord_command()
	_ui.setup(self)
	_setup_barks()
	if is_siege_combat():
		var cname := str(GameState.get_castle_marker(siege_castle_id).get("name_ko", siege_castle_id))
		var bname := str(GameState.get_boss_def(siege_boss_id).get("name", siege_boss_id))
		log_combat(tr("COMBAT_SIEGE_DEFENDING_BOSS") % I18n.a([cname, bname]))
	elif special_encounter_id != "":
		log_combat(tr("COMBAT_SPECIAL_ENCOUNTER") % I18n.a(special_encounter_id))
	elif is_mission_combat():
		var run := GameState.get_mission_run(mission_quest_id)
		var tile := GameState.mission_current_tile_def(mission_quest_id)
		log_combat(tr("COMBAT_MISSION_START_TILE") % I18n.a([
			str(run.get("quest_id", mission_quest_id)),
			int(run.get("current_tile", 1)),
			int(run.get("tile_count", 7)),
		]))
		if bool(tile.get("cleared", false)):
			phase = Phase.VICTORY
			_clear_living_enemies_quiet()
			_mission_tile_reported = true
			log_combat(tr("COMBAT_SECTION_ALREADY_CLEARED_MOVE_FORWARD"))
	elif dungeon_id != "" and dungeon_floor > 0:
		var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
		var boss := str(fdef.get("boss", ""))
		var tag := tr("COMBAT_MID_BOSS") if boss == "mid" else (tr("COMBAT_FINAL_BOSS") if boss == "final" else tr("COMMON_NORMAL"))
		log_combat(tr("COMBAT_DUNGEON_BATTLE_F") % I18n.a([
			str(GameState.get_dungeon_def(dungeon_id).get("name", dungeon_id)),
			dungeon_floor,
			tag,
		]))
		if GameState.dungeon_is_floor_cleared(dungeon_id, dungeon_floor):
			# Revisit cleared floor: no fight, allow ↑/↓ travel like hunt cleared rooms.
			phase = Phase.VICTORY
			_clear_living_enemies_quiet()
			_floor_cleared_reported = true
			log_combat(tr("COMBAT_FLOOR_ALREADY_CLEARED_GO_UP_OR"))
	elif is_hunt_combat():
		var room := GameState.get_current_hunt_room()
		log_combat(tr("COMBAT_HUNT_START") % I18n.a([
			str(GameState.get_active_hunt_map().get("hunt_name", hunt_id)),
			str(room.get("name", "")),
		]))
		if bool(room.get("cleared", false)):
			# Revisit cleared room: no fight, allow map travel.
			phase = Phase.VICTORY
			_clear_living_enemies_quiet()
			log_combat(tr("COMBAT_ROOM_ALREADY_CLEARED_OPEN_THE_MAP"))
	else:
		log_combat(tr("COMBAT_BATTLE_START_AUTO_BATTLE_PHASE_2"))
	# Map / floor exists now. Start (or confirm) combat BGM after encounter context is ready.
	if AudioManager:
		if is_hunt_combat():
			AudioManager.on_enter_combat(fresh_hunt_entry)
		elif is_dungeon_combat() or special_encounter_id != "" or is_mission_combat() or is_siege_combat():
			AudioManager.on_enter_combat(true)
	set_process(true)


func _setup_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "CombatCamera"
	_camera.enabled = true
	_camera.position = _cam_home
	add_child(_camera)
	_camera.make_current()


func skill_target_rules() -> Dictionary:
	## Any battle with this shows marks, sounds and notes on skill targets (SkillTargetFx, EffectNotes).
	return {"z": CombatFx.HUNT_FX_Z + 30, "sound_gap": 80, "volume": 0.7}


func uses_hunt_hit_feel() -> bool:
	## Actors look for this: skill damage lands on the drawn strike, effects draw above actors.
	return true


func shake_camera(amplitude: float = 3.0, duration: float = 0.12) -> void:
	## Hits come faster at 2x and 4x, so each shake and pause is that much shorter.
	duration /= get_combat_speed()
	_shake_amp = maxf(_shake_amp, amplitude)
	_shake_t = maxf(_shake_t, duration)


func request_hit_stop(duration: float = 0.05) -> void:
	# Local combat slowdown only — never leave Engine.time_scale stuck.
	# The slowdown lasts whole frames. On a slow device one frame outlasts the pause itself,
	# so every hit would hold the battle back instead of adding punch.
	if _last_frame_sec > HIT_STOP_MAX_FRAME_SEC:
		return
	_hit_stop_t = maxf(_hit_stop_t, clampf(duration, 0.02, 0.08) / get_combat_speed())
	Engine.time_scale = 0.15


func _process(delta: float) -> void:
	_last_frame_sec = delta / maxf(Engine.time_scale, 0.01)
	if _hit_stop_t > 0.0:
		_hit_stop_t -= delta / maxf(Engine.time_scale, 0.01)
		if _hit_stop_t <= 0.0:
			Engine.time_scale = 1.0
	if _shake_t > 0.0 and _camera:
		_shake_t -= delta
		var falloff := clampf(_shake_t / 0.12, 0.0, 1.0)
		_camera.position = _cam_home + Vector2(
			randf_range(-_shake_amp, _shake_amp) * falloff,
			randf_range(-_shake_amp, _shake_amp) * falloff * 0.7
		)
		if _shake_t <= 0.0:
			_camera.position = _cam_home
			_shake_amp = 0.0

	if Input.is_action_just_pressed("ui_cancel"):
		toggle_pause()
	# Wave timers follow combat speed; pause freezes via phase gate.
	# Undo hit-stop time_scale so retreat / waves keep wall-clock progress at combat_speed.
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	var cd := real_dt * combat_speed if phase == Phase.FIGHTING else 0.0
	if phase == Phase.FIGHTING:
		_tick_wave_spawns(cd)
		_tick_retreat(cd)
		_tick_summons(cd)
		_check_end_conditions()
	_since_end = _since_end + real_dt if phase == Phase.VICTORY or phase == Phase.DEFEAT else 0.0
	_tick_barks(real_dt)
	_tick_auto_move(real_dt)
	_ui.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.FIGHTING and phase != Phase.PAUSED:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var world := get_global_mouse_position()
			# Enemy focus wins when both are near the click.
			var enemy := pick_enemy_at(world, FOCUS_PICK_RADIUS)
			if enemy != null:
				set_focus_enemy(enemy)
				get_viewport().set_input_as_handled()
				return
			var ally := pick_ally_at(world, ALLY_PICK_RADIUS)
			if ally != null:
				select_ally(ally)
				get_viewport().set_input_as_handled()
				return
			# Empty field click clears ally selection.
			if selected_ally != null:
				clear_selected_ally()
				get_viewport().set_input_as_handled()


func is_combat_active() -> bool:
	return phase == Phase.FIGHTING


func get_combat_speed() -> float:
	return combat_speed if phase == Phase.FIGHTING else 1.0


func cycle_combat_speed() -> float:
	var idx := 0
	for i in range(COMBAT_SPEED_STEPS.size()):
		if is_equal_approx(float(COMBAT_SPEED_STEPS[i]), combat_speed):
			idx = i
			break
	idx = (idx + 1) % COMBAT_SPEED_STEPS.size()
	combat_speed = float(COMBAT_SPEED_STEPS[idx])
	log_combat(tr("COMBAT_BATTLE_SPEED") % int(combat_speed))
	return combat_speed


func get_def_mitigation() -> float:
	return float(balance.get("def_mitigation", 0.5))


func get_opponents(team: int) -> Array:
	# CombatCharacter.Team.ALLY == 0, ENEMY == 1
	if team == 0:
		return _enemies
	return _allies


func get_allies() -> Array:
	return _allies


func get_enemies() -> Array:
	return _enemies


## Hunts, dungeons and missions only. Sieges and guild wars have their own orders.
func uses_party_tactics() -> bool:
	return is_hunt_combat() or is_mission_combat() or is_dungeon_combat()


func get_party_tactic() -> String:
	return party_tactic


func _living_members() -> Array:
	return _allies.filter(func(a): return a != null and is_instance_valid(a) and not a.is_dead and not a.is_summon)


func tactic_kinds() -> Array:
	return _living_members().map(func(a): return PartyTactics.kind(a.job, a.sub_job))


func set_party_tactic(id: String) -> void:
	if not uses_party_tactics() or PartyTactics.block_reason(id, tactic_kinds()) != "":
		return
	chosen_tactic = PartyTactics.valid(id)
	party_tactic = chosen_tactic
	_tactic_mark = null
	log_combat(tr("TACTIC_CHOSEN") % I18n.a(tr(PartyTactics.LABELS[party_tactic])))
	if _ui:
		_ui.refresh()


## Each battle starts with the chosen tactic, if the members for it are there.
func _start_party_tactic() -> void:
	tank_met_enemy = false
	_tactic_mark = null
	party_tactic = PartyTactics.BALANCED
	if uses_party_tactics() and PartyTactics.block_reason(chosen_tactic, tactic_kinds()) == "":
		party_tactic = chosen_tactic


## A tactic ends when the members it needs have fallen.
func _check_party_tactic() -> void:
	if PartyTactics.block_reason(party_tactic, tactic_kinds()) == "":
		return
	log_combat(tr("TACTIC_BROKEN") % I18n.a(tr(PartyTactics.LABELS[party_tactic])))
	party_tactic = PartyTactics.BALANCED


## Someone is back on their feet: the chosen tactic goes on if that was what it lacked.
func _resume_party_tactic() -> void:
	if phase == Phase.FIGHTING and party_tactic != chosen_tactic:
		_start_party_tactic()
		if party_tactic == chosen_tactic:
			log_combat(tr("TACTIC_CHOSEN") % I18n.a(tr(PartyTactics.LABELS[party_tactic])))


## The tank who leads tank_push.
func tactic_tank() -> CombatCharacter:
	for a in _living_members():
		if a.job == "tank":
			return a
	return null


func nearest_foe(at: Vector2, foes: Array = _enemies) -> CombatCharacter:
	var best: CombatCharacter = null
	var best_d := INF
	for f in foes:
		if f == null or not is_instance_valid(f) or f.is_dead:
			continue
		var d := at.distance_squared_to(f.global_position)
		if d < best_d:
			best_d = d
			best = f
	return best


## Whom this ally attacks under the tactic. Null leaves the usual choice.
func tactic_target(who: CombatCharacter, foes: Array) -> CombatCharacter:
	match party_tactic:
		PartyTactics.TANK_PUSH:
			## Everyone fights the enemies around the tank, each the one closest to him.
			var tank := tactic_tank()
			if tank == null:
				return null
			var front := nearest_foe(tank.global_position, foes)
			if who == tank or who.is_ranged_member():
				return front
			var reach := tank.global_position.distance_to(front.global_position) + float(get_tactics_config().get("tank_push", {}).get("front_width", 0.0))
			return nearest_foe(who.global_position, foes.filter(func(f): return tank.global_position.distance_to(f.global_position) <= reach))
		PartyTactics.FIRE_RUN:
			return nearest_foe(who.global_position, foes) if who.is_ranged_member() else null
		PartyTactics.FOCUS_LOW:
			if _tactic_mark == null or not is_instance_valid(_tactic_mark) or _tactic_mark.is_dead:
				_tactic_mark = _weakest_near_party(foes)
			return _tactic_mark
	return null


## The enemy with the least HP among those near the party, so nobody runs across the field.
## Of equals, the closest one.
func _weakest_near_party(foes: Array) -> CombatCharacter:
	var members := _living_members()
	if members.is_empty():
		return null
	var center := Vector2.ZERO
	for a in members:
		center += a.global_position / members.size()
	var first := nearest_foe(center, foes)
	var reach := center.distance_to(first.global_position) + float(get_tactics_config().get("focus_low", {}).get("reach", 0.0))
	var best := first
	for f: CombatCharacter in foes:
		if f.hp < best.hp * 0.99 and center.distance_to(f.global_position) <= reach:
			best = f
	return best


func get_party_stance() -> String:
	return party_stance


func stance_label(stance: String) -> String:
	match stance:
		STANCE_DEFENSIVE:
			return tr("COMMON_DEFEND")
		STANCE_HEAL_FOCUS:
			return tr("COMMON_HEAL_FIRST")
		STANCE_RETREAT:
			return tr("COMMON_RETREAT")
		_:
			return tr("COMMON_ATTACK")


func get_party_stance_label() -> String:
	return stance_label(party_stance)


func _ally_stance_key(ally: Node) -> String:
	if ally == null or not is_instance_valid(ally):
		return ""
	var mid := str(ally.get("member_id"))
	if mid != "":
		return mid
	return "inst_%d" % ally.get_instance_id()


func get_stance_for(ally: Node) -> String:
	## Effective stance for one combatant. Party-wide retreat forces everyone.
	if party_stance == STANCE_RETREAT:
		return STANCE_RETREAT
	var key := _ally_stance_key(ally)
	if key != "" and ally_stances.has(key):
		return str(ally_stances[key])
	return party_stance


func has_ally_stance_override(ally: Node) -> bool:
	if party_stance == STANCE_RETREAT:
		return false
	var key := _ally_stance_key(ally)
	return key != "" and ally_stances.has(key)


func set_ally_stance(ally: Node, stance: String) -> void:
	if phase != Phase.FIGHTING and phase != Phase.PAUSED:
		return
	if ally == null or not is_instance_valid(ally) or not _allies.has(ally):
		return
	if bool(ally.get("is_dead")):
		return
	var next := stance
	if not STANCE_ORDER.has(next):
		next = STANCE_AGGRESSIVE
	# Personal retreat never starts the party withdrawal timer.
	if party_stance == STANCE_RETREAT:
		log_combat(tr("COMBAT_PARTY_RETREATING_STANCES_ARE_LOCKED"))
		return
	var key := _ally_stance_key(ally)
	if key == "":
		return
	ally_stances[key] = next
	select_ally(ally)
	log_combat(tr("COMBAT_PERSONAL_STANCE") % I18n.a([str(ally.get("display_name")), stance_label(next)]))
	if ally.has_method("queue_redraw"):
		ally.queue_redraw()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func clear_ally_stance(ally: Node) -> void:
	var key := _ally_stance_key(ally)
	if key == "" or not ally_stances.has(key):
		return
	ally_stances.erase(key)
	log_combat(tr("COMBAT_PERSONAL_STANCE_CLEARED_FOLLOWS_PARTY") % I18n.a(str(ally.get("display_name"))))
	if ally != null and is_instance_valid(ally) and ally.has_method("queue_redraw"):
		ally.queue_redraw()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func clear_all_ally_stances() -> void:
	if ally_stances.is_empty():
		return
	var keys: Array = ally_stances.keys()
	ally_stances.clear()
	for a in _allies:
		if a != null and is_instance_valid(a) and a.has_method("queue_redraw"):
			a.queue_redraw()
	if keys.size() > 0:
		log_combat(tr("COMBAT_ALL_PERSONAL_STANCES_CLEARED_PARTY_STANCE"))


func select_ally(ally: Node) -> void:
	if ally == null or not is_instance_valid(ally) or not _allies.has(ally):
		return
	if bool(ally.get("is_dead")):
		return
	var prev := selected_ally
	selected_ally = ally
	if prev != null and is_instance_valid(prev) and prev != ally and prev.has_method("queue_redraw"):
		prev.queue_redraw()
	if ally.has_method("queue_redraw"):
		ally.queue_redraw()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func clear_selected_ally() -> void:
	if selected_ally == null:
		return
	var prev := selected_ally
	selected_ally = null
	if prev != null and is_instance_valid(prev) and prev.has_method("queue_redraw"):
		prev.queue_redraw()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func get_selected_ally() -> Node:
	if selected_ally != null and is_instance_valid(selected_ally) and not bool(selected_ally.get("is_dead")):
		return selected_ally
	selected_ally = null
	return null


func is_selected_ally(who: Node) -> bool:
	return get_selected_ally() != null and who == selected_ally


func set_party_stance(stance: String) -> void:
	if phase != Phase.FIGHTING and phase != Phase.PAUSED:
		return
	var next := stance
	if not STANCE_ORDER.has(next):
		next = STANCE_AGGRESSIVE
	# Party bar = apply to everyone: wipe personal overrides.
	clear_all_ally_stances()
	if next == party_stance and next != STANCE_RETREAT:
		if _ui and _ui.has_method("refresh"):
			_ui.refresh()
		return
	party_stance = next
	if party_stance == STANCE_RETREAT:
		var tactics: Dictionary = balance.get("tactics", {})
		_retreat_t = float(tactics.get("retreat_duration", 4.0))
		log_combat(tr("COMBAT_TACTICS_FULL_RETREAT_LEAVING_IN_S") % _retreat_t)
	else:
		_retreat_t = 0.0
		log_combat(tr("COMBAT_TACTICS_PARTY_STANCE") % I18n.a(get_party_stance_label()))
	for a in _allies:
		if a != null and is_instance_valid(a) and a.has_method("queue_redraw"):
			a.queue_redraw()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func get_focus_enemy() -> Node:
	if focus_enemy != null and is_instance_valid(focus_enemy) and not bool(focus_enemy.get("is_dead")):
		return focus_enemy
	return null


func set_focus_enemy(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if bool(enemy.get("is_dead")):
		return
	# Allies only focus living enemies.
	if not _enemies.has(enemy):
		return
	var prev := focus_enemy
	focus_enemy = enemy
	if prev != null and is_instance_valid(prev) and prev != enemy and prev.has_method("queue_redraw"):
		prev.queue_redraw()
	if enemy.has_method("queue_redraw"):
		enemy.queue_redraw()
	var ename := str(enemy.get("display_name"))
	log_combat(tr("COMBAT_FOCUS_FIRE") % I18n.a(ename))
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func clear_focus_enemy() -> void:
	if focus_enemy == null:
		return
	var prev := focus_enemy
	focus_enemy = null
	if prev != null and is_instance_valid(prev) and prev.has_method("queue_redraw"):
		prev.queue_redraw()
	log_combat(tr("COMBAT_FOCUS_FIRE_CLEARED"))
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()


func pick_enemy_at(world_pos: Vector2, radius: float = FOCUS_PICK_RADIUS) -> Node:
	var best: Node = null
	var best_d := radius
	for e in _enemies:
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var d: float = world_pos.distance_to(e.global_position)
		if d <= best_d:
			best_d = d
			best = e
	return best


func pick_ally_at(world_pos: Vector2, radius: float = ALLY_PICK_RADIUS) -> Node:
	var best: Node = null
	var best_d := radius
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.get("is_dead")):
			continue
		var d: float = world_pos.distance_to(a.global_position)
		if d <= best_d:
			best_d = d
			best = a
	return best


func get_retreat_point(actor: Node2D) -> Vector2:
	## Pull allies toward the left field edge (party spawn flank / exit).
	var r := CombatFieldBounds.safe_rect(actor)
	var y := actor.global_position.y if actor != null else r.get_center().y
	return CombatFieldBounds.clamp_point(Vector2(r.position.x + 28.0, y), actor)


func get_tactics_config() -> Dictionary:
	var raw = balance.get("tactics", {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


func is_focus_target(who: Node) -> bool:
	var cur := get_focus_enemy()
	return cur != null and who == cur


func _tick_retreat(cd: float) -> void:
	if party_stance != STANCE_RETREAT:
		return
	if _retreat_t <= 0.0:
		return
	_retreat_t = maxf(0.0, _retreat_t - cd)
	if _retreat_t > 0.0:
		return
	# Retreat completed → defeat / withdrawal payout (plan §7).
	phase = Phase.DEFEAT
	Engine.time_scale = 1.0
	_hit_stop_t = 0.0
	party_stance = STANCE_AGGRESSIVE
	ally_stances.clear()
	selected_ally = null
	focus_enemy = null
	log_combat(tr("COMBAT_RETREAT_COMPLETE"))
	if _barks != null and _barks.has_method("notify_defeat"):
		_barks.notify_defeat()
	_grant_defeat_rewards()


func _reset_tactics_for_encounter() -> void:
	focus_enemy = null
	selected_ally = null
	ally_stances.clear()
	_retreat_t = 0.0
	if party_stance == STANCE_RETREAT:
		party_stance = STANCE_AGGRESSIVE


func get_phase() -> Phase:
	return phase


func get_phase_name() -> String:
	match phase:
		Phase.FIGHTING:
			return "fighting"
		Phase.PAUSED:
			return "paused"
		Phase.VICTORY:
			return "victory"
		Phase.DEFEAT:
			return "defeat"
		_:
			return "unknown"


func get_log_text() -> String:
	var n := mini(8, _log_lines.size())
	var start := _log_lines.size() - n
	var out := ""
	for i in range(start, _log_lines.size()):
		out += _log_lines[i] + "\n"
	return out


func log_combat(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > 40:
		_log_lines = _log_lines.slice(_log_lines.size() - 40)


## Drink one owned consumable. HP goes to the most wounded living ally,
## MP to the ally with the most missing MP, attack buffs to every living ally.
## Does not spend the item when nobody can receive the effect.
## Drink one owned consumable.
## Single-target HP/MP pick the neediest living ally; `heal_party` applies to every
## living ally who can receive that resource. Attack buffs always hit living allies.
## Does not spend the item when nobody can receive the effect.
func use_combat_item(item_id: String) -> Dictionary:
	if GameState == null:
		return {"ok": false, "reason": tr("COMMON_NO_SUCH_ITEM")}
	var item: Dictionary = GameState.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "reason": tr("COMMON_NO_SUCH_ITEM")}
	if GameState.inventory_qty(item_id) <= 0:
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var heal_amt := float(item.get("heal", 0))
	var mp_amt := float(item.get("heal_mp", 0))
	var buff := float(item.get("buff_atk", 0))
	var party := bool(item.get("heal_party", false))
	var party_buff := str(item.get("party_buff", ""))
	var bomb := float(item.get("bomb_damage", 0))
	var summon_role := str(item.get("summon_role", ""))
	if is_siege_combat() and SiegeItemRules.is_blocked(item):
		return {"ok": false, "reason": SiegeItemRules.BLOCKED_MESSAGE}
	var revive_percent := int(item.get("revive_hp_percent", 0))
	if revive_percent > 0:
		return _use_revive_potion(item, revive_percent)
	if heal_amt <= 0.0 and mp_amt <= 0.0 and buff <= 0.0 and party_buff == "" and bomb <= 0.0 and summon_role == "":
		return {"ok": false, "reason": tr("COMBAT_THIS_ITEM_CANT_BE_USED_IN")}
	if party_buff != "" or bomb > 0.0 or summon_role != "":
		if not (is_hunt_combat() or is_mission_combat() or is_dungeon_combat() or is_siege_combat()):
			return {"ok": false, "reason": tr("COMBAT_ONLY_USABLE_IN_HUNTS_DUNGEONS_MISSIONS")}
	if party_buff != "" and _living_party_allies().is_empty():
		return {"ok": false, "reason": tr("COMBAT_NO_ALLY_CAN_RECEIVE_THE_EFFECT")}
	if bomb > 0.0 and _living_enemies().is_empty():
		return {"ok": false, "reason": tr("COMBAT_NO_ENEMY_TO_DAMAGE")}
	if summon_role != "":
		if _living_summon(_summon_kind(item)) != null:
			return {"ok": false, "reason": tr("COMMON_ALREADY_SUMMONED")}
		if phase == Phase.DEFEAT:
			return {"ok": false, "reason": tr("COMBAT_CANT_SUMMON_RIGHT_NOW")}
	var heal_targets: Array = []
	var mp_targets: Array = []
	if heal_amt > 0.0:
		heal_targets = _party_heal_targets() if party else []
		if not party:
			var one := _most_wounded_ally()
			if one != null:
				heal_targets = [one]
		if heal_targets.is_empty():
			return {"ok": false, "reason": tr("COMMON_NO_ALLY_NEEDS_HEALING")}
	if mp_amt > 0.0:
		mp_targets = _party_mp_targets() if party else []
		if not party:
			var one_mp := _lowest_mp_ally()
			if one_mp != null:
				mp_targets = [one_mp]
		if mp_targets.is_empty():
			return {"ok": false, "reason": tr("COMMON_NO_ALLY_NEEDS_MANA")}
	if not GameState.remove_item(item_id, 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var name := str(item.get("name", item_id))
	if not heal_targets.is_empty():
		for tgt in heal_targets:
			if tgt != null and is_instance_valid(tgt) and tgt.has_method("receive_heal"):
				var before: float = tgt.hp
				tgt.receive_heal(heal_amt)
				tgt._note_hp(before)
		if party:
			log_combat(tr("COMBAT_USED_ALL_ALLIES_HP") % I18n.a([name, int(heal_amt)]))
		else:
			log_combat(tr("COMBAT_USED_HP") % I18n.a([name, str(heal_targets[0].display_name), int(heal_amt)]))
	if not mp_targets.is_empty():
		for tgt in mp_targets:
			if tgt != null and is_instance_valid(tgt) and tgt.has_method("receive_mp"):
				var before: float = tgt.mp
				tgt.receive_mp(mp_amt)
				tgt.note_effect("mana", int(round(tgt.mp - before)))
		if party:
			log_combat(tr("COMBAT_USED_ALL_ALLIES_MP") % I18n.a([name, int(mp_amt)]))
		else:
			log_combat(tr("COMBAT_USED_MP") % I18n.a([name, str(mp_targets[0].display_name), int(mp_amt)]))
	if buff > 0.0:
		for a in _allies:
			if a != null and is_instance_valid(a) and not bool(a.is_dead):
				a.atk += buff
				a.note_effect("attack_flat", int(buff))
		log_combat(tr("COMBAT_USED_ATTACK") % I18n.a([name, int(buff)]))
	if party_buff != "":
		_apply_party_item_buff(item)
	if bomb > 0.0:
		_apply_party_bomb(name, bomb)
	if summon_role != "":
		_spawn_item_summon(item)
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()
	return {"ok": true, "reason": ""}


func _party_level_factor() -> float:
	var total := 0
	var n := 0
	if GameState != null:
		for m in GameState.combat_party_members():
			if typeof(m) != TYPE_DICTIONARY:
				continue
			total += int(m.get("level", 1))
			n += 1
	var level := 1 if n <= 0 else int(round(float(total) / float(n)))
	return 1.0 + 0.12 * float(maxi(level, 1) - 1)


func _living_party_allies() -> Array:
	var out: Array = []
	for a in _allies:
		if a != null and is_instance_valid(a) and not bool(a.is_dead) and not bool(a.get("is_summon")):
			out.append(a)
	return out


func _living_enemies() -> Array:
	var out: Array = []
	for e in _enemies:
		if e != null and is_instance_valid(e) and not bool(e.is_dead):
			out.append(e)
	return out


func _summon_kind(item: Dictionary) -> String:
	var kind := str(item.get("summon_kind", ""))
	return kind if kind != "" else str(item.get("id", ""))


func _living_summon(kind: String) -> Node:
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		var live_kind := str(a.get("summon_kind"))
		if live_kind == "":
			live_kind = str(a.get("summon_item_id"))
		if live_kind == kind or str(a.get("summon_item_id")) == kind:
			return a
	return null


func _apply_party_item_buff(item: Dictionary) -> void:
	var kind := str(item.get("party_buff", ""))
	var sec := float(item.get("buff_sec", 10))
	var spec := {}
	match kind:
		"invuln":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0, "invuln": true}
		"atk_x2":
			spec = {"atk_bonus": 1.0, "matk_bonus": 1.0}
		"def_x2":
			spec = {"def_bonus": 1.0, "mdef_bonus": 1.0}
		_:
			return
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		if a.has_method("apply_item_buff"):
			a.apply_item_buff("item_%s" % kind, sec, spec)
	log_combat(tr("COMBAT_USED_WHOLE_PARTY_FOR_S") % I18n.a([str(item.get("name", "")), kind, sec]))


func _apply_party_bomb(item_name: String, base_damage: float) -> void:
	var dmg := base_damage * _party_level_factor()
	var targets: Array = _living_enemies()
	_play_party_bomb_fx(targets)
	var hit := 0
	for e in targets:
		if e == null or not is_instance_valid(e):
			continue
		if e.has_method("start_bomb_flicker"):
			e.start_bomb_flicker(0.95)
		if e.has_method("take_damage"):
			e.take_damage(dmg, null, {"heavy": true})
			hit += 1
	log_combat(tr("COMBAT_USED_HIT_ENEMIES_FOR_DAMAGE") % I18n.a([item_name, hit, int(round(dmg))]))


func bomb_fx_burst_count() -> int:
	var n := 0
	var field := _enemy_root.get_parent() if _enemy_root != null else self
	if field == null:
		return 0
	for child in field.get_children():
		if child.has_meta("bomb_burst"):
			n += 1
	return n


func _play_party_bomb_fx(targets: Array) -> void:
	last_bomb_burst_count = 0
	var spots: Array[Vector2] = []
	for e in targets:
		if e == null or not is_instance_valid(e):
			continue
		var pos: Vector2 = e.global_position + Vector2(randf_range(-10.0, 10.0), -26.0)
		spots.append(pos)
	## Extra blasts so bombs pop across the enemy side even when few foes remain.
	var extras := maxi(3, 6 - spots.size())
	for i in extras:
		if spots.is_empty():
			spots.append(Vector2(760.0 + float(i) * 36.0, 340.0))
		else:
			var anchor: Vector2 = spots[i % spots.size()]
			spots.append(anchor + Vector2(randf_range(-70.0, 70.0), randf_range(-36.0, 28.0)))
	for i in spots.size():
		_queue_bomb_burst(spots[i], float(i) * 0.08)
	shake_camera(5.5, 0.28)


func _queue_bomb_burst(pos: Vector2, delay: float) -> void:
	if delay <= 0.001:
		_spawn_bomb_burst(pos)
		return
	var tree := get_tree()
	if tree == null:
		_spawn_bomb_burst(pos)
		return
	tree.create_timer(delay).timeout.connect(_spawn_bomb_burst.bind(pos))


func _spawn_bomb_burst(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var field: Node = _enemy_root.get_parent() if _enemy_root != null else self
	if field == null:
		return
	var vfx := AnimatedSprite2D.new()
	vfx.name = "BombBurst_%d" % last_bomb_burst_count
	vfx.set_meta("bomb_burst", true)
	vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx.sprite_frames = SpriteFactory.vfx_frames("bomb")
	vfx.centered = true
	vfx.z_index = 60 + CombatFx.HUNT_FX_Z
	vfx.scale = Vector2(1.85, 1.85)
	field.add_child(vfx)
	vfx.global_position = pos
	vfx.play("play")
	vfx.animation_finished.connect(vfx.queue_free)
	last_bomb_burst_count += 1
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_bomb_burst"):
		audio.play_bomb_burst()


func _summon_anchor() -> Vector2:
	for a in _allies:
		if a != null and is_instance_valid(a) and not bool(a.get("is_summon")):
			return a.global_position
	return Vector2(420, 420)


func _add_summon(data: Dictionary, at: Vector2) -> Node:
	var actor: Node = ALLY_SCRIPT.new()
	actor.name = "Summon_%s" % str(data.get("id", "unit"))
	_ally_root.add_child(actor)
	actor.bind_manager(self)
	actor.setup_summon(data, balance)
	actor.global_position = CombatFieldBounds.clamp_point(at, actor)
	actor.died.connect(_on_combatant_died)
	actor.hp_changed.connect(func(_c, _m): _ui.refresh())
	_allies.append(actor)
	return actor


func _spawn_item_summon(item: Dictionary) -> void:
	var factor := _party_level_factor()
	var data := {
		"id": str(item.get("id", "")),
		"summon_item_id": str(item.get("id", "")),
		"summon_kind": _summon_kind(item),
		"name": str(item.get("name", "소환")),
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
	_add_summon(data, _summon_anchor() + Vector2(36.0 + float(_allies.size() % 3) * 28.0, -24.0 - float(_allies.size() % 2) * 20.0))
	var hold := float(data.get("summon_sec", -1.0))
	if hold > 0.0:
		log_combat(tr("COMBAT_SUMMONED_LASTS_S") % I18n.a([str(item.get("name", "")), hold]))
	else:
		log_combat(tr("COMBAT_SUMMONED_STAYS_FOR_THIS_EXPEDITION") % I18n.a(str(item.get("name", ""))))


func spawn_shield_goblin(owner: Node) -> void:
	## Summon shield: one goblin per hit, at most 3 living goblins for that wearer.
	## The goblin exists only for this battle.
	if owner == null or not is_instance_valid(owner) or bool(owner.get("is_dead")):
		return
	if phase == Phase.DEFEAT:
		return
	var owner_id := str(owner.get("member_id"))
	var living := 0
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		if str(a.get("summon_item_id")) == "shield_goblin" and str(a.get_meta("shield_owner", "")) == owner_id:
			living += 1
	if living >= 3:
		return
	var item: Dictionary = GameState.get_item("summon_goblin") if GameState else {}
	var factor := _party_level_factor()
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
	var actor: Node = ALLY_SCRIPT.new()
	actor.name = "Summon_shield_goblin_%d" % _allies.size()
	_ally_root.add_child(actor)
	actor.bind_manager(self)
	actor.setup_summon(data, balance)
	actor.set_meta("shield_owner", owner_id)
	actor.global_position = CombatFieldBounds.clamp_point(owner.global_position + Vector2(28, 16), actor)
	actor.died.connect(_on_combatant_died)
	actor.hp_changed.connect(func(_c, _m):
		if _ui and _ui.has_method("refresh"):
			_ui.refresh()
	)
	_allies.append(actor)
	log_combat(tr("COMBAT_S_SUMMONING_SHIELD_GOBLIN_SUMMONED") % I18n.a(str(owner.get("display_name"))))


func proc_gear_summon(owner: Node, summon_item_id: String, duration: float) -> void:
	## Weapon proc (Demon King blade): one timed summon per wielder. A re-proc while it
	## is alive refreshes its timer instead of adding a second one.
	if owner == null or not is_instance_valid(owner) or bool(owner.get("is_dead")):
		return
	if phase == Phase.DEFEAT or phase == Phase.VICTORY:
		return
	var owner_id := str(owner.get("member_id"))
	var hold := duration if duration > 0.0 else 15.0
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		if a.has_meta("gear_summon_owner") and str(a.get_meta("gear_summon_owner")) == owner_id and str(a.get("summon_item_id")) == summon_item_id:
			a.summon_time_left = hold
			return
	var item: Dictionary = GameState.get_item(summon_item_id) if GameState else {}
	if item.is_empty():
		return
	var factor := _party_level_factor()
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
	var actor: Node = ALLY_SCRIPT.new()
	actor.name = "Summon_gear_%s_%d" % [summon_item_id, _allies.size()]
	_ally_root.add_child(actor)
	actor.bind_manager(self)
	actor.setup_summon(data, balance)
	actor.set_meta("gear_summon_owner", owner_id)
	actor.global_position = CombatFieldBounds.clamp_point(owner.global_position + Vector2(40, -20), actor)
	actor.died.connect(_on_combatant_died)
	actor.hp_changed.connect(func(_c, _m):
		if _ui and _ui.has_method("refresh"):
			_ui.refresh()
	)
	_allies.append(actor)
	log_combat(tr("COMBAT_SUMMONED_LASTS_S") % I18n.a([str(data["name"]), hold]))


func _tick_summons(delta: float) -> void:
	var expired: Array = []
	for a in _allies:
		if a == null or not is_instance_valid(a) or not bool(a.get("is_summon")):
			continue
		if bool(a.is_dead):
			continue
		var left := float(a.get("summon_time_left"))
		if left < 0.0:
			continue
		left -= delta
		a.summon_time_left = left
		if left <= 0.0:
			expired.append(a)
	for a2 in expired:
		log_combat(tr("COMBAT_S_SUMMON_TIME_IS_OVER") % I18n.a(str(a2.display_name)))
		_release_summon(a2)


func _release_summon(who: Node) -> void:
	if who == null or not is_instance_valid(who):
		return
	_allies.erase(who)
	who.queue_free()


func _most_wounded_ally() -> Node:
	var best: Node = null
	var best_ratio := 1.0
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		var mx := float(a.hp_max)
		if mx <= 0.0 or float(a.hp) >= mx:
			continue
		var ratio := float(a.hp) / mx
		if best == null or ratio < best_ratio:
			best = a
			best_ratio = ratio
	return best


func _lowest_mp_ally() -> Node:
	var best: Node = null
	var best_missing := 0.0
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		var mx := float(a.mp_max)
		if mx <= 0.0 or float(a.mp) >= mx:
			continue
		var missing := mx - float(a.mp)
		if best == null or missing > best_missing:
			best = a
			best_missing = missing
	return best


func _party_heal_targets() -> Array:
	var out: Array = []
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		var mx := float(a.hp_max)
		if mx <= 0.0 or float(a.hp) >= mx:
			continue
		out.append(a)
	return out


## Gets the member who fell first back up.
func _use_revive_potion(item: Dictionary, percent: int) -> Dictionary:
	if not _keeps_downed() or phase == Phase.DEFEAT:
		return {"ok": false, "reason": tr("COMBAT_THIS_ITEM_CANT_BE_USED_IN")}
	var fallen := _allies.filter(func(a): return is_instance_valid(a) and a.is_dead and not a.is_summon)
	if fallen.is_empty():
		return {"ok": false, "reason": tr("COMBAT_NO_ONE_IS_DOWN")}
	fallen.sort_custom(func(a, b): return int(a.get_meta("fell_at", 0)) < int(b.get_meta("fell_at", 0)))
	if not GameState.remove_item(str(item.id), 1):
		return {"ok": false, "reason": tr("COMMON_OUT_OF_THAT_ITEM")}
	var who: Node = lord_revive("atk", fallen[0], percent / 100.0)
	if lord_command != null and str(who.job) == "lord":
		lord_command.lord_is_back()
	who.show_skill_target("heal")
	log_combat(tr("COMBAT_USED_REVIVE") % I18n.a([str(item.name), str(who.display_name), int(round(who.hp))]))
	GameState.save_game()
	if _ui and _ui.has_method("refresh"):
		_ui.refresh()
	return {"ok": true, "reason": ""}


func _party_mp_targets() -> Array:
	var out: Array = []
	for a in _allies:
		if a == null or not is_instance_valid(a) or bool(a.is_dead):
			continue
		var mx := float(a.mp_max)
		if mx <= 0.0 or float(a.mp) >= mx:
			continue
		out.append(a)
	return out


func toggle_pause() -> void:
	if phase == Phase.VICTORY or phase == Phase.DEFEAT:
		return
	if phase == Phase.FIGHTING:
		phase = Phase.PAUSED
		Engine.time_scale = 1.0
		_hit_stop_t = 0.0
		# Keep BGM playing while paused — players open tactics UI during pause.
		log_combat(tr("COMMON_PAUSED"))
	elif phase == Phase.PAUSED:
		phase = Phase.FIGHTING
		if AudioManager:
			AudioManager.resume_bgm()
		log_combat(tr("COMBAT_BATTLE_RESUMED"))


func return_to_town() -> void:
	_report_downed()
	Engine.time_scale = 1.0
	_hit_stop_t = 0.0
	var return_castle := siege_castle_id
	get_tree().root.set_meta("special_encounter_id", "")
	get_tree().root.set_meta("dungeon_id", "")
	get_tree().root.set_meta("dungeon_floor", 0)
	get_tree().root.set_meta("mission_quest_id", "")
	get_tree().root.set_meta("mission_village_id", "")
	get_tree().root.set_meta("siege_castle_id", "")
	get_tree().root.set_meta("siege_boss_id", "")
	CombatFieldBounds.use_dungeon_arena = false
	CombatFieldBounds.use_background("")
	# Full leave: always pass local hunt_id so reset works even if active_hunt_id was cleared.
	if hunt_id != "" and GameState and special_encounter_id == "" and mission_quest_id == "" and siege_boss_id == "":
		GameState.leave_hunt_session(hunt_id)
	if GameState and mission_quest_id != "":
		GameState.leave_mission_session()
	var dungeon_return := str(get_tree().root.get_meta("dungeon_return", ""))
	get_tree().root.set_meta("dungeon_return", "")
	get_tree().root.set_meta("lair_id", "")
	if return_castle != "":
		SceneRouter.go_castle(return_castle)
	elif dungeon_return == "world_map":
		SceneRouter.go_world_map()
	else:
		SceneRouter.go_town()


func is_dungeon_combat() -> bool:
	return dungeon_id != "" and dungeon_floor > 0


func dungeon_run_finished() -> bool:
	return _dungeon_run_finished


func dungeon_boss_hold() -> bool:
	return _dungeon_boss_hold


func is_hunt_combat() -> bool:
	return (
		hunt_id != ""
		and dungeon_id == ""
		and special_encounter_id == ""
		and mission_quest_id == ""
		and siege_boss_id == ""
		and not GameState.get_active_hunt_map().is_empty()
	)


func is_mission_combat() -> bool:
	return mission_quest_id != "" and GameState != null and not GameState.get_mission_run(mission_quest_id).is_empty()


func is_special_encounter() -> bool:
	return special_encounter_id != ""


func is_siege_combat() -> bool:
	return siege_castle_id != "" and siege_boss_id != ""


func get_active_boss() -> Node:
	return _active_boss if _active_boss != null and is_instance_valid(_active_boss) else null


func travel_hunt_room(room_id: String) -> void:
	if not is_hunt_combat():
		return
	if phase == Phase.FIGHTING:
		log_combat(tr("COMBAT_YOU_CANT_MOVE_DURING_BATTLE"))
		GameState.emit_message(tr("COMMON_YOU_CAN_MOVE_AFTER_THE_BATTLE"), true)
		return
	if _party_is_down():
		return
	if not GameState.hunt_move_to(room_id):
		return
	_hunt_clear_reported = false
	_reload_room_encounter()


func travel_hunt_direction(dir: String) -> void:
	## Convenience for N/E/S/W pad — still validates via hunt_can_move_to / hunt_move_to.
	if not is_hunt_combat():
		return
	var room := GameState.get_current_hunt_room()
	var cons: Dictionary = room.get("connected_rooms", {})
	var o = cons.get(dir, null)
	if o == null:
		GameState.emit_message(tr("COMBAT_THERE_IS_NO_PATH_THAT_WAY"), true)
		return
	travel_hunt_room(str(o))


## Linear mission: one-way forward after a tile clear. Final tile returns to town.
func travel_mission_forward() -> void:
	if not is_mission_combat():
		return
	if phase == Phase.FIGHTING:
		log_combat(tr("COMBAT_YOU_CANT_ADVANCE_DURING_BATTLE"))
		GameState.emit_message(tr("COMBAT_YOU_CAN_ADVANCE_AFTER_THE_BATTLE"), true)
		return
	var run := GameState.get_mission_run(mission_quest_id)
	var aq := GameState.get_active_quest(mission_quest_id, str(run.get("village_id", "")))
	## After boss clear, quest status is completed and the map is already reset.
	if str(aq.get("status", "")) == "completed":
		log_combat(tr("COMBAT_MISSION_COMPLETE_RETURNING_TO_TOWN"))
		return_to_town()
		return
	var cur := int(run.get("current_tile", 1))
	var max_t := int(run.get("tile_count", 7))
	if cur >= max_t and GameState.mission_is_tile_cleared(mission_quest_id):
		if not bool(run.get("completed", false)):
			GameState.active_mission_quest_id = mission_quest_id
			GameState.active_mission_village_id = str(run.get("village_id", GameState.active_mission_village_id))
			var done: Dictionary = GameState.complete_mission_if_ready()
			_store_mission_complete_result(done)
		log_combat(tr("COMBAT_MISSION_COMPLETE_RETURNING_TO_TOWN"))
		return_to_town()
		return
	GameState.active_mission_quest_id = mission_quest_id
	GameState.active_mission_village_id = str(run.get("village_id", GameState.active_mission_village_id))
	if _party_is_down():
		return
	if not GameState.advance_mission_tile():
		return
	_mission_tile_reported = false
	_reload_mission_tile_encounter()


func _reload_mission_tile_encounter() -> void:
	_clear_living_enemies_quiet()
	_rewards_granted = false
	_kill_gold = 0
	_kill_exp = 0
	_kill_items.clear()
	_battle_result = {}
	_battle_result_dismissed = true
	_auto_move_t = -1.0
	_set_battle_summary_duck(false)
	_active_boss = null
	var run := GameState.get_mission_run(mission_quest_id)
	var tile := GameState.mission_current_tile_def(mission_quest_id)
	log_combat(tr("COMBAT_MISSION_ADVANCE_TILE") % I18n.a([
		int(run.get("current_tile", 1)),
		int(run.get("tile_count", 7)),
		str(tile.get("name", "")),
	]))
	if bool(tile.get("cleared", false)):
		phase = Phase.VICTORY
		_mission_tile_reported = true
		_ui.refresh()
		return
	_prep_allies_for_next_encounter()
	_spawn_enemies()
	phase = Phase.FIGHTING
	if AudioManager:
		AudioManager.on_enter_combat(false)
	_begin_bark_encounter()
	_ui.refresh()


func travel_dungeon_floor(delta: int) -> void:
	if not is_dungeon_combat():
		return
	if phase == Phase.FIGHTING:
		log_combat(tr("COMBAT_YOU_CANT_CHANGE_FLOORS_DURING_BATTLE"))
		GameState.emit_message(tr("COMMON_YOU_CAN_MOVE_AFTER_THE_BATTLE"), true)
		return
	if _dungeon_run_finished:
		log_combat(tr("COMBAT_FINAL_BOSS_DEFEATED_THIS_EXPEDITION_IS"))
		GameState.emit_message(tr("COMBAT_YOU_DEFEATED_THE_FINAL_BOSS_RETURN"), true)
		return
	var target := dungeon_floor + delta
	if delta > 0 and not GameState.dungeon_can_go_next(dungeon_id):
		GameState.emit_message(tr("COMBAT_DEFEAT_EVERY_ENEMY_ON_THIS_FLOOR"), true)
		return
	if _party_is_down():
		return
	if not GameState.dungeon_set_floor(dungeon_id, target):
		return
	dungeon_floor = GameState.dungeon_current_floor(dungeon_id)
	get_tree().root.set_meta("dungeon_floor", dungeon_floor)
	get_tree().root.set_meta("combat_hunt_id", "dungeon_%s_f%d" % [dungeon_id, dungeon_floor])
	_floor_cleared_reported = false
	## Player chose to leave the boss floor. Later normal floors may auto-advance again.
	_dungeon_boss_hold = false
	_reload_dungeon_floor_encounter()


func get_battle_result() -> Dictionary:
	return _battle_result


func is_last_blow_playing() -> bool:
	## The result card waits for this, so it does not cover the last fall.
	return _since_end < float(hit_feel.get("result_delay_sec", 0.0))


func is_battle_result_open() -> bool:
	return (
		(is_hunt_combat() or is_mission_combat() or is_dungeon_combat())
		and not _battle_result_dismissed
		and not _battle_result.is_empty()
	)


func dismiss_battle_result() -> void:
	_battle_result_dismissed = true
	_set_battle_summary_duck(false)


func _set_battle_summary_duck(on: bool) -> void:
	if AudioManager == null or not AudioManager.has_method("set_battle_summary_duck"):
		return
	AudioManager.set_battle_summary_duck(on)


func get_auto_move_countdown() -> float:
	return _auto_move_t


func _tick_auto_move(real_dt: float) -> void:
	if GameState == null or not bool(GameState.auto_move_enabled):
		_auto_move_t = -1.0
		return
	if phase != Phase.VICTORY:
		_auto_move_t = -1.0
		return
	if is_siege_combat() or is_special_encounter():
		_auto_move_t = -1.0
		return
	if not _can_auto_move_now():
		_auto_move_t = -1.0
		return
	if _auto_move_t < 0.0:
		_auto_move_t = AUTO_MOVE_DELAY_SEC
		log_combat(tr("COMBAT_AUTO_MOVE_NEXT_BATTLE_IN_S") % int(AUTO_MOVE_DELAY_SEC))
		return
	_auto_move_t -= real_dt
	if _auto_move_t > 0.0:
		return
	_auto_move_t = -1.0
	## Dismiss summary if still open, then travel.
	if is_battle_result_open():
		dismiss_battle_result()
	_perform_auto_move()


func _can_auto_move_now() -> bool:
	if is_mission_combat():
		var run := GameState.get_mission_run(mission_quest_id)
		var aq := GameState.get_active_quest(mission_quest_id, str(run.get("village_id", "")))
		if str(aq.get("status", "")) == "completed":
			return true
		if GameState.mission_can_advance():
			return true
		var cur := int(run.get("current_tile", 1))
		var max_t := int(run.get("tile_count", 7))
		if cur >= max_t and GameState.mission_is_tile_cleared(mission_quest_id):
			return true
		return false
	if is_dungeon_combat():
		if _dungeon_run_finished or _dungeon_boss_hold:
			return false
		return GameState.dungeon_can_go_next(dungeon_id)
	if is_hunt_combat():
		return GameState.hunt_next_auto_move_room() != ""
	return false


func _perform_auto_move() -> void:
	if not _can_auto_move_now():
		return
	if is_mission_combat():
		log_combat(tr("COMBAT_AUTO_MOVE_MISSION_ADVANCE"))
		travel_mission_forward()
		return
	if is_dungeon_combat():
		log_combat(tr("COMBAT_AUTO_MOVE_NEXT_FLOOR"))
		travel_dungeon_floor(1)
		return
	if is_hunt_combat():
		var next_id := GameState.hunt_next_auto_move_room()
		if next_id == "":
			return
		log_combat(tr("COMBAT_AUTO_MOVE") % I18n.a(next_id))
		travel_hunt_room(next_id)


func _reload_room_encounter() -> void:
	_clear_living_enemies_quiet()
	_rewards_granted = false
	_kill_gold = 0
	_kill_exp = 0
	_kill_items.clear()
	_battle_result = {}
	_battle_result_dismissed = true
	_auto_move_t = -1.0
	_set_battle_summary_duck(false)
	_active_boss = null
	_reset_tactics_for_encounter()
	var room := GameState.get_current_hunt_room()
	log_combat(tr("COMBAT_MOVED_TO") % I18n.a(str(room.get("name", room_id_safe()))))
	if bool(room.get("cleared", false)):
		phase = Phase.VICTORY
		log_combat(tr("COMBAT_CLEARED_ROOM_PICK_ANOTHER_ROOM_ON"))
		# Cleared-room browse: exploration bed is fine (no imminent fight restart).
		if AudioManager:
			AudioManager.on_enter_combat(false)
		_ui.refresh()
		return
	_prep_allies_for_next_encounter()
	_spawn_enemies()
	phase = Phase.FIGHTING
	# Intensity refresh only — AudioManager keeps playback position when mode/track unchanged.
	if AudioManager:
		AudioManager.on_enter_combat(false)
	_begin_bark_encounter()
	_ui.refresh()


func _reload_dungeon_floor_encounter() -> void:
	_clear_living_enemies_quiet()
	_rewards_granted = false
	_kill_gold = 0
	_kill_exp = 0
	_kill_items.clear()
	_battle_result = {}
	_battle_result_dismissed = true
	_auto_move_t = -1.0
	_set_battle_summary_duck(false)
	_active_boss = null
	var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
	log_combat(tr("COMBAT_CHANGED_FLOOR_F") % I18n.a([dungeon_floor, str(fdef.get("name", ""))]))
	if GameState.dungeon_is_floor_cleared(dungeon_id, dungeon_floor):
		phase = Phase.VICTORY
		_floor_cleared_reported = true
		log_combat(tr("COMBAT_CLEARED_FLOOR_YOU_CAN_GO_UP"))
		_ui.refresh()
		return
	_prep_allies_for_next_encounter()
	_spawn_enemies()
	phase = Phase.FIGHTING
	if AudioManager:
		AudioManager.on_enter_combat(false)
	_begin_bark_encounter()
	_ui.refresh()


## A fallen member of an expedition stays down until a lord skill or the infirmary brings it back.
func _keeps_downed() -> bool:
	return GameState != null and (is_hunt_combat() or is_mission_combat() or is_dungeon_combat())


## Nobody is left to fight on. Tells the player why the party cannot move.
func _party_is_down() -> bool:
	if not _living_party_allies().is_empty():
		return false
	GameState.emit_message(tr("GAME_EVERYONE_IS_INJURED"), true)
	return true


func _mark_downed(who: Node) -> void:
	var mid := str(who.get("member_id"))
	if GameState.mark_member_injured(mid, true) and not _new_downed.has(mid):
		_new_downed.append(mid)


## At the end of a battle: who went down in it, and a save.
func _report_downed(reason: String = "") -> void:
	if not _keeps_downed():
		return
	for a in _allies:
		if is_instance_valid(a) and a.is_dead and not a.is_summon:
			_mark_downed(a)
	GameState.report_members_injured(_new_downed, reason)
	if not _new_downed.is_empty():
		log_combat(tr("COMMON_INJURED_TREAT_THEM_AT_THE_INFIRMARY") % _new_downed.size())
	_new_downed.clear()


func _prep_allies_for_next_encounter() -> void:
	# Living allies recover a little for the next fight and lose attack soft-locks. The fallen stay down.
	var kept_allies: Array = []
	for a in _allies:
		if a == null or not is_instance_valid(a):
			continue
		if bool(a.get("is_summon")):
			if bool(a.get("is_dead")) or float(a.hp) <= 0.0:
				a.queue_free()
				continue
			if a.has_method("reset_for_next_encounter"):
				a.reset_for_next_encounter()
			kept_allies.append(a)
			continue
		kept_allies.append(a)
		if bool(a.get("is_dead")) or float(a.hp) <= 0.0:
			continue
		var hp_before: float = float(a.hp)
		if a.has_method("reset_for_next_encounter"):
			a.reset_for_next_encounter()
		a.hp = minf(float(a.hp_max), hp_before + float(a.hp_max) * 0.15)
		if a.has_signal("hp_changed"):
			a.hp_changed.emit(a.hp, a.hp_max)
	_allies = kept_allies
	_start_party_tactic()
	if lord_command != null:
		lord_command.new_battle()


# --- Lord skills (lord_command.gd) ---

func _start_lord_command() -> void:
	if lord_actor("atk") == null:
		return
	lord_command = LordCommandScript.new()
	lord_command.setup(self, "atk", GameState.lord_build(), GameState.lord_level(), true)
	add_child(lord_command)
	lord_command.begin()


func lord_actor(side: String):
	if side == "atk":
		for a in _allies:
			if a != null and is_instance_valid(a) and str(a.job) == "lord" and not a.is_summon:
				return a
	return null


func lord_troop(side: String) -> Array:
	return (_allies if side == "atk" else _enemies).filter(func(f): return f != null and is_instance_valid(f) and not f.is_dead)


func lord_reach(side: String) -> Array:
	return lord_troop(side)


## Foes the lord's skills reach.
func lord_foes(side: String) -> Array:
	return lord_troop("def" if side == "atk" else "atk")


func lord_mates(_side: String) -> Array:
	return _allies.filter(func(a): return str(a.job) != "lord" and not a.is_summon).map(func(a): return a.source_member)


## Fallen members, first to fall first. With a radius, only those near the lord.
func lord_fallen(_side: String, radius: float = INF) -> Array:
	var who = lord_actor("atk")
	var out := _allies.filter(func(a): return is_instance_valid(a) and a.is_dead and not a.is_summon and a != who \
		and (who == null or a.position.distance_to(who.position) <= radius))
	out.sort_custom(func(a, b): return int(a.get_meta("fell_at", 0)) < int(b.get_meta("fell_at", 0)))
	return out


func lord_revive(side: String, entry, frac: float):
	var who = lord_actor(side) if entry is String else entry
	if who != null:
		who.revive(frac)
		if _keeps_downed():
			GameState.clear_member_injured(str(who.member_id))
			_new_downed.erase(str(who.member_id))
		_resume_party_tactic()
	return who


func lord_lost(_side: String) -> void:
	pass ## The others fight on; a wiped party loses by the usual check.


func lord_is_boss(foe) -> bool:
	return foe.get_script() == BOSS_SCRIPT or str(foe.enemy_tier).begins_with("boss")


func lord_can_strike(_lord, _foe, _from_afar: bool) -> bool:
	return true


func lord_heal_mult() -> float:
	return 1.0


## Royal soldiers step out beside the lord, toward the front.
func lord_summon(side: String, data: Dictionary, index: int):
	var who = lord_actor(side)
	if who == null or _ally_root == null:
		return null
	return _add_summon(data, who.global_position + Vector2(46.0 + 10.0 * float(index % 2), (float(index % 3) - 1.0) * 44.0))


func lord_dismiss(who) -> void:
	log_combat(tr("COMBAT_S_SUMMON_TIME_IS_OVER") % I18n.a(str(who.display_name)))
	_release_summon(who)


func lord_step(lord, point: Vector2) -> void:
	lord.position = CombatFieldBounds.clamp_point(point, lord)


func room_id_safe() -> String:
	return str(GameState.get_active_hunt_map().get("current_room_id", ""))


func _clear_living_enemies_quiet() -> void:
	for e in _enemies:
		if e and is_instance_valid(e):
			e.queue_free()
	_enemies.clear()
	_spawn_queue.clear()
	_active_boss = null
	if _ui and _ui.has_method("bind_boss"):
		_ui.bind_boss(null)


func _ensure_game_state() -> void:
	if GameState.members.is_empty():
		GameState.new_game()


func _build_ground() -> void:
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.centered = false
	ground.position = Vector2(0, 0)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var dungeon_bg := "res://assets/backgrounds/dungeon_bg.png"
	var hunt_bg := "res://assets/backgrounds/combat_bg.png"
	var use_dungeon := dungeon_id != "" and dungeon_floor > 0
	CombatFieldBounds.use_dungeon_arena = use_dungeon
	var mission_bg := ""
	if is_mission_combat():
		mission_bg = str(GameState.get_mission_run(mission_quest_id).get("background", ""))
	if is_hunt_combat():
		var own_bg := str(GameState.get_hunt_def(hunt_id).get("background", ""))
		if own_bg != "" and ResourceLoader.exists(own_bg):
			hunt_bg = own_bg
	if mission_bg != "" and ResourceLoader.exists(mission_bg):
		ground.texture = load(mission_bg)
	elif use_dungeon and ResourceLoader.exists(dungeon_bg):
		ground.texture = load(dungeon_bg)
	elif ResourceLoader.exists(hunt_bg):
		ground.texture = load(hunt_bg)
	CombatFieldBounds.use_background("" if ground.texture == null else ground.texture.resource_path)
	_battlefield.add_child(ground)
	_battlefield.move_child(ground, 0)


func _begin_exp_context() -> void:
	if GameState == null:
		return
	if is_mission_combat() or mission_quest_id != "":
		var vid := str(GameState.active_mission_village_id)
		if vid == "":
			vid = GameState.current_village_town_id()
		var aq: Dictionary = GameState.get_active_quest(mission_quest_id, vid)
		var replay := int(aq.get("clear_count", 0)) > 0
		GameState.begin_combat_exp_context("mission", GameState._village_design_band(vid), replay)
	elif is_hunt_combat() or (hunt_id != "" and dungeon_id == "" and special_encounter_id == "" and siege_boss_id == ""):
		GameState.begin_combat_exp_context("hunt", GameState.design_village_for_hunt(hunt_id), false)
	elif dungeon_id != "":
		GameState.begin_combat_exp_context("dungeon", GameState.design_village_for_dungeon(dungeon_id), false)
		GameState.combat_exp_context["dungeon_id"] = dungeon_id
	elif is_siege_combat():
		GameState.begin_combat_exp_context("siege", 1, false)
	elif special_encounter_id != "":
		GameState.begin_combat_exp_context("special", 1, false)
	else:
		GameState.combat_exp_context = {}


## Front slots 1–3 stand toward the enemy; back slots 4–5 stay behind them.
const FORMATION_COMBAT_SLOTS := [
	Vector2(400, 250),
	Vector2(430, 360),
	Vector2(400, 470),
	Vector2(320, 290),
	Vector2(320, 430),
]
const LEGACY_COMBAT_SLOTS := [
	Vector2(220, 280),
	Vector2(180, 360),
	Vector2(260, 420),
	Vector2(160, 220),
	Vector2(300, 340),
]


func _combat_spawn_slots() -> Array:
	## Hunt, mission, and dungeon start in the saved party-formation rows.
	if is_hunt_combat() or is_mission_combat() or is_dungeon_combat():
		return FORMATION_COMBAT_SLOTS
	return LEGACY_COMBAT_SLOTS


func _apply_saved_combat_stances() -> void:
	ally_stances.clear()
	for actor in _allies:
		if actor == null or not is_instance_valid(actor):
			continue
		var mid := str(actor.get("member_id"))
		if mid == "":
			continue
		var stance := str(GameState.member_combat_stance(mid))
		if stance != party_stance:
			ally_stances[mid] = stance


func _spawn_party() -> void:
	GameState.begin_expedition_roster()
	var party: Array = GameState.combat_party_members()
	if party.is_empty():
		party = GameState.members.duplicate()

	var slots: Array = _combat_spawn_slots()
	var saved_slots: Array = []
	if is_hunt_combat() or is_mission_combat() or is_dungeon_combat():
		var formation: Array = GameState.get_guild_party_slots(GameState.expedition_party_id)
		if formation.has(""):
			saved_slots = formation
			for member in party:
				if not formation.has(str(member.get("id", ""))):
					saved_slots = []
					break
	var i := 0
	for m in party:
		if i >= 5:
			break
		var actor: Node
		var job := str(m.get("job", ""))
		if job == "lord":
			actor = LORD_SCRIPT.new()
		else:
			actor = ALLY_SCRIPT.new()
		actor.name = "Ally_%s" % str(m.get("id", i))
		_ally_root.add_child(actor)
		actor.bind_manager(self)
		actor.setup_from_member(m, balance)
		## Design v1.2: equipment modifiers apply after grade/level base stats.
		var eq: Dictionary = GameState.get_equipment_bonuses(m) if GameState else {}
		if not eq.is_empty() and is_instance_valid(actor):
			actor.hp_max += float(eq.get("hp", 0))
			actor.hp = actor.hp_max
			actor.mp_max += float(eq.get("mp", 0))
			actor.mp = actor.mp_max
			actor.atk += float(eq.get("atk", 0))
			actor.matk += float(eq.get("matk", 0))
			actor.defense += float(eq.get("def", 0))
			actor.mdef += float(eq.get("mdef", 0))
			actor.crit_chance += float(eq.get("crit", 0)) / 100.0
		if is_instance_valid(actor) and actor.has_method("apply_gear_effects") and GameState:
			actor.apply_gear_effects(GameState.equipment_effects(m))
		if is_instance_valid(actor) and actor.has_method("commit_base_stats"):
			actor.commit_base_stats()
		if actor.has_method("apply_saved_mp"):
			actor.apply_saved_mp(m)
		var spawn_slot := i
		if not saved_slots.is_empty():
			var saved_index := saved_slots.find(str(m.get("id", "")))
			if saved_index >= 0 and saved_index < slots.size():
				spawn_slot = saved_index
		if actor.has_method("assign_formation"):
			actor.assign_formation(spawn_slot)
		actor.global_position = CombatFieldBounds.clamp_point(slots[spawn_slot], actor)
		actor.died.connect(_on_combatant_died)
		actor.hp_changed.connect(func(_c, _m): _ui.refresh())
		_allies.append(actor)
		i += 1
	_apply_saved_combat_stances()
	chosen_tactic = GameState.party_tactic(GameState.expedition_party_id)
	_start_party_tactic()


func _spawn_enemies() -> void:
	_spawn_queue.clear()
	_respawn_timer = 0.0
	_active_boss = null
	var roster: Array = _resolve_enemy_roster()
	if roster.is_empty():
		return
	var live_cap := _max_live_enemies()
	var initial := mini(roster.size(), live_cap)
	for i in range(initial):
		_spawn_one_enemy(roster[i], i)
	for j in range(initial, roster.size()):
		_spawn_queue.append(roster[j])
	if _ui and _ui.has_method("bind_boss"):
		_ui.bind_boss(get_active_boss())


func _max_live_enemies() -> int:
	var hc: Dictionary = balance.get("hunt_content", {})
	return clampi(int(hc.get("max_live_enemies", 12)), 3, 16)


func _spawn_point_for(data: Dictionary, slot_i: int) -> Vector2:
	## Throne escorts keep a readable triangle around the demon king.
	var eid := str(data.get("id", ""))
	match eid:
		"boss_demon_king":
			return Vector2(930, 250)
		"dk_retainer_tank":
			return Vector2(820, 330)
		"dk_retainer_dps":
			return Vector2(900, 420)
		"dk_retainer_healer":
			return Vector2(1000, 310)
		_:
			return _enemy_slot(slot_i)


func _enemy_slot(i: int) -> Vector2:
	# Keep enemies left of the right HUD (~268px) so sprites are not clipped.
	var slots := [
		Vector2(860, 240),
		Vector2(920, 360),
		Vector2(800, 440),
		Vector2(940, 300),
		Vector2(820, 500),
		Vector2(780, 320),
		Vector2(900, 480),
		Vector2(840, 200),
		Vector2(960, 400),
		Vector2(760, 460),
		Vector2(880, 280),
		Vector2(820, 380),
	]
	var base: Vector2 = slots[i % slots.size()]
	var ring := int(i / slots.size())
	var spread := Vector2((i % 5 - 2) * 16.0, (i % 4 - 1) * 36.0) + Vector2(ring * 12.0, ring * 10.0)
	return base + spread + Vector2(randf_range(-8, 8), randf_range(-5, 5))


func _spawn_one_enemy(data: Dictionary, slot_i: int) -> Node:
	var is_boss := _is_boss_def(data)
	var scaled := data
	if not is_boss:
		scaled = _apply_content_level_bonus(scaled)
	scaled = _apply_hunt_difficulty(scaled)
	var enemy: Node
	if is_boss:
		enemy = BOSS_SCRIPT.new()
		enemy.name = "Boss_%s_%d" % [str(scaled.get("id", "boss")), slot_i]
		_enemy_root.add_child(enemy)
		enemy.bind_manager(self)
		var boss_id := str(scaled.get("boss_id", ""))
		var bdef := GameState.get_boss_def(boss_id) if boss_id != "" else {}
		if bdef.is_empty() and scaled.has("id"):
			bdef = GameState.get_boss_def_by_enemy_id(str(scaled.get("id")))
		if not bdef.is_empty() and enemy.has_method("setup_from_boss"):
			if is_mission_combat() and GameState.has_method("scale_mission_boss_def"):
				var mrun := GameState.get_mission_run(mission_quest_id)
				bdef = GameState.scale_mission_boss_def(bdef, int(mrun.get("level_bonus", 0)))
			elif is_dungeon_combat() and GameState.has_method("scale_dungeon_boss_def"):
				var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
				var boss_bonus := GameState.dungeon_level_bonus(dungeon_id) + int(fdef.get("boss_level_bonus", 0))
				if boss_bonus > 0:
					bdef = GameState.scale_dungeon_boss_def(bdef, boss_bonus)
			elif is_hunt_combat():
				## Same per-level curve as dungeon bosses. No clears, no change.
				bdef = GameState.scale_dungeon_boss_def(bdef, GameState.hunt_level_bonus(hunt_id))
			enemy.setup_from_boss(bdef, scaled)
		else:
			enemy.setup_from_enemy(scaled)
		_active_boss = enemy
	else:
		enemy = ENEMY_SCRIPT.new()
		enemy.name = "Enemy_%s_%d" % [str(scaled.get("id", "mob")), slot_i]
		_enemy_root.add_child(enemy)
		enemy.bind_manager(self)
		enemy.setup_from_enemy(scaled)
	if enemy.has_method("assign_formation"):
		enemy.assign_formation(slot_i % 8)
	enemy.global_position = CombatFieldBounds.clamp_point(_spawn_point_for(scaled, slot_i), enemy)
	enemy.died.connect(_on_combatant_died)
	enemy.hp_changed.connect(func(_c, _m): _ui.refresh())
	_enemies.append(enemy)
	return enemy


func _is_boss_def(data: Dictionary) -> bool:
	var tier := str(data.get("tier", ""))
	if tier.begins_with("boss"):
		return true
	if str(data.get("behavior", "")) == "boss":
		return true
	return str(data.get("boss_id", "")) != ""


func _apply_hunt_difficulty(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	if not is_hunt_combat():
		return out
	var hunt := GameState.get_hunt_def(hunt_id)
	var diff: Dictionary = hunt.get("difficulty", {})
	if diff.is_empty():
		return out
	out["hp"] = float(out.get("hp", 40)) * float(diff.get("hp_mult", 1.0))
	out["atk"] = float(out.get("atk", 8)) * float(diff.get("atk_mult", 1.0))
	out["def"] = float(out.get("def", 2)) * float(diff.get("def_mult", 1.0))
	out["aspd"] = float(out.get("aspd", 1.0)) * float(diff.get("aspd_mult", 1.0))
	out["aggro_range"] = float(out.get("aggro_range", 900)) * float(diff.get("aggro_mult", 1.0))
	out["exp"] = int(round(float(out.get("exp", 10)) * float(diff.get("reward_exp_mult", 1.0))))
	out["gold_min"] = int(round(float(out.get("gold_min", 3)) * float(diff.get("reward_gold_mult", 1.0))))
	out["gold_max"] = int(round(float(out.get("gold_max", 8)) * float(diff.get("reward_gold_mult", 1.0))))
	return out


## Hunt and dungeon trash use the village design level. Each boss clear adds +1.
func _apply_content_level_bonus(data: Dictionary) -> Dictionary:
	if not is_hunt_combat() and not is_dungeon_combat():
		return data
	var bonus := 0
	if is_hunt_combat():
		bonus = GameState.hunt_level_bonus(hunt_id)
	elif is_dungeon_combat():
		var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
		bonus = GameState.dungeon_level_bonus(dungeon_id) + int(fdef.get("level_offset", 0))
	var type_id := str(data.get("design_type", ""))
	var base_lv := int(data.get("design_level", 0))
	if type_id != "" and base_lv > 0:
		var tier := "normal"
		var raw_tier := str(data.get("tier", "normal"))
		if raw_tier == "elite" or str(data.get("id", "")).begins_with("elite_"):
			tier = "elite"
		elif raw_tier == "enhanced":
			tier = "enhanced"
		var cap := GameState.max_member_level() if GameState and GameState.has_method("max_member_level") else 1000
		var level := clampi(base_lv + bonus, 1, cap)
		var row := {
			"id": str(data.get("id", "")),
			"name": str(data.get("name", "")),
			"type": type_id,
			"sprite": str(data.get("sprite", "wolf")),
		}
		var rebuilt: Dictionary = MonsterStatCalculatorScript.build_enemy_def(row, level, tier)
		if not rebuilt.is_empty():
			rebuilt["exp"] = int(data.get("exp", rebuilt.get("exp", maxi(5, level))))
			rebuilt["gold_min"] = int(data.get("gold_min", 3))
			rebuilt["gold_max"] = int(data.get("gold_max", 8))
			rebuilt["aggro_range"] = float(data.get("aggro_range", 900))
			rebuilt["content_level_bonus"] = bonus
			if data.has("boss_id"):
				rebuilt["boss_id"] = data.get("boss_id")
			if data.has("color"):
				rebuilt["color"] = data.get("color")
			rebuilt["tier"] = tier
			return rebuilt
	if bonus <= 0:
		return data
	## Fallback for catalog rows without design_type: apply design per-level deltas.
	var out := data.duplicate(true)
	var b := float(bonus)
	out["hp"] = float(out.get("hp", 40)) * (1.0 + 0.22 * b)
	out["atk"] = float(out.get("atk", 8)) * (1.0 + 0.12 * b)
	if out.has("matk"):
		out["matk"] = float(out.get("matk", 0)) * (1.0 + 0.12 * b)
	out["def"] = float(out.get("def", 2)) + 0.8 * b
	if out.has("mdef"):
		out["mdef"] = float(out.get("mdef", 0)) + 0.8 * b
	out["content_level_bonus"] = bonus
	return out


func _tick_wave_spawns(delta: float) -> void:
	if _spawn_queue.is_empty():
		return
	if _is_boss_only_encounter():
		return
	var live := 0
	for e in _enemies:
		if e and is_instance_valid(e) and not e.is_dead:
			live += 1
	var cap := _max_live_enemies()
	if live >= cap:
		return
	var hunt := GameState.get_hunt_def(hunt_id) if is_hunt_combat() else {}
	var resp: Dictionary = hunt.get("respawn", {})
	var delay := float(resp.get("delay_sec", 3.0))
	if not bool(resp.get("enabled", true)):
		# Still drain queue immediately up to cap without delay when respawn disabled.
		delay = 0.0
	_respawn_timer -= delta
	if _respawn_timer > 0.0:
		return
	while live < cap and not _spawn_queue.is_empty():
		var data: Dictionary = _spawn_queue.pop_front()
		_spawn_one_enemy(data, _enemies.size())
		live += 1
		_respawn_timer = delay
		if delay > 0.0:
			break


func _is_boss_only_encounter() -> bool:
	if get_active_boss() != null:
		return true
	if special_encounter_id != "":
		return true
	if is_siege_combat():
		return true
	if is_mission_combat():
		var mtile := GameState.mission_current_tile_def(mission_quest_id)
		return str(mtile.get("boss_id", "")) != ""
	if is_hunt_combat():
		var room := GameState.get_current_hunt_room()
		return str(room.get("room_type", "")) == "boss"
	if is_dungeon_combat():
		var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
		return str(fdef.get("boss", "")) != ""
	return false


func _boss_enemy_from_def(bdef: Dictionary, tier_tag: String = "boss_special") -> Dictionary:
	if bdef.is_empty():
		return {}
	var data := _enemy_def_by_id(str(bdef.get("enemy_id", "")))
	if data.is_empty():
		data = {
			"id": str(bdef.get("enemy_id", bdef.get("id"))),
			"boss_id": str(bdef.get("id")),
			"name": str(bdef.get("name")),
			"tier": tier_tag,
			"behavior": "boss",
			"hp": bdef.get("hp", 1000),
			"atk": bdef.get("atk", 20),
			"def": bdef.get("def", 8),
			"move": bdef.get("move", 100),
			"aspd": bdef.get("aspd", 1.0),
			"sprite": bdef.get("sprite", "wolf"),
			"color": bdef.get("color", [1, 1, 1, 1]),
		}
	else:
		data["boss_id"] = str(bdef.get("id"))
	return data


func _resolve_enemy_roster() -> Array:
	var list: Array = enemy_catalog.get("enemies", [])
	if list.is_empty():
		return []
	# Castle siege — one regional defender boss.
	if is_siege_combat():
		var sdef := GameState.get_boss_def(siege_boss_id)
		var sdata := _boss_enemy_from_def(sdef, "boss_siege")
		return [sdata] if not sdata.is_empty() else []
	# Special named boss encounter (Vorak / Morgana) — one boss, never a hunt pack.
	if special_encounter_id != "":
		var bdef := GameState.get_boss_for_special_encounter(special_encounter_id)
		var data := _boss_enemy_from_def(bdef, "boss_special")
		return [data] if not data.is_empty() else []
	# Linear quest mission tile encounter (village-scaled level; final tile = village boss).
	if is_mission_combat():
		if GameState.mission_is_tile_cleared(mission_quest_id):
			return []
		var tile := GameState.mission_current_tile_def(mission_quest_id)
		var run := GameState.get_mission_run(mission_quest_id)
		var mlevel := int(tile.get("enemy_level", run.get("enemy_level", 1)))
		var mission_boss_id := str(tile.get("boss_id", ""))
		var ids: Array = tile.get("enemies", [])
		var mout: Array = []
		var replay_bonus := int(run.get("level_bonus", 0))
		var tile_i := int(tile.get("tile", run.get("current_tile", 1)))
		if mission_boss_id != "":
			var mbdef := GameState.get_boss_def(mission_boss_id)
			if GameState.has_method("scale_mission_boss_def"):
				mbdef = GameState.scale_mission_boss_def(mbdef, replay_bonus)
			var mbdata := _boss_enemy_from_def(mbdef, "boss_mission")
			if not mbdata.is_empty():
				mout.append(mbdata)
		var pack_n := ids.size()
		for slot in range(pack_n):
			var eid := str(ids[slot])
			var mtier := "normal"
			if GameState.has_method("mission_replay_mob_tier"):
				mtier = str(GameState.mission_replay_mob_tier(replay_bonus, tile_i, slot, pack_n))
			var data := _mission_enemy_def(eid, mlevel, mtier)
			if data.is_empty():
				data = _mission_enemy_def("slime", mlevel, mtier)
			if not data.is_empty():
				mout.append(data)
		if mout.is_empty() and mission_boss_id == "" and not list.is_empty():
			mout.append(_mission_enemy_def(str(list[0].get("id", "slime")), mlevel))
		return mout
	# Dungeon floor encounter from dungeons.json (vertical progression).
	if dungeon_id != "" and dungeon_floor > 0:
		if GameState.dungeon_is_floor_cleared(dungeon_id, dungeon_floor):
			return []
		var fdef := GameState.get_dungeon_floor_def(dungeon_id, dungeon_floor)
		var ids: Array = fdef.get("enemies", [])
		var out: Array = []
		for eid in ids:
			var data := _enemy_def_by_id(str(eid))
			if not data.is_empty():
				var floor_boss := str(fdef.get("boss_id", ""))
				var is_boss_body := str(data.get("tier", "")).begins_with("boss") or str(data.get("behavior", "")) == "boss" or str(eid).begins_with("boss_")
				# Escorts on a boss floor stay normal enemies.
				if floor_boss != "" and is_boss_body:
					data["boss_id"] = floor_boss
				out.append(data)
		if out.is_empty() and not list.is_empty():
			out.append(list[0])
		return out
	# Hunting maze room encounter from active map room.monsters.
	if is_hunt_combat():
		var room := GameState.get_current_hunt_room()
		if bool(room.get("cleared", false)):
			return []
		var ids: Array = room.get("monsters", [])
		var hout: Array = []
		for eid in ids:
			var data := _enemy_def_by_id(str(eid))
			if data.is_empty():
				continue
			if str(room.get("room_type", "")) == "boss":
				var hunt := GameState.get_hunt_def(hunt_id)
				if str(hunt.get("boss_id", "")) != "":
					data["boss_id"] = str(hunt.get("boss_id"))
			hout.append(data)
		if hout.is_empty() and not list.is_empty():
			hout.append(list[0])
		return hout
	# Legacy phase test: mixed encounter of up to 3 distinct monsters.
	var roster: Array = []
	for id_wanted in ["wolf", "slime", "goblin"]:
		var data := _enemy_def_by_id(id_wanted)
		if not data.is_empty():
			roster.append(data)
	if roster.is_empty():
		roster.append(list[0])
	var count: int = int(balance.get("enemy_count_phase_2_1", 3))
	count = clampi(count, 1, maxi(3, roster.size()))
	var out2: Array = []
	for i in range(count):
		out2.append(roster[i % roster.size()])
	return out2


func _enemy_def_by_id(enemy_id: String) -> Dictionary:
	for e in enemy_catalog.get("enemies", []):
		if str(e.get("id", "")) == enemy_id:
			return (e as Dictionary).duplicate(true)
	return {}


func _mission_enemy_def(enemy_id: String, level: int, tier: String = "normal") -> Dictionary:
	## Rebuild mission mobs at the village/quest enemy_level (design v1.2 formulas).
	var base := _enemy_def_by_id(enemy_id)
	if base.is_empty():
		return {}
	var lvl := maxi(1, level)
	var type_id := str(base.get("design_type", "melee"))
	if type_id == "":
		type_id = "melee"
	var use_tier := tier if tier in ["normal", "enhanced", "elite"] else "normal"
	var row := {
		"id": str(base.get("id", enemy_id)),
		"name": str(base.get("name", enemy_id)),
		"type": type_id,
		"sprite": str(base.get("sprite", "wolf")),
	}
	if use_tier == "enhanced":
		row["name"] = tr("COMBAT_ENHANCED") % I18n.a(str(row["name"]))
	elif use_tier == "elite":
		row["name"] = tr("COMBAT_ELITE") % I18n.a(str(row["name"]))
	var scaled: Dictionary = MonsterStatCalculatorScript.build_enemy_def(row, lvl, use_tier)
	if scaled.is_empty():
		var fallback := base.duplicate(true)
		fallback["design_level"] = lvl
		return fallback
	scaled["exp"] = int(base.get("exp", maxi(5, lvl)))
	scaled["gold_min"] = int(base.get("gold_min", maxi(1, lvl / 4)))
	scaled["gold_max"] = int(base.get("gold_max", maxi(2, lvl / 2)))
	scaled["behavior"] = str(base.get("behavior", scaled.get("behavior", "chase_melee")))
	if base.has("color"):
		scaled["color"] = base.get("color")
	return scaled


func _on_combatant_died(who: Node) -> void:
	if who != null and who == focus_enemy:
		focus_enemy = null
		if who.has_method("queue_redraw"):
			who.queue_redraw()
		log_combat(tr("COMBAT_FOCUS_TARGET_DEFEATED"))
	if who != null and who == selected_ally:
		selected_ally = null
	if who != null:
		var key := _ally_stance_key(who)
		if key != "" and ally_stances.has(key):
			ally_stances.erase(key)
	if who != null and bool(who.get("is_summon")):
		_release_summon(who)
	elif who != null and _allies.has(who) and _keeps_downed():
		_mark_downed(who)
		if phase != Phase.FIGHTING:
			_report_downed() ## The last foe fell during this member's fall.
	elif who != null and who.has_method("setup_from_enemy"):
		_accumulate_kill_rewards(who)
	_check_end_conditions()
	if phase == Phase.FIGHTING:
		_check_party_tactic()
	if who != null and who.has_method("setup_from_enemy") and phase == Phase.FIGHTING:
		if _barks != null and _barks.has_method("notify_enemy_died"):
			_barks.notify_enemy_died(who)
	_ui.refresh()


func _accumulate_kill_rewards(who: Node) -> void:
	# Boss kill rewards granted once via GameState.grant_boss_rewards.
	if who == _active_boss:
		return
	if who.get("boss_id") != null and str(who.get("boss_id")) != "":
		return
	var eid := str(who.member_id)
	var data := _enemy_def_by_id(eid)
	if data.is_empty():
		return
	var gmin := int(data.get("gold_min", 2))
	var gmax := int(data.get("gold_max", maxi(gmin, 4)))
	_kill_gold += randi_range(gmin, gmax)
	var kill_exp := GameState.monster_kill_exp(eid)
	if kill_exp < 0:
		kill_exp = int(data.get("exp", 8))
	_kill_exp += kill_exp
	if is_hunt_combat():
		var hunt := GameState.get_hunt_def(hunt_id)
		var table: Dictionary = hunt.get("reward_table", {})
		if randf() < float(table.get("material_chance", 0.0)):
			var mats: Array = table.get("materials", [])
			if mats.size() > 0:
				var mid := str(mats[randi_range(0, mats.size() - 1)])
				_kill_items[mid] = int(_kill_items.get(mid, 0)) + 1


func _check_end_conditions() -> void:
	if phase != Phase.FIGHTING:
		return
	var enemies_alive := false
	for e in _enemies:
		if e and is_instance_valid(e) and not e.is_dead:
			enemies_alive = true
			break
	if enemies_alive:
		pass
	elif not _spawn_queue.is_empty():
		# Waves remaining — keep fighting.
		return
	else:
		phase = Phase.VICTORY ## The pause of the last blow runs out in _process.
		log_combat(tr("COMBAT_VICTORY_ALL_ENEMIES_DEFEATED"))
		if _barks != null and _barks.has_method("notify_victory"):
			_barks.notify_victory()
		_grant_victory_rewards()
		_on_dungeon_victory()
		_on_hunt_victory()
		_on_mission_victory()
		_on_special_victory()
		_on_siege_victory()
		return
	var allies_alive := false
	for a in _allies:
		if a and not a.is_dead and not bool(a.get("is_summon")):
			allies_alive = true
			break
	if not allies_alive and lord_command != null and lord_command.holds_defeat():
		return
	if not allies_alive:
		phase = Phase.DEFEAT
		Engine.time_scale = 1.0
		_hit_stop_t = 0.0
		log_combat(tr("COMBAT_DEFEAT_THE_WHOLE_PARTY_IS_DOWN"))
		if _barks != null and _barks.has_method("notify_defeat"):
			_barks.notify_defeat()
		_grant_defeat_rewards()


func _grant_victory_rewards() -> void:
	if _rewards_granted:
		return
	_rewards_granted = true
	_settle_party_mp()
	var before := _party_progress_snapshot()
	var gold := 0
	var exp := 0
	var items: Dictionary = {}
	var boss := get_active_boss()
	if boss != null and str(boss.boss_id) != "":
		var summary: Dictionary = GameState.grant_boss_rewards(str(boss.boss_id))
		gold = int(summary.get("gold", 0))
		exp = int(summary.get("exp", 0))
		var raw = summary.get("items", {})
		if typeof(raw) == TYPE_DICTIONARY:
			items = raw
		log_combat(tr("COMBAT_BOSS_REWARD_G_EXP") % [gold, exp])
		for mid in items.keys():
			log_combat(tr("COMBAT_MATERIAL_X") % I18n.a([mid, int(items[mid])]))
	else:
		gold = _kill_gold
		exp = _kill_exp
		items = _kill_items.duplicate()
		if gold > 0:
			GameState.add_gold(gold)
		if exp > 0:
			GameState.grant_party_exp(exp)
		for mid in items.keys():
			GameState.add_item(str(mid), int(items[mid]))
		if gold > 0 or exp > 0:
			log_combat(tr("COMBAT_REWARD_G_EXP") % [gold, exp])
		GameState.save_game()
	_last_reward_gold = gold
	_last_reward_exp = exp
	_last_reward_items = items.duplicate(true)
	_last_reward_before = before.duplicate(true)
	_store_battle_result("victory", gold, exp, items, before)
	_report_downed()


func _grant_defeat_rewards() -> void:
	if _rewards_granted:
		return
	_rewards_granted = true
	_settle_party_mp()
	var before := _party_progress_snapshot()
	var hc: Dictionary = balance.get("hunt_content", {})
	var g := int(round(float(_kill_gold) * float(hc.get("defeat_gold_frac", 0.15))))
	var e := int(round(float(_kill_exp) * float(hc.get("defeat_exp_frac", 0.1))))
	if g > 0:
		GameState.add_gold(g)
	if e > 0:
		GameState.grant_party_exp(e)
	# Items never on defeat (D2).
	if g > 0 or e > 0:
		log_combat(tr("COMBAT_CONSOLATION_REWARD_G_EXP") % [g, e])
	GameState.save_game()
	_last_reward_gold = g
	_last_reward_exp = e
	_last_reward_items = {}
	_last_reward_before = before.duplicate(true)
	_store_battle_result("defeat", g, e, {}, before)
	_apply_wipe_injuries()


func _apply_wipe_injuries() -> void:
	## Only full-party wipe feeds the infirmary. Retreat with survivors does not.
	if GameState == null:
		return
	var ids: Array = []
	var any_alive := false
	for a in _allies:
		if a == null or not is_instance_valid(a):
			continue
		var mid := str(a.member_id)
		if mid == "":
			continue
		if bool(a.is_dead):
			ids.append(mid)
		else:
			any_alive = true
	if any_alive or ids.is_empty():
		return
	## Members down since an earlier battle are not reported again.
	var kind := tr("COMBAT_BATTLE")
	if is_hunt_combat():
		kind = tr("COMMON_HUNT")
	elif is_dungeon_combat():
		kind = tr("COMMON_DUNGEON")
	elif is_mission_combat():
		kind = tr("COMMON_MISSION")
	elif is_siege_combat():
		kind = tr("COMMON_SIEGE")
	if _keeps_downed():
		_report_downed(tr("COMBAT_WIPEOUT") % I18n.a(kind))
		return
	var n: int = GameState.mark_members_injured(ids, tr("COMBAT_WIPEOUT") % I18n.a(kind))
	if n > 0:
		log_combat(tr("COMMON_INJURED_TREAT_THEM_AT_THE_INFIRMARY") % n)


func _settle_party_mp() -> void:
	## Each finished battle returns a fraction of max MP. Cooldowns reset with the next fight.
	if GameState == null:
		return
	var share: float = lord_command.rest_frac() if lord_command != null else SkillCatalog.mp_restore_frac()
	for a in _allies:
		if a == null or not is_instance_valid(a):
			continue
		if not a.has_method("apply_saved_mp"):
			continue
		if bool(a.get("is_summon")):
			continue
		var restored: float = GameState.restore_mp_after_battle(str(a.member_id), float(a.mp), float(a.mp_max), share)
		a.mp = restored
		if a.has_method("clear_skill_cooldowns"):
			a.clear_skill_cooldowns()
	log_combat(tr("COMBAT_MANA_RESTORED_OF_MAX_MP") % int(round(share * 100.0)))


func _party_progress_snapshot() -> Dictionary:
	var out := {}
	if GameState == null:
		return out
	for m in GameState.combat_party_members():
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var mid := str(m.get("id", ""))
		out[mid] = {"level": int(m.get("level", 1)), "exp": int(m.get("exp", 0))}
	return out


func _store_battle_result(outcome: String, gold: int, exp: int, items: Dictionary, before: Dictionary) -> void:
	## Hunt rooms always show a summary. Mission mid-tiles skip it; final clear uses
	## _store_mission_complete_result instead.
	if not is_hunt_combat():
		return
	_battle_result = _build_battle_result_payload(
		outcome, gold, exp, items, before,
		str(GameState.get_active_hunt_map().get("hunt_name", hunt_id)),
		str(GameState.get_current_hunt_room().get("name", "")),
		{}
	)
	_battle_result_dismissed = false
	_set_battle_summary_duck(true)


func _build_battle_result_payload(
	outcome: String,
	gold: int,
	exp: int,
	items: Dictionary,
	before: Dictionary,
	place_name: String,
	room_name: String,
	extra: Dictionary = {}
) -> Dictionary:
	var members: Array = []
	for m in GameState.combat_party_members():
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var mid := str(m.get("id", ""))
		var prev: Dictionary = before.get(mid, {})
		var lv0 := int(prev.get("level", m.get("level", 1)))
		var lv1 := int(m.get("level", lv0))
		members.append({
			"id": mid,
			"name": str(m.get("name", mid)),
			"job": str(m.get("job", "")),
			"level_before": lv0,
			"level_after": lv1,
			"exp": int(m.get("exp", 0)),
			"leveled_up": lv1 > lv0,
		})
	var payload := {
		"outcome": outcome,
		"hunt_name": place_name,
		"room_name": room_name,
		"gold": gold,
		"exp": exp,
		"items": items.duplicate(true),
		"members": members,
	}
	for k in extra.keys():
		payload[k] = extra[k]
	return payload


func _store_mission_complete_result(done: Dictionary) -> void:
	## Mission-clear summary: combat payout + quest gold/reputation.
	if not is_mission_combat():
		return
	if not bool(done.get("ok", false)) or bool(done.get("already", false)):
		return
	var mission_gold := int(done.get("gold", 0))
	var total_gold := _last_reward_gold + mission_gold
	var place := str(done.get("quest_name", mission_quest_id))
	var boss_id := str(done.get("boss_id", ""))
	var boss_name := ""
	if boss_id != "":
		boss_name = str(GameState.get_boss_def(boss_id).get("name", boss_id))
	var room := tr("COMBAT_MISSION_COMPLETE")
	if boss_name != "":
		room = tr("COMBAT_DEFEATED_MISSION_COMPLETE") % I18n.a(boss_name)
	var clears := int(done.get("clear_count", 0))
	var max_c := int(done.get("max_clears", GameState.mission_max_clears()))
	_battle_result = _build_battle_result_payload(
		"victory",
		total_gold,
		_last_reward_exp + int(done.get("completion_exp", 0)),
		_last_reward_items,
		_last_reward_before,
		place,
		room,
		{
			"mission_complete": true,
			"mission_gold": mission_gold,
			"reputation": int(done.get("reputation", 0)),
			"score": int(done.get("score", 0)),
			"clear_count": clears,
			"max_clears": max_c,
			"can_replay": bool(done.get("can_replay", false)),
		}
	)
	_battle_result_dismissed = false
	_set_battle_summary_duck(true)


func _on_dungeon_victory() -> void:
	if _floor_cleared_reported:
		return
	if dungeon_id == "" or dungeon_floor <= 0:
		return
	_floor_cleared_reported = true
	var kills := _enemies.size()
	var cleared_floor := dungeon_floor
	var floor_def: Dictionary = GameState.get_dungeon_floor_def(dungeon_id, cleared_floor)
	var boss_kind := str(floor_def.get("boss", ""))
	var info: Dictionary = GameState.mark_dungeon_floor_cleared(dungeon_id, cleared_floor, kills)
	var dname := str(GameState.get_dungeon_def(dungeon_id).get("name", dungeon_id))
	if bool(info.get("final_reset", false)):
		_dungeon_run_finished = true
		_dungeon_boss_hold = true
		_auto_move_t = -1.0
		_last_reward_exp += int(info.get("completion_exp", 0))
		log_combat(tr("COMMON_FINAL_BOSS_DEFEATED_MAP_RESET_NEXT") % I18n.a([
			dname, int(info.get("level_bonus", 0)),
		]))
		## Progress resets to floor 1 for the next entry. Keep this session on the
		## cleared boss floor so victory does not open the next run.
		if _battle_result.is_empty():
			_battle_result = _build_battle_result_payload(
				"victory",
				_last_reward_gold,
				_last_reward_exp,
				_last_reward_items,
				_last_reward_before,
				dname,
				tr("COMBAT_FINAL_BOSS_DEFEATED_MAP_RESET"),
				{}
			)
		else:
			_battle_result["exp"] = _last_reward_exp
		_patch_battle_result_clear({
			"clear_count": int(info.get("clear_count", 0)),
			"level_bonus": int(info.get("level_bonus", 0)),
			"map_reset": true,
			"content_kind": "dungeon",
		})
	elif boss_kind != "":
		_dungeon_boss_hold = true
		_auto_move_t = -1.0
		log_combat(tr("COMBAT_F_BOSS_DEFEATED_MOVE_TO_THE") % I18n.a([dname, cleared_floor]))
	else:
		log_combat(tr("COMBAT_F_CLEARED_GO_UP_OR_DOWN") % I18n.a([dname, dungeon_floor]))
	## Victory already paid out. Remove defeated bodies so the floor reads as cleared.
	_clear_living_enemies_quiet()
	## Keep current combat bed; next-floor travel refreshes intensity without a hard restart.


func _on_hunt_victory() -> void:
	if _hunt_clear_reported:
		return
	if not is_hunt_combat():
		return
	_hunt_clear_reported = true
	var info: Dictionary = GameState.mark_hunt_room_cleared()
	## Do NOT flip to exploration BGM here — that restarts battle music on the next room.
	## Keep the fight bed; the result card ducks volume until dismiss / next encounter.
	if bool(info.get("goal_boss", false)):
		_last_reward_exp += int(info.get("completion_exp", 0))
		if not _battle_result.is_empty():
			_battle_result["exp"] = _last_reward_exp
			_battle_result["members"] = _build_battle_result_payload(
				"victory", _last_reward_gold, _last_reward_exp, _last_reward_items, _last_reward_before,
				str(_battle_result.get("hunt_name", "")), str(_battle_result.get("room_name", "")), {}
			).get("members", [])
		log_combat(tr("COMBAT_TARGET_BOSS_DEFEATED_MAP_RESET_NEXT") % int(info.get("level_bonus", 0)))
		_patch_battle_result_clear({
			"clear_count": int(info.get("clear_count", 0)),
			"level_bonus": int(info.get("level_bonus", 0)),
			"map_reset": true,
			"content_kind": "hunt",
		})
	else:
		log_combat(tr("COMBAT_ROOM_CLEARED_PICK_A_CONNECTED_ROOM"))


func _patch_battle_result_clear(extra: Dictionary) -> void:
	## Attach clear/reset info onto the already-stored hunt (or open) battle result card.
	if _battle_result.is_empty():
		return
	for k in extra.keys():
		_battle_result[k] = extra[k]
	_battle_result_dismissed = false
	_set_battle_summary_duck(true)


func _on_mission_victory() -> void:
	if _mission_tile_reported:
		return
	if not is_mission_combat():
		return
	_mission_tile_reported = true
	GameState.active_mission_quest_id = mission_quest_id
	var run_pre := GameState.get_mission_run(mission_quest_id)
	GameState.active_mission_village_id = str(run_pre.get("village_id", GameState.active_mission_village_id))
	var tile := GameState.mission_current_tile_def(mission_quest_id)
	var kills := _enemies.size()
	var info: Dictionary = GameState.mark_mission_tile_cleared(kills)
	var run := GameState.get_mission_run(mission_quest_id)
	var cur := int(run.get("current_tile", 1))
	var max_t := int(run.get("tile_count", 7))
	var is_boss_tile := str(tile.get("boss_id", "")) != ""
	if cur >= max_t or is_boss_tile:
		if is_boss_tile:
			var bname := str(GameState.get_boss_def(str(tile.get("boss_id"))).get("name", tile.get("boss_id")))
			log_combat(tr("COMBAT_MISSION_BOSS_DEFEATED_MISSION_CLEAR") % I18n.a(bname))
		else:
			log_combat(tr("COMBAT_FINAL_MISSION_SECTION_CLEARED"))
		GameState.active_mission_quest_id = mission_quest_id
		GameState.active_mission_village_id = str(run.get("village_id", GameState.active_mission_village_id))
		var done: Dictionary = GameState.complete_mission_if_ready()
		_store_mission_complete_result(done)
	else:
		log_combat(tr("COMBAT_MISSION_TILE_CLEARED_MOVE_FORWARD_SCORE") % [
			cur, max_t, int(info.get("score", run.get("score", 0))),
		])
	## Keep combat BGM continuous across mission tile hops (summary ducks only).


func _on_special_victory() -> void:
	if special_encounter_id == "":
		return
	GameState.mark_special_encounter_cleared(special_encounter_id)
	log_combat(tr("COMBAT_SPECIAL_ENCOUNTER_CLEARED") % I18n.a(special_encounter_id))


func _on_siege_victory() -> void:
	if _siege_victory_reported:
		return
	if not is_siege_combat():
		return
	_siege_victory_reported = true
	# grant_boss_rewards already marks bosses_cleared; sync castle ownership if complete.
	var claimed := GameState.sync_castle_ownership_from_bosses(siege_castle_id)
	var bname := str(GameState.get_boss_def(siege_boss_id).get("name", siege_boss_id))
	log_combat(tr("COMBAT_DEFENDING_BOSS_DEFEATED") % I18n.a(bname))
	if claimed and GameState.get_castle_owner(siege_castle_id) == "player":
		var cname := str(GameState.get_castle_marker(siege_castle_id).get("name_ko", siege_castle_id))
		log_combat(tr("COMBAT_CASTLE_CAPTURED") % I18n.a(cname))


func get_bark_director() -> Node:
	return _barks


func _setup_barks() -> void:
	if _barks != null and is_instance_valid(_barks):
		return
	_barks = BarkDirectorScript.new()
	_barks.name = "BarkDirector"
	add_child(_barks)
	_barks.setup(self)
	if phase == Phase.FIGHTING:
		_begin_bark_encounter()


func _begin_bark_encounter() -> void:
	if _barks != null and _barks.has_method("begin_encounter"):
		_barks.begin_encounter()


func _tick_barks(real_dt: float) -> void:
	if _barks == null or not _barks.has_method("tick"):
		return
	var paused := phase == Phase.PAUSED
	_barks.tick(0.0 if paused else real_dt, paused)


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to read %s" % path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
