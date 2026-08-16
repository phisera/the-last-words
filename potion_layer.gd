extends CanvasLayer

## score, stars (1-3), misses
signal done(score: int, stars: int, misses: int)

# checked in order, so it doesn't matter which folder the scene ended up in
const SCENE_PATHS: Array[String] = [
	"res://potion_game.tscn",
	"res://scenes/potion_game.tscn",
	"res://scenes/minigame/potion_game.tscn",
]

var reading_index: int = 0
var skills_unlocked: int = 1
var difficulty: int = 1                  # 0 gentle, 1 ordinary, 2 restless

## Set this to the night sky so the minigame doesn't look like a different game.
var backdrop_texture: Texture2D

var _game: Node
var _backdrop: ColorRect
var _art: TextureRect


func _ready() -> void:
	layer = 2

	_build_backdrop()

	var path: String = ""
	for p in SCENE_PATHS:
		if ResourceLoader.exists(p):
			path = p
			break

	if path == "":
		push_error("[potion] potion_game.tscn not found. Looked in: " + str(SCENE_PATHS))
		done.emit(0, 1, 0)
		return

	var packed: PackedScene = load(path)
	_game = packed.instantiate()
	_game.reading_index = reading_index
	_game.skills_unlocked = skills_unlocked
	_game.difficulty = difficulty
	_game.finished.connect(_on_finished)
	add_child(_game)


func _build_backdrop() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.09, 0.10, 0.24)
	_backdrop.size = screen
	# swallow clicks so the scene underneath can't be interacted with
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	if backdrop_texture != null:
		_art = TextureRect.new()
		_art.texture = backdrop_texture
		_art.size = screen
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_art)

	# CanvasLayer has no modulate — it isn't a CanvasItem — so fade the
	# backdrop pieces instead of the layer itself
	_fade_in()


func _fade_in() -> void:
	_backdrop.modulate.a = 0.0
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_backdrop, "modulate:a", 1.0, 0.4)
	if _art != null:
		_art.modulate.a = 0.0
		t.tween_property(_art, "modulate:a", 1.0, 0.4)


func _on_finished(score: int, stars: int, misses: int) -> void:
	done.emit(score, stars, misses)
	# the eyelids are already shut by this point, so just go
	queue_free()
