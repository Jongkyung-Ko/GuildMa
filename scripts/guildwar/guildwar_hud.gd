extends Control

## Battle HUD for guild wars: guild HP on top, member status and item tray on the left,
## party orders and lord policy at the bottom. Everything is painted in one pass and
## hit-tested from the same rects, so the picture and the touch areas cannot drift apart.

const I18n = preload("res://scripts/core/i18n.gd")

signal order_pressed(party: int, order: String)
signal policy_pressed(policy: String)
signal all_front_pressed
signal retreat_pressed
signal speed_pressed
## `target` is null when the item picks its own target.
signal item_used(item_id: String, target)
## The picture changed and has to be shown again.
signal repainted

const TOP_H := 60.0
const BOTTOM_H := 176.0
const LEFT_RATIO := 0.216 ## Same share of the screen as the siege side panel.
const ITEM_COLS := 4
const ITEM_ROWS := 3
const CHECK_SEC := 0.1

const GOLD := Color(0.72, 0.58, 0.29)
const GOLD_LIT := Color(1.0, 0.85, 0.3)
const INK := Color(0.95, 0.92, 0.85)
const HP_TONE := Color(0.38, 0.82, 0.38)
const LOW_TONE := Color(0.94, 0.27, 0.2)
const MP_TONE := Color(0.3, 0.58, 0.95)
const LOW_HP := 0.3
const KIND_TONE := {
	"heal": Color(0.36, 0.65, 0.34), "buff": Color(0.79, 0.56, 0.2), "summon": Color(0.54, 0.41, 0.81),
}
## Item names are cut to fit a slot, in this order.
const SHORT_NAMES := {
	"ko": [["단체 체력 물약", "단체 체력"], ["단체 마나 물약", "단체 마나"], ["체력 물약", "체력"], ["마나 물약", "마나"], [" 소환", ""], [" AI봇", "봇"]],
	"en": [["Health Potion", "HP"], ["Mana Potion", "MP"], [" Summon", ""], [" AI Bot", " Bot"]],
	"zh_CN": [["生命药水", "生命"], ["魔力药水", "魔力"], ["召唤", ""], ["AI机器人", "机器人"]],
}
const ORDERS := [["front", "GUILDWAR_FRONT", "atk"], ["support", "GUILDWAR_SUPPORT", "shield"], ["rear", "GUILDWAR_REAR", "heal"]]
const POLICIES := [["attack", "GUILDWAR_ADVANCE", "COMMON_ATTACK", "burst"], ["rear", "GUILDWAR_REAR", "GUILDWAR_SUPPORT", "crown"]]
const ICONS := {
	"atk": "res://assets/icons/stat/stat_atk.png",
	"shield": "res://assets/icons/stat/stat_def.png",
	"heal": "res://assets/icons/skill/skill_heal.png",
	"crown": "res://assets/icons/skill/skill_command.png",
	"burst": "res://assets/icons/skill/skill_burst.png",
	"speed": "res://assets/icons/action/action_fast_forward.png",
	"cancel": "res://assets/icons/action/action_cancel.png",
	"retreat": "res://assets/icons/action/action_home.png",
	"ally": "res://assets/icons/siege/faction_ally.png",
	"enemy": "res://assets/icons/siege/faction_enemy.png",
	"job_lord": "res://assets/icons/job/job_leader.png",
	"job_tank": "res://assets/icons/job/job_tank.png",
	"job_dps": "res://assets/icons/job/job_dealer.png",
	"job_healer": "res://assets/icons/job/job_healer.png",
	"job_mage": "res://assets/icons/job/job_mage.png",
	"st_barrier": "res://assets/icons/skill/core/SK_HLR_003_ICON.png",
	"st_taunt": "res://assets/icons/skill/core/SK_TNK_002_ICON.png",
	"st_slow": "res://assets/icons/skill/core/SK_MAG_003_ICON.png",
	"st_atk": "res://assets/icons/skill/core/SK_DPS_001_ICON.png",
	"st_def": "res://assets/icons/skill/core/SK_TNK_001_ICON.png",
}
const FACE_DIR := "res://assets/sprites/characters/"
const FACE_BY_JOB := {
	"lord": "party_detail/portrait_lord_aren.png", "tank": "party_detail/portrait_tank_garen.png",
	"dps": "party_detail/portrait_dps_risa.png", "healer": "party_detail/portrait_healer_seira.png",
	"mage": "party_detail/portrait_mage_kai.png",
}

var field = null
var armed_item := "" ## A single-target item waiting for a member.
var page := 0

