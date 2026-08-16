extends Control

## The video. Drop a different .ogv in here to swap the cutscene.
@export var video: VideoStream

## Where it goes when it's over, or when she skips it.
@export_file("*.tscn") var next_scene: String = "res://scenes/intro.tscn"

## Held under the video. Leave it empty for silence — a screen recording has
## no sound of its own.
@export var music_key: String = ""

## How long before the skip prompt fades in. Showing it immediately tells
## people the thing they're about to watch isn't worth watching.
@export_range(0.0, 8.0, 0.5) var skip_hint_after: float = 2.5
@export var skip_hint_text: String = "click to skip"

@onready var _player: VideoStreamPlayer = $video
@onready var _hint: Label = $hint

var _leaving: bool = false


func _ready() -> void:
	if music_key != "":
		Sfx.music(music_key)

	_hint.text = skip_hint_text
	_hint.modulate.a = 0.0

	if video != null:
		_player.stream = video

	if _player.stream == null:
		push_error("[cutscene] no video assigned — skipping straight through")
		_finish()
		return

	_player.finished.connect(_finish)
	_player.play()

	_show_hint()


func _show_hint() -> void:
	await get_tree().create_timer(skip_hint_after).timeout
	if _leaving:
		return

	var t := create_tween()
	t.tween_property(_hint, "modulate:a", 0.55, 0.6)


## Anything at all skips it. Someone who wants out shouldn't have to hunt for
## the right key.
func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return

	var pressed: bool = (
		(event is InputEventMouseButton and event.pressed)
		or (event is InputEventKey and event.pressed and not event.echo)
	)
	if not pressed:
		return

	get_viewport().set_input_as_handled()
	Sfx.play("ui_click")
	_finish()


func _finish() -> void:
	if _leaving:
		return
	_leaving = true

	_player.stop()

	if not ResourceLoader.exists(next_scene):
		push_error("[cutscene] next_scene not found: " + next_scene)
		return

	var failed: int = get_tree().change_scene_to_file(next_scene)
	if failed != OK:
		push_error("[cutscene] couldn't load %s (error %d)" % [next_scene, failed])
