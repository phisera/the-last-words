extends CanvasLayer

@export var lit_texture: Texture2D
@export var dim_texture: Texture2D
@export var answer: Array[int] = [0, 2]

@onready var stars = $stars.get_children()

func _ready() -> void:
	visible = false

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
	visible = false
