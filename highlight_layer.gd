extends CanvasLayer

const DIM_COLOUR := Color(0.06, 0.07, 0.18, 0.62)
const OUTLINE_COLOUR := Color("ffd778")
const OUTLINE_WIDTH := 4
const CORNER_RADIUS := 18
const PADDING := 16.0
const FADE := 0.25

var _top: ColorRect
var _bottom: ColorRect
var _left: ColorRect
var _right: ColorRect
var _outline: Panel
var _tween: Tween


func _ready() -> void:
	layer = 10

	_top = _make_dim()
	_bottom = _make_dim()
	_left = _make_dim()
	_right = _make_dim()

	_outline = Panel.new()
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = OUTLINE_COLOUR
	sb.set_border_width_all(OUTLINE_WIDTH)
	sb.set_corner_radius_all(CORNER_RADIUS)
	_outline.add_theme_stylebox_override("panel", sb)
	add_child(_outline)

	_set_alpha(0.0)


func _make_dim() -> ColorRect:
	var r := ColorRect.new()
	r.color = DIM_COLOUR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func show_rect(target: Rect2) -> void:
	if target.size == Vector2.ZERO:
		clear()
		return

	var screen: Vector2 = get_viewport().get_visible_rect().size
	var hole := target.grow(PADDING)


	hole.position.x = clampf(hole.position.x, 0.0, screen.x)
	hole.position.y = clampf(hole.position.y, 0.0, screen.y)
	hole.size.x = clampf(hole.size.x, 0.0, screen.x - hole.position.x)
	hole.size.y = clampf(hole.size.y, 0.0, screen.y - hole.position.y)

	var l: float = hole.position.x
	var t: float = hole.position.y
	var r: float = hole.position.x + hole.size.x
	var b: float = hole.position.y + hole.size.y

	_top.position = Vector2.ZERO
	_top.size = Vector2(screen.x, t)

	_bottom.position = Vector2(0.0, b)
	_bottom.size = Vector2(screen.x, screen.y - b)

	_left.position = Vector2(0.0, t)
	_left.size = Vector2(l, b - t)

	_right.position = Vector2(r, t)
	_right.size = Vector2(screen.x - r, b - t)

	_outline.position = hole.position
	_outline.size = hole.size

	_fade_to(1.0)


func clear() -> void:
	_fade_to(0.0)


func _fade_to(a: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_parallel(true)
	for node in [_top, _bottom, _left, _right, _outline]:
		_tween.tween_property(node, "modulate:a", a, FADE)


func _set_alpha(a: float) -> void:
	for node in [_top, _bottom, _left, _right, _outline]:
		node.modulate.a = a