var _names := {"atk": "", "def": ""}
var _title := ""
var _colors: Array = []
var _roster: Array = [] ## Per party, the fighters in seat order, fallen ones included.
var _slots: Array = [] ## Item rows flattened to ITEM_COLS per row. {} is an empty slot.
var _tex: Dictionary = {}
var _hits: Array = [] ## [{rect, id, args}] in paint order.
var _pressed_id := ""
var _notice := ""
var _notice_t := 0.0
var _check_t := 0.0
var _seen := 0 ## Hash of what the last picture showed.
static var _baked: Dictionary = {} ## Prepared pictures, shared between fights.
var _boxes: Dictionary = {}


static func left_width(view: Vector2) -> float:
	return floorf(view.x * LEFT_RATIO)


func setup(p_field, ally_name: String, enemy_name: String, title: String, colors: Array) -> void:
	field = p_field
	_names = {"atk": ally_name, "def": enemy_name}
	_title = title
	_colors = colors
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for p in range(field.orders.atk.size()):
		_roster.append(field.members_of("atk", p))
	for key in ICONS:
		_tex[key] = bake(ICONS[key], 112, "frame")
	for row in _roster:
		for f in row:
			_tex["face_%s" % f.member_id] = _face(f)
	_slots = _build_slots()
	field.orders_changed.connect(refresh)
	refresh()


# --- Pictures ---

static func bake(path: String, px: int, mode: String) -> Texture2D:
	var key := "%s|%d|%s" % [path, px, mode]
	if not _baked.has(key):
		_baked[key] = _bake(path, px, mode)
	return _baked[key]


## "frame" trims the soft edge around framed icons, "item" lifts art off its black card.
static func _bake(path: String, px: int, mode: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	match mode:
		"frame":
			if w >= 200 and not path.contains("/siege/"):
				img = img.get_region(Rect2i(int(w * 0.115), int(h * 0.115), int(w * 0.77), int(h * 0.77)))
		"face":
			if w >= 200:
				img = img.get_region(Rect2i(int(w * 0.1), int(h * 0.06), int(w * 0.84), int(h * 0.84)))
	img.resize(px, int(round(float(px) * img.get_height() / img.get_width())), Image.INTERPOLATE_TRILINEAR)
	if mode == "item":
		_drop_black(img)
		var used := img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			img = img.get_region(used)
	return ImageTexture.create_from_image(img)


static func _drop_black(img: Image) -> void:
	var corner := img.get_pixel(1, 1)
	if corner.a < 0.9 or corner.v > 0.1:
		return
	var data := img.get_data()
	for i in range(0, data.size(), 4):
		data[i + 3] = mini(255, int(maxi(data[i], maxi(data[i + 1], data[i + 2])) * 3.2))
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)


func _face(f) -> Texture2D:
	var m: Dictionary = GameState.get_member_by_id(f.member_id) if GameState else {}
	return bake(face_path(m if not m.is_empty() else {"job": f.job}), 128, "face")


static func face_path(m: Dictionary) -> String:
	var path := str(m.get("portrait", ""))
	if path != "" and ResourceLoader.exists(path):
		return path
	return FACE_DIR + str(FACE_BY_JOB.get(str(m.get("job", "")), FACE_BY_JOB.dps))


# --- Item tray ---

static func item_kind(item: Dictionary) -> String:
	if str(item.get("summon_role", "")) != "":
		return "summon"
	if float(item.get("heal", 0)) > 0.0 or float(item.get("heal_mp", 0)) > 0.0:
		return "heal"
	return "buff"


## One kind per row, so the tray reads as recovery / strengthening / summons.
func _build_slots() -> Array:
	var kinds := {"heal": [], "buff": [], "summon": []}
	for item in GuildwarSetup.usable_items(GameState):
		kinds[item_kind(item)].append(item)
	var out: Array = []
	for kind in ["heal", "buff", "summon"]:
		var row: Array = kinds[kind]
		for i in range(maxi(ITEM_COLS, int(ceil(row.size() / float(ITEM_COLS))) * ITEM_COLS)):
			if i < row.size():
				var id := str(row[i].id)
				_tex["item_%s" % id] = bake(str(row[i].get("icon", "")), 112, "item")
				out.append({"id": id, "name": _short(str(row[i].get("name", id))), "kind": kind})
			else:
				out.append({"id": "", "name": "", "kind": kind})
	return out


static func _short(name_ko: String) -> String:
	var out := I18n.t(name_ko)
	for pair in SHORT_NAMES.get(I18n.current(), []):
		out = out.replace(pair[0], pair[1])
	return out


