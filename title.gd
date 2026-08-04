extends Control

@onready var second_camera: Camera2D = $puzzlecamera
@onready var first_camera: Camera2D = $startcamera

func _ready() -> void:
	$start.pressed.connect(_on_start_button_pressed)
	first_camera.make_current()

func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("tutorial.tscn")
	second_camera.make_current()

func _on_continue_pressed() -> void:
	if Game.current_reading == 0:
		get_tree().change_scene_to_file("res://tutorial.tscn")
	if Game.current_reading == 1:
		get_tree().change_scene_to_file("res://main.tscn")
		# change to level 1 and so on

func _on_quit_pressed() -> void:
	get_tree().quit()
