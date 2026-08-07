extends Node2D

@export var dialogue_resource: DialogueResource
@export_file("*.tscn") var next_scene: String = "res://tutorial.tscn"

var part: int = 1

func _ready() -> void:
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	_start_dialogue("intro_1")

const BALLOON := preload("res://balloon.tscn")

func _start_dialogue(title: String) -> void:
	var balloon = BALLOON.instantiate()
	add_child(balloon)
	balloon.start(dialogue_resource, title)

func _on_dialogue_ended(_resource: DialogueResource) -> void:
	if part == 1:
		part = 2
	#	_ask_for_name()
	else:
		get_tree().change_scene_to_file(next_scene)


# func _ask_for_name() -> void:


func _on_name_input_text_submitted(new_text: String) -> void:
	var cleaned := new_text.strip_edges()
	if cleaned != "":
		Game.player_name = cleaned

#	name_input.visible = false
	_start_dialogue("intro_1")
