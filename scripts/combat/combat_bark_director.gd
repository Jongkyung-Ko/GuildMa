class_name CombatBarkDirector
extends Node

## Picks job-flavored call-and-response lines and shows speech bubbles in combat.

const DATA_PATH := "res://data/combat/combat_barks.json"
const SpeechBubbleScript := preload("res://scripts/combat/speech_bubble.gd")
const MAX_VISIBLE := 2

const PRIORITY := {
	"defeat": 0,
	"low_hp": 1,
	"pressure": 2,
	"near_death": 3,
	"enemy_killed": 4,
	"encounter_start": 5,
	"victory": 6,
	"skill_shout": 20,
}

var _manager: Node = null
var _data: Dictionary = {}
var _bubbles: Array = []
var _pending_reply: Dictionary = {}
var _reply_wait: float = -1.0
var _active_situation: String = ""
var _active_priority: int = 99
var _start_delay: float = -1.0
var _kill_cd: float = 0.0
var _kill_count: int = 0
var _near_death_done: bool = false
var _pressure_done: bool = false
var _victory_done: bool = false
var _defeat_done: bool = false
var _low_hp_spoken: Dictionary = {}
var _encounter_live: bool = false
var _skill_cd: Dictionary = {}
var _skill_global_cd: float = 0.0
var _last_skill_line: Dictionary = {}


func setup(manager: Node) -> void:
	_manager = manager
	_data = _read_json(DATA_PATH)
	set_process(false)


func begin_encounter() -> void:
	clear_all()
	_low_hp_spoken.clear()
	_near_death_done = false
	_pressure_done = false
	_victory_done = false
	_defeat_done = false
	_kill_cd = 0.0
	_kill_count = 0
	_skill_cd.clear()
	_skill_global_cd = 0.0
	_last_skill_line.clear()
	_encounter_live = true
	_start_delay = float(_data.get("start_delay_sec", 0.55))


func notify_enemy_died(_enemy: Node) -> void:
	if not _encounter_live:
		return
	if _kill_count >= int(_data.get("kill_max_per_encounter", 2)):
		return
	if _kill_cd > 0.0:
		return
	_try_start("enemy_killed")


func notify_victory() -> void:
	if _victory_done or _defeat_done:
		return
	_victory_done = true
	_encounter_live = false
	_try_start("victory")


func notify_skill_used(caster: Node, skill_id: String) -> bool:
	## One short shout from the caster. Situation talk keeps the floor.
	return _try_skill_shout(caster, skill_id, false)


func force_skill_shout(caster: Node, skill_id: String) -> bool:
	## Capture / validate helper. Ignores shout cooldowns.
	_start_delay = -1.0
	return _try_skill_shout(caster, skill_id, true)


func notify_defeat() -> void:
	## Retreat or a wipe. A full wipe has no living speaker, so the lines stay quiet.
	if _defeat_done or _victory_done:
		return
	_defeat_done = true
	_encounter_live = false
	_try_start("defeat")


func clear_all() -> void:
	_pending_reply.clear()
	_reply_wait = -1.0
	_active_situation = ""
	_active_priority = 99
	_start_delay = -1.0
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble):
			bubble.queue_free()
	_bubbles.clear()


func tick(delta: float, paused: bool) -> void:
	_prune_bubbles()
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble) and bubble.has_method("set_frozen"):
			bubble.set_frozen(paused)
	if paused or delta <= 0.0:
		return
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble) and bubble.has_method("advance"):
			bubble.advance(delta)
	_prune_bubbles()
	if _kill_cd > 0.0:
		_kill_cd = maxf(0.0, _kill_cd - delta)
	if _skill_global_cd > 0.0:
		_skill_global_cd = maxf(0.0, _skill_global_cd - delta)
	for key in _skill_cd.keys():
		_skill_cd[key] = maxf(0.0, float(_skill_cd[key]) - delta)
	if _start_delay >= 0.0:
		_start_delay -= delta
		if _start_delay <= 0.0:
			_start_delay = -1.0
			_try_start("encounter_start")
	_scan_low_hp()
	_scan_pressure()
	_scan_near_death()
	if _reply_wait >= 0.0:
		_reply_wait -= delta
		if _reply_wait <= 0.0:
			_speak_pending_reply()
	if _pending_reply.is_empty() and _reply_wait < 0.0 and _bubbles.is_empty():
		_active_situation = ""
		_active_priority = 99


func force_situation(situation: String, open_speaker: Node = null) -> bool:
	## Capture / validate helper. Starts the exchange immediately.
	_start_delay = -1.0
	return _try_start(situation, open_speaker, true)


func active_bubble_count() -> int:
	_prune_bubbles()
	return _bubbles.size()


func active_lines() -> PackedStringArray:
	_prune_bubbles()
	var out := PackedStringArray()
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble):
			out.append(str(bubble.get("line_text")))
	return out


