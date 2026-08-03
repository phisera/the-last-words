extends CanvasLayer

@export var lit_texture: Texture2D
@export var dim_texture: Texture2D

@onready var stars = [$stars/star1, $stars/star2, $stars/star3, $stars/star4]

func _ready() -> void:
	visible = false

func show_result(correct: int) -> void:
	visible = true
	for i in stars.size():
		if i < correct:
			stars[i].texture = lit_texture
		else:
			stars[i].texture = dim_texture

func _on_return_button_pressed() -> void:
	visible = false
