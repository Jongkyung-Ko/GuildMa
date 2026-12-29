extends Control

## Guild war speech bubbles. Orders and reports come from guildwar_barks.json; common
## battle lines and skill shouts are shared with hunts through combat_barks.json.

const WAR_PATH := "res://data/combat/guildwar_barks.json"
const COMMON_PATH := "res://data/combat/combat_barks.json"
const MAX_BUBBLES := 3

var field = null
var left_edge := 8.0 ## Bubbles stay right of the side panel.
var _war: Dictionary = {}
var _common: Dictionary = {}
var _cfg: Dictionary = {}
var _last: Dictionary = {} ## group key -> last line, so a line never repeats back to back
var _wait: Dictionary = {} ## event key -> seconds left
var _bubbles: Array = [] ## {node, who, t}
var _replies: Array = [] ## {who, text, t}
var _hurt_parties: Dictionary = {} ## Parties that pulled back wounded and are not healed yet.
var _rng := RandomNumberGenerator.new()


func setup(p_field) -> void:
	field = p_field
	field.speech = self
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 150 ## Above every fighter, below the dialogs.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	_war = _read(WAR_PATH)
	_common = _read(COMMON_PATH)
	_cfg = GuildwarSetup.rules().get("speech", {})


func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func pick(path: String, args: Dictionary = {}) -> String:
	var node: Variant = _war
	for key in path.split("/"):
		node = node.get(key, {}) if typeof(node) == TYPE_DICTIONARY else {}
	if typeof(node) != TYPE_ARRAY or node.is_empty():
		return ""
	var pool: Array = node.duplicate()
	if pool.size() > 1:
		pool.erase(_last.get(path, ""))
	var line := str(pool[_rng.randi_range(0, pool.size() - 1)])
	_last[path] = line
	return line.format(args)


## Lord orders always speak and replace what the lord was saying.
func say_lord(group: String, key: String, args: Dictionary) -> void:
	_show(field.lord_of("atk"), pick("%s/%s" % [group, key], args), true)


func say_policy(key: String) -> void:
	say_lord("lord_policy", key, {})
	var jobs := {"tank": "tank", "healer": "healer", "dps": "dealer", "mage": "dealer"}
	var pool: Array = []
	for f in field.living("atk"):
		if jobs.has(f.job):
			pool.append(f)
	if pool.is_empty():
		return
	var who = pool[_rng.randi_range(0, pool.size() - 1)]
	_reply(who, pick("lord_policy_reply/%s/%s" % [key, jobs[who.job]]))


## Shared open/reply pairs from the hunt bark file.
func say_common(key: String) -> void:
	var sets: Array = _common.get("sets", {}).get(key, [])
	if sets.is_empty():
		return
	var start := _rng.randi_range(0, sets.size() - 1)
	for i in range(sets.size()):
		var row: Dictionary = sets[(start + i) % sets.size()]
		var opener = _by_job(str(row.get("open_job", "")), null)
		if opener == null:
			continue
		_show(opener, str(row.get("open", "")), true)
		var other = _by_job(str(row.get("reply_job", "")), opener)
		if other != null:
			_reply(other, str(row.get("reply", "")))
		return


func notify_skill_used(caster: Node, skill_id: String) -> bool:
	if caster.siege_side != "atk" or not _ready_for("skill", 5.0):
		return false
	var lines: Array = _common.get("skill_shouts", {}).get(skill_id, [])
	if lines.is_empty():
		return false
	return _show(caster, str(lines[_rng.randi_range(0, lines.size() - 1)]), false)


func on_member_hurt(f) -> void:
	if f.is_summon or f.hp_ratio() > float(GuildwarSetup.rules().get("low_hp", 0.3)):
		return
	if f.job == "tank":
		_report(f, "member_report/tank/low_hp", {})
	elif not f.is_lord() and _ready_for("common_low", float(_cfg.get("same_event_gap_sec", 14.0))):
		say_common("low_hp")


func on_member_fallen(f) -> void:
	if f.siege_side == "def":
		if _ready_for("kill", 9.0):
			say_common("enemy_killed")
		return
	var left: Array = field.living("atk", f.party)
	var total := 0
	for x in field.fighters:
		if x.siege_side == "atk" and x.party == f.party:
			total += 1
	if not left.is_empty() and left.size() * 2 <= total:
		_report(left[0], "party_report/half_down", {"party": field.party_name(f.party)}, "half_%d" % f.party)


func report_enemy_party_back(party: int) -> void:
	var who = _by_job("dps", null)
	if who == null:
		who = _by_job("mage", null)
	_report(who, "party_report/enemy_party_retreat", {"party": field.party_name(party)}, "enemy_back_%d" % party)


