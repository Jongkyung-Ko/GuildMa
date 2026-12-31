extends Control

## Guild home stage: every member gathers in the main hall at hunting size.
## The lord's party stands on the dais, other parties group on the floor and
## chat about the duty they are on. Hovering a member fades in a short summary.

signal member_pressed(member_id: String)

const I18n = preload("res://scripts/core/i18n.gd")
const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")
const CharacterBaseScript = preload("res://scripts/combat/character_base.gd")
const TALK_PATH := "res://data/ui/guild_hall_talk.json"

## Slots below are written on this canvas; the art is the same picture at 2x.
const STAGE := Vector2(1072.0, 422.0)
const MAX_BUBBLES := 4
const BUBBLE_ALPHA := 0.6
const BUBBLE_SEC := 4.5
const REPLY_DELAY_SEC := 2.0
const TALK_GAP_SEC := 1.4
const FADE_IN_SEC := 0.18
const FADE_OUT_SEC := 0.3

const LORD_SLOT := Vector2(534, 206)
const DAIS_SLOTS := [
	Vector2(444, 206), Vector2(626, 208), Vector2(364, 212), Vector2(722, 212), Vector2(792, 206),
]
const CARPET_SLOTS := [Vector2(500, 352), Vector2(572, 356), Vector2(536, 398)]
## One party on a rug: loose circle. Two: tighter circles. More: one row each.
const CIRCLE := [
	Vector2(-88, 2), Vector2(-4, -10), Vector2(92, -2), Vector2(-48, 54), Vector2(50, 52),
]
const RUG_X := 200.0
const RUG_Y := 330.0
const ROW_TOP := 292.0
const ROW_BOTTOM := 402.0

## Quiet breathing. The lord's party only for now; true gives it to every member.
const BreathShader = preload("res://shaders/idle_breath.gdshader")
const BREATH_EVERYONE := false
const BREATH_SEC := 3.0
const BREATH_RISE := 3.0  ## Screen units the head travels.

## The hover summary is English in every language, by the owner's choice.
const JOB_EN := {"lord": "Lord", "tank": "Tank", "dps": "DPS", "healer": "Healer", "mage": "Mage"}

const JOB_BORDER := {
	"lord": Color(0.82, 0.68, 0.32),
	"tank": Color(0.42, 0.62, 0.86),
	"dps": Color(0.86, 0.42, 0.36),
	"healer": Color(0.38, 0.74, 0.48),
	"mage": Color(0.62, 0.46, 0.86),
}

var _talk: Dictionary = {}
var _actors: Dictionary = {}  ## member id -> Control
var _groups: Array = []  ## {"party": id, "ids": [], "side": int, "tag": Control}
var _signature := ""
var _large := false  ## Phone layout: bigger text.
var _selected_party := ""
var _talking := false
var _bubbles: Array = []  ## {"id", "node", "left"}
var _pending: Array = []  ## {"ids", "text", "left"}
var _gap := 0.6
var _last_group := -1
var _last_lines: Dictionary = {}
var _card: PanelContainer
var _card_member := ""
var _card_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TALK_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_talk = parsed


## Where the backdrop goes so it covers the panel; extra height is cut from the wall.
static func backdrop_rect(area: Vector2) -> Rect2:
	var s := maxf(area.x / STAGE.x, area.y / STAGE.y)
	var sz := STAGE * s
	return Rect2(Vector2((area.x - sz.x) * 0.5, area.y - sz.y), sz)


func refresh(large: bool, selected_party: String) -> void:
	_selected_party = selected_party
	var groups := _build_groups()
	## Clock ticks refresh the screen often. Rebuild only when the crowd changes.
	var sig := str([size, large, TranslationServer.get_locale()])
	for g in groups:
		sig += "|%s:%d" % [g.party, g.side]
		for mid in g.ids:
			var m: Dictionary = GameState.get_member_by_id(mid)
			sig += ",%s/%s/%s" % [mid, m.get("job", ""), LookCatalogScript.draw_dir(m)]
	if sig != _signature:
		_signature = sig
		_large = large
		_rebuild(groups)
	_refresh_tags()
	for actor in _actors.values():
		(actor as Control).queue_redraw()
	if _card_member != "":
		_fill_card(_card_member)


func set_talking(on: bool) -> void:
	_talking = on
	if not on:
		_hide_card()


func member_ids() -> Array:
	return _actors.keys()


func actor_for(member_id: String) -> Control:
	return _actors.get(member_id)


