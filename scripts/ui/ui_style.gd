extends Node

## Shared UI colors/styles + embedded Korean font + PC/mobile display adapt.
## Landscape-only game. Design size stays 1280×720 (town hotspots / facility shell
## assume that width). Aspect EXPAND fills landscape windows without letterboxing;
## portrait is out of scope (no dedicated portrait layout).
## Fonts are static OTFs shipped in the project (no OS / variable-font reliance).

const I18n = preload("res://scripts/core/i18n.gd")
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const PANEL_BG := Color(0.11, 0.13, 0.2, 0.94)
const PANEL_BG_SOFT := Color(0.14, 0.16, 0.24, 0.9)
const TEXT := Color(0.95, 0.93, 0.88)
const TEXT_DIM := Color(0.72, 0.7, 0.64)
const DANGER := Color(0.9, 0.35, 0.35)
const OK := Color(0.45, 0.85, 0.5)
const SHADE := Color(0.035, 0.03, 0.095)

const FONT_REGULAR_PATH := "res://assets/fonts/NotoSansKR-Regular.otf"
const FONT_BOLD_PATH := "res://assets/fonts/NotoSansKR-Bold.otf"

## Sample used to force glyph rasterization for Hangul + UI ASCII on web.
const FONT_WARMUP := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789" \
	+ "가나다라마바사아자차카타파하한글길드마스터상점대장간여관훈련창고의무의뢰사냥전투" \
	+ "공격방어체력경험치골드명성파티적새게임이어하기설정마을시설구매장착강화부상출정" \
	+ "미니맵현재위치이동가능클리어한방보스방연결된출구출현몬스터이동하기북쪽남쪽동쪽서쪽" \
	+ "전투중에는이동할수없습니다화살표탐험승리패배자동기본방침" \
	+ "전투결과레벨업계속획득한아이템없음" \
	+ "물약사용보유선택칸교체마나소모품없음회복" \
	+ "전술집중해제치유우선후퇴태세방어클릭대상" \
	+ "개인전원파티따름닫기멤버성향지정백업불능처치" \
	+ "늑대가죽참나무목재멧돼지리넨천구리광석못자연의결정그림자분쇄힘줄마력핵기억의파편빛의" \
	+ "세계지도출발마을성채프로스트하임엘더우드어비스칼아이스크라운엘드리아" \
	+ "인간의세계엘프의세계오크의세계실바렌이슬가반딧불골서리잎별무리안개샘이끼문덩굴다리황혼잎루나실아르카디아실피드" \
	+ "남부화산마왕수문장증표지하층입장불가최초격파둥지어비스칼점령길드기준레벨현재" \
	+ "피의깃발뼈문북소리골잿가루쇠사슬늑대이빨용암목해골능검은굴그롬가르카르가쉬모르둠" \
	+ "달빛맹약은빛성약고대수호붉은깃발철엄니잿불군단루미엘아르웬실바나그롬카르갈굴단" \
	+ "공성전공격군수비군남은시간중앙광장점령도전장현황서문중문동문군주버프" \
	+ "전투아이템미니맵지휘예비병력투입탱커마법사힐러병력격돌방어교전대기중" \
	+ "디버그모드켜짐꺼짐모든장소입장아군즉시부활금화명성최대로유지확인용" \
	+ "회계소병원석상세금수입수령미수령시급정산주기성문입장" \
	+ "채취남은고갈배치광산마석량잔여시간당" \
	+ "소요시간경과남은시간훈련중레벨업파티단위" \
	+ "—·/()[]{}.,!?:+-%"

var ui_font: Font = null
var ui_font_bold: Font = null
var app_theme: Theme = null
var _mobile_like: bool = false


func _init() -> void:
	I18n.apply_saved()


## For tests and captures. The menu buttons call I18n.choose, which also saves.
func set_language(lang: String) -> void:
	I18n.set_language(lang)


func _ready() -> void:
	_setup_embedded_font_theme()
	_apply_display_adapt()
	var win := get_window()
	if win and not win.size_changed.is_connected(_apply_display_adapt):
		win.size_changed.connect(_apply_display_adapt)
	var root_vp := get_tree().root
	if root_vp and not root_vp.size_changed.is_connected(_apply_display_adapt):
		root_vp.size_changed.connect(_apply_display_adapt)


