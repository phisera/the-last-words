extends Node2D

const BALLOON := preload("res://scenes/balloon.tscn")

@export var dialogue_resource: DialogueResource
@export_file("*.tscn") var next_scene: String = "res://scenes/story1.tscn"

## Shown above the text box.
@export var prompt_text: String = "what is your name?"

# Palette
const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const CYAN := Color("c9f3f9")

## 1 while the first half is playing, 2 after the name has been entered.
var part: int = 1

var _name_layer: CanvasLayer
var _name_input: LineEdit
var _name_box: Control

## Tracks the length of what's typed so backspaces don't click.
var _name_length: int = 0


func _ready() -> void:
	_build_name_prompt()

	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)

	if dialogue_resource != null:
		print("[intro] titles in resource: ", dialogue_resource.titles.keys())

	_start_dialogue("intro_1")


func _start_dialogue(title: String) -> void:
	if dialogue_resource == null:
		push_error("[intro] No dialogue resource assigned on the Intro node.")
		return

	if not dialogue_resource.titles.has(title):
		push_error("[intro] Title '" + title + "' is not in the .dialogue file. " +
			"Found: " + str(dialogue_resource.titles.keys()))
		return

	var balloon = BALLOON.instantiate()
	add_child(balloon)
	balloon.start(dialogue_resource, title)


func _on_dialogue_ended(_resource: DialogueResource) -> void:
	if part == 1:
		part = 2
		_ask_for_name()
	else:
		get_tree().change_scene_to_file(next_scene)


func _ask_for_name() -> void:
	_name_layer.visible = true
	_name_input.text = ""
	_name_input.grab_focus()

	# Pop it in, same feel as the bubbles.
	await get_tree().process_frame
	_name_box.pivot_offset = _name_box.size * 0.5
	_name_box.scale = Vector2(0.7, 0.7)
	Sfx.play("bubble_pop")
	var tween := create_tween()
	tween.tween_property(_name_box, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One keystroke sound per character. Backspaces stay silent, otherwise
## deleting a long name sounds like typing it.
func _on_name_changed(new_text: String) -> void:
	if new_text.length() > _name_length:
		Sfx.play_varied("type_key", 0.1, 1.0)
	_name_length = new_text.length()


func _on_name_submitted(new_text: String) -> void:
	var cleaned: String = new_text.strip_edges()

	if cleaned != "":
		var game := get_node_or_null("/root/Game")
		if game != null:
			game.player_name = cleaned
		else:
			push_warning("No Game autoload")

	Sfx.play("name_confirm")
	_name_layer.visible = false
	_start_dialogue("intro_2")


func _build_name_prompt() -> void:
	_name_layer = CanvasLayer.new()
	_name_layer.layer = 5
	_name_layer.visible = false
	add_child(_name_layer)

	# Dim everything behind it.
	var dim := ColorRect.new()
	dim.color = Color(NAVY.r, NAVY.g, NAVY.b, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_name_layer.add_child(dim)

	# Center the box on screen.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_layer.add_child(center)

	_name_box = PanelContainer.new()
	_name_box.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(_name_box)

	var pad := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 28)
	_name_box.add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	pad.add_child(column)

	var prompt := Label.new()
	prompt.text = prompt_text
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", NAVY)
	prompt.add_theme_font_size_override("font_size", 22)
	column.add_child(prompt)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "…"
	_name_input.max_length = 16
	_name_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_input.custom_minimum_size = Vector2(320, 52)
	_name_input.add_theme_color_override("font_color", NAVY)
	_name_input.add_theme_color_override("font_placeholder_color", Color(NAVY, 0.35))
	_name_input.add_theme_color_override("caret_color", NAVY)
	_name_input.add_theme_font_size_override("font_size", 24)
	_name_input.add_theme_stylebox_override("normal", _input_style(false))
	_name_input.add_theme_stylebox_override("focus", _input_style(true))
	_name_input.text_submitted.connect(_on_name_submitted)
	_name_input.text_changed.connect(_on_name_changed)
	column.add_child(_name_input)

	var hint := Label.new()
	hint.text = "press enter"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(NAVY, 0.45))
	hint.add_theme_font_size_override("font_size", 15)
	column.add_child(hint)


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = NAVY
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(32)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	return sb


func _input_style(focused: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE if focused else CYAN
	sb.border_color = NAVY
	sb.set_border_width_all(4 if focused else 3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(10)
	return sb

const POTION_LAYER_PATHS: Array[String] = [
	"res://potion_layer.gd",
	"res://scenes/potion_layer.gd",
]

func _start_potion() -> void:
	var s: Script = null
	for p in POTION_LAYER_PATHS:
		if ResourceLoader.exists(p):
			s = load(p)
			break
	if s == null:
		push_error("potion_layer.gd not found")
		return
	var potion: CanvasLayer = s.new()
	potion.done.connect(_on_potion_done)
	add_child(potion)


func _on_potion_done(_score: int, stars: int, _misses: int) -> void:
	print("brewed, ", stars, " stars")
	get_tree().change_scene_to_file(next_scene)
