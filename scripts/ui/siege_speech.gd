extends Control

## Event-driven siege dialogue. Two reusable bubble slots, limited to the lord's location.

const I18n = preload("res://scripts/core/i18n.gd")

const Zones := preload("res://scripts/ui/siege_zones.gd")
const DATA_PATH := "res://data/combat/siege_barks.json"
const MAX_VISIBLE := 2
const REPLY_DELAY := 0.85

var field = null
var screen = null
var enabled: bool = true
var bubbles: Array = []
var situation: String = ""

var _data: Dictionary = {}
var _bags: Dictionary = {}
var _last_pick: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _pending: Dictionary = {}
var _reply_wait: float = 0.0
var _queue: Array = []
var _location: String = ""
var _priority: int = 0
var _age: float = 0.0
var _ambient_wait: float = 5.0
var _deaths: Dictionary = {}
var _announced: Dictionary = {}
var _ended: bool = false
var _font: Font
var _bold: Font
var _lord_style: StyleBoxFlat
var _member_style: StyleBoxFlat
var _unit: float = 1.0
var _dirty: bool = true
var _nearby_bodies: Array[Rect2] = []
var _gate_obstacles: Array[Rect2] = []
var bottom_pad := 0.0 ## Height at the bottom kept for the lord skill bar.


func setup(p_screen, p_field) -> void:
	screen = p_screen
	field = p_field
	name = "SiegeSpeech"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_as_relative = false
	z_index = 95
	set_process(false)
	_rng.randomize()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = parsed
	var ui := get_node_or_null("/root/UIStyle")
	_font = ui.draw_font() if ui != null else ThemeDB.fallback_font
	_bold = ui.ui_font_bold if ui != null and ui.ui_font_bold != null else _font
	_lord_style = _style(Color(0.16, 0.11, 0.06, 0.58), Color(1.0, 0.80, 0.30, 1.0), 3)
	_member_style = _style(Color(0.98, 0.95, 0.87, 0.58), Color(0.35, 0.45, 0.55, 1.0), 2)
	_location = _lord_location()
	field.speech = self


func _style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(10)
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	return s


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		clear()
		_queue.clear()
		_deaths.clear()


func clear() -> void:
	bubbles.clear()
	_pending.clear()
	_reply_wait = 0.0
	situation = ""
	_priority = 0
	_age = 0.0
	_dirty = true
	_force_layout = true
	queue_redraw()


func _lord_location() -> String:
	if field == null or field.battle == null:
		return ""
	return str(field.battle.lord_gate)


func _alive(f) -> bool:
	return f != null and is_instance_valid(f) and not f.is_queued_for_deletion() and not bool(f.is_dead)


func _lord():
	if field == null:
		return null
	return field.fighters.get("lord")


func same_location(f) -> bool:
	var lord = _lord()
	if not _alive(f) or not _alive(lord):
		return false
	if f == lord:
		return true
	var loc := _lord_location()
	var f_tower := Zones.in_tower(f.position)
	var lord_tower := Zones.in_tower(lord.position)
	if loc == Zones.TOWER:
		return str(f.gate_id) == Zones.TOWER or f_tower
	if lord_tower and f_tower:
		return true
	if str(f.gate_id) != loc:
		return false
	## Fighters who have already entered the keep are elsewhere if the lord stayed outside.
	return not f_tower


func _on_screen(f) -> bool:
	if not _alive(f) or not f.is_visible_in_tree():
		return false
	var p := _point(f, Vector2(0, -40))
	return Rect2(Vector2.ZERO, size).has_point(p)


func _eligible(f) -> bool:
	return same_location(f) and _on_screen(f)


