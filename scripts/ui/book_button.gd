extends TextureButton


@export var guide_scene: PackedScene = preload("res://scenes/arcana_guide.tscn")
@export var mask_clicks: bool = true
@export var debug_clicks: bool = false

const ALPHA_CUTOFF := 0.15
const MASK_MAX := 320

var _mask: Image
var _guide: ArcanaGuide


func _ready() -> void:
	if mask_clicks:
		_build_mask()

	pressed.connect(_on_pressed)
	mouse_entered.connect(_on_hover)

	if debug_clicks:
		print("[book] rect ", get_global_rect(), "  mask ",
			"none" if _mask == null else str(_mask.get_size()),
			"  mouse_filter ", mouse_filter, "  disabled ", disabled)


func _build_mask() -> void:
	if texture_normal == null:
		push_warning("[book] No texture_normal — nothing to mask against.")
		return

	var img: Image = texture_normal.get_image()
	if img == null:
		push_warning("[book] texture_normal has no readable image.")
		return

	img = img.duplicate()
	img.convert(Image.FORMAT_RGBA8)

	var biggest: int = maxi(img.get_width(), img.get_height())
	if biggest > MASK_MAX:
		var scale: float = float(MASK_MAX) / float(biggest)
		img.resize(maxi(1, int(img.get_width() * scale)),
			maxi(1, int(img.get_height() * scale)), Image.INTERPOLATE_BILINEAR)

	_mask = img


func _has_point(point: Vector2) -> bool:
	var inside: bool = Rect2(Vector2.ZERO, size).has_point(point)
	if _mask == null or not mask_clicks:
		return inside
	if not inside:
		return false

	var tex := Vector2(_mask.get_width(), _mask.get_height())
	var fit: float = minf(size.x / tex.x, size.y / tex.y)
	var drawn: Vector2 = tex * fit
	var local: Vector2 = (point - (size - drawn) * 0.5) / fit

	if local.x < 0.0 or local.y < 0.0 or local.x >= tex.x or local.y >= tex.y:
		return false

	return _mask.get_pixel(int(local.x), int(local.y)).a > ALPHA_CUTOFF


func _input(event: InputEvent) -> void:
	if not debug_clicks:
		return
	if not (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		return

	var mouse: Vector2 = get_global_mouse_position()
	var rect: Rect2 = get_global_rect()
	var hovered: Control = get_viewport().gui_get_hovered_control()

	print("[book] click at ", mouse,
		" | in rect: ", rect.has_point(mouse),
		" | _has_point: ", _has_point(mouse - rect.position),
		" | hovered control: ",
		"none" if hovered == null else "%s (%s)" % [hovered.name, hovered.get_class()])


func _on_hover() -> void:
	Sfx.play("book_hover", 1.0, 0.7)


func _on_pressed() -> void:
	var existing := _find_open_guide()
	if existing != null:
		existing.close()
		_guide = null
		return

	if guide_scene == null:
		push_error("[book] No guide_scene set.")
		return

	Sfx.play("ui_click")

	_guide = guide_scene.instantiate()
	_guide.closed.connect(_on_guide_closed)

	get_tree().current_scene.add_child(_guide)


func _on_guide_closed() -> void:
	_guide = null


func _find_open_guide() -> ArcanaGuide:
	if _guide != null and is_instance_valid(_guide):
		return _guide
	return _search(get_tree().current_scene)


func _search(from: Node) -> ArcanaGuide:
	if from == null:
		return null
	for child in from.get_children():
		if child is ArcanaGuide:
			return child
		var found := _search(child)
		if found != null:
			return found
	return null