func _process(delta: float) -> void:
	if field == null:
		return
	for key in _wait.keys():
		_wait[key] = float(_wait[key]) - delta
	for i in range(_replies.size() - 1, -1, -1):
		_replies[i].t -= delta
		if _replies[i].t <= 0.0:
			var r: Dictionary = _replies[i]
			_replies.remove_at(i)
			_show(r.who, r.text, true)
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		b.t -= delta
		if b.t <= 0.0 or not is_instance_valid(b.who) or b.who.is_dead:
			b.node.queue_free()
			_bubbles.remove_at(i)
	_place()
	if field.fighting and _ready_for("scan", 1.0):
		_scan()


## Slow reports that follow the state of the fight rather than one hit.
func _scan() -> void:
	for f in field.living("atk"):
		if f.is_summon:
			continue
		var order: String = field.order_of("atk", f.party)
		match f.job:
			"healer":
				if f.mp_max > 0.0 and f.mp / f.mp_max < 0.15:
					_report(f, "member_report/healer/low_mp", {"party": field.party_name(f.party)})
				elif _hurt_parties.has(f.party) and field.party_hp("atk", f.party) >= 0.9:
					_hurt_parties.erase(f.party)
					_report(f, "member_report/healer/heal_done", {"party": field.party_name(f.party)})
				elif order == "rear" and field.party_hp("atk", f.party) < 0.7:
					_hurt_parties[f.party] = true
					_report(f, "member_report/healer/rear_healing", {})
			"tank":
				if order == "front" and f.hp_ratio() > 0.7 and field.elapsed > 8.0:
					_report(f, "member_report/tank/holding", {})
				elif order == "front" and f.hp_ratio() < 0.5:
					_report(f, "member_report/tank/request_swap", {})
			"dps", "mage":
				if order == "rear" and f.is_ranged():
					_report(f, "member_report/dealer/rear_fire", {})
				elif field.living("def").size() * 2 <= field.living("atk").size():
					_report(f, "member_report/dealer/enemy_breaking", {})


func _report(who, path: String, args: Dictionary, key: String = "") -> void:
	if who == null or not field.fighting:
		return
	var k := key if key != "" else path
	if float(_wait.get(k, 0.0)) > 0.0 or float(_wait.get("report", 0.0)) > 0.0:
		return
	if _show(who, pick(path, args), false):
		_wait[k] = float(_cfg.get("same_event_gap_sec", 14.0))
		_wait["report"] = float(_cfg.get("report_gap_sec", 4.0))


func _ready_for(key: String, gap: float) -> bool:
	if float(_wait.get(key, 0.0)) > 0.0:
		return false
	_wait[key] = gap
	return true


func _by_job(job: String, skip):
	for f in field.living("atk"):
		if not f.is_summon and f != skip and f.job == job:
			return f
	return null


func _reply(who, text: String) -> void:
	_replies.append({"who": who, "text": text, "t": float(_cfg.get("reply_delay_sec", 0.9))})


func _show(who, text: String, force: bool) -> bool:
	if who == null or not is_instance_valid(who) or who.is_dead or text == "":
		return false
	for i in range(_bubbles.size() - 1, -1, -1):
		if _bubbles[i].who == who:
			if not force:
				return false
			_bubbles[i].node.queue_free()
			_bubbles.remove_at(i)
	if _bubbles.size() >= MAX_BUBBLES:
		if not force:
			return false
		## The lord's order stays readable while members answer.
		var drop := 1 if _bubbles[0].who.is_lord() else 0
		_bubbles[drop].node.queue_free()
		_bubbles.remove_at(drop)
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	var lord: bool = who.is_lord()
	style.bg_color = Color(0.16, 0.11, 0.06, 0.94) if lord else Color(0.98, 0.95, 0.87, 0.95)
	style.border_color = Color(1.0, 0.8, 0.3) if lord else Color(0.35, 0.45, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", style)
	var lab := UIStyle.label(text, 18, Color(1.0, 0.95, 0.8) if lord else Color(0.12, 0.12, 0.16))
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = minf(270.0, UIStyle.draw_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 8.0)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lab)
	add_child(box)
	box.reset_size()
	_bubbles.append({"node": box, "who": who, "t": float(_cfg.get("duration_sec", 3.0))})
	_place()
	return true


func showing() -> Array:
	var out: Array = []
	for b in _bubbles:
		out.append(b.node.get_child(0).text)
	return out


## Bubbles sit over the speaker, stay on the field, and never cover each other.
func _place() -> void:
	var view := get_viewport_rect().size
	var taken: Array = []
	for b in _bubbles:
		var size: Vector2 = b.node.size
		var at: Vector2 = b.who.position + Vector2(-size.x * 0.5, -104.0 - size.y)
		at.x = clampf(at.x, left_edge, view.x - size.x - 8.0)
		at.y = clampf(at.y, 72.0, view.y - size.y - 190.0)
		## Slide below whatever it covers until it is clear.
		for _pass in range(taken.size()):
			for r in taken:
				if Rect2(at, size).grow(3.0).intersects(r):
					at.y = r.end.y + 6.0
		b.node.position = at
		taken.append(Rect2(at, size))