func _point(f, offset: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * (f.get_global_transform() * offset)


func _local_fighters() -> Array:
	var out: Array = []
	var loc := _lord_location()
	var lord = _lord()
	if not _alive(lord):
		return out
	var source: Array = field.fighters_on(loc)
	if loc == Zones.TOWER or Zones.in_tower(lord.position):
		source = field.fighters.values()
	for f in source:
		if f == lord or not _alive(f):
			continue
		if str(f.summon_item_id) != "":
			continue
		if _eligible(f):
			out.append(f)
	return out


func _pick_member(local: Array, preferred: String = "", exclude = null, enemy: bool = false):
	var lord = _lord()
	var candidates: Array = []
	var preferred_candidates: Array = []
	for f in local:
		if f == exclude or not _eligible(f):
			continue
		var is_enemy := str(f.siege_side) == "def"
		if is_enemy != enemy:
			continue
		if not enemy and str(f.siege_side) != "atk":
			continue
		candidates.append(f)
		if preferred != "" and str(f.job) == preferred:
			preferred_candidates.append(f)
	if not preferred_candidates.is_empty():
		candidates = preferred_candidates
	if candidates.is_empty():
		return null
	## Prefer nearby speakers so a conversation stays readable.
	var origin: Vector2 = lord.position
	if exclude != null and is_instance_valid(exclude):
		origin = exclude.position
	candidates.sort_custom(func(a, b): return a.position.distance_squared_to(origin) < b.position.distance_squared_to(origin))
	return candidates[_rng.randi_range(0, mini(2, candidates.size() - 1))]


func _pick(key: String, entries: Array) -> Array:
	if entries.is_empty():
		return []
	var bag: Array = _bags.get(key, [])
	if bag.is_empty():
		for i in entries.size():
			bag.append(i)
		for i in range(bag.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
		if bag.size() > 1 and int(bag[-1]) == int(_last_pick.get(key, -1)):
			var swap = bag[0]
			bag[0] = bag[-1]
			bag[-1] = swap
	var index := int(bag.pop_back())
	_bags[key] = bag
	_last_pick[key] = index
	return entries[index]


func _busy() -> bool:
	return not bubbles.is_empty() or not _pending.is_empty()


func _can_speak() -> bool:
	return enabled and field != null and field.battle != null and _alive(_lord()) and not _ended


func _sync_location() -> void:
	var loc := _lord_location()
	if loc != _location:
		_location = loc
		clear()
		_deaths.clear()


func lord_moved(previous: String) -> void:
	if not _can_speak():
		return
	_location = _lord_location()
	if previous == _location and situation.begins_with("arrive") and _busy():
		return
	clear()
	_deaths.clear()
	_queue.clear()
	var key := "arrive"
	if _location == Zones.TOWER:
		key = "arrive_tower"
	elif field.is_breached(_location):
		key = "arrive_breached"
	say_lord(key, _location, 3)


func lord_policy_changed(policy: String) -> void:
	if _can_speak():
		say_lord("policy_" + policy, _lord_location(), 3)


func command_changed(gate: String, cmd: String, all_gates: bool = false) -> void:
	if not _can_speak():
		return
	var suffix := ""
	match cmd:
		"공격":
			suffix = "attack"
		"방어":
			suffix = "defend"
		"성문 돌파":
			suffix = "breach"
		"지원":
			suffix = "support"
		_:
			return
	if all_gates:
		say_lord("all_" + suffix, _lord_location(), 3)
		return
	var key := "cmd_" + suffix
	if (suffix == "attack" or suffix == "breach") and field.is_breached(gate):
		key = "cmd_inside"
	var local := gate == _lord_location()
	say_lord(key, gate, 3, local)


func gate_breached(gate: String) -> void:
	if not _can_speak():
		return
	_sync_location()
	var key := "breach"
	if _lord_location() == Zones.TOWER:
		key = "breach_tower"
	elif gate != _lord_location():
		key = "breach_remote"
	if _busy() and _priority >= 3 and _age < 1.5:
		if _queue.size() >= 2:
			_queue.pop_front()
		_queue.append({"key": key, "gate": gate, "wait": 1.5 - _age})
		return
	say_lord(key, gate, 4)


func battle_started() -> void:
	if _can_speak():
		_location = _lord_location()
		say_lord("start", _lord_location(), 3)
		_ambient_wait = 6.0


func buff_changed(id: String) -> void:
	if _can_speak() and id in ["atk", "def", "rally"]:
		say_lord("buff_" + id, _lord_location(), 3)


func item_used(category: String) -> void:
	if _can_speak():
		var key := "item_support"
		if category == "siege":
			key = "item_siege"
		elif category == "heal":
			key = "item_heal"
		say_lord(key, _lord_location(), 3)


func notify_death(f) -> void:
	if not enabled or _ended or f == null:
		return
	if f == _lord():
		clear()
		_queue.clear()
		return
	if str(f.siege_side) == "def" and field.fighters.get("def_lord") == f:
		_deaths["enemy_lord_down"] = true
	elif _death_is_local(f):
		if str(f.siege_side) == "def":
			_deaths["enemy_down"] = true
		elif str(f.siege_side) == "atk":
			_deaths["ally_down"] = true


func _death_is_local(f) -> bool:
	var lord = _lord()
	if not _alive(lord):
		return false
	var loc := _lord_location()
	if loc == Zones.TOWER:
		return str(f.gate_id) == Zones.TOWER or Zones.in_tower(f.position)
	return str(f.gate_id) == loc and (not Zones.in_tower(f.position) or Zones.in_tower(lord.position))


func battle_ended(kind: String) -> void:
	if _ended:
		return
	clear()
	_queue.clear()
	if enabled and _alive(_lord()):
		var key := "victory" if kind == "win" else "defeat"
		var line := _pick(key, _data.get("lord", {}).get(key, []))
		if not line.is_empty():
			situation = key
			_show(_lord(), str(line[0]), 4.0)
	_ended = true


func say_lord(key: String, gate: String, priority: int = 3, reply: bool = true) -> bool:
	if not _can_speak():
		return false
	_sync_location()
	var line := _pick(key, _data.get("lord", {}).get(key, []))
	if line.is_empty():
		return false
	clear()
	situation = key
	_priority = priority
	_ambient_wait = _rng.randf_range(5.5, 8.0)
	var lord = _lord()
	_show(lord, I18n.t(str(line[0])).replace("{gate}", Zones.display_name(gate)), 3.6)
	if reply and line.size() > 1:
		var preferred := ""
		match key:
			"cmd_defend", "all_defend", "lord_low":
				preferred = "tank"
			"ally_low", "item_heal":
				preferred = "healer"
		var member = _pick_member(_local_fighters(), preferred)
		if member != null:
			_pending = {"speaker": member, "text": I18n.t(str(line[1])).replace("{gate}", Zones.display_name(gate))}
			_reply_wait = REPLY_DELAY
	_layout()
	return true


func _member_conversation() -> bool:
	var local := _local_fighters()
	if local.is_empty():
		return false
	var opener = _pick_member(local)
	if _rng.randf() < 0.2:
		var enemy = _pick_member(local, "", null, true)
		if enemy != null:
			opener = enemy
	if opener == null:
		return false
	var enemy_opener := str(opener.siege_side) == "def"
	var key := str(opener.job)
	if enemy_opener:
		key = "def_inside" if field.is_breached(_lord_location()) else "def"
	var entries: Array = _data.get("members", {}).get(key, [])
	var line := _pick("member_" + key, entries)
	if line.is_empty():
		return false
	clear()
	situation = "member"
	_priority = 1
	_show(opener, str(line[0]), 3.4)
	var responder = null
	if str(line[1]) == "lord":
		responder = _lord()
	else:
		responder = _pick_member(local, str(line[1]), opener, enemy_opener)
	if responder != null and responder != opener:
		_pending = {"speaker": responder, "text": str(line[2])}
		_reply_wait = REPLY_DELAY
	_layout()
	return true


func tick(delta: float, paused: bool = false) -> void:
	if not enabled or field == null:
		return
	_layout_elapsed += maxf(delta, 0.0)
	_sync_location()
	if not paused and delta > 0.0:
		_age += delta
		for i in range(bubbles.size() - 1, -1, -1):
			bubbles[i]["life"] = float(bubbles[i]["life"]) - delta
		if not _pending.is_empty():
			_reply_wait -= delta
			if _reply_wait <= 0.0:
				var responder = _pending.get("speaker")
				var text := str(_pending.get("text", ""))
				_pending.clear()
				if _eligible(responder):
					_show(responder, text, 2.9)
	for i in range(bubbles.size() - 1, -1, -1):
		var b: Dictionary = bubbles[i]
		var f = b.get("speaker")
		if float(b["life"]) <= 0.0 or not same_location(f):
			bubbles.remove_at(i)
			_dirty = true
	if paused:
		_layout()
		return
	if not _ended:
		if not _queue.is_empty():
			var next: Dictionary = _queue[0]
			next["wait"] = float(next["wait"]) - delta
			if float(next["wait"]) <= 0.0:
				_queue.pop_front()
				var gate := str(next["gate"])
				var key := "breach"
				if _lord_location() == Zones.TOWER:
					key = "breach_tower"
				elif gate != _lord_location():
					key = "breach_remote"
				say_lord(key, gate, 4)
		if not _busy():
			_priority = 0
			situation = ""
		if bool(field.fighting):
			_ambient_wait -= delta
			if _ambient_wait <= 0.0:
				_ambient_wait = _rng.randf_range(6.0, 9.0)
				if bool(field.reduced_effects):
					_ambient_wait += 3.0
				if not _busy():
					_ambient()
	_layout()


func _ambient() -> void:
	var lord = _lord()
	if not _can_speak() or not _on_screen(lord):
		_deaths.clear()
		return
	var loc := _lord_location()
	var battle = field.battle
	if _deaths.has("enemy_lord_down"):
		_deaths.clear()
		say_lord("enemy_lord_down", loc, 2)
		return
	if float(lord.hp_ratio()) <= 0.35 and not _announced.has("lord_low"):
		_announced["lord_low"] = true
		say_lord("lord_low", loc, 2)
		return
	if float(lord.hp_ratio()) > 0.6:
		_announced.erase("lord_low")
	if loc == Zones.TOWER or Zones.in_tower(lord.position):
		if float(battle.tower_hp) > 0.0 and float(battle.tower_hp) <= float(battle.TOWER_HP_MAX) * 0.35 and not _announced.has("tower_weak"):
			_announced["tower_weak"] = true
			say_lord("tower_weak", loc, 2)
			return
	else:
		var hp := float(battle.gate_hp.get(loc, 0.0))
		if hp > 0.0 and hp <= float(battle.GATE_HP_MAX) * 0.35 and not _announced.has("weak_" + loc):
			_announced["weak_" + loc] = true
			say_lord("gate_weak", loc, 2)
			return
	var local := _local_fighters()
	var wounded := 0
	for f in local:
		if str(f.siege_side) == "atk" and float(f.hp_ratio()) <= 0.35:
			wounded += 1
	if wounded >= 2 and _rng.randf() < 0.6:
		say_lord("ally_low", loc, 2)
		return
	if _deaths.has("ally_down"):
		_deaths.clear()
		say_lord("ally_down", loc, 2)
		return
	if _deaths.has("enemy_down") and _rng.randf() < 0.5:
		_deaths.clear()
		say_lord("enemy_down", loc, 2)
		return
	_deaths.clear()
	if _rng.randf() < 0.55:
		_member_conversation()
		return
	var cmd := str(field.command_of(loc))
	var key := "ambient_attack"
	if cmd == "방어" or cmd == "지원":
		key = "ambient_defend"
	elif loc == Zones.TOWER or field.is_breached(loc):
		key = "ambient_inside"
	elif cmd == "성문 돌파":
		key = "ambient_breach"
	say_lord(key, loc, 1)


func _show(f, text: String, duration: float) -> void:
	text = I18n.t(text)
	if not _alive(f) or not same_location(f):
		return
	for i in range(bubbles.size() - 1, -1, -1):
		if bubbles[i].get("speaker") == f:
			bubbles.remove_at(i)
	while bubbles.size() >= MAX_VISIBLE:
		bubbles.pop_front()
	var is_lord: bool = f == _lord()
	bubbles.append({
		"speaker": f,
		"text": text,
		"lord": is_lord,
		"enemy": str(f.siege_side) == "def",
		"job": str(f.job),
		"life": duration,
		"lines": PackedStringArray(),
		"font_size": 0,
		"panel": Rect2(),
		"tip": Vector2.ZERO,
		"visible": false,
	})
	_dirty = true
	_force_layout = true


func _update_scale() -> void:
	var s := get_global_transform_with_canvas().get_scale().x
	var vp := get_viewport()
	if vp != null:
		s *= vp.get_final_transform().get_scale().x
	s = maxf(s, 0.1)
	## Keep text readable on a short landscape screen without making PC bubbles oversized.
	var target_px := lerpf(13.0, 18.0, clampf((s - 0.42) / (0.83 - 0.42), 0.0, 1.0))
	var unit := target_px / 22.0 / s
	if absf(unit - _unit) > 0.005:
		_unit = unit
		_dirty = true
		for b in bubbles:
			b["font_size"] = 0


func _measure(b: Dictionary) -> void:
	var fs := int(round((24.0 if bool(b["lord"]) else 22.0) * _unit))
	if int(b["font_size"]) == fs:
		return
	var font: Font = _bold if bool(b["lord"]) else _font
	var max_w := minf(390.0 * _unit, maxf(120.0, size.x - 40.0))
	var lines := PackedStringArray()
	var current := ""
	for word in str(b["text"]).split(" "):
		var candidate := word if current == "" else current + " " + word
		if current != "" and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			lines.append(current)
			current = word
		else:
			current = candidate
	if current != "":
		lines.append(current)
	## Balance two-line bubbles to avoid a single short word on the second line.
	if lines.size() == 2:
		var words := str(b["text"]).split(" ")
		var best := INF
		for i in range(1, words.size()):
			var a := " ".join(words.slice(0, i))
			var c := " ".join(words.slice(i))
			var wa := font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var wc := font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if maxf(wa, wc) <= max_w and maxf(wa, wc) < best:
				best = maxf(wa, wc)
				lines = PackedStringArray([a, c])
	var width := 0.0
	for line in lines:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var line_h := font.get_height(fs)
	var header := (18.0 * _unit) if bool(b["lord"]) else 0.0
	b["font_size"] = fs
	b["lines"] = lines
	b["line_h"] = line_h
	b["header"] = header
	b["size"] = Vector2(ceilf(width + 24.0 * _unit), ceilf(line_h * lines.size() + 14.0 * _unit + header))
	_dirty = true


var _layout_elapsed: float = 0.0
var _force_layout: bool = true


func _layout() -> void:
	if bubbles.is_empty():
		_layout_full()
		return
	var force := _force_layout or _layout_elapsed >= 0.1
	var old_unit := _unit
	_update_scale()
	if old_unit != _unit:
		force = true
	var deploying: bool = screen != null and screen.get("_deploy") != null and bool(screen.get("_deploy").visible)
	var shifts: Array[Vector2] = []
	for b in bubbles:
		var f = b["speaker"]
		var show := _eligible(f) and _on_screen(_lord()) and not deploying
		if show != bool(b["visible"]) or not b.has("anchor"):
			force = true
			break
		var anchor := _point(f, Vector2.ZERO)
		shifts.append(anchor - (b["anchor"] as Vector2))
	if force:
		_layout_full()
		_force_layout = false
		_layout_elapsed = 0.0
		for b in bubbles:
			if _alive(b["speaker"]):
				b["anchor"] = _point(b["speaker"], Vector2.ZERO)
		return
	var moved := false
	for i in bubbles.size():
		var b: Dictionary = bubbles[i]
		var shift := shifts[i]
		if shift.length_squared() < 0.01:
			continue
		var rect: Rect2 = b["panel"]
		rect.position += shift
		var bounds := _bubble_bounds()
		rect.position.x = clampf(rect.position.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - rect.size.x))
		rect.position.y = clampf(rect.position.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - rect.size.y))
		b["panel"] = rect
		b["tip"] = (b["tip"] as Vector2) + shift
		b["anchor"] = (b["anchor"] as Vector2) + shift
		moved = true
	if moved:
		## Recalculate immediately if following the speakers causes the two bubbles to overlap.
		if bubbles.size() == 2 and bool(bubbles[0]["visible"]) and bool(bubbles[1]["visible"]) and (bubbles[0]["panel"] as Rect2).intersects(bubbles[1]["panel"]):
			_force_layout = true
			_layout()
			return
		queue_redraw()