func page_count() -> int:
	return maxi(1, int(ceil(_slots.size() / float(ITEM_COLS * ITEM_ROWS))))


func press_item(item_id: String) -> void:
	if item_id == "" or GameState.inventory_qty(item_id) <= 0:
		return
	if armed_item == item_id:
		## Second tap: give it to whoever needs it most.
		armed_item = ""
		item_used.emit(item_id, null)
	elif GuildwarSetup.needs_target(GameState.get_item(item_id)):
		armed_item = item_id
	else:
		armed_item = ""
		item_used.emit(item_id, null)
	refresh()


func press_member(f) -> void:
	if armed_item == "" or f.is_dead:
		return
	var id := armed_item
	armed_item = ""
	item_used.emit(id, f)
	refresh()


func notice(text: String) -> void:
	_notice = text
	_notice_t = 2.2
	refresh()


func _process(delta: float) -> void:
	_notice_t = maxf(0.0, _notice_t - delta)
	for party in _roster:
		for f in party:
			if is_instance_valid(f):
				f.effect_notes.tick(delta) ## Real time, so 2x and 4x leave it readable.
	_check_t += delta
	if _check_t < CHECK_SEC or field == null:
		return
	_check_t = 0.0
	if field.outcome != "":
		armed_item = ""
	var now := _state_hash()
	if now != _seen:
		_seen = now
		refresh()


func refresh() -> void:
	queue_redraw()
	repainted.emit()


## Everything the picture depends on, rounded to what a bar can show.
func _state_hash() -> int:
	var row: Array = [armed_item, page, _pressed_id, _notice if _notice_t > 0.0 else "", field.speed, size]
	for side in ["atk", "def"]:
		var now := 0.0
		var full := 0.0
		var alive := 0
		for f in field.members_of(side):
			full += f.hp_max
			if f.is_dead:
				continue
			now += f.hp
			alive += 1
		row.append_array([alive, int(now / maxf(1.0, full) * 200.0)])
	for party in _roster:
		for f in party:
			row.append_array([f.is_dead, int(f.hp_ratio() * 40.0), int(f.mp / maxf(1.0, f.mp_max) * 40.0), status_icons(f), f.effect_notes.short()])
	for slot in _slots:
		if str(slot.id) != "":
			row.append(GameState.inventory_qty(str(slot.id)))
	return row.hash()


## Screen areas that carry paint.
func painted_rects() -> Array:
	var left := left_width(size)
	var out: Array = [
		Rect2(0, 0, size.x, TOP_H), Rect2(0, TOP_H, left, size.y - TOP_H - BOTTOM_H),
		Rect2(0, size.y - BOTTOM_H, size.x, BOTTOM_H),
	]
	if armed_item != "" or _notice_t > 0.0:
		out.append(Rect2(left, size.y - BOTTOM_H - 80.0, minf(560.0, size.x - left), 80.0))
	return out


# --- Input ---

func _has_point(p: Vector2) -> bool:
	for h in _hits:
		if h.rect.has_point(p):
			return true
	return p.y < TOP_H or p.y > size.y - BOTTOM_H or p.x < left_width(size)


func _gui_input(event: InputEvent) -> void:
	handle_input(event)


func handle_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var hit := _hit_at(click.position)
	if click.pressed:
		_pressed_id = str(hit.get("key", ""))
	else:
		if _pressed_id != "" and _pressed_id == str(hit.get("key", "")):
			_activate(hit)
		_pressed_id = ""
	refresh()


func _hit_at(p: Vector2) -> Dictionary:
	for i in range(_hits.size() - 1, -1, -1):
		if _hits[i].rect.has_point(p):
			return _hits[i]
	return {}


func _activate(hit: Dictionary) -> void:
	if field == null or field.outcome != "":
		return
	if AudioManager:
		AudioManager.play_ui_click()
	var a: Array = hit.args
	match str(hit.id):
		"order":
			order_pressed.emit(a[0], a[1])
		"policy":
			policy_pressed.emit(a[0])
		"all_front":
			all_front_pressed.emit()
		"retreat":
			retreat_pressed.emit()
		"speed":
			speed_pressed.emit()
		"item":
			press_item(a[0])
		"member":
			press_member(a[0])
		"cancel":
			armed_item = ""
		"page":
			page = (page + 1) % page_count()


func _hit(rect: Rect2, id: String, args: Array = []) -> bool:
	var key := "%s%s" % [id, args]
	_hits.append({"rect": rect, "id": id, "args": args, "key": key})
	return key == _pressed_id


# --- Painting ---