func bubble_count() -> int:
	return _bubbles.size()


## Lines this party would use now, by what it is doing.
func talk_kind(party_id: String) -> String:
	if party_id == "":
		return "free"
	if party_id == GameState.expedition_party_id:
		return "lord"
	if GameState.is_mine_party(party_id):
		return "mine"
	if GameState.is_party_training(party_id):
		return "train"
	var party := _party(party_id)
	if str(party.get("duty_status", "")) == "running":
		return str(party.get("duty", "idle"))
	return "idle"


func say(member_id: String, text: String) -> void:
	var actor := _actors.get(member_id) as Control
	if actor == null or text == "":
		return
	for b in _bubbles.duplicate():
		if b.id == member_id:
			_drop_bubble(b)
	while _bubbles.size() >= MAX_BUBBLES:
		_drop_bubble(_bubbles[0])
	var node := _make_bubble(text, str(actor.get_meta("job")))
	add_child(node)
	node.size = node.get_combined_minimum_size()
	node.position = _bubble_spot(actor, node)
	node.modulate.a = 0.0
	node.create_tween().tween_property(node, "modulate:a", 1.0, FADE_IN_SEC)
	_bubbles.append({"id": member_id, "node": node, "left": BUBBLE_SEC})


## A line that fits what this member's party is doing.
func say_something(member_id: String) -> void:
	for g in _groups:
		if g.ids.has(member_id):
			var pair := _pick_pair(g)
			if not pair.is_empty():
				say(member_id, _line(str(pair[0]), g.party))
			return


func _party(pid: String) -> Dictionary:
	for p in GameState.guild_party_list:
		if typeof(p) == TYPE_DICTIONARY and str(p.get("id", "")) == pid:
			return p
	return {}


func _build_groups() -> Array:
	var out: Array = []
	var placed := {}
	var lord_pid: String = GameState.expedition_party_id
	var dais: Array = GameState.get_guild_party(lord_pid)
	for m in GameState.members:
		if str(m.get("job", "")) == "lord":
			dais.erase(str(m.get("id", "")))
			dais.push_front(str(m.get("id", "")))
			break
	dais = dais.filter(func(mid): return not GameState.get_member_by_id(str(mid)).is_empty())
	for mid in dais:
		placed[str(mid)] = true
	out.append({"party": lord_pid, "ids": dais, "side": 0, "tag": null})
	var side := -1
	for pid in GameState.list_guild_party_ids():
		if pid == lord_pid:
			continue
		var ids: Array = []
		for mid in GameState.get_guild_party(pid):
			if not placed.has(str(mid)) and not GameState.get_member_by_id(str(mid)).is_empty():
				ids.append(str(mid))
				placed[str(mid)] = true
		if ids.is_empty():
			continue
		out.append({"party": pid, "ids": ids, "side": side, "tag": null})
		side = -side
	var free: Array = []
	for m in GameState.members:
		if not placed.has(str(m.get("id", ""))):
			free.append(str(m.get("id", "")))
	if free.size() <= CARPET_SLOTS.size():
		if not free.is_empty():
			out.append({"party": "", "ids": free, "side": 2, "tag": null})
	else:
		for i in range(0, free.size(), 5):
			out.append({"party": "", "ids": free.slice(i, i + 5), "side": side, "tag": null})
			side = -side
	return out


func _rebuild(groups: Array) -> void:
	_hide_card(true)
	_bubbles.clear()
	_pending.clear()
	_actors.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_card = null
	_groups = groups
	_last_group = -1
	var spots: Array = []
	for side in [-1, 1]:
		var here := _groups.filter(func(g): return g.side == side)
		for i in here.size():
			_place_floor_group(here[i], i, here.size(), side, spots)
	for g in _groups:
		if g.side == 0:
			for i in g.ids.size():
				var is_lord := str(GameState.get_member_by_id(g.ids[i]).get("job", "")) == "lord"
				var has_lord := str(GameState.get_member_by_id(g.ids[0]).get("job", "")) == "lord"
				var at: Vector2 = LORD_SLOT if is_lord else DAIS_SLOTS[(i - (1 if has_lord else 0)) % DAIS_SLOTS.size()]
				spots.append([g.ids[i], at, at.x > LORD_SLOT.x, g.party])
		elif g.side == 2:
			for i in g.ids.size():
				spots.append([g.ids[i], CARPET_SLOTS[i], i == 1, ""])
	## Lower on the floor is closer to the viewer.
	spots.sort_custom(func(a, b): return a[1].y < b[1].y)
	var r := backdrop_rect(size)
	var s := r.size.x / STAGE.x
	for spot in spots:
		_add_actor(spot[0], r.position + spot[1] * s, spot[2], spot[3])
	for g in _groups:
		if g.tag != null:
			add_child(g.tag)


