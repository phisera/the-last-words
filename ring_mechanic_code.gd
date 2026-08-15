extends Node2D

# Story 1 — walkthrough, potion, dream, reading.
#
# IMPORTANT: potion_layer.gd must NOT be a node in this scene. If it is, its
# _ready() runs the moment the scene loads and the minigame starts on top of
# the walkthrough. It gets created in code, below, when the button is pressed.

const BALLOON := preload("res://scenes/balloon.tscn")
const HighlightLayer := preload("res://highlight_layer.gd")

# loaded at runtime rather than preloaded, so a wrong path is a readable error
# instead of the whole script refusing to parse
const POTION_LAYER_PATHS: Array[String] = [
	"res://potion_layer.gd",
	"res://scenes/potion_layer.gd",
	"res://scripts/potion_layer.gd",
]

@export var dialogue_resource: DialogueResource
@export var answer: Array[int] = [0, 2, 6, 10]
## How many stargazes before the magic runs out. A clean brew adds one.
@export var max_attempts: int = 3
## Drag the stargaze button in here — saves guessing at node paths.
@export var stargaze_button_path: NodePath
## Optional. Shown behind the minigame so it matches the rest of the game.
@export var potion_backdrop: Texture2D
## What the button says.
@export var potion_button_text: String = "make potion"
## Prints every phase change. Handy while the flow is still moving around.
@export var debug_flow: bool = true

@onready var rings = $puzzle/rings.get_children()
@onready var camera: Camera2D = $puzzlecamera

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const GOLD := Color("ffd778")

## What each highlight name points at.
## Node2D targets need a radius in world units. Controls don't.
const TARGETS := {
	"wheel":    {"path": "puzzle/rings",       "radius": 520.0},
	"inner":    {"path": "puzzle/rings/ring1", "radius": 130.0},
	"outer":    {"path": "puzzle/rings/ring4", "radius": 520.0},
	"guide":    {"path": "ui/book button"},
}

enum Phase { EXPLAINING, WAITING_FOR_POTION, BREWING, DREAMING, READY, SOLVED }

var phase: Phase = Phase.EXPLAINING
var attempts_left: int = 0

## DialogueManager.dialogue_ended is global — it fires for any dialogue,
## including one left over from the previous scene arriving a frame late.
var _waiting_on_dialogue: bool = false

var _highlight: CanvasLayer
var _stargaze_button: Button
var _potion_button: Button
var _potion: CanvasLayer


func _ready() -> void:
	attempts_left = max_attempts

	$stargaze.visible = false

	_highlight = HighlightLayer.new()
	add_child(_highlight)

	_build_potion_button()

	_stargaze_button = get_node_or_null(stargaze_button_path) as Button
	if _stargaze_button != null:
		_stargaze_button.disabled = true

	_set_wheel_enabled(false)

	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	_start_dialogue("story1_start")


func _log(msg: String) -> void:
	if debug_flow:
		print("[story1] ", msg)


# ─────────────────────────── the potion button ───────────────────────────

func _build_potion_button() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 3
	add_child(ui)

	var screen: Vector2 = get_viewport().get_visible_rect().size

	_potion_button = Button.new()
	_potion_button.text = potion_button_text
	_potion_button.focus_mode = Control.FOCUS_NONE
	_potion_button.custom_minimum_size = Vector2(300, 74)
	_potion_button.size = Vector2(300, 74)
	_potion_button.position = Vector2(screen.x * 0.5 - 150.0, screen.y - 130.0)
	_potion_button.add_theme_color_override("font_color", NAVY)
	_potion_button.add_theme_color_override("font_hover_color", NAVY)
	_potion_button.add_theme_color_override("font_pressed_color", NAVY)
	_potion_button.add_theme_font_size_override("font_size", 26)
	_potion_button.add_theme_stylebox_override("normal", _pill(CREAM))
	_potion_button.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	_potion_button.add_theme_stylebox_override("pressed", _pill(GOLD))
	_potion_button.pressed.connect(_on_potion_pressed)
	_potion_button.visible = false          # only appears when it's time
	ui.add_child(_potion_button)