func _box(rect: Rect2, bg: Color, edge: Color, width: int = 2, radius: int = 7, glow: Color = Color.TRANSPARENT) -> void:
	var key := "%s%s%d%d%s" % [bg.to_html(), edge.to_html(), width, radius, glow.to_html()]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = edge
		s.set_border_width_all(width)
		s.set_corner_radius_all(radius)
		if glow.a > 0.0:
			s.shadow_color = glow
			s.shadow_size = 7
		_boxes[key] = s
	draw_style_box(_boxes[key], rect)


func _pic(key: String, rect: Rect2, tone: Color = Color.WHITE) -> void:
	var t: Texture2D = _tex.get(key)
	if t == null:
		return
	var s := t.get_size()
	var k := minf(rect.size.x / s.x, rect.size.y / s.y)
	draw_texture_rect(t, Rect2(rect.get_center() - s * k * 0.5, s * k), false, tone)


func _bar(rect: Rect2, ratio: float, tone: Color, from_right: bool = false) -> void:
	draw_rect(rect.grow(1.0), Color(0, 0, 0, 0.9))
	draw_rect(rect, Color(0.05, 0.06, 0.08))
	var w := rect.size.x * clampf(ratio, 0.0, 1.0)
	if w < 0.5:
		return
	var x := rect.end.x - w if from_right else rect.position.x
	draw_rect(Rect2(x, rect.position.y, w, rect.size.y), tone)
	draw_rect(Rect2(x, rect.position.y, w, rect.size.y * 0.4), tone.lightened(0.3))


func _text(text: String, rect: Rect2, px: int, tone: Color = INK, align: int = HORIZONTAL_ALIGNMENT_CENTER, outline: int = 0) -> void:
	text = I18n.t(text)
	var font: Font = UIStyle.ui_font_bold if UIStyle.ui_font_bold != null else UIStyle.draw_font()
	var base := rect.position.y + (rect.size.y + font.get_ascent(px) - font.get_descent(px)) * 0.5
	var at := Vector2(rect.position.x, base)
	if outline > 0:
		draw_string_outline(font, at, text, align, rect.size.x, px, outline, Color(0, 0, 0, 0.9))
	draw_string(font, at, text, align, rect.size.x, px, tone)


func _draw() -> void:
	if field == null:
		return
	_hits.clear()
	_draw_top()
	_draw_left()
	_draw_bottom()
	_draw_prompt()