func _place_floor_group(g: Dictionary, index: int, count: int, side: int, spots: Array) -> void:
	var n: int = g.ids.size()
	for i in n:
		var at: Vector2
		var inward: bool
		if count <= 2:
			var tight := 1.0 if count == 1 else 0.6
			var cx := RUG_X if count == 1 else (118.0 if index == 0 else 318.0)
			var off: Vector2 = CIRCLE[i % CIRCLE.size()]
			at = Vector2(cx + off.x * tight, RUG_Y + off.y)
			inward = off.x > 0.0
		else:
			var step := (ROW_BOTTOM - ROW_TOP) / float(count - 1)
			at = Vector2(48.0 + 70.0 * i + (18.0 if index % 2 == 1 else 0.0), ROW_TOP + step * index)
			inward = i >= 3
		if side > 0:
			## Mirror the whole rug, so facing flips with it.
			at.x = STAGE.x - at.x
			inward = not inward
		spots.append([g.ids[i], at, inward, g.party])
	if g.party == "":
		return
	var anchor := Vector2(344.0, 375.0)
	if count == 2:
		anchor = Vector2(118.0 if index == 0 else 318.0, 408.0)
	elif count > 2:
		## End of the row, by the carpet.
		anchor = Vector2(412.0, ROW_TOP + (ROW_BOTTOM - ROW_TOP) / float(count - 1) * index - 16.0)
	g.tag = _make_tag(count == 1)
	g.tag.set_meta("anchor", anchor)
	g.tag.set_meta("side", side)


func _add_actor(mid: String, foot: Vector2, face_left: bool, party_id: String) -> void:
	var member: Dictionary = GameState.get_member_by_id(mid)
	var job := str(member.get("job", "dps"))
	var dir := LookCatalogScript.draw_dir(member)
	var root := Control.new()
	root.name = "Actor_%s" % mid
	root.set_meta("member_id", mid)
	root.set_meta("job", job)
	root.set_meta("party_id", party_id)
	root.position = foot
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_draw_ground.bind(root))
	add_child(root)

	## Same art, foot pivot and scale as the hunting ground.
	var scl := CharacterBaseScript.BASE_SPRITE_SCALE * SpriteFactory.ally_scale(dir)
	var pivot := SpriteFactory.ally_pivot(job, dir)
	var spr := AnimatedSprite2D.new()
	spr.name = "Sprite"
	spr.sprite_frames = SpriteFactory.ally_frames(job, dir)
	spr.animation = &"idle"
	spr.stop()
	spr.frame = 0
	spr.centered = false
	spr.offset = -pivot
	spr.scale = Vector2(-scl if face_left else scl, scl)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if BREATH_EVERYONE or party_id == GameState.expedition_party_id:
		var mat := ShaderMaterial.new()
		mat.shader = BreathShader
		mat.set_shader_parameter("foot", pivot)
		mat.set_shader_parameter("rise", BREATH_RISE / scl)
		mat.set_shader_parameter("period", BREATH_SEC)
		## Golden-ratio steps keep neighbours out of time with each other.
		mat.set_shader_parameter("phase", fmod(_actors.size() * 0.618, 1.0))
		spr.material = mat
	root.add_child(spr)

	var body := Rect2(-18, -56, 36, 58)
	root.set_meta("head", body.position.y)
	var btn := Button.new()
	btn.name = "Hit"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.position = body.position
	btn.size = body.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.mouse_entered.connect(_show_card.bind(mid))
	btn.mouse_exited.connect(func():
		if _card_member == mid:
			_hide_card()
	)
	btn.button_down.connect(func(): member_pressed.emit(mid))
	root.add_child(btn)
	_actors[mid] = root


