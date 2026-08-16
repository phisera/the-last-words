extends CanvasLayer

# The night sky that comes up when she stargazes, and the button that puts it
# away again.

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const GOLD := Color("ffd778")

@export var lit_texture: Texture2D
@export var dim_texture: Texture2D
@export var answer: Array[int] = [0, 2]

## Matches the buttons on the wheel behind it. Turn it off if you'd rather
## dress the button up in the editor.
@export var style_return_button: bool = true

@onready var stars = $stars.get_children()
@onready var _return: Button = get_node_or_null("return button") as Button


func _ready() -> void:
	visible = false

	if _return != null and style_return_button:
		_dress(_return)


func show_result(correct: int) -> void:
	visible = true
	for i in stars.size():
		if i < correct:
			stars[i].texture = lit_texture
		else:
			stars[i].texture = dim_texture
	if correct == stars.size():
		print("solved")


func _on_return_button_pressed() -> void:
	Sfx.play("ui_back")
	visible = false


# ─────────────────────────── the look ───────────────────────────

## The same cream pill as "back to the dream" and "make potion", so the three
## of them read as the same kind of thing.
func _dress(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(230, 58)

	button.add_theme_color_override("font_color", NAVY)
	button.add_theme_color_override("font_hover_color", NAVY)
	button.add_theme_color_override("font_pressed_color", NAVY)
	button.add_theme_font_size_override("font_size", 21)

	button.add_theme_stylebox_override("normal", _pill(CREAM))
	button.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	button.add_theme_stylebox_override("pressed", _pill(GOLD))

	if not button.mouse_entered.is_connected(_on_hover):
		button.mouse_entered.connect(_on_hover)


func _pill(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = NAVY
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(28)
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 8
	return sb


func _on_hover() -> void:
	Sfx.play("ui_hover", 1.0, 0.6)