func _draw_top() -> void:
	var w := size.x
	_box(Rect2(0, 0, w, TOP_H), Color(0.1, 0.125, 0.18), GOLD, 2, 0)
	var mid := 230.0
	var wing := (w - mid - 72.0) * 0.5
	for side in ["atk", "def"]:
		var right: bool = side == "def"
		var x := wing + mid if right else 0.0
		var crest := Rect2(x + wing - 54 if right else x + 8, 7, 46, 46)
		_pic("enemy" if right else "ally", crest)
		var body := Rect2(x + 10 if right else x + 62, 6, wing - 72, 48)
		var tone := Color(1.0, 0.64, 0.59) if right else Color(0.65, 0.88, 1.0)
		var line := Rect2(body.position, Vector2(body.size.x, 26))
		var all: Array = field.members_of(side)
		var alive := 0
		var now := 0.0
		var full := 0.0
		for f in all:
			full += f.hp_max
			if not f.is_dead:
				alive += 1
				now += f.hp
		_text(_names[side], line, 19, tone, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
		_text("%d / %d" % [alive, all.size()], line, 18, INK, HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)
		_bar(Rect2(body.position + Vector2(0, 31), Vector2(body.size.x, 14)), now / maxf(1.0, full),
			Color(0.82, 0.25, 0.21) if right else Color(0.2, 0.53, 0.87), right)
	_text(_title, Rect2(wing, 0, mid, TOP_H), 21, Color(1.0, 0.88, 0.45))
	draw_line(Vector2(wing, 10), Vector2(wing, TOP_H - 10), Color(GOLD, 0.45), 1.0)
	draw_line(Vector2(wing + mid, 10), Vector2(wing + mid, TOP_H - 10), Color(GOLD, 0.45), 1.0)
	var fast := Rect2(w - 62, 5, 50, 50)
	var down := _hit(Rect2(w - 70, 0, 70, TOP_H), "speed")
	_pic("speed", fast.grow(-2.0 if down else 0.0))
	var tag := Rect2(w - 34, 36, 30, 20)
	_box(tag, Color(0.07, 0.05, 0.03), GOLD_LIT, 1, 8)
	_text("x%d" % int(field.speed), tag, 14)


func _draw_left() -> void:
	var w := left_width(size)
	var h := size.y - TOP_H - BOTTOM_H
	_box(Rect2(0, TOP_H, w, h), Color(0.135, 0.085, 0.05), GOLD, 2, 0)
	var pad := 7.0
	var head := 21.0
	var y := TOP_H + 3.0
	_text(tr("GUILDWAR_MEMBERS"), Rect2(0, y, w, head), 15, Color(1.0, 0.88, 0.45))
	y += head
	var body := h - head * 2.0 - 14.0
	var row_h := floorf(body * 0.5 / 3.0)
	for p in range(3):
		_draw_party_row(p, Rect2(pad, y, w - pad * 2.0, row_h - 4.0))
		y += row_h
	var pages := page_count()
	var bar := Rect2(0, y, w, head)
	_text(tr("COMMON_BATTLE_ITEMS") if pages == 1 else tr("GUILDWAR_BATTLE_ITEMS") % [page + 1, pages], bar, 15, Color(1.0, 0.88, 0.45))
	if pages > 1:
		_hit(bar.grow_individual(0, 4, 0, 4), "page")
	y += head + 1.0
	var gap := 5.0
	var cell := Vector2((w - pad * 2.0 - gap * 3.0) / 4.0, (TOP_H + h - 6.0 - y - gap * 2.0) / 3.0)
	for i in range(ITEM_COLS * ITEM_ROWS):
		var at := page * ITEM_COLS * ITEM_ROWS + i
		var r := Rect2(Vector2(pad + (i % ITEM_COLS) * (cell.x + gap), y + floorf(i / float(ITEM_COLS)) * (cell.y + gap)), cell)
		_draw_item(_slots[at] if at < _slots.size() else {"id": "", "name": "", "kind": "buff"}, r)


func _draw_party_row(p: int, r: Rect2) -> void:
	if p >= _roster.size():
		_box(r, Color(0.09, 0.06, 0.04), Color(1, 1, 1, 0.08), 1)
		return
	var tone: Color = _colors[p]
	_box(r, tone.darkened(0.82), Color(tone, 0.35), 1, 6)
	draw_rect(Rect2(r.position + Vector2(0, 3), Vector2(4, r.size.y - 6)), tone)
	var tag := Rect2(r.position + Vector2(5, 0), Vector2(25, r.size.y))
	_text(str(p + 1), Rect2(tag.position, Vector2(25, r.size.y * 0.5)), 20, tone)
	for o in ORDERS:
		if o[0] == field.order_of("atk", p):
			_pic(o[2], Rect2(tag.position + Vector2(1, r.size.y * 0.5), Vector2(23, 23)))
	var gap := 4.0
	var seat := (r.size.x - 36.0 - gap * 4.0) / 5.0
	for i in range(mini(5, _roster[p].size())):
		_draw_member(_roster[p][i], Rect2(r.position + Vector2(33.0 + i * (seat + gap), 3), Vector2(seat, r.size.y - 5)))


func _draw_member(f, r: Rect2) -> void:
	var face := Rect2(r.position, Vector2(r.size.x, r.size.y - 15.0))
	var hp: float = 0.0 if f.is_dead else f.hp_ratio()
	var aim: bool = armed_item != "" and not f.is_dead
	var low: bool = not f.is_dead and hp <= LOW_HP
	var edge := Color(0.66, 0.53, 0.26)
	var glow := Color.TRANSPARENT
	if f.is_dead:
		edge = Color(0.36, 0.32, 0.27)
	elif aim:
		edge = Color(0.49, 1.0, 0.48)
		glow = Color(0.39, 0.94, 0.42, 0.55)
	elif low:
		edge = Color(1.0, 0.3, 0.24)
		glow = Color(1.0, 0.2, 0.15, 0.6)
	if aim and _hit(r.grow(2.0), "member", [f]):
		edge = Color.WHITE
	_box(face, Color(0.1, 0.11, 0.22), edge, 2, 5, glow)
	var inner := face.grow(-2.0)
	var t: Texture2D = _tex.get("face_%s" % f.member_id)
	if t != null:
		## Fill the frame and keep the eyes: crop below the chin first.
		var s := t.get_size()
		var k := maxf(inner.size.x / s.x, inner.size.y / s.y)
		var part := inner.size / k
		draw_texture_rect_region(t, inner, Rect2(Vector2((s.x - part.x) * 0.5, (s.y - part.y) * 0.2), part),
			Color(0.22, 0.22, 0.24) if f.is_dead else Color.WHITE)
	_pic("job_%s" % f.job, Rect2(face.position + Vector2(1, 1), Vector2(17, 17)), Color(0.5, 0.5, 0.5) if f.is_dead else Color.WHITE)
	if f.is_dead:
		_text(tr("GUILDWAR_DOWN"), face, 14, Color(1.0, 0.6, 0.54), HORIZONTAL_ALIGNMENT_CENTER, 4)
	elif not f.effect_notes.is_empty():
		_draw_note(f.effect_notes, inner)
	else:
		var x := face.end.x - 1.0
		for key in status_icons(f):
			x -= 20.0
			_pic(key, Rect2(x, face.end.y - 21.0, 20, 20))
	_bar(Rect2(r.position.x + 1, face.end.y + 3, r.size.x - 2, 6), hp, LOW_TONE if low else HP_TONE)
	_bar(Rect2(r.position.x + 1, face.end.y + 11, r.size.x - 2, 4), 0.0 if f.is_dead or f.mp_max <= 0.0 else f.mp / f.mp_max, MP_TONE)


## What a skill or an item just changed, over the lower part of the portrait.
func _draw_note(notes: EffectNotes, r: Rect2) -> void:
	var n: Dictionary = notes.short()
	var tone := Color(notes.color(), 1.0)
	var one_line: bool = n.value == "" or n.label in ["HP", "MP"]
	var lines: Array = [n.label + " " + n.value if n.label in ["HP", "MP"] else n.label] if one_line else [n.label, n.value]
	var line_h := 13.0
	var back := Rect2(r.position.x, r.end.y - line_h * lines.size() - 2.0, r.size.x, line_h * lines.size() + 2.0)
	draw_rect(back, Color(0.03, 0.03, 0.06, 0.78))
	for i in lines.size():
		_fit_text(lines[i], Rect2(back.position + Vector2(0, 1.0 + line_h * i), Vector2(r.size.x, line_h)), 12, tone)
	if n.sec != "":
		var tag := Rect2(r.end.x - 23.0, r.position.y, 23.0, 14.0)
		draw_rect(tag, Color(0.03, 0.03, 0.06, 0.78))
		_fit_text(n.sec, tag, 11, INK)


func _fit_text(text: String, r: Rect2, px: int, tone: Color) -> void:
	var font: Font = UIStyle.ui_font_bold if UIStyle.ui_font_bold != null else UIStyle.draw_font()
	while px > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 1.0:
		px -= 1
	_text(text, r, px, tone)


## The two most pressing effects, trouble first.
static func status_icons(f) -> Array:
	var out: Array = []
	if f._stun_t > 0.0 or f._move_slow_t > 0.0 or f._aspd_slow_t > 0.0:
		out.append("st_slow")
	if f._taunt_target != null and is_instance_valid(f._taunt_target):
		out.append("st_taunt")
	if f._barrier > 0.0 or f._item_invulnerable:
		out.append("st_barrier")
	if f.atk > f._base_atk * 1.01 or f.matk > f._base_matk * 1.01:
		out.append("st_atk")
	if f.defense > f._base_def * 1.01 or f._damage_taken_mult < 0.99:
		out.append("st_def")
	return out.slice(0, 2)


func _draw_item(slot: Dictionary, r: Rect2) -> void:
	var tone: Color = KIND_TONE[slot.kind]
	var id := str(slot.id)
	if id == "":
		_box(r, Color(0.07, 0.045, 0.03), Color(tone, 0.22), 2, 6)
		return
	var qty: int = GameState.inventory_qty(id)
	var on := armed_item == id
	var dim := 0.35 if qty <= 0 else (0.5 if armed_item != "" and not on else 1.0)
	var down := qty > 0 and _hit(r, "item", [id])
	_box(r, tone.darkened(0.68 if not down else 0.45), Color.WHITE if on else Color(tone, dim), 3 if on else 2, 6,
		Color(1.0, 0.81, 0.24, 0.8) if on else Color.TRANSPARENT)
	_pic("item_%s" % id, Rect2(r.position + Vector2(4, 3), r.size - Vector2(8, 21)), Color(1, 1, 1, dim))
	var strip := Rect2(r.position.x + 2, r.end.y - 18, r.size.x - 4, 16)
	draw_rect(strip, Color(0, 0, 0, 0.6))
	_text(slot.name, strip, 12, Color(INK, maxf(dim, 0.6)))
	_text(str(qty), Rect2(r.end.x - 26, r.position.y + 1, 22, 18), 15, Color(1, 1, 1, maxf(dim, 0.6)), HORIZONTAL_ALIGNMENT_RIGHT, 5)


func _draw_bottom() -> void:
	var top := size.y - BOTTOM_H
	_box(Rect2(0, top, size.x, BOTTOM_H), Color(0.1, 0.125, 0.18), GOLD, 2, 0)
	var pad := 10.0
	var gap := 11.0
	var side_w := 148.0
	var lord_w := 224.0
	var card := (size.x - pad * 2.0 - side_w - lord_w - gap * 4.0) / 3.0
	var y := top + 9.0
	var h := BOTTOM_H - 18.0
	for p in range(3):
		_draw_card(p, Rect2(pad + p * (card + gap), y, card, h))
	_draw_lord(Rect2(pad + 3.0 * (card + gap), y, lord_w, h))
	var x := size.x - pad - side_w
	var half := (h - 7.0) * 0.5
	var go := Rect2(x, y, side_w, half)
	_wide_button(go, "atk", tr("COMMON_ALL"), tr("GUILDWAR_FRONT"), Color(0.42, 0.15, 0.1), Color(0.88, 0.42, 0.29), _hit(go, "all_front"))
	var out := Rect2(x, y + half + 7.0, side_w, half)
	_wide_button(out, "retreat", tr("COMMON_RETREAT_2"), "", Color(0.13, 0.17, 0.24), Color(0.5, 0.55, 0.65), _hit(out, "retreat"))


func _draw_card(p: int, r: Rect2) -> void:
	if p >= _roster.size():
		_box(r, Color(0.07, 0.09, 0.13), Color(1, 1, 1, 0.08), 1)
		return
	var tone: Color = _colors[p]
	var head := Rect2(r.position, Vector2(r.size.x, 40))
	_box(head, tone.darkened(0.8), Color(tone, 0.3), 1)
	var s := head.position + Vector2(4, 4)
	draw_colored_polygon(PackedVector2Array([s, s + Vector2(31, 0), s + Vector2(31, 23), s + Vector2(15.5, 33), s + Vector2(0, 23)]), tone)
	_text(str(p + 1), Rect2(s, Vector2(31, 27)), 20, Color(0.1, 0.08, 0.03))
	var x := s.x + 37.0
	var alive := 0
	var mp := 0.0
	var mp_full := 0.0
	for f in _roster[p]:
		var t: Texture2D = _tex.get("face_%s" % f.member_id)
		var c := Rect2(x, head.position.y + 8, 24, 24)
		_box(c.grow(1.0), Color(0.1, 0.11, 0.22), Color(tone, 0.3 if f.is_dead else 1.0), 2, 5)
		if t != null:
			var side := minf(t.get_size().x, t.get_size().y)
			draw_texture_rect_region(t, c.grow(-1.0), Rect2((t.get_size().x - side) * 0.5, 0, side, side), Color(0.22, 0.22, 0.24) if f.is_dead else Color.WHITE)
		x += 24.0
		if not f.is_dead:
			alive += 1
			mp += f.mp
			mp_full += f.mp_max
	x += 8.0
	var ratio: float = field.party_hp("atk", p)
	_bar(Rect2(x, head.position.y + 9, head.end.x - x - 8, 12), ratio, LOW_TONE if ratio <= LOW_HP else HP_TONE)
	_bar(Rect2(x, head.position.y + 25, head.end.x - x - 8, 7), mp / mp_full if mp_full > 0.0 else 0.0, MP_TONE)
	var gap := 6.0
	var bw := (r.size.x - gap * 2.0) / 3.0
	var by := head.end.y + 6.0
	for i in range(3):
		var o: Array = ORDERS[i]
		var b := Rect2(r.position.x + i * (bw + gap), by, bw, r.end.y - by)
		var on: bool = field.order_of("atk", p) == o[0]
		var down := alive > 0 and _hit(b, "order", [p, o[0]])
		_button(b, on, down)
		var tint := Color.WHITE if on or down else Color(0.66, 0.63, 0.6)
		if alive == 0:
			tint = Color(0.3, 0.3, 0.3)
		var icon := minf(60.0, b.size.y - 32.0)
		_pic(o[2], Rect2(b.get_center().x - icon * 0.5, b.position.y + 7, icon, icon), tint)
		_text(o[1], Rect2(b.position.x, b.end.y - 27, b.size.x, 23), 17, Color(1.0, 0.95, 0.75) if on else Color(INK, 0.75 if alive > 0 else 0.35))


func _button(r: Rect2, on: bool, down: bool) -> void:
	if on:
		_box(r, Color(0.5, 0.36, 0.12), GOLD_LIT, 2, 8, Color(1.0, 0.78, 0.23, 0.4))
	else:
		_box(r, Color(0.28, 0.21, 0.13) if down else Color(0.16, 0.12, 0.08), Color(0.55, 0.44, 0.22), 2, 8)


func _draw_lord(r: Rect2) -> void:
	var lord = field.lord_of("atk")
	var pic := Rect2(r.position, Vector2(82, r.size.y))
	_box(pic, Color(0.1, 0.11, 0.22), GOLD_LIT, 2, 8)
	if lord != null:
		var t: Texture2D = _tex.get("face_%s" % lord.member_id)
		var inner := Rect2(pic.position + Vector2(3, 3), pic.size - Vector2(6, 24))
		if t != null:
			var s := t.get_size()
			var k := maxf(inner.size.x / s.x, inner.size.y / s.y)
			var part := inner.size / k
			draw_texture_rect_region(t, inner, Rect2((s - part) * 0.5, part), Color(0.25, 0.25, 0.27) if lord.is_dead else Color.WHITE)
		_pic("job_lord", Rect2(pic.position + Vector2(3, 3), Vector2(27, 27)))
		var hp: float = 0.0 if lord.is_dead else lord.hp_ratio()
		_bar(Rect2(pic.position.x + 5, pic.end.y - 18, pic.size.x - 10, 7), hp, LOW_TONE if hp <= LOW_HP else HP_TONE)
		_bar(Rect2(pic.position.x + 5, pic.end.y - 9, pic.size.x - 10, 4), lord.mp / maxf(1.0, lord.mp_max), MP_TONE)
	var half := (r.size.y - 7.0) * 0.5
	for i in range(2):
		var q: Array = POLICIES[i]
		var b := Rect2(r.position.x + 89, r.position.y + i * (half + 7.0), r.size.x - 89, half)
		var on: bool = field.lord_policy("atk") == q[0]
		var down := _hit(b, "policy", [q[0]])
		_button(b, on, down)
		_icon_lines(b, q[3], q[1], q[2], 42.0, Color.WHITE if on or down else Color(0.66, 0.63, 0.6), Color(1.0, 0.95, 0.75) if on else Color(INK, 0.75))


func _wide_button(r: Rect2, icon: String, a: String, b: String, bg: Color, edge: Color, down: bool) -> void:
	_box(r, bg.lightened(0.12) if down else bg, edge, 2, 8)
	_icon_lines(r, icon, a, b, 46.0, Color.WHITE, INK)


func _icon_lines(r: Rect2, icon: String, a: String, b: String, px: float, tint: Color, ink: Color) -> void:
	_pic(icon, Rect2(r.position.x + 8, r.get_center().y - px * 0.5, px, px), tint)
	var x := r.position.x + px + 14.0
	var w := r.end.x - x - 4.0
	if b == "":
		_text(a, Rect2(x, r.position.y, w, r.size.y), 18, ink, HORIZONTAL_ALIGNMENT_LEFT)
		return
	_text(a, Rect2(x, r.get_center().y - 22, w, 22), 17, ink, HORIZONTAL_ALIGNMENT_LEFT)
	_text(b, Rect2(x, r.get_center().y, w, 22), 17, ink, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_prompt() -> void:
	var x := left_width(size) + 14.0
	var y := size.y - BOTTOM_H - 70.0
	if armed_item != "":
		var item: Dictionary = GameState.get_item(armed_item)
		var r := Rect2(x, y, 326, 58)
		_box(r, Color(0.07, 0.05, 0.03, 0.94), GOLD_LIT, 2, 9)
		_pic("item_%s" % armed_item, Rect2(x + 8, y + 8, 42, 42))
		_text(str(item.get("name", "")), Rect2(x + 58, y + 5, 210, 24), 17, Color(1.0, 0.88, 0.45), HORIZONTAL_ALIGNMENT_LEFT)
		_text(tr("GUILDWAR_TAP_A_MEMBER_TO_HEAL"), Rect2(x + 58, y + 28, 210, 24), 16, INK, HORIZONTAL_ALIGNMENT_LEFT)
		var close := Rect2(r.end.x - 52, y + 6, 46, 46)
		_pic("cancel", close.grow(-2.0 if _hit(close, "cancel") else 0.0))
	elif _notice_t > 0.0:
		var font: Font = UIStyle.ui_font_bold if UIStyle.ui_font_bold != null else UIStyle.draw_font()
		var w := font.get_string_size(_notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 32.0
		var r2 := Rect2(x, y + 20, w, 38)
		_box(r2, Color(0.07, 0.05, 0.03, 0.9), GOLD, 2, 9)
		_text(_notice, r2, 17)