func _draw_ground(root: Control) -> void:
	var mid := str(root.get_meta("member_id"))
	root.draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.3))
	root.draw_circle(Vector2.ZERO, 17.0, Color(0.03, 0.02, 0.04, 0.5))
	if mid == GameState.selected_guild_member_id:
		root.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, UIStyle.GOLD_BRIGHT, 3.0)
	elif _selected_party != "" and str(root.get_meta("party_id")) == _selected_party:
		root.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, Color(0.15, 1.0, 1.0, 0.75), 2.0)
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _make_tag(two_lines: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "PartyTag"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("two_lines", two_lines)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.16, 0.9)
	sb.border_color = UIStyle.GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vb)
	var head := UIStyle.label("", 17 if _large else 12, UIStyle.GOLD_BRIGHT)
	head.name = "Head"
	vb.add_child(head)
	var sub := UIStyle.label("", 15 if _large else 11, UIStyle.TEXT)
	sub.name = "Sub"
	sub.visible = two_lines
	vb.add_child(sub)
	return box


func _refresh_tags() -> void:
	var r := backdrop_rect(size)
	var s := r.size.x / STAGE.x
	for g in _groups:
		if g.tag == null:
			continue
		var tag := g.tag as PanelContainer
		var kind := talk_kind(g.party)
		var party := _party(g.party)
		var left := ""
		if kind == "train" and str(party.get("train_status", "")) == "running":
			left = tr("GAME_LEFT") % I18n.a(GameState._format_game_minutes(GameState.party_training_left_min(g.party)))
		else:
			left = GameState.duty_remaining_text(party)
		if left == "":
			left = tr("COMMON_NO_DUTY_SET") if kind == "idle" else tr("COMMON_IN_PROGRESS")
		(tag.get_child(0).get_node("Head") as Label).text = "%s · %s" % [
			GameState.guild_party_label(g.party), GameState.duty_label("" if kind == "idle" else kind)
		]
		(tag.get_child(0).get_node("Sub") as Label).text = left
		tag.size = Vector2.ZERO
		tag.size = tag.get_combined_minimum_size()
		var anchor: Vector2 = tag.get_meta("anchor")
		if int(tag.get_meta("side")) > 0:
			anchor.x = STAGE.x - anchor.x
		var at := r.position + anchor * s - tag.size * 0.5
		tag.position = Vector2(
			clampf(at.x, 4.0, maxf(4.0, size.x - tag.size.x - 4.0)),
			minf(at.y, size.y - tag.size.y - 4.0)
		)


func _process(delta: float) -> void:
	for b in _bubbles.duplicate():
		b.left -= delta
		if b.left <= 0.0:
			_drop_bubble(b)
	if not _talking or not is_visible_in_tree():
		return
	for p in _pending.duplicate():
		p.left -= delta
		if p.left <= 0.0:
			_pending.erase(p)
			if _bubbles.size() < MAX_BUBBLES:
				say(_clearest_speaker(p.ids, p.text), p.text)
	_gap -= delta
	if _gap <= 0.0:
		_gap = TALK_GAP_SEC
		if _bubbles.size() + _pending.size() <= MAX_BUBBLES - 2:
			_start_talk()


## One group speaks, then another member of the same group answers.
func _start_talk() -> void:
	if _groups.is_empty():
		return
	for step in range(1, _groups.size() + 1):
		var gi := (_last_group + step) % _groups.size()
		var g: Dictionary = _groups[gi]
		var ids: Array = g.ids.duplicate()
		if ids.is_empty() or _bubbles.any(func(b): return ids.has(b.id)) or _pending.any(func(p): return ids.has(p.ids[0])):
			continue
		var pair := _pick_pair(g)
		if pair.is_empty():
			continue
		_last_group = gi
		var opening := _line(str(pair[0]), g.party)
		## On the dais the lord always opens.
		var first: String = ids[0] if g.side == 0 else _clearest_speaker(ids, opening)
		say(first, opening)
		ids.erase(first)
		if not ids.is_empty() and pair.size() > 1:
			_pending.append({"ids": ids, "text": _line(str(pair[1]), g.party), "left": REPLY_DELAY_SEC})
		return


## A random member whose bubble would hide nobody; else the one that hides least.
func _clearest_speaker(ids: Array, text: String) -> String:
	var order := ids.duplicate()
	order.shuffle()
	var probe := _make_bubble(text, "")
	add_child(probe)
	probe.size = probe.get_combined_minimum_size()
	var best := str(order[0])
	var best_cost := INF
	for mid in order:
		_bubble_spot(_actors[mid], probe)
		var cost: float = probe.get_meta("cost")
		if cost < best_cost:
			best_cost = cost
			best = str(mid)
		if cost < 1.0:
			break
	remove_child(probe)
	probe.free()
	return best


