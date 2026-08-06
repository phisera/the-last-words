extends Node2D

@export var dialogue_resource: DialogueResource
@export_file("*.tscn") var next_scene: String = "res://tutorial.tscn"

@onready var name_input: LineEdit = $NameInput

var part: int = 1

func _ready() -> void:
	name_input.visible = false
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	DialogueManager.show_dialogue_balloon(dialogue_resource, "intro_1")


func _on_dialogue_ended(_resource: DialogueResource) -> void:
	if part == 1:
		part = 2
		_ask_for_name()
	else:
		get_tree().change_scene_to_file(next_scene)


func _ask_for_name() -> void:
	name_input.visible = true
	name_input.grab_focus()


func _on_name_input_text_submitted(new_text: String) -> void:
	var cleaned := new_text.strip_edges()
	if cleaned != "":
		Game.player_name = cleaned

	name_input.visible = false
	DialogueManager.show_dialogue_balloon(dialogue_resource, "intro_2")
