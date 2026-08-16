extends TextureButton

const HIT_RADIUS := 0.92

const PULSE_LOW := 0.55
const PULSE_HIGH := 1.0
const PULSE_TIME := 1.4

const HOVER_SCALE := 1.06
const HOVER_TIME := 0.18

var _pulse: Tween
var _hover: Tween
var _base_scale: Vector2


func _ready() -> void:
	_base_scale = scale
	pivot_offset = size * 0.5

	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	pressed.connect(_on_stargaze_sound)

	start_pulse()


func _on_stargaze_sound() -> void:
	Sfx.play("stargaze_press")


## Only points inside the circle count as inside the button.
## Control calls this for every hover and click test.
func _has_point(point: Vector2) -> bool:
	var centre: Vector2 = size * 0.5
	return point.distance_to(centre) <= size.x * 0.5 * HIT_RADIUS


func start_pulse() -> void:
	stop_pulse()
	_pulse = create_tween().set_loops()
	_pulse.tween_property(self, "modulate:a", PULSE_LOW, PULSE_TIME) \
		.set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(self, "modulate:a", PULSE_HIGH, PULSE_TIME) \
		.set_trans(Tween.TRANS_SINE)


func stop_pulse() -> void:
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	modulate.a = 1.0


func _on_hover(entering: bool) -> void:
	if entering:
		Sfx.play("ui_hover", 1.0, 0.6)

	if _hover != null and _hover.is_valid():
		_hover.kill()

	_hover = create_tween()
	_hover.tween_property(self, "scale",
		_base_scale * (HOVER_SCALE if entering else 1.0), HOVER_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