func _pick_pair(g: Dictionary) -> Array:
	var kind := talk_kind(g.party)
	var pool: Array = _talk.get(kind, _talk.get("idle", []))
	if pool.is_empty():
		return []
	var fresh := range(pool.size())
	fresh.erase(int(_last_lines.get(kind, -1)))
	var pick: int = fresh.pick_random() if not fresh.is_empty() else 0
	_last_lines[kind] = pick
	return pool[pick]


func _line(text: String, party_id: String) -> String:
	return I18n.t(text).replace("{target}", I18n.t(GameState.duty_target_label(_party(party_id))))


func _make_bubble(text: String, job: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Bubble"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.94, 0.86, BUBBLE_ALPHA)
	var border: Color = JOB_BORDER.get(job, UIStyle.GOLD)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 3
	box.add_theme_stylebox_override("panel", sb)
	var lab := UIStyle.label(text, 18 if _large else 13, Color(0.09, 0.07, 0.06))
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lab)
	box.draw.connect(func():
		var tip: Vector2 = box.get_meta("tip", Vector2(box.size.x * 0.5, box.size.y + 8.0))
		var x := clampf(tip.x, 12.0, box.size.x - 12.0)
		var y := 0.0 if tip.y < 0.0 else box.size.y
		box.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y), Vector2(x + 6, y), tip]), border)
	)
	return box


## Close to the speaker: over the head or under the feet, wherever it hides least.
func _bubble_spot(actor: Control, node: Control) -> Vector2:
	var sz := node.size
	var head := actor.position + Vector2(0, float(actor.get_meta("head")) - 9.0)
	var feet := actor.position + Vector2(0, 12.0)
	var best := Vector2.ZERO
	var best_cost := INF
	for step in [0, -1, 1, 2]:
		for slide in [0.5, 0.3, 0.7, 0.12, 0.88]:
			var y: float = feet.y if step < 0 else head.y - sz.y - (sz.y + 5.0) * step
			var at := Vector2(
				clampf(head.x - sz.x * slide, 4.0, maxf(4.0, size.x - sz.x - 4.0)),
				clampf(y, 4.0, maxf(4.0, size.y - sz.y - 3.0))
			)
			var cost: float = absf(slide - 0.5) * 0.5 + (0.4 if step < 0 else 1.6 * step)
			var rect := Rect2(at, sz).grow(3.0)
			## Never over another bubble, nor its tail, if avoidable.
			var tail := _tail_rect(at, sz, _tip(actor, at.y > actor.position.y))
			for b in _bubbles:
				var body := Rect2(b.node.position, b.node.size)
				var its_tail := _tail_rect(body.position, body.size, body.position + b.node.get_meta("tip"))
				if rect.intersects(body) or tail.intersects(body) or rect.intersects(its_tail):
					cost += 100.0
			for g in _groups:
				if g.tag != null and rect.intersects(Rect2(g.tag.position, g.tag.size)):
					cost += 3.0
			for other in _actors.values():
				if rect.intersects(_body_rect(other)):
					cost += 2.0 if other != actor else 6.0
			if cost < best_cost:
				best_cost = cost
				best = at
	## The tail reaches the speaker even when the bubble had to move away.
	node.set_meta("cost", best_cost)
	node.set_meta("tip", _tip(actor, best.y > actor.position.y) - best)
	return best


## Where a tail touches the speaker: under the feet or just over the head.
func _tip(actor: Control, below: bool) -> Vector2:
	return actor.position + Vector2(0, 4.0 if below else float(actor.get_meta("head")) - 1.0)


func _tail_rect(at: Vector2, sz: Vector2, tip: Vector2) -> Rect2:
	var root := Vector2(clampf(tip.x, at.x + 12.0, at.x + sz.x - 12.0), at.y if tip.y < at.y else at.y + sz.y)
	return Rect2(root, Vector2.ZERO).expand(tip).grow_individual(6.0, 0.0, 6.0, 0.0)


func _body_rect(actor: Control) -> Rect2:
	return Rect2(actor.position + Vector2(-14, -52), Vector2(28, 52))


func _drop_bubble(b: Dictionary) -> void:
	_bubbles.erase(b)
	var node := b.node as Control
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 0.0, FADE_OUT_SEC)
	tw.tween_callback(node.queue_free)