func _setup_embedded_font_theme() -> void:
	if ResourceLoader.exists(FONT_REGULAR_PATH):
		ui_font = load(FONT_REGULAR_PATH) as Font
	else:
		push_warning("UIStyle: missing embedded font %s" % FONT_REGULAR_PATH)
		return

	if ResourceLoader.exists(FONT_BOLD_PATH):
		ui_font_bold = load(FONT_BOLD_PATH) as Font
	else:
		ui_font_bold = ui_font

	## Simplified Chinese characters that Noto Sans KR lacks.
	ui_font.fallbacks = [load(I18n.FONT_REGULAR_SC)]
	if ui_font_bold != ui_font:
		ui_font_bold.fallbacks = [load(I18n.FONT_BOLD_SC)]

	_warm_font_cache()

	app_theme = Theme.new()
	app_theme.default_font = ui_font
	app_theme.default_font_size = 16

	for type_name in [
		"Label", "Button", "LineEdit", "OptionButton", "CheckBox",
		"AcceptDialog", "Window", "PopupMenu", "ItemList", "Tree",
		"TextEdit", "CodeEdit", "TooltipLabel"
	]:
		app_theme.set_font("font", type_name, ui_font)
		app_theme.set_font_size("font_size", type_name, 16)

	# Buttons prefer bold for readability
	app_theme.set_font("font", "Button", ui_font_bold)
	app_theme.set_font_size("font_size", "Button", 16)

	app_theme.set_font("normal_font", "RichTextLabel", ui_font)
	app_theme.set_font("bold_font", "RichTextLabel", ui_font_bold)
	app_theme.set_font("italics_font", "RichTextLabel", ui_font)
	app_theme.set_font("bold_italics_font", "RichTextLabel", ui_font_bold)
	app_theme.set_font("mono_font", "RichTextLabel", ui_font)
	app_theme.set_font_size("normal_font_size", "RichTextLabel", 14)
	app_theme.set_font_size("bold_font_size", "RichTextLabel", 14)

	app_theme.set_stylebox("normal", "Button", button_normal())
	app_theme.set_stylebox("hover", "Button", button_hover())
	app_theme.set_stylebox("pressed", "Button", button_pressed())
	app_theme.set_stylebox("disabled", "Button", button_disabled())

	# Apply as early as possible so every subsequent Control inherits Korean glyphs.
	get_tree().root.theme = app_theme


func _warm_font_cache() -> void:
	if ui_font == null:
		return
	for size in [11, 13, 14, 15, 16, 17, 18, 20, 22, 28, 56]:
		ui_font.get_string_size(FONT_WARMUP, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		if ui_font_bold != null and ui_font_bold != ui_font:
			ui_font_bold.get_string_size(FONT_WARMUP, HORIZONTAL_ALIGNMENT_LEFT, -1, size)


func apply_font(control: Control, size: int = -1) -> void:
	if ui_font == null or control == null:
		return
	if control is RichTextLabel:
		var rtl := control as RichTextLabel
		rtl.add_theme_font_override("normal_font", ui_font)
		rtl.add_theme_font_override("bold_font", ui_font_bold if ui_font_bold else ui_font)
		if size > 0:
			rtl.add_theme_font_size_override("normal_font_size", size)
			rtl.add_theme_font_size_override("bold_font_size", size)
	elif control is Button:
		control.add_theme_font_override("font", ui_font_bold if ui_font_bold else ui_font)
		if size > 0:
			control.add_theme_font_size_override("font_size", size)
	else:
		control.add_theme_font_override("font", ui_font)
		if size > 0:
			control.add_theme_font_size_override("font_size", size)


func is_mobile_like() -> bool:
	return _mobile_like


func draw_font() -> Font:
	## Prefer embedded Noto Sans KR for CanvasItem.draw_string (maps / custom draw).
	if ui_font != null:
		return ui_font
	return ThemeDB.fallback_font


func _detect_mobile_like() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	var win := get_window()
	if win == null:
		return false
	var sz := win.size
	if sz.x <= 0 or sz.y <= 0:
		return false
	var portrait := sz.y > sz.x
	var narrow := sz.x < 900
	if OS.has_feature("web") and (portrait or narrow):
		return true
	if DisplayServer.is_touchscreen_available() and (portrait or sz.x < 700):
		return true
	return false


func _apply_display_adapt() -> void:
	var win := get_window()
	if win == null:
		return
	_mobile_like = _detect_mobile_like()

	# Keep 1280×720 design size globally — absolute town/facility layouts depend on it.
	# EXPAND: landscape phones (e.g. 844×390) fill the screen without side letterboxing.
	win.content_scale_size = Vector2i(1280, 720)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if _mobile_like:
		if app_theme:
			app_theme.default_font_size = 18
			app_theme.set_font_size("font_size", "Button", 18)
			app_theme.set_font_size("font_size", "Label", 17)
			app_theme.set_font_size("normal_font_size", "RichTextLabel", 15)
	else:
		if app_theme:
			app_theme.default_font_size = 16
			app_theme.set_font_size("font_size", "Button", 16)
			app_theme.set_font_size("font_size", "Label", 16)
			app_theme.set_font_size("normal_font_size", "RichTextLabel", 14)


static func panel_style(active: bool = false) -> StyleBoxFlat:
	# Painted collage crops are unreliable as 9-slice sources; keep coherent flat panels.
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG if not active else Color(0.18, 0.16, 0.1, 0.95)
	outline(s, active)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s



static func button_normal() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.2, 0.16, 0.1, 1)
	s.border_color = GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func button_hover() -> StyleBoxFlat:
	var s := button_normal()
	s.bg_color = Color(0.32, 0.26, 0.14, 1)
	s.border_color = GOLD_BRIGHT
	return s