func _layout_full() -> void:
	if bubbles.is_empty():
		if _dirty:
			queue_redraw()
			_dirty = false
		return
	_update_scale()
	var bounds := _bubble_bounds()
	var zoom_rect := Rect2(size.x - 124.0, 0.0, 124.0, 124.0)
	var active: Array = []
	var bodies: Array[Rect2] = []
	var deploying: bool = screen != null and screen.get("_deploy") != null and bool(screen.get("_deploy").visible)
	for b in bubbles:
		var f = b["speaker"]
		var show := _eligible(f) and _on_screen(_lord()) and not deploying
		if bool(b["visible"]) != show:
			b["visible"] = show
			_dirty = true
		if not show:
			continue
		_measure(b)
		var head := _point(f, Vector2(0, -66))
		var feet := _point(f, Vector2.ZERO)
		var half_body := maxf(12.0 * _unit, absf(_point(f, Vector2(24, 0)).x - feet.x))
		var body := Rect2(Vector2(feet.x - half_body, head.y), Vector2(half_body * 2.0, maxf(1.0, feet.y - head.y)))
		bodies.append(body)
		active.append({"bubble": b, "head": head, "feet": feet, "body": body})

	_nearby_bodies.clear()
	if not active.is_empty():
		var lord = _lord()
		var nearby: Array = field.fighters_on(_lord_location())
		if _lord_location() == Zones.TOWER:
			nearby = field.fighters.values()
		for other in nearby:
			if not _alive(other) or other == lord:
				continue
			if other.position.distance_squared_to(lord.position) > 650.0 * 650.0:
				continue
			var feet := _point(other, Vector2.ZERO)
			var head := _point(other, Vector2(0, -60))
			var half_w := 16.0 * _unit
			_nearby_bodies.append(Rect2(Vector2(feet.x - half_w, head.y), Vector2(half_w * 2.0, maxf(1.0, feet.y - head.y))))
			if _nearby_bodies.size() >= 24:
				break

	_gate_obstacles.clear()
	if not active.is_empty() and field.actors != null:
		var to_local := get_global_transform().affine_inverse() * (field.actors as CanvasItem).get_global_transform()
		for gate in field.battle.GATES:
			var chrome: Rect2 = field._gate_chrome_rect(str(gate))
			if chrome.size.x > 0.0:
				_gate_obstacles.append(to_local * chrome)

	var options: Array = []
	for item in active:
		var candidates := _placement_options(item, bodies, bounds, zoom_rect)
		if active.size() > 1 and candidates.size() > 8:
			candidates.sort_custom(func(a, b): return float(a["score"]) < float(b["score"]))
			candidates.resize(8)
		options.append(candidates)

	var chosen: Array = []
	if active.size() == 1:
		chosen = [0]
	elif active.size() == 2:
		var best := INF
		chosen = [0, 0]
		var first: Array = options[0]
		var second: Array = options[1]
		for i in first.size():
			var r1: Rect2 = first[i]["rect"]
			for j in second.size():
				var r2: Rect2 = second[j]["rect"]
				var score := float(first[i]["score"]) + float(second[j]["score"])
				if r1.grow(4.0 * _unit).intersects(r2):
					score += 5000.0 + r1.intersection(r2).get_area()
				if r1.grow(2.0).has_point(second[j]["tip"]) or r2.grow(2.0).has_point(first[j]["tip"]):
					score += 800.0
				if _tail_crosses(r1, first[i]["tip"], r2) or _tail_crosses(r2, second[j]["tip"], r1):
					score += 1200.0
				if score < best:
					best = score
					chosen = [i, j]

	for i in active.size():
		var b: Dictionary = active[i]["bubble"]
		var index: int = chosen[i]
		var option: Dictionary = options[i][index]
		b["choice"] = int(option["index"])
		if b["panel"] != option["rect"] or b["tip"] != option["tip"]:
			b["panel"] = option["rect"]
			b["tip"] = option["tip"]
			_dirty = true
	if _dirty:
		queue_redraw()
		_dirty = false


