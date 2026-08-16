extends Control

## One row. Needs the nodes portrait / who / note inside it.
@export var option_scene: PackedScene

## Where the portraits live. A person's "art" is a file name inside this.
@export_dir var portrait_dir: String = "res://recipients_aug16"

## Where to go once she's chosen.
@export_file("*.tscn") var win_scene: String = "res://scenes/win.tscn"

## How long the chosen row stays lit before the ending arrives.
@export_range(0.0, 3.0, 0.05) var choose_delay: float = 0.9

## What a wrong name gets told. The choice isn't taken and she picks again —
## there's nothing to lose here, only something to be sure of.
@export var refusal_line: String = "Not quite. Look again."

## How long that stays up before the question comes back.
@export_range(0.5, 5.0, 0.1) var refusal_hold: float = 1.8

@export var music_key: String = "music_wheel"

const PEOPLE: Array[Dictionary] = [
	{
		"id": "stacy",
		"name": "Stacy",
		"note": "the friend who left a note in the flower pot",
		"right": true,
	},
	{
		"id": "child",
		"name": "Her daughter",
		"note": "the one with the trophies in the cabinet",
		"right": false,
	},
	{
		"id": "janus",
		"name": "Janus Cozbi",
		"note": "fifty-seven years old",
		"right": false,
	},
	{
		"id": "mom",
		"name": "mom",
		"note": "perhaps yearning for her mom",
		"art": "",
		"right": false,
	},
]

@onready var _panel: PanelContainer = $centre/panel
@onready var _options: VBoxContainer = $centre/panel/column/options
@onready var _title: Label = get_node_or_null("centre/panel/column/title") as Label
## Optional. Without it the refusal speaks through the title instead.
@onready var _subtitle: Label = get_node_or_null("centre/panel/column/subtitle") as Label

var _asking: String = ""
var _choosing: bool = false
var _refusals: int = 0


func _ready() -> void:
	if music_key != "":
		Sfx.music(music_key)

	var voice := _voice()
	if voice != null:
		_asking = voice.text

	_build_rows()
	_appear()


## Whichever label the question is written in. The subtitle if there is one,
## otherwise the title.
func _voice() -> Label:
	if _subtitle != null:
		return _subtitle
	return _title


func _build_rows() -> void:
	for old in _options.get_children():
		old.queue_free()

	if option_scene == null:
		push_error("[recipient] no option_scene set — nothing to show")
		return

	for person in PEOPLE:
		var row := option_scene.instantiate()
		_options.add_child(row)
		_fill_row(row, person)

		var button := row as BaseButton
		if button == null:
			push_error("[recipient] option_scene root has to be a button")
			continue
		button.pressed.connect(_on_chosen.bind(person, button))
		button.mouse_entered.connect(_on_hover)


func _fill_row(row: Node, person: Dictionary) -> void:
	var who := row.get_node_or_null("row/text/who") as Label
	if who != null:
		who.text = String(person.get("name", ""))

	var note := row.get_node_or_null("row/text/note") as Label
	if note != null:
		note.text = String(person.get("note", ""))

	var portrait := row.get_node_or_null("row/portrait") as TextureRect
	if portrait == null:
		return

	var art := String(person.get("art", ""))
	if art == "":
		portrait.visible = false
		return

	var path := portrait_dir.path_join(art)
	if not ResourceLoader.exists(path):
		# no art yet is fine — the row still reads
		portrait.visible = false
		return
	portrait.texture = load(path)


func _appear() -> void:
	await get_tree().process_frame

	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	_panel.modulate.a = 0.0

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "modulate:a", 1.0, 0.3)


# ─────────────────────────── choosing ───────────────────────────

func _on_chosen(person: Dictionary, row: BaseButton) -> void:
	if _choosing:
		return

	var right: bool = bool(person.get("right", false))

	if not right:
		Sfx.play("ui_back")
		_refuse(row)
		return

	_choosing = true
	Sfx.play("choice_pick")

	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.recipient = String(person.get("id", ""))
		game_state.recipient_name = String(person.get("name", ""))
		game_state.recipient_right = right

	# everyone else fades out, so the last thing on screen is the choice
	for other in _options.get_children():
		if other == row:
			continue
		var fade := create_tween()
		fade.tween_property(other, "modulate:a", 0.25, 0.35)
	row.disabled = true

	var t := create_tween()
	t.tween_interval(choose_delay)
	t.tween_callback(_go_to_win)


## Says no and lets her pick again. The row flinches rather than sliding — a
## position tween would fight the container that put it there.
func _refuse(row: BaseButton) -> void:
	var voice := _voice()
	if voice != null:
		voice.text = refusal_line

	row.pivot_offset = row.size * 0.5
	var t := create_tween()
	t.tween_property(row, "scale", Vector2(0.97, 0.97), 0.07) \
		.set_trans(Tween.TRANS_SINE)
	t.tween_property(row, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# a second wrong guess restarts the clock instead of cutting the first short
	_refusals += 1
	var mine: int = _refusals
	await get_tree().create_timer(refusal_hold).timeout
	if _choosing or mine != _refusals or voice == null:
		return
	voice.text = _asking


func _go_to_win() -> void:
	if not ResourceLoader.exists(win_scene):
		push_error("[recipient] win_scene not found: " + win_scene)
		return
	get_tree().change_scene_to_file(win_scene)


func _on_hover() -> void:
	if _choosing:
		return
	Sfx.play("choice_hover", 1.0, 0.7)
