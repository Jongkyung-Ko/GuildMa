extends SceneTree

## Plays the real game from a new save with a scripted player, and logs how long it takes.
## Every battle runs in its real scene. --fixed-fps 60 makes each frame worth 1/60 s of play,
## so the clock below is play time, however fast the machine gets through it.
##
## godot4 --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://scripts/core/simulate_playthrough.gd
## SIM_SPEED=1|2|4   combat speed button (hunts, missions, dungeons; guild wars stop at 2, sieges at 1)
## SIM_CASTLES=3     castles to take before stopping
## SIM_SEED=1        random seed
## SIM_HOURS=60      give up after this many hours of play
## SIM_OUT=path      result JSON, rewritten after every milestone

const FPS := 60.0
## Assumptions about the person playing. They are not game data.
const TAP_SEC := 1.0 ## One button press, finding the button included.
const LOAD_SEC := 1.5 ## One screen change.
const QUESTS := ["q_exterminate", "q_herb", "q_escort", "q_ruins"]
const FIGHTING := 0
const VICTORY := 2
const DEFEAT := 3

var gs: Node
var router: Node
var Setup
var combat_speed := 1.0
var castles_wanted := 3
var hours_limit := 60.0
var out_path := "user://sim.json"

var _frame0 := 0
var _frames_off := 0 ## Frames spent on background loading that a real device does in LOAD_SEC.
var village := "elderwood"
var town := {} ## village id -> counters
var wars: Array = []
var sieges: Array = []
var tries: Array = []
var recruits: Array = []
var crafts: Array = []
var notes: Array = []
var spent := {} ## activity -> seconds
var content_fails := {}
var seen_reports := {}
var train_goal := 0.0 ## Before a siege: delegated parties below this level train.
var stopped := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	combat_speed = float(_env("SIM_SPEED", "1"))
	castles_wanted = int(_env("SIM_CASTLES", "3"))
	hours_limit = float(_env("SIM_HOURS", "60"))
	out_path = _env("SIM_OUT", out_path)
	await process_frame
	seed(int(_env("SIM_SEED", "1")))
	gs = root.get_node("/root/GameState")
	router = root.get_node("/root/SceneRouter")
	Setup = load("res://scripts/guildwar/guildwar_setup.gd")
	_frame0 = Engine.get_process_frames()
	gs.debug_mode = false
	gs.new_game()
	gs.auto_move_enabled = true
	router.go_town()
	await _load()
	var resume := int(_env("SIM_RESUME", "0"))
	if resume > 0:
		_resume(resume)
	var links: Array = gs.list_village_boss_links().duplicate()
	links.sort_custom(func(a, b): return int(a.design_village) < int(b.design_village))
	var castle := str(links[0].castle_id)
	var taken := 0
	taken = resume
	if resume > 0:
		castle = str(links[resume * 3].castle_id)
	for i in range(resume * 3, links.size()):
		var vid := str(links[i].village_id)
		if i > 0:
			await _win_war(vid)
			if stopped != "":
				break
		await _enter(vid)
		await _standard_route()
		if stopped != "":
			break
		var last_of_castle: bool = i + 1 >= links.size() or str(links[i + 1].castle_id) != castle
		if last_of_castle:
			await _win_siege(castle)
			if stopped != "":
				break
			await _mine_and_craft(castle)
			taken += 1
			_checkpoint(taken)
			if taken >= castles_wanted or i + 1 >= links.size():
				break
			castle = str(links[i + 1].castle_id)
	_save(true)
	print("DONE ", stopped if stopped != "" else "all goals", " at ", _hms(now()))
	quit()


## SIM_RESUME=n goes on from the state kept after the n-th castle.
func _checkpoint(n: int) -> void:
	gs.save_to_slot(1 + n)
	_save()
	var f := FileAccess.open(out_path + ".castle%d" % n, FileAccess.WRITE)
	f.store_string(JSON.stringify({"seen": seen_reports, "fails": content_fails, "village": village, "log": JSON.parse_string(FileAccess.get_file_as_string(out_path))}))
	f.close()


func _resume(n: int) -> void:
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path + ".castle%d" % n))
	gs.load_game(1 + n)
	gs.current_slot = 1
	gs.is_playing = true
	village = str(kept.village)
	root.set_meta("village_town_id", village)
	seen_reports = kept.seen
	content_fails = kept.fails
	var row: Dictionary = kept.log
	town = row.towns
	wars = row.wars
	sieges = row.sieges
	tries = row.tries
	recruits = row.recruits
	crafts = row.crafts
	notes = row.notes
	spent = row.spent
	_frame0 = Engine.get_process_frames() - int(float(row.total_sec) * FPS)


# --- Clock ---

func now() -> float:
	return float(Engine.get_process_frames() - _frame0 - _frames_off) / FPS


func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else fallback


func _hms(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


func _wait(sec: float) -> void:
	for _i in range(int(ceil(sec * FPS))):
		await process_frame


func _tap(n: int = 1) -> void:
	await _wait(TAP_SEC * n)


func _load() -> void:
	await _wait(LOAD_SEC)


func _spend(kind: String, since: float) -> void:
	spent[kind] = float(spent.get(kind, 0.0)) + now() - since


func _say(line: String) -> void:
	print("[%s] %s" % [_hms(now()), line])


# --- Guild ---

func _counters(vid: String) -> Dictionary:
	if not town.has(vid):
		var row := {"arrived": now(), "design": int(gs.get_village_boss_link(vid).design_village), "recruited": 0, "lord_training": 0}
		for kind in QUESTS + ["hunt", "dungeon"]:
			row[kind] = {"tried": 0, "cleared": 0, "wiped": 0, "sec": 0.0}
		for duty in ["hunt", "mission", "dungeon", "train"]:
			row["duty_" + duty] = 0
		town[vid] = row
	return town[vid]


func _avg(rows: Array) -> float:
	var sum := 0.0
	for m in rows:
		sum += float(m.get("level", 1))
	return sum / maxf(1.0, rows.size())


func _party(pid: String) -> Array:
	var out: Array = []
	for mid in gs.get_guild_party(pid):
		out.append(gs.get_member_by_id(str(mid)))
	return out


func _party_cp(pids: Array) -> int:
	var sum := 0
	for pid in pids:
		sum += int(gs.compute_party_combat_power(gs.get_guild_party(str(pid))).get("party_cp", 0))
	return sum


func _top_members(n: int) -> Array:
	var rows: Array = []
	for m in gs.members:
		if str(m.job) != "lord":
			rows.append(m)
	rows.sort_custom(func(a, b): return int(a.level) > int(b.level))
	rows = rows.slice(0, n - 1)
	rows.append(gs.get_member_by_id("m_lord"))
	return rows


func _snapshot(pids: Array) -> Dictionary:
	var lv: Array = []
	var cp := 0
	for m in gs.members:
		lv.append(int(m.level))
		cp += gs.get_member_combat_power_value(m)
	lv.sort()
	var fighters: Array = []
	for pid in pids:
		fighters.append_array(_party(pid))
	return {
		"time": now(), "game_time": gs.time_text(), "lord_level": int(gs.get_member_by_id("m_lord").level),
		"lord_party_level": snappedf(_avg(_party("p1")), 0.1), "lord_party_cp": _party_cp(["p1"]),
		"anchor": gs.guild_level_anchor(), "guild_level_field": gs.guild_level,
		"avg_level": snappedf(_avg(gs.members), 0.1), "min_level": lv[0], "max_level": lv[-1],
		"members": lv.size(), "guild_cp": cp,
		"fighters": fighters.size() if not pids.is_empty() else lv.size(),
		"fighters_level": snappedf(_avg(fighters if not pids.is_empty() else gs.members), 0.1),
		"fighters_cp": _party_cp(pids) if not pids.is_empty() else cp,
		"gold": gs.gold, "reputation": gs.reputation, "mana_stones": gs.mana_stones,
	}


## Infirmary, inn, shop, then hand duties out again. The rest a player does between outings.
func _service() -> void:
	var t := now()
	_read_reports()
	if gs.injured_count() > 0:
		if gs.gold >= gs.heal_all_gold_cost():
			await _tap(3)
			gs.heal_all_injured()
		else:
			for m in gs.list_injured_members():
				if gs.gold >= gs.heal_gold_cost():
					await _tap(2)
					gs.heal_member(str(m.id))
	await _recruit()
	await _shop()
	await _delegate()
	_spend("town", t)


func _read_reports() -> void:
	for r in gs.duty_reports:
		var key := "%s/%s/%s" % [r.id, r.time, r.party_label]
		if seen_reports.has(key):
			continue
		seen_reports[key] = true
		_counters(village)["duty_" + str(r.duty)] += 1


func _recruit() -> void:
	var rows: Array = []
	for adv in gs.inn_adventurers_for_current_village():
		if not bool(adv.get("dismissed", false)) and gs.can_recruit(str(adv.id)):
			rows.append(adv)
	rows.sort_custom(func(a, b): return int(a.level) > int(b.level))
	var visited := false
	for adv in rows:
		## Keep enough to treat a party and pay for one training session.
		if gs.gold < int(adv.contract) + 600:
			continue
		if gs.members.size() >= int(gs.balance.get("max_members", 50)):
			var weak: Dictionary = {}
			for m in gs.members:
				if str(m.job) != "lord" and gs.member_dismiss_block_reason(str(m.id)) == "" \
						and (weak.is_empty() or int(m.level) < int(weak.level)):
					weak = m
			if weak.is_empty() or int(weak.level) + 3 > int(adv.level):
				continue
			await _tap(3)
			gs.dismiss_guild_member(str(weak.id))
		if not visited:
			visited = true
			await _tap(1)
			await _load()
		await _tap(2)
		if gs.recruit_adventurer(adv):
			_counters(village)["recruited"] += 1
			recruits.append({"time": now(), "village": village, "name": adv.name, "job": adv.job, "level": adv.level, "grade": adv.grade, "gold": adv.contract})
			_say("영입 %s Lv.%d (%dG) → %d명" % [adv.name, int(adv.level), int(adv.contract), gs.members.size()])
	if visited:
		await _tap(1)
		await _load()


## Free gear first. Buys for the lord's party only once nobody is left to recruit here.
func _shop() -> void:
	for m in _party("p1"):
		for slot in ["weapon", "armor", "accessory"]:
			var best := ""
			var gain := 0
			for e in gs.inventory_entries_for_slot(slot):
				if gs.available_equip_qty(e.id, e.enhance) <= 0 or gs.equip_level_block_reason(m.id, e.id) != "":
					continue
				var d := int(gs.preview_equip_combat_power(m.id, e.id, e.enhance).get("delta", 0))
				if d > gain:
					gain = d
					best = e.id
			if best != "":
				await _tap(3)
				gs.equip_item(m.id, best)
	for adv in gs.inn_adventurers_for_current_village():
		if gs.can_recruit(str(adv.id)) and gs.members.size() < int(gs.balance.get("max_members", 50)):
			return
	for m in _party("p1"):
		var best := ""
		var rate := 0.0
		for cat in ["weapon", "armor", "accessory"]:
			for it in gs.shop_items_by_category(cat):
				var price := int(it.price)
				if gs.gold < price + 3000 or gs.equip_level_block_reason(m.id, it.id) != "":
					continue
				var d := float(gs.preview_equip_combat_power(m.id, it.id).get("delta", 0))
				if d > 5.0 and d / price > rate:
					rate = d / price
					best = it.id
		if best != "":
			await _tap(5)
			if gs.buy_item(best):
				gs.equip_item(m.id, best)


## The hall's even-split button. Before a siege, every party that lags trains instead.
func _delegate() -> void:
	var idle: Array = []
	for pid in gs.list_guild_party_ids():
		var p: Dictionary = gs._party_by_id(pid)
		if pid != "p1" and str(p.duty_status) != "running" and not gs.is_party_training(pid) and not gs.is_mine_party(pid) \
				and gs.get_guild_party(pid).size() >= 4 and not gs._party_has_injured(gs.get_guild_party(pid)):
			idle.append(pid)
	if gs.unassigned_member_count() > 0:
		await _tap(1)
		gs.assign_unassigned_members_to_parties(false)
	if idle.is_empty():
		return
	if train_goal <= 0.0:
		await _tap(2)
		gs.distribute_party_duties_evenly()
		return
	for pid in idle:
		await _tap(3)
		if _avg(_party(pid)) >= train_goal or not gs.set_party_duty(pid, "train", "training"):
			gs.set_party_duty(pid, "mission", "q_ruins")
		gs.set_party_duty_repeat(pid, true)


## Calls everyone back and lets the game form parties by level.
func _regroup() -> void:
	_read_reports()
	for pid in gs.list_guild_party_ids():
		if str(gs._party_by_id(pid).duty_status) == "running":
			await _tap(1)
			gs.stop_party_duty(pid)
	## Auto setup leaves injured members out, so treat everyone first.
	while gs.injured_count() > 0 and not _over_time():
		if gs.gold >= gs.heal_gold_cost():
			await _tap(1)
			gs.heal_member(str(gs.list_injured_members()[0].id))
		else:
			await _earn()
	for pid in gs.list_guild_party_ids():
		if str(gs._party_by_id(pid).duty_status) == "running":
			gs.stop_party_duty(pid)
	await _tap(2)
	gs.auto_form_all_parties()


func _enter(vid: String) -> void:
	_read_reports() ## Still the town being left.
	village = vid
	await _tap(2)
	router.go_village_town(vid)
	await _load()
	_counters(vid)
	_say("== %s 입장 · 길드 기준 Lv.%d · %d명" % [vid, gs.guild_level_anchor(), gs.members.size()])
	for q in QUESTS:
		await _tap(1)
		gs.accept_quest(q)
	await _tap(1)
	await _regroup()
	await _service()
	_save()


# --- Lord party outings ---

## One hunt, dungeon or mission by the lord's party. True when it was cleared.
func _outing(kind: String) -> bool:
	if _over_time():
		return false
	var row: Dictionary = _counters(village)[kind]
	var link: Dictionary = gs.get_village_boss_link(village)
	var t := now()
	var before := _clears(kind)
	if gs.expedition_gate_reason() != "":
		await _wait(30.0) ## Everyone is down and there is no gold to treat them. Duties may bring some.
		return false
	await _tap(3)
	if kind == "hunt":
		router.go_village_hunt(village)
	elif kind == "dungeon":
		router.go_village_dungeon(village)
	else:
		var aq: Dictionary = gs.get_active_quest(kind, village)
		if str(aq.get("status", "")) == "completed":
			gs.restart_mission(kind, village)
		router.go_mission(kind)
	await _load()
	row.tried += 1
	var cm = current_scene
	if combat_speed > 1.0:
		await _tap(1 if combat_speed < 3.0 else 2)
		if is_instance_valid(cm):
			cm.combat_speed = combat_speed
	var wiped := false
	var where := ""
	while is_instance_valid(cm) and current_scene == cm:
		await process_frame
		if not is_instance_valid(cm) or current_scene != cm:
			break
		if now() - t > 3600.0:
			notes.append("%s %s 1시간 초과로 철수" % [village, kind])
			_say(notes[-1])
			cm.return_to_town()
			break
		if cm.phase == DEFEAT:
			wiped = true
			if kind == "dungeon":
				where = " %d층" % cm.dungeon_floor
			elif kind != "hunt":
				where = " %d칸" % int(gs.get_mission_run(kind, village).get("current_tile", 0))
			await _wait(1.5)
			await _tap(2)
			cm.return_to_town()
			break
		if cm.phase != VICTORY:
			continue
		if kind == "hunt" and bool(gs.hunt_progress.get(str(link.hunt_id), {}).get("pending_map_reset", false)):
			await _wait(1.5)
			await _tap(2)
			cm.return_to_town()
			break
		if kind == "dungeon" and cm._dungeon_boss_hold:
			await _wait(1.0)
			await _tap(1)
			if cm._dungeon_run_finished:
				await _tap(1)
				cm.return_to_town()
				break
			cm.travel_dungeon_floor(1)
	await _load()
	var ok := _clears(kind) > before
	row.sec += now() - t
	if ok:
		row.cleared += 1
	if wiped:
		row.wiped += 1
	_spend("hunt" if kind == "hunt" else ("dungeon" if kind == "dungeon" else "mission"), t)
	_say("%s %s %s %s · 군주팀 평균 Lv.%.1f · %dG · 명성 %d" % [village, kind, "성공" if ok else "실패" + where, _hms(now() - t), _avg(_party("p1")), gs.gold, gs.reputation])
	await _service()
	if wiped and gs.mine_workers.is_empty() and _bench_is_stronger():
		await _regroup()
		await _delegate()
		_say("재편성 → 군주팀 평균 Lv.%.1f" % _avg(_party("p1")))
	return ok


## Would auto setup put clearly better members in the lord's party?
func _bench_is_stronger() -> bool:
	return _avg(_top_members(5)) >= _avg(_party("p1")) + 1.5


func _clears(kind: String) -> int:
	var link: Dictionary = gs.get_village_boss_link(village)
	if kind == "hunt":
		return int(gs.hunt_progress.get(str(link.hunt_id), {}).get("clear_count", 0))
	if kind == "dungeon":
		return int(gs.ensure_dungeon_progress(str(link.dungeon_id)).get("clear_count", 0))
	return gs.mission_clear_count(kind, village)


## Training ground for the lord's own party. The player waits in town meanwhile.
func _train() -> bool:
	if gs.gold < gs.party_training_cost("p1") + 200 or gs._party_has_injured(gs.get_guild_party("p1")):
		return false
	var t := now()
	await _tap(3)
	if not gs.start_party_training("p1"):
		return false
	while gs.is_party_training("p1"):
		await process_frame
	_counters(village)["lord_training"] += 1
	_spend("train", t)
	await _service()
	return true


## Money when even training is out of reach: the easiest outing that pays.
func _earn() -> void:
	for q in QUESTS:
		if gs.mission_clear_count(q, village) < gs.mission_max_clears() and int(content_fails.get(village + q, 0)) < 3:
			if not await _outing(q):
				content_fails[village + q] = int(content_fails.get(village + q, 0)) + 1
			return
	await _outing("hunt")


## Leveling_Balance §4.1: extermination, hunt, then dungeon, herbs, escort and ruins once each.
func _standard_route() -> void:
	for kind in ["q_exterminate", "hunt", "q_herb", "q_escort", "q_ruins", "dungeon"]:
		var fails := 0
		while not await _outing(kind):
			if _over_time():
				return
			fails += 1
			if fails >= 12:
				notes.append("%s %s: 12회 실패로 건너뜀" % [village, kind])
				_say(notes[-1])
				break
			for _i in range(mini(fails, 3)):
				if not await _train():
					await _earn()
	_save()


## One step of growth: outings while they still pay full EXP, training after that.
var _turn := 0
func _grow() -> void:
	var band := int(gs.leveling_village(int(_counters(village).design)).get("band_max", 12))
	if _avg(_party("p1")) >= band and await _train():
		return
	_turn += 1
	var kinds: Array = ["hunt", "dungeon"]
	for q in QUESTS:
		if gs.mission_clear_count(q, village) < gs.mission_max_clears():
			kinds.append(q)
	var kind: String = kinds[_turn % kinds.size()]
	if not await _outing(kind):
		if not await _train():
			await _earn()


func _over_time() -> bool:
	if stopped == "" and now() > hours_limit * 3600.0:
		stopped = "플레이 %.0f시간 제한" % hours_limit
	return stopped != ""


# --- Guild war ---

func _win_war(vid: String) -> void:
	var enemy := int(Setup.opponent_level(gs, vid))
	var need := float(enemy)
	var losses := 0
	var wait_from := now()
	while true:
		while _avg(_top_members(15)) < need:
			await _grow()
			if _over_time():
				return
		await _regroup()
		var t := now()
		var picks: Array = ["p1"]
		var others: Array = []
		for pid in gs.list_guild_party_ids():
			if pid != "p1" and gs.get_guild_party(pid).size() > 0 and not gs.is_mine_party(pid):
				others.append(pid)
		others.sort_custom(func(a, b): return _party_cp([a]) > _party_cp([b]))
		picks.append_array(others.slice(0, 2))
		var snap := _snapshot(picks)
		var res: Dictionary = await _fight_war(vid, picks)
		_spend("guildwar", t)
		snap.merge({"village": vid, "design": int(gs.get_village_boss_link(vid).design_village), "enemy_level": enemy, "enemy_cp": _enemy_cp(vid), "outcome": res.outcome, "reason": res.reason, "battle_sec": res.sec, "fallen": res.fallen, "end": now()})
		tries.append(snap.duplicate())
		_say("길드전 %s Lv.%d: %s (%s) %s · 참전 평균 Lv.%.1f CP %d vs %d" % [vid, enemy, res.outcome, res.reason, _hms(res.sec), snap.fighters_level, snap.fighters_cp, snap.enemy_cp])
		if res.outcome == "victory":
			snap["losses"] = losses
			snap["prep_sec"] = t - wait_from
			wars.append(snap)
			_save()
			return
		losses += 1
		need = maxf(need, float(snap.fighters_level)) + 1.0
		await _service()
		_save()


func _enemy_cp(vid: String) -> int:
	var sum := 0
	for p in Setup.opponent_parties(gs, vid):
		for m in p.members:
			sum += gs.get_member_combat_power_value(m)
	return sum


func _fight_war(vid: String, picks: Array) -> Dictionary:
	await _tap(1)
	router.go_world_map()
	await _load()
	await _tap(2)
	var f0 := Engine.get_process_frames()
	gs.is_playing = false
	router.go_guildwar(vid)
	await process_frame
	await process_frame
	var sc = current_scene
	sc.picked = picks.duplicate()
	sc._refresh_setup()
	await sc.start_battle()
	_frames_off += Engine.get_process_frames() - f0
	gs.is_playing = true
	await _load()
	await _tap(picks.size())
	var f = sc.field
	if f == null:
		return {"outcome": "blocked", "reason": str(sc._hint.text), "sec": 0.0, "fallen": 0}
	if combat_speed > 1.0:
		f.speed = 2.0
	var t := now()
	var last := -10.0
	while f.outcome == "" and now() - t < 1800.0:
		await process_frame
		if now() - last >= 1.0:
			last = now()
			_command_war(f)
	if f.outcome == "":
		f.rout("atk")
	var sec := now() - t
	var fallen: int = f.fallen_ids("atk").size()
	var out := {"outcome": f.outcome, "reason": f.outcome_reason, "sec": sec, "fallen": fallen}
	await _wait(2.0)
	await _tap(1)
	router.go_town()
	await _load()
	return out


## Same plain commander as validate_guildwar: tired party out, fittest in, press when ahead.
func _command_war(f) -> void:
	for who in f.living("atk"):
		if not who.is_summon and who.hp_ratio() < 0.35 and gs.inventory_qty("potion_hp_s") > 0:
			f.use_item("potion_hp_s", who)
			break
	if f.living("atk").size() >= f.living("def").size() + 4:
		if f.orders.atk.has("rear") or f.orders.atk.has("support"):
			f.order_all_front("atk")
		return
	var best := 0
	for p in range(f.orders.atk.size()):
		if f.party_hp("atk", p) > f.party_hp("atk", best):
			best = p
	for p in range(f.orders.atk.size()):
		if f.living("atk", p).is_empty():
			continue
		if f.order_of("atk", p) == "front" and p != best and f.party_hp("atk", p) < 0.6:
			f.give_order("atk", best, "front")
			f.give_order("atk", p, "rear")
		elif f.order_of("atk", p) == "rear" and f.party_hp("atk", p) > 0.85:
			f.give_order("atk", p, "support")


# --- Siege ---

func _win_siege(castle: String) -> void:
	var guild: Dictionary = gs.get_occupying_guild(castle)
	var level := float(guild.level_max)
	var floor_level := float(guild.level_min)
	var losses := 0
	var from := now()
	while true:
		train_goal = floor_level
		while float(gs.guild_level_anchor()) < level or _avg(gs.members) < floor_level:
			await _grow()
			if _over_time():
				return
		await _regroup()
		var t := now()
		var snap := _snapshot([])
		snap["enemy_cp"] = gs.castle_guild_total_cp(castle)
		var res: Dictionary = await _fight_siege(castle)
		_spend("siege", t)
		snap.merge({"castle": castle, "name": str(gs.get_castle_marker(castle).get("name_ko", castle)), "enemy_level": int(guild.level_max), "outcome": res.outcome, "reason": res.reason, "battle_sec": res.sec, "fallen": res.fallen, "tower": res.tower, "end": now()})
		tries.append(snap.duplicate())
		_say("공성전 %s: %s (%s) %s · 평균 Lv.%.1f 길드 CP %d vs %d · 탑 %d%%" % [castle, res.outcome, res.reason, _hms(res.sec), snap.avg_level, snap.guild_cp, snap.enemy_cp, int(res.tower * 100)])
		if res.outcome == "win":
			train_goal = 0.0
			snap["losses"] = losses
			snap["prep_sec"] = t - from
			sieges.append(snap)
			_save()
			return
		losses += 1
		level = maxf(level, float(gs.guild_level_anchor())) + 1.0
		floor_level = maxf(floor_level, float(snap.avg_level)) + 1.0
		await _service()
		_save()


func _fight_siege(castle: String) -> Dictionary:
	await _tap(1)
	router.go_world_map()
	await _load()
	await _tap(2)
	router.go_siege(castle, village)
	await _load()
	var sc = current_scene
	var b = sc._battle
	var f = sc._field
	await _tap(1)
	b.auto_deploy()
	f.sync()
	for id in sc._side_panels.buffs:
		await _tap(1)
		sc._side_panels._on_buff_clicked(id)
	await _tap(1)
	sc._begin_combat()
	var t := now()
	var last := -10.0
	var at_tower := false
	while str(b.outcome) == "" and now() - t < 660.0:
		await process_frame
		if now() - last < 1.0:
			continue
		last = now()
		if b.any_gate_breached() and not at_tower:
			at_tower = true
			sc._move_lord(b.TOWER)
			continue
		var acted := false
		for sid in b.incapacitated.keys():
			if b.can_replace_incapacitated(str(sid)):
				sc._on_replace_member(str(sid))
				acted = true
				break
		if acted:
			continue
		for iid in gs.siege_catalog_ids():
			if gs.inventory_qty(str(iid)) > 0 and bool(sc._use_siege_item(str(iid)).get("ok", false)):
				break
	var sec := now() - t
	var out := {"outcome": str(b.outcome), "reason": str(b.outcome_reason), "sec": sec, "fallen": b.incapacitated.size(), "tower": float(b.tower_hp) / float(b.TOWER_HP_MAX)}
	await _wait(2.0)
	await _tap(2)
	sc._leave_to_map()
	await _load()
	await _tap(2)
	router.go_town()
	await _load()
	return out


# --- Castle mine and workshop ---

func _mine_and_craft(castle: String) -> void:
	var from := now()
	router.go_castle_town(castle)
	await _load()
	_read_reports()
	await _regroup()
	await _tap(1)
	for pid in gs.list_guild_party_ids():
		if pid != "p1" and gs.get_guild_party(pid).size() > 0:
			await _tap(1)
			gs.toggle_mine_party(pid, castle)
	_say("%s 광산에 %d개 파티 투입" % [castle, gs.mine_parties_at(castle).size()])
	await _tap(1)
	router.go_town()
	await _load()
	## The lord's party keeps working while the others dig.
	while gs.castle_mine_remaining(castle) > 0 and stopped == "":
		await _earn_or_train()
		_over_time()
	var dug := now()
	router.go_castle_town(castle)
	await _load()
	for pid in gs.mine_parties_at(castle):
		await _tap(1)
	_recall_miners(castle)
	if not gs.mine_parties_at(castle).is_empty():
		notes.append("%s 광산 소환 실패" % castle)
		_say(notes[-1])
	await _tap(2)
	for id in ["ring_berserk", "staff_red", "sword_heaven", "shield_summon", "cloak_charm", "potion_grade_up", "potion_grade_up"]:
		for row in gs.workshop_recipes():
			if str(row.id) == id and gs.mana_stones >= int(row.cost):
				await _tap(2)
				if gs.craft_workshop_item(id):
					crafts.append({"time": now(), "castle": castle, "id": id, "name": gs.get_item(id).name, "cost": row.cost})
					await _wear(id)
	_say("%s 마석 채굴 %s, 제작 %d개" % [castle, _hms(dug - from), crafts.size()])
	for row in sieges:
		if row.castle == castle:
			row["mine_sec"] = dug - from
			row["craft_done"] = now()
	await _tap(2)
	gs.collect_castle_tax(castle)
	router.go_town()
	await _load()
	await _service()
	_save()


## GameState.toggle_mine_party cannot recall anyone: _sync_mine_workers reads the old worker
## list and sends the party straight back, for good. Empty the rows here so the run can go on.
func _recall_miners(castle: String) -> void:
	gs.castle_mine[castle]["parties"] = []
	gs.mine_workers = []
	gs._sync_mine_workers()


func _earn_or_train() -> void:
	if _avg(_party("p1")) >= int(gs.leveling_village(int(_counters(village).design)).get("band_max", 12)) and await _train():
		return
	await _earn()


func _wear(id: String) -> void:
	var item: Dictionary = gs.get_item(id)
	if id == "potion_grade_up":
		for m in _party("p1"):
			if str(m.job) != "lord" and str(m.grade) != "S":
				await _tap(2)
				gs.use_warehouse_item(str(m.id), id)
				return
		return
	var jobs: Array = {"ring_berserk": ["lord", "tank"], "staff_red": ["mage"], "sword_heaven": ["dps"], "shield_summon": ["tank"], "cloak_charm": ["lord", "tank", "dps"]}[id]
	for job in jobs:
		for m in _party("p1") + gs.members:
			if str(m.job) != job:
				continue
			var worn = m.equipment.get(item.slot, "")
			var old: Dictionary = gs.get_item(str(worn.get("id", "")) if typeof(worn) == TYPE_DICTIONARY else str(worn))
			if not old.is_empty() and old.get("shop", true) == false:
				continue
			await _tap(2)
			gs.equip_item(str(m.id), id)
			return


# --- Result ---

func _save(done: bool = false) -> void:
	_read_reports()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"done": done, "stopped": stopped, "speed": combat_speed, "total_sec": now(), "tap_sec": TAP_SEC, "load_sec": LOAD_SEC,
		"spent": spent, "towns": town, "wars": wars, "sieges": sieges, "tries": tries, "recruits": recruits,
		"crafts": crafts, "notes": notes, "final": _snapshot([]),
	}, "\t"))
	f.close()