func _tail_crosses(rect: Rect2, tip: Vector2, other: Rect2) -> bool:
	var start := Vector2(clampf(tip.x, rect.position.x, rect.end.x), clampf(tip.y, rect.position.y, rect.end.y))
	for t in [0.25, 0.5, 0.75]:
		if other.has_point(start.lerp(tip, t)):
			return true
	return false


func _placement_options(item: Dictionary, bodies: Array[Rect2], bounds: Rect2, zoom_rect: Rect2) -> Array:
	var b: Dictionary = item["bubble"]
	var f = b["speaker"]
	var bs: Vector2 = b["size"]
	var head: Vector2 = item["head"]
	var feet: Vector2 = item["feet"]
	var body: Rect2 = item["body"]
	var gap := 11.0 * _unit
	var overhead := head.y
	var label = f.get("_name_label")
	var bar = f.get("_hp_bar")
	var plate := Rect2()
	if label != null and is_instance_valid(label) and label.is_visible_in_tree():
		var p := _point(f, label.position)
		overhead = minf(overhead, p.y)
		plate = Rect2(Vector2(head.x - 65.0 * _unit, p.y), Vector2(130.0 * _unit, maxf(1.0, head.y - p.y)))
	if bar != null and is_instance_valid(bar) and bar.is_visible_in_tree():
		overhead = minf(overhead, _point(f, bar.position).y)
	var mid := (head.y + feet.y) * 0.5
	var candidates: Array[Vector2] = [
		Vector2(head.x - bs.x * 0.5, overhead - gap - bs.y),
		Vector2(body.end.x + gap, mid - bs.y * 0.5),
		Vector2(body.position.x - gap - bs.x, mid - bs.y * 0.5),
		Vector2(head.x - bs.x * 0.5, feet.y + gap),
		Vector2(body.end.x + gap, head.y - bs.y - gap * 0.5),
		Vector2(body.position.x - gap - bs.x, head.y - bs.y - gap * 0.5),
		Vector2(head.x - bs.x * 0.5, head.y - gap - bs.y),
		Vector2(body.end.x + gap, feet.y + gap * 0.5),
		Vector2(body.position.x - gap - bs.x, feet.y + gap * 0.5),
		Vector2(head.x - bs.x * 0.5, overhead - gap * 2.0 - bs.y * 2.0),
		Vector2(head.x - bs.x + 24.0 * _unit, head.y - gap - bs.y),
		Vector2(head.x - 24.0 * _unit, head.y - gap - bs.y),
		Vector2(head.x - bs.x + 24.0 * _unit, feet.y + gap),
		Vector2(head.x - 24.0 * _unit, feet.y + gap),
		Vector2(body.end.x + gap, head.y - bs.y * 0.5 - 35.0 * _unit),
		Vector2(body.position.x - gap - bs.x, head.y - bs.y * 0.5 - 35.0 * _unit),
	]
	var result: Array = []
	for i in candidates.size():
		var pos := candidates[i]
		pos.x = clampf(pos.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - bs.x))
		pos.y = clampf(pos.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - bs.y))
		var rect := Rect2(pos, bs)
		var tip := head
		if rect.end.y <= head.y + 1.0:
			tip = head
			if plate.size.y > 0.0 and rect.end.y <= overhead + 1.0 and head.x >= rect.position.x and head.x <= rect.end.x:
				tip = Vector2(head.x, overhead)
		elif rect.position.y >= feet.y - 1.0:
			tip = feet + Vector2(0, 2.0 * _unit)
		elif rect.end.x <= body.get_center().x:
			tip = Vector2(body.position.x, mid)
		elif rect.position.x >= body.get_center().x:
			tip = Vector2(body.end.x, mid)
		var nearest := Vector2(clampf(tip.x, rect.position.x, rect.end.x), clampf(tip.y, rect.position.y, rect.end.y))
		var distance := nearest.distance_to(tip) / _unit
		var score := distance * 2.0 + maxf(0.0, distance - 24.0) * 3.0
		match i:
			0:
				score += 8.0
			1, 2:
				score += 18.0
			3:
				score += 30.0
			4, 5:
				score += 25.0
			6:
				score += 0.0
			7, 8:
				score += 40.0
			9:
				score += 65.0
			_:
				score += 35.0
		if int(b.get("choice", -1)) == i:
			score -= 15.0
		if rect.intersects(zoom_rect):
			score += 3000.0
		for other_body in bodies:
			if rect.intersects(other_body):
				score += 900.0 + rect.intersection(other_body).get_area() * 0.1
		for nearby_body in _nearby_bodies:
			if rect.intersects(nearby_body):
				score += 160.0
			if not nearby_body.has_point(body.get_center()) and _tail_crosses(rect, tip, nearby_body):
				score += 180.0
		for gate_rect in _gate_obstacles:
			if rect.intersects(gate_rect):
				score += 700.0
		if plate.size.y > 0.0 and rect.intersects(plate):
			score += 45.0
		if rect.grow(1.0).has_point(tip):
			score += 900.0
		result.append({"rect": rect, "tip": tip, "score": score, "index": i})
	return result


