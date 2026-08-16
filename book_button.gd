extends TextureButton

## How much it grows on hover.
const HOVER_SCALE := 1.06
## How far it tilts, in degrees.
const HOVER_TILT := -2.5
## How far it lifts, in pixels.
const HOVER_LIFT := -6.0
const SPEED := 0.18

var _base_scale: Vector2
var _base_position: Vector2
var _tween: Tween


func _ready() -> void:
	_base_scale = scale
	_base_position = position

	# Scale and rotate around the middle rather than the top-left corner.
	pivot_offset = size * 0.5

	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func _on_hover(entering: bool) -> void:
	if entering:
		Sfx.play("book_hover", 1.0, 0.7)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	var target_scale: Vector2 = _base_scale * (HOVER_SCALE if entering else 1.0)
	var target_rot: float = HOVER_TILT if entering else 0.0
	var target_pos: Vector2 = _base_position + Vector2(0, HOVER_LIFT if entering else 0.0)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", target_scale, SPEED) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation_degrees", target_rot, SPEED) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target_pos, SPEED) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_pressed() -> void:
	# todo: open the arcana guide overlay
	pass
