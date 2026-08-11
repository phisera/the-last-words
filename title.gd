extends Control

func _ready() -> void:
	$start.pressed.connect(_on_start_button_pressed)
	var cam = get_viewport().get_camera_2d()
	print("pos: ", cam.global_position, "  zoom: ", cam.zoom)

func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/intro.tscn")

func _on_continue_pressed() -> void:
	if Game.current_reading == 0:
		get_tree().change_scene_to_file("res://intro.tscn")
	if Game.current_reading == 1:
		get_tree().change_scene_to_file("res://story1.tscn")
		# change to level 1 and so on

func _on_quit_pressed() -> void:
	get_tree().quit()