func _draw() -> void:
	## Mark each speaker at their feet so nearby characters are not mistaken for the speaker.
	for b in bubbles:
		if not bool(b["visible"]) or not _alive(b["speaker"]):
			continue
		var feet := _point(b["speaker"], Vector2.ZERO)
		var ring := PackedVector2Array()
		for i in 25:
			var angle := TAU * float(i) / 24.0
			ring.append(feet + Vector2(cos(angle) * 23.0, sin(angle) * 8.0) * _unit)
		var ring_color := Color(1.0, 0.80, 0.30, 1.0) if bool(b["lord"]) else Color(1.0, 0.97, 0.86, 1.0)
		draw_polyline(ring, Color(0.08, 0.06, 0.04, 0.75), 5.0 * _unit, true)
		draw_polyline(ring, ring_color, 2.5 * _unit, true)
	for b in bubbles:
		if not bool(b["visible"]):
			continue
		var rect: Rect2 = b["panel"]
		var tip: Vector2 = b["tip"]
		var is_lord := bool(b["lord"])
		var style: StyleBoxFlat = _lord_style if is_lord else _member_style
		if not is_lord:
			var border := Color(0.30, 0.48, 0.72, 1.0)
			match str(b["job"]):
				"dps":
					border = Color(0.72, 0.34, 0.28, 1.0)
				"healer":
					border = Color(0.25, 0.55, 0.34, 1.0)
				"mage":
					border = Color(0.48, 0.34, 0.70, 1.0)
			if bool(b["enemy"]):
				border = Color(0.75, 0.18, 0.16, 1.0)
			style.border_color = border
		draw_style_box(style, rect)
		if not rect.grow(1.0).has_point(tip):
			var half := 8.0 * _unit
			var a := Vector2.ZERO
			var c := Vector2.ZERO
			if tip.y >= rect.end.y:
				var x := clampf(tip.x, rect.position.x + half + 8.0, rect.end.x - half - 8.0)
				a = Vector2(x - half, rect.end.y - 2.0)
				c = Vector2(x + half, rect.end.y - 2.0)
			elif tip.y <= rect.position.y:
				var x := clampf(tip.x, rect.position.x + half + 8.0, rect.end.x - half - 8.0)
				a = Vector2(x - half, rect.position.y + 2.0)
				c = Vector2(x + half, rect.position.y + 2.0)
			elif tip.x < rect.position.x:
				var y := clampf(tip.y, rect.position.y + half + 6.0, rect.end.y - half - 6.0)
				a = Vector2(rect.position.x + 2.0, y - half)
				c = Vector2(rect.position.x + 2.0, y + half)
			else:
				var y := clampf(tip.y, rect.position.y + half + 6.0, rect.end.y - half - 6.0)
				a = Vector2(rect.end.x - 2.0, y - half)
				c = Vector2(rect.end.x - 2.0, y + half)
			var base := (a + c) * 0.5
			var max_tail := 20.0 * _unit
			if base.distance_to(tip) > max_tail:
				tip = base + (tip - base).normalized() * max_tail
			draw_colored_polygon(PackedVector2Array([a, tip, c]), style.bg_color)
			draw_line(a, tip, style.border_color, 2.0, true)
			draw_line(c, tip, style.border_color, 2.0, true)
		var fs := int(b["font_size"])
		var font: Font = _bold if is_lord else _font
		var y := rect.position.y + 7.0 * _unit
		if is_lord:
			var hs := int(round(16.0 * _unit))
			draw_string(_bold, Vector2(rect.position.x + 12.0 * _unit, y + _bold.get_ascent(hs)), tr("COMMON_LORD_2"), HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(1.0, 0.80, 0.30))
			y += float(b["header"])
		var color := Color(1.0, 0.97, 0.88) if is_lord else Color(0.13, 0.11, 0.09)
		for line in b["lines"]:
			draw_string(font, Vector2(rect.position.x, y + font.get_ascent(fs)), str(line), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, color)
			y += float(b["line_h"])


func _bubble_bounds() -> Rect2:
	return Rect2(Vector2(8, 8) * _unit, size - Vector2(16, 16) * _unit - Vector2(0, bottom_pad))