static func button_pressed() -> StyleBoxFlat:
	var s := button_normal()
	s.bg_color = Color(0.45, 0.34, 0.14, 1)
	s.border_color = GOLD_BRIGHT
	return s


static func button_disabled() -> StyleBoxFlat:
	var s := button_normal()
	s.bg_color = Color(0.12, 0.12, 0.14, 1)
	s.border_color = Color(0.35, 0.33, 0.3)
	return s


static func apply_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", button_normal())
	btn.add_theme_stylebox_override("hover", button_hover())
	btn.add_theme_stylebox_override("pressed", button_pressed())
	btn.add_theme_stylebox_override("disabled", button_disabled())
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 0.85))
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style_node := _ui_style_autoload()
	if style_node:
		style_node.apply_font(btn)
		if style_node.is_mobile_like():
			btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 48.0)
	# UI click SFX once per button (audio wiring only — no layout change).
	if not btn.has_meta("_gm_click_sfx"):
		btn.set_meta("_gm_click_sfx", true)
		btn.pressed.connect(_play_ui_click_sfx)


## Slim blue menu buttons of the world map and the town top bar.
const SLIM_LINE := Color(0.31, 0.45, 0.69)
const SLIM_CHOSEN := [Color(0.16, 0.3, 0.56), Color(0.56, 0.76, 1.0)]


## Dark blue frame that goes with the slim buttons.
static func slim_panel_style() -> StyleBoxFlat:
	var box := panel_style()
	box.bg_color = Color(0.045, 0.068, 0.12, 0.95)
	box.border_color = Color(SLIM_LINE, 0.6)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	return box


## look: [fill, border]
static func slim_button_box(look: Array) -> StyleBoxFlat:
	var box := button_normal()
	box.bg_color = look[0]
	box.border_color = look[1]
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	return box


## main: the most important action, filled brighter.
static func apply_slim_button(btn: Button, main := false) -> void:
	apply_button(btn)
	btn.add_theme_stylebox_override("normal", slim_button_box([Color(0.13, 0.27, 0.53), Color(0.42, 0.62, 0.95)] if main else [Color(0.075, 0.115, 0.2), Color(SLIM_LINE, 0.75)]))
	btn.add_theme_stylebox_override("hover", slim_button_box([Color(0.18, 0.35, 0.66), Color(0.6, 0.79, 1.0)] if main else [Color(0.115, 0.18, 0.31), Color(0.5, 0.68, 0.94)]))
	btn.add_theme_stylebox_override("pressed", slim_button_box(SLIM_CHOSEN))
	btn.add_theme_stylebox_override("hover_pressed", slim_button_box(SLIM_CHOSEN))
	btn.add_theme_stylebox_override("disabled", slim_button_box([Color(0.06, 0.075, 0.11), Color(0.2, 0.25, 0.34)]))
	# The engine's grey focus ring does not fit these buttons.
	var focus := slim_button_box([Color.TRANSPARENT, SLIM_CHOSEN[1]])
	focus.draw_center = false
	focus.shadow_size = 0
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.58, 0.68))
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(state, Color.WHITE)


static func gradient(tint: Color, direction: Vector2, offsets: Array, alphas: Array) -> GradientTexture2D:
	var colors := PackedColorArray()
	for alpha in alphas:
		colors.append(Color(tint, alpha))
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(offsets)
	ramp.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.width = 256
	texture.height = 256
	texture.fill_to = direction
	return texture