func _show_card(mid: String) -> void:
	if _card == null:
		_card = PanelContainer.new()
		_card.name = "MemberCard"
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.z_index = 8
		_card.modulate.a = 0.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.12, 0.9)
		sb.border_color = Color(UIStyle.GOLD, 0.7)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 1
		sb.content_margin_bottom = 2
		_card.add_theme_stylebox_override("panel", sb)
		add_child(_card)
	if _card_member != mid:
		_card.modulate.a = 0.0
	_card_member = mid
	_card.visible = true
	_fill_card(mid)
	_fade_card(1.0)


func _hide_card(now: bool = false) -> void:
	_card_member = ""
	if _card == null or not is_instance_valid(_card):
		return
	if now:
		if _card_tween:
			_card_tween.kill()
		_card.visible = false
	else:
		_fade_card(0.0)


func _fade_card(to: float) -> void:
	if _card_tween:
		_card_tween.kill()
	_card_tween = _card.create_tween()
	_card_tween.tween_property(_card, "modulate:a", to, FADE_IN_SEC)
	if to == 0.0:
		_card_tween.tween_callback(_card.hide)


func _fill_card(mid: String) -> void:
	var m: Dictionary = GameState.get_member_by_id(mid)
	var actor := _actors.get(mid) as Control
	if _card == null or m.is_empty() or actor == null:
		return
	for c in _card.get_children():
		_card.remove_child(c)
		c.queue_free()
	var fs := 14 if _large else 11
	var pv: Dictionary = GameState.compute_combat_preview(m)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	_card.add_child(vb)
	var job := str(m.get("job", ""))
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 6)
	vb.add_child(head)
	head.add_child(UIStyle.label(_english_name(str(m.get("name", ""))), fs + 1, UIStyle.GOLD_BRIGHT))
	head.add_child(UIStyle.label("%s Lv.%d" % [JOB_EN.get(job, job), int(m.get("level", 1))], fs, UIStyle.TEXT))
	head.add_child(UIStyle.label("CP %s" % GameState.format_combat_power(int(pv.get("cp", 0))), fs, UIStyle.GOLD_BRIGHT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 0)
	vb.add_child(grid)
	## Members recover HP at home; only MP is stored between fights.
	var mp_max := int(pv.get("mp", 0))
	var mp := int(roundf(clampf(float(m.get("mp", mp_max)), 0.0, float(mp_max))))
	for text in [
		"HP %d" % int(pv.get("hp", 0)), "MP %d" % mp if mp == mp_max else "MP %d/%d" % [mp, mp_max],
		"ATK %d" % int(pv.get("atk", 0)), "DEF %d" % int(pv.get("def", 0)),
		"MATK %d" % int(pv.get("matk", 0)), "MDEF %d" % int(pv.get("mdef", 0)),
	]:
		grid.add_child(UIStyle.label(text, fs, UIStyle.TEXT))
	_card.size = Vector2.ZERO
	_card.size = _card.get_combined_minimum_size()
	_card.position = _card_spot(actor)


## Beside or above the member, on the side that covers the fewest others.
func _card_spot(actor: Control) -> Vector2:
	var sz := _card.size
	var p := actor.position
	var best := Vector2.ZERO
	var best_cost := INF
	for at: Vector2 in [
		Vector2(p.x + 28.0, p.y - 30.0 - sz.y * 0.5), Vector2(p.x - 28.0 - sz.x, p.y - 30.0 - sz.y * 0.5),
		Vector2(p.x + 28.0, p.y - 30.0 - sz.y), Vector2(p.x - 28.0 - sz.x, p.y - 30.0 - sz.y),
		Vector2(p.x - sz.x * 0.5, p.y - 66.0 - sz.y), Vector2(p.x - sz.x * 0.5, p.y + 10.0),
	]:
		var to := Vector2(
			clampf(at.x, 6.0, maxf(6.0, size.x - sz.x - 6.0)), clampf(at.y, 6.0, maxf(6.0, size.y - sz.y - 6.0))
		)
		var rect := Rect2(to, sz)
		var cost := to.distance_to(at) * 0.01 + (50.0 if rect.intersects(_body_rect(actor)) else 0.0)
		for other in _actors.values():
			if other != actor and rect.intersects(_body_rect(other)):
				cost += 1.0
		for b in _bubbles:
			if rect.intersects(Rect2(b.node.position, b.node.size)):
				cost += 0.6
		if cost < best_cost:
			best_cost = cost
			best = to
	return best


## Names the player typed have no English entry and stay as written.
func _english_name(member_name: String) -> String:
	var table := load("res://data/i18n/data.en.translation") as Translation
	var en := String(table.get_message(member_name)) if table else ""
	return en if en != "" else member_name