func _pill(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = NAVY
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(28)
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 8
	return sb


# ─────────────────────────── dialogue ───────────────────────────

func _start_dialogue(title: String) -> void:
	if dialogue_resource == null:
		push_error("[story1] No dialogue resource assigned.")
		return
	if not dialogue_resource.titles.has(title):
		push_error("[story1] Title '" + title + "' not found. Have: " +
			str(dialogue_resource.titles.keys()))
		return

	var balloon = BALLOON.instantiate()
	balloon.layout = Balloon.Layout.WHEEL
	add_child(balloon)
	_waiting_on_dialogue = true
	_log("started '%s'" % title)
	# Passing self is what makes highlight() callable from the .dialogue file.
	balloon.start(dialogue_resource, title, [self])


func _on_dialogue_ended(_resource: DialogueResource) -> void:
	if not _waiting_on_dialogue:
		_log("ignored a dialogue_ended that wasn't ours")
		return
	_waiting_on_dialogue = false

	_highlight.clear()
	_log("dialogue ended in phase %d" % phase)

	match phase:
		Phase.EXPLAINING:
			phase = Phase.WAITING_FOR_POTION
			_offer_potion()

		Phase.DREAMING:
			phase = Phase.READY
			_set_wheel_enabled(true)
			if _stargaze_button != null:
				_stargaze_button.disabled = false
			_log("wheel unlocked")

		_:
			pass


# ─────────────────────────── the potion ───────────────────────────

func _offer_potion() -> void:
	_potion_button.visible = true
	_potion_button.pivot_offset = _potion_button.size * 0.5
	_potion_button.scale = Vector2(0.7, 0.7)

	var t := create_tween()
	t.tween_property(_potion_button, "scale", Vector2.ONE, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	highlight("potion")
	_log("potion offered")


func _on_potion_pressed() -> void:
	# can't brew during the walkthrough, and can't brew twice
	if phase != Phase.WAITING_FOR_POTION or _potion != null:
		_log("potion press ignored, phase %d" % phase)
		return

	_potion_button.visible = false
	_highlight.clear()
	phase = Phase.BREWING
	_log("brewing")

	# nothing underneath should be clickable while the minigame is up
	_set_wheel_enabled(false)
	if _stargaze_button != null:
		_stargaze_button.disabled = true

	var layer_script: Script = null
	for p in POTION_LAYER_PATHS:
		if ResourceLoader.exists(p):
			layer_script = load(p)
			break

	if layer_script == null:
		push_error("[story1] potion_layer.gd not found. Looked in: " + str(POTION_LAYER_PATHS))
		_on_potion_done(0, 1, 0)
		return

	var game_state := get_node_or_null("/root/Game")

	_potion = layer_script.new()
	_potion.reading_index = game_state.current_reading if game_state != null else 0
	_potion.skills_unlocked = game_state.skills_unlocked if game_state != null else 1
	_potion.backdrop_texture = potion_backdrop
	_potion.done.connect(_on_potion_done)
	add_child(_potion)


func _on_potion_done(score: int, stars: int, misses: int) -> void:
	_potion = null
	_log("potion done — %d points, %d stars, %d missed" % [score, stars, misses])

	# Read from the same table the potion's title card promises from, so the
	# reward can never disagree with what the player was told.
	var last: int = PotionGame.STAR_REWARDS.size() - 1
	var earned: int = PotionGame.STAR_REWARDS[clampi(stars, 0, last)]
	attempts_left += earned
	_log("earned %d extra attempts, %d left" % [earned, attempts_left])

	# a perfect brew also steadies her hands next time
	if stars >= 3:
		var game_state := get_node_or_null("/root/Game")
		if game_state != null:
			game_state.skills_unlocked = mini(3, game_state.skills_unlocked + 1)

	phase = Phase.DREAMING

	var title: String = "dream_%d_stars" % stars
	if dialogue_resource != null and dialogue_resource.titles.has(title):
		_start_dialogue(title)          # Mother comments on the potion
	elif dialogue_resource != null and dialogue_resource.titles.has("dream_enter"):
		_start_dialogue("dream_enter")
	else:
		# nothing written yet — carry on so the scene stays playable
		_waiting_on_dialogue = true
		_on_dialogue_ended(dialogue_resource)


# ─────────────────────────── highlights ───────────────────────────

## Called from the dialogue:  do highlight("wheel")
func highlight(target: String) -> void:
	if target == "" or target == "none":
		_highlight.clear()
		return

	if target == "stargaze" and _stargaze_button != null:
		_highlight.show_rect(_stargaze_button.get_global_rect())
		return

	if target == "potion" and _potion_button != null and _potion_button.visible:
		_highlight.show_rect(_potion_button.get_global_rect())
		return

	var rect: Rect2 = _rect_for(target)
	if rect.size == Vector2.ZERO:
		push_warning("[story1] Can't highlight '" + target + "' — check TARGETS.")
		_highlight.clear()
		return

	_highlight.show_rect(rect)


## Screen-space rectangle for a target, whichever space it lives in.
func _rect_for(target: String) -> Rect2:
	if not TARGETS.has(target):
		return Rect2()

	var info: Dictionary = TARGETS[target]
	var node := get_node_or_null(NodePath(info["path"]))
	if node == null:
		return Rect2()

	# Controls in a CanvasLayer are already in screen coordinates.
	if node is Control:
		return (node as Control).get_global_rect()

	# Node2D lives in the world, so the camera transform has to be applied.
	if node is Node2D:
		var xf: Transform2D = get_viewport().get_canvas_transform()
		var centre: Vector2 = xf * (node as Node2D).global_position
		var r: float = float(info.get("radius", 100.0)) * xf.get_scale().x
		return Rect2(centre - Vector2(r, r), Vector2(r * 2.0, r * 2.0))

	return Rect2()


# ─────────────────────────── the wheel ───────────────────────────

## Rings read input in their own _input(), so switching that off locks them.
func _set_wheel_enabled(enabled: bool) -> void:
	for ring in rings:
		ring.set_process_input(enabled)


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
	if phase != Phase.READY:
		return

	attempts_left -= 1

	var correct: int = check_guess()
	$stargaze.visible = true
	$stargaze.show_result(correct)

	if correct == rings.size():
		phase = Phase.SOLVED
		_set_wheel_enabled(false)
		if _stargaze_button != null:
			_stargaze_button.disabled = true
		# TODO: recipient choice, then the letter

	elif attempts_left <= 0:
		if _stargaze_button != null:
			_stargaze_button.disabled = true
		# TODO: out-of-attempts beat