## Dark gradient over a full-screen background, so text stays readable without a panel.
static func shade(direction: Vector2, offsets: Array, alphas: Array) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = gradient(SHADE, direction, offsets, alphas)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Button without a box, for the title and the save slots. Pointing at it focuses it, so the mouse
## and the arrow keys share one mark (add_focus_mark).
static func text_button(text: String, font_size: int, height: int) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	apply_text_look(b, font_size, height)
	b.mouse_entered.connect(func():
		if b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	return b


## The look of text_button for a button that already exists. Hovering does not take the focus, so
## Space or Enter cannot press a battle button the mouse only passed over.
static func apply_text_look(b: Button, font_size: int, height: int, side_margin: int = 0) -> void:
	apply_button(b)
	b.custom_minimum_size.y = height
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxEmpty.new()
		if side_margin > 0:
			box.content_margin_left = side_margin
			box.content_margin_right = side_margin
		b.add_theme_stylebox_override(state, box)
	b.add_theme_font_override("font", _ui_style_autoload().ui_font)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_disabled_color", Color(TEXT_DIM, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	b.add_theme_constant_override("outline_size", 3)


## Button on a dark bar or window: a gold outline and a light fill, so it reads as a button.
static func apply_outlined_button(b: Button, font_size: int, height: int, side_margin: int) -> void:
	apply_text_look(b, font_size, height)
	b.set_meta("side_margin", side_margin)
	fill_outlined_button(b, false)


## `filled` marks the chosen option or the main action.
static func fill_outlined_button(b: Button, filled: bool) -> void:
	var looks := { ## [fill, border]
		"normal": [Color(0.42, 0.31, 0.09) if filled else Color(0.17, 0.15, 0.20, 0.95), GOLD_BRIGHT if filled else Color(GOLD, 0.8)],
		"hover": [Color(0.54, 0.40, 0.12) if filled else Color(0.29, 0.25, 0.23), GOLD_BRIGHT],
		"pressed": [Color(0.42, 0.31, 0.09), GOLD_BRIGHT],
		"disabled": [Color(0.10, 0.10, 0.14, 0.8), Color(TEXT_DIM, 0.35)],
		"focus": [Color(0, 0, 0, 0), GOLD_BRIGHT],
	}
	for state in looks:
		var s := StyleBoxFlat.new()
		s.bg_color = looks[state][0]
		s.border_color = looks[state][1]
		s.set_border_width_all(outline_width())
		s.set_corner_radius_all(4)
		s.content_margin_left = b.get_meta("side_margin", 10)
		s.content_margin_right = b.get_meta("side_margin", 10)
		b.add_theme_stylebox_override(state, s)
	b.add_theme_font_override("font", _ui_style_autoload().ui_font_bold if filled else _ui_style_autoload().ui_font)
	b.add_theme_color_override("font_color", GOLD_BRIGHT if filled else TEXT)


## Button that floats over the battlefield: it needs a back, so it is a small window.
static func apply_float_button(b: Button, font_size: int) -> void:
	apply_button(b)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := hud_style()
		box.set_content_margin_all(4)
		if state == "hover" or state == "pressed":
			box.border_color = GOLD_BRIGHT
		elif state == "disabled":
			box.border_color = Color(TEXT_DIM, 0.3)
		b.add_theme_stylebox_override(state, box)
	b.add_theme_font_size_override("font_size", font_size)


## Phones shrink the 1280×720 design, so text is drawn larger there.
static func is_big_text() -> bool:
	var node := _ui_style_autoload()
	return node != null and (node.is_mobile_like() or node.get_window().size.y < 500)


static func hairline(alpha: float, vertical: bool = false) -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(GOLD, alpha)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width := 2 if is_big_text() else 1
	line.custom_minimum_size = Vector2(width, 0) if vertical else Vector2(0, width)
	return line


## Thin flat bar in the manner of the volume sliders.
static func style_bar(bar: ProgressBar, color: Color) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(TEXT_DIM, 0.25)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)


