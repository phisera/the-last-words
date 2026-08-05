extends Node2D

@onready var rings = $puzzle/rings.get_children()
@export var answer: Array[int] = [0, 2]
@onready var camera: Camera2D = $puzzlecamera

func _ready() -> void:
	print("active camera: ", get_viewport().get_camera_2d())
	$stargaze.visible = false
	var cam := get_viewport().get_camera_2d()
	print("cam ", cam.name, " pos ", cam.global_position, " zoom ", cam.zoom)
	print("viewport ", get_viewport_rect().size)

func check_guess() -> int:
	var correct = 0
	for i in rings.size():
		if rings[i].current_symbol == answer[i]:
			correct += 1
	return correct

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		print("correct rings: ", check_guess())

func _on_stargaze_button_pressed() -> void:
	$stargaze.visible = true
	$stargaze.show_result(check_guess())
