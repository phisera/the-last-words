extends Control

func _ready() -> void:
	$start.pressed.connect(_on_start_button_pressed)


func _on_start_button_pressed() -> void:
	print("button pressed!")
	get_tree().change_scene_to_file("tutorial.tscn")
