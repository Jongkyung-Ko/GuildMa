extends Control

## Shows the HUD as a finished picture. The HUD paints about 230 small pieces, so it is
## drawn into its own viewport only when something changed and reused on every other frame.

var hud = null
var _view: SubViewport = null


func _init(p_hud) -> void:
	hud = p_hud
	z_index = 100 ## Above fighters, below bubbles and dialogs.
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.add_child(hud)
	add_child(_view)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.repainted.connect(_on_repainted)
	resized.connect(_fit)
	get_tree().root.size_changed.connect(_fit)
	_fit()


## Paint at real screen pixels so small text stays sharp.
func _fit() -> void:
	var area := get_viewport_rect().size
	var px := (area * get_viewport().get_screen_transform().get_scale()).round()
	px = px.clamp(Vector2(2, 2), Vector2(4096, 4096))
	_view.size = Vector2i(px)
	_view.size_2d_override = Vector2i(area.round())
	hud.refresh()


func _on_repainted() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _has_point(p: Vector2) -> bool:
	return hud._has_point(p)


func _gui_input(event: InputEvent) -> void:
	hud.handle_input(event)
	if event is InputEventMouseButton:
		accept_event()


## Only the parts that hold something, so the open field costs nothing.
func _draw() -> void:
	var tex := _view.get_texture()
	var k := Vector2(_view.size) / size
	for r in hud.painted_rects():
		draw_texture_rect_region(tex, r, Rect2(r.position * k, r.size * k))