func duration_sec() -> float:
	return float(_data.get("duration_sec", 3.0))


func _scan_low_hp() -> void:
	if not _encounter_live or _manager == null:
		return
	var threshold := float(_data.get("low_hp_ratio", 0.3))
	for ally in _living_allies():
		var key := _ally_key(ally)
		if _low_hp_spoken.has(key):
			continue
		if float(ally.hp_ratio()) > threshold:
			continue
		_low_hp_spoken[key] = true
		if _try_start("low_hp", ally):
			return


func _scan_pressure() -> void:
	if not _encounter_live or _pressure_done or _manager == null:
		return
	var ratio := float(_data.get("pressure_ally_ratio", 0.5))
	var need := int(_data.get("pressure_wounded_count", 2))
	var wounded := 0
	for ally in _living_allies():
		if float(ally.hp_ratio()) <= ratio:
			wounded += 1
	if wounded < need:
		return
	_pressure_done = true
	_try_start("pressure")


func _scan_near_death() -> void:
	if not _encounter_live or _near_death_done or _manager == null:
		return
	var threshold := float(_data.get("near_death_ratio", 0.25))
	var living := 0
	var weak := false
	for enemy in _manager.get_enemies():
		if enemy == null or not is_instance_valid(enemy) or bool(enemy.is_dead):
			continue
		living += 1
		if float(enemy.hp_ratio()) <= threshold:
			weak = true
	if living <= 0:
		return
	if weak or (living == 1 and _any_enemy_below(0.4)):
		_near_death_done = true
		_try_start("near_death")


func _any_enemy_below(ratio: float) -> bool:
	for enemy in _manager.get_enemies():
		if enemy == null or not is_instance_valid(enemy) or bool(enemy.is_dead):
			continue
		if float(enemy.hp_ratio()) <= ratio:
			return true
	return false


func _try_start(situation: String, preferred_open: Node = null, force: bool = false) -> bool:
	var priority := int(PRIORITY.get(situation, 99))
	if not force and _conversation_busy() and priority >= _active_priority:
		return false
	var pair := _pick_pair(situation, preferred_open)
	if pair.is_empty():
		return false
	if _conversation_busy() and priority < _active_priority:
		_cancel_pending_reply()
		if _active_situation == "skill_shout":
			_clear_bubbles()
	_active_situation = situation
	_active_priority = priority
	if situation == "enemy_killed":
		_kill_count += 1
		_kill_cd = float(_data.get("kill_cooldown_sec", 7.0))
	_show_line(pair["open_speaker"], str(pair["open_text"]))
	if pair.has("reply_speaker") and pair["reply_speaker"] != null:
		_pending_reply = {
			"speaker": pair["reply_speaker"],
			"text": str(pair["reply_text"]),
		}
		_reply_wait = float(_data.get("reply_delay_sec", 0.9))
	else:
		_pending_reply.clear()
		_reply_wait = -1.0
	return true


func _pick_pair(situation: String, preferred_open: Node) -> Dictionary:
	var sets: Array = _sets_for(situation)
	if sets.is_empty():
		return {}
	var order: Array = sets.duplicate()
	order.shuffle()
	if preferred_open != null and is_instance_valid(preferred_open):
		var job := str(preferred_open.get("job"))
		var matched: Array = []
		var rest: Array = []
		for raw in order:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			if str(raw.get("open_job", "")) == job:
				matched.append(raw)
			else:
				rest.append(raw)
		order = matched + rest
	for raw in order:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var pair := _bind_set(raw, preferred_open)
		if not pair.is_empty():
			return pair
	return {}


func _bind_set(entry: Dictionary, preferred_open: Node) -> Dictionary:
	var open_job := str(entry.get("open_job", ""))
	var reply_job := str(entry.get("reply_job", ""))
	var opener: Node = null
	if preferred_open != null and _is_living_ally(preferred_open):
		if open_job == "" or str(preferred_open.get("job")) == open_job:
			opener = preferred_open
	if opener == null:
		opener = _living_by_job(open_job)
	if opener == null:
		return {}
	var replier := _living_by_job(reply_job, opener)
	if replier == null:
		replier = _any_other_living(opener)
	return {
		"open_speaker": opener,
		"open_text": str(entry.get("open", "")),
		"reply_speaker": replier,
		"reply_text": str(entry.get("reply", "")),
	}


func _speak_pending_reply() -> void:
	_reply_wait = -1.0
	if _pending_reply.is_empty():
		return
	var speaker: Node = _pending_reply.get("speaker")
	var text := str(_pending_reply.get("text", ""))
	_pending_reply.clear()
	if speaker == null or not _is_living_ally(speaker) or text == "":
		return
	_show_line(speaker, text)