static func style_scroll(bar: ScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(TEXT_DIM, 0.12)
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(GOLD, 0.6) if state == "grabber" else GOLD_BRIGHT
		bar.add_theme_stylebox_override(state, grab)


static func add_focus_mark(b: Button) -> void:
	var mark := TextureRect.new()
	mark.texture = gradient(GOLD, Vector2(1, 0), [0.0, 1.0], [0.32, 0.0])
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.offset_left = -14
	mark.show_behind_parent = true
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = false
	b.add_child(mark)
	var bar := ColorRect.new()
	bar.color = GOLD_BRIGHT
	bar.anchor_bottom = 1.0
	bar.offset_right = 2
	bar.offset_top = 7
	bar.offset_bottom = -7
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(bar)
	var fonts := _ui_style_autoload()
	b.focus_entered.connect(func():
		mark.show()
		b.add_theme_font_override("font", fonts.ui_font_bold))
	b.focus_exited.connect(func():
		mark.hide()
		b.add_theme_font_override("font", fonts.ui_font))


static func _play_ui_click_sfx() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var audio := tree.root.get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_ui_click"):
		audio.play_ui_click()


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var style_node := _ui_style_autoload()
	if style_node:
		# On mobile, bump small HUD labels a bit without changing PC sizes.
		var final_size := size
		if style_node.is_mobile_like() and size <= 16:
			final_size = size + 1
		style_node.apply_font(l, final_size)
	return l


## Thin small digits break up when the canvas is scaled to the window, so battle numbers are bold.
static func number_label(text: String, size: int, color: Color = TEXT) -> Label:
	var number := label(text, size, color)
	var face := FontVariation.new()
	face.base_font = _ui_style_autoload().ui_font_bold
	if is_big_text():
		face.spacing_glyph = 1 ## Keeps the digits apart on a phone.
	number.add_theme_font_override("font", face)
	return number


static func _ui_style_autoload() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/UIStyle")


static func make_panel(active: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(active))
	return p


## Speech bubble shared by the guild hall and guild war. See-through back, solid text.
## The lord speaks in a dark bubble. The label is the first child.
static func speech_bubble(text: String, font_size: int, lord: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.11, 0.06, 0.75) if lord else Color(0.98, 0.95, 0.87, 0.75)
	style.border_color = Color(1.0, 0.8, 0.3) if lord else Color(0.35, 0.45, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", style)
	var lab := label(text, font_size, Color(1.0, 0.95, 0.8) if lord else Color(0.12, 0.12, 0.16))
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lab)
	return box


## Row of language buttons for the title and settings screens. Their names never change.
static func language_row(font_size: int, height: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "LanguageRow"
	row.add_theme_constant_override("separation", 20)
	for lang in I18n.LANGS:
		var b := text_button(lang[1], font_size, height)
		b.name = "Lang_%s" % lang[0]
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		mark_chosen(b, lang[0] == I18n.current())
		b.pressed.connect(I18n.choose.bind(lang[0]))
		row.add_child(b)
	return row


## Underline for the chosen one in a row of text buttons.
static func mark_chosen(b: Button, chosen: bool) -> void:
	var line := b.get_node_or_null("Chosen") as ColorRect
	if line == null:
		line = ColorRect.new()
		line.name = "Chosen"
		line.color = GOLD_BRIGHT
		line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
	line.visible = chosen
	var fonts := _ui_style_autoload()
	line.offset_top = -outline_width()
	b.add_theme_font_override("font", fonts.ui_font_bold if chosen else fonts.ui_font)
	b.add_theme_color_override("font_color", GOLD_BRIGHT if chosen else TEXT)


## Frame outline shared by the settings window and every menu frame: a hairline in soft gold.
## A chosen frame keeps the same line in bright gold.
static func outline(s: StyleBoxFlat, active: bool = false) -> void:
	s.border_color = GOLD_BRIGHT if active else Color(GOLD, 0.5)
	s.set_border_width_all(outline_width())
	s.set_corner_radius_all(4)


## One unit can vanish on a phone, where the whole screen is scaled down.
static func outline_width() -> int:
	return 2 if is_big_text() else 1


## Floating window with a hairline border.
static func window_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(SHADE, 0.98)
	outline(s)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 24
	return s


## window_style for panels that stay on the battlefield: slightly see-through, almost no shadow.
static func apply_menu(menu: PopupMenu, font_size: int) -> void:
	var box := hud_style()
	box.bg_color.a = 0.98
	menu.add_theme_stylebox_override("panel", box)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.29, 0.25, 0.23)
	hover.set_corner_radius_all(4)
	menu.add_theme_stylebox_override("hover", hover)
	menu.add_theme_font_override("font", _ui_style_autoload().ui_font)
	menu.add_theme_font_size_override("font_size", font_size)
	menu.add_theme_constant_override("v_separation", 10)
	menu.add_theme_color_override("font_color", TEXT)
	menu.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	menu.add_theme_color_override("font_disabled_color", Color(TEXT_DIM, 0.75))


static func hud_style() -> StyleBoxFlat:
	var s := window_style()
	s.bg_color = Color(SHADE, 0.88)
	s.shadow_size = 4
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


## Keeps the keyboard inside a window that lies over another screen.
static func keep_focus_in(window: Control) -> void:
	var vp := window.get_viewport()
	var last := [vp.gui_get_focus_owner()]
	var watch := func(now: Control):
		if window.is_ancestor_of(now):
			last[0] = now
		elif is_instance_valid(last[0]) and last[0] != null and window.is_ancestor_of(last[0]):
			(func():
				if is_instance_valid(last[0]) and last[0].is_inside_tree():
					last[0].grab_focus()).call_deferred()
	vp.gui_focus_changed.connect(watch)
	window.tree_exiting.connect(func():
		if vp.gui_focus_changed.is_connected(watch):
			vp.gui_focus_changed.disconnect(watch))


static func job_name(job: String) -> String:
	match job:
		"lord":
			return I18n.t("COMMON_LORD_2")
		"tank":
			return I18n.t("COMMON_TANK")
		"dps":
			return I18n.t("COMMON_DPS")
		"healer":
			return I18n.t("COMMON_HEALER")
		"mage":
			return I18n.t("COMMON_MAGE")
		_:
			return job


static func facility_name(id: String) -> String:
	match id:
		"guild":
			return I18n.t("UI_GUILD_HQ")
		"inn":
			return I18n.t("COMMON_INN")
		"shop":
			return I18n.t("COMMON_SHOP")
		"blacksmith":
			return I18n.t("COMMON_BLACKSMITH")
		"training":
			return I18n.t("COMMON_TRAINING_GROUND")
		"warehouse":
			return I18n.t("COMMON_WAREHOUSE")
		"infirmary":
			return I18n.t("COMMON_INFIRMARY")
		"accounting":
			return I18n.t("COMMON_TAX_OFFICE")
		"workshop":
			return I18n.t("COMMON_MANA_STONE_WORKSHOP")
		"mine":
			return I18n.t("COMMON_MINE")
		"quest":
			return I18n.t("UI_QUEST_BOARD")
		"gate":
			return I18n.t("UI_HUNTING_GATE")
		_:
			return id


static func apply_cover_texture(tex_rect: TextureRect, tex: Texture2D = null) -> void:
	## Aspect-safe cover fill. Godot centers KEEP_ASPECT_COVERED — no bottom-only crop.
	if tex_rect == null:
		return
	if tex != null:
		tex_rect.texture = tex
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static var _blurred := {}


## Soft copy of a picture, or of one part of it, for use behind text. Kept after the first call.
static func blurred(path: String, crop := Rect2i()) -> Texture2D:
	var key := "%s%s" % [path, crop]
	if not _blurred.has(key):
		var img := (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		if crop.has_area():
			img = img.get_region(crop)
		var small := Vector2i(140, maxi(1, roundi(140.0 * img.get_height() / img.get_width())))
		img.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
		for i in 2: ## Doubling in steps leaves no grid from the small copy.
			small *= 2
			img.resize(small.x, small.y, Image.INTERPOLATE_BILINEAR)
		_blurred[key] = ImageTexture.create_from_image(img)
	return _blurred[key]


static func fit_texture_cover_centered(
	tex_rect: TextureRect,
	area: Vector2,
	aspect: float = 0.0,
	zoom: float = 1.0
) -> void:
	## Manual cover with true center alignment (X and Y). Prefer over bottom-pin.
	if tex_rect == null or area.x < 8.0 or area.y < 8.0:
		return
	var a := aspect
	if a <= 0.0:
		var t := tex_rect.texture
		if t != null and t.get_height() > 0:
			a = float(t.get_width()) / float(t.get_height())
		else:
			a = 16.0 / 9.0
	var z := maxf(0.01, zoom)
	var w := area.x * z
	var h := w / a
	if h < area.y * z:
		h = area.y * z
		w = h * a
	tex_rect.anchor_left = 0.0
	tex_rect.anchor_top = 0.0
	tex_rect.anchor_right = 0.0
	tex_rect.anchor_bottom = 0.0
	tex_rect.position = Vector2((area.x - w) * 0.5, (area.y - h) * 0.5)
	tex_rect.size = Vector2(w, h)
