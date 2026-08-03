extends Node2D

@onready var rings = [$ring1, $ring2, $ring3, $ring4]

var answer = [0, 0, 0, 0]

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
	$stargaze.show_result(check_guess())