func _try_skill_shout(caster: Node, skill_id: String, force: bool) -> bool:
	if not _encounter_live and not force:
		return false
	if not _is_living_ally(caster):
		return false
	var key := _ally_key(caster)
	if not force:
		if _skill_global_cd > 0.0 or float(_skill_cd.get(key, 0.0)) > 0.0:
			return false
		if _conversation_busy() and _active_situation != "skill_shout":
			return false
	var line := _pick_skill_line(skill_id)
	if line == "":
		return false
	if _active_situation == "skill_shout" or force:
		_cancel_pending_reply()
		_clear_bubbles()
	_active_situation = "skill_shout"
	_active_priority = int(PRIORITY["skill_shout"])
	_show_line(caster, line, skill_shout_duration_sec())
	_last_skill_line[skill_id] = line
	if not force:
		_skill_cd[key] = float(_data.get("skill_shout_cooldown_sec", 7.0))
		_skill_global_cd = float(_data.get("skill_shout_global_cooldown_sec", 2.4))
	return true


func _pick_skill_line(skill_id: String) -> String:
	var shouts: Dictionary = _data.get("skill_shouts", {})
	var raw = shouts.get(skill_id, [])
	if typeof(raw) != TYPE_ARRAY or raw.is_empty():
		return ""
	var lines: Array = []
	for item in raw:
		var text := str(item).strip_edges()
		if text != "":
			lines.append(text)
	if lines.is_empty():
		return ""
	var previous := str(_last_skill_line.get(skill_id, ""))
	if lines.size() > 1 and previous != "":
		var fresh: Array = []
		for line in lines:
			if str(line) != previous:
				fresh.append(line)
		if not fresh.is_empty():
			lines = fresh
	lines.shuffle()
	return str(lines[0])


func skill_shout_duration_sec() -> float:
	return float(_data.get("skill_shout_duration_sec", 2.2))


func _clear_bubbles() -> void:
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble):
			bubble.queue_free()
	_bubbles.clear()


func _show_line(speaker: Node, text: String, duration: float = -1.0) -> void:
	if speaker == null or not is_instance_valid(speaker) or text == "":
		return
	_prune_bubbles()
	while _bubbles.size() >= MAX_VISIBLE:
		var oldest = _bubbles.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()
	var bubble: Node2D = SpeechBubbleScript.new()
	bubble.name = "SpeechBubble"
	var parent: Node = speaker.get_parent()
	if parent == null:
		parent = _manager
	parent.add_child(bubble)
	var life := duration_sec() if duration < 0.0 else duration
	bubble.setup(speaker, text, str(speaker.get("job")), life)
	_bubbles.append(bubble)
	_separate_bubbles()


func _separate_bubbles() -> void:
	_prune_bubbles()
	if _bubbles.size() < 2:
		return
	var a = _bubbles[0]
	var b = _bubbles[1]
	if a == null or b == null or not a.has_method("world_panel_rect"):
		return
	var ra: Rect2 = a.world_panel_rect()
	var rb: Rect2 = b.world_panel_rect()
	if not ra.intersects(rb):
		return
	var shift := 28.0
	if rb.get_center().x >= ra.get_center().x:
		b.nudge(Vector2(shift, -10.0))
	else:
		b.nudge(Vector2(-shift, -10.0))


func _conversation_busy() -> bool:
	_prune_bubbles()
	return not _bubbles.is_empty() or _reply_wait >= 0.0 or not _pending_reply.is_empty()


func _cancel_pending_reply() -> void:
	_pending_reply.clear()
	_reply_wait = -1.0


func _prune_bubbles() -> void:
	var kept: Array = []
	for bubble in _bubbles:
		if bubble != null and is_instance_valid(bubble) and not bubble.is_queued_for_deletion():
			kept.append(bubble)
	_bubbles = kept


func _sets_for(situation: String) -> Array:
	var sets: Dictionary = _data.get("sets", {})
	var raw = sets.get(situation, [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return raw


func _living_allies() -> Array:
	var out: Array = []
	if _manager == null or not _manager.has_method("get_allies"):
		return out
	for ally in _manager.get_allies():
		if _is_living_ally(ally):
			out.append(ally)
	return out


func _living_by_job(job: String, exclude: Node = null) -> Node:
	if job == "":
		return null
	for ally in _living_allies():
		if ally == exclude:
			continue
		if str(ally.get("job")) == job:
			return ally
	return null


func _any_other_living(exclude: Node) -> Node:
	for ally in _living_allies():
		if ally != exclude:
			return ally
	return null


func _is_living_ally(ally: Node) -> bool:
	return ally != null and is_instance_valid(ally) and not bool(ally.get("is_dead"))


func _ally_key(ally: Node) -> String:
	var mid := str(ally.get("member_id"))
	if mid != "":
		return mid
	return str(ally.get_instance_id())


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to read %s" % path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed
