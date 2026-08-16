extends Node2D

const BALLOON := preload("res://scenes/balloon.tscn")
const HighlightLayer := preload("res://highlight_layer.gd")

const POTION_LAYER_PATHS: Array[String] = [
	"res://potion_layer.gd",
	"res://scenes/potion_layer.gd",
	"res://scripts/potion_layer.gd",
]

@export var dialogue_resource: DialogueResource
@export var answer: Array[int] = [0, 5, 1, 13]
## How many stargazes before the magic runs out. A clean brew adds one.
@export var max_attempts: int = 5
## Drag the stargaze button in here — saves guessing at node paths.
@export var stargaze_button_path: NodePath
## Optional. Shown behind the minigame so it matches the rest of the game.
@export var potion_backdrop: Texture2D
## What the button says.
@export var potion_button_text: String = "make potion"
## The dream. Loaded once the brewing is finished, and again if she goes back.
@export_file("*.tscn") var dream_scene: String = "res://scenes/story1scene.tscn"
## What the return-to-the-dream button says.
@export var dream_button_text: String = "back to the dream"
## Shown once the reading is right. She picks who the letter goes to there,
## and that scene is what loads the ending afterwards.
@export_file("*.tscn") var win_scene: String = "res://scenes/recipient.tscn"
## How long the constellation stays up before the ending arrives.
@export_range(0.5, 6.0, 0.1) var win_delay: float = 2.6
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
## BaseButton, not Button. The node in the scene is a TextureButton, and those
## are siblings under BaseButton — `as Button` on a TextureButton gives null.
var _stargaze_button: BaseButton
var _potion_button: Button
var _dream_button: Button
var _potion: CanvasLayer

var _attempt_row: HBoxContainer
var _attempt_note: Label
var _star_lit: ImageTexture
var _star_spent: ImageTexture


func _ready() -> void:
	attempts_left = max_attempts

	Sfx.music("music_wheel")

	$stargaze.visible = false

	_highlight = HighlightLayer.new()
	add_child(_highlight)

	_build_potion_button()

	_stargaze_button = get_node_or_null(stargaze_button_path) as BaseButton
	if _stargaze_button != null:
		_stargaze_button.disabled = true
	else:
		push_warning("[story1] No button at stargaze_button_path — the wheel " +
			"will never lock or unlock.")

	_set_wheel_enabled(false)

	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)

	var game_state := get_node_or_null("/root/Game")

	# Waking up from the dream for the first time: collect what the brew earned.
	if game_state != null and game_state.potion_done:
		_collect_brew(game_state)
		_open_wheel()
		return

	# Been here before — she just went back to look at the room again.
	if game_state != null and game_state.wheel_ready:
		_open_wheel()
		return

	_start_dialogue("story1_start")


## The reward is paid out here rather than at the end of the brew, because
## nothing on that node survived the scene change into the dream.
func _collect_brew(game_state: Node) -> void:
	var stars: int = game_state.potion_stars

	var last: int = PotionGame.STAR_REWARDS.size() - 1
	var earned: int = PotionGame.STAR_REWARDS[clampi(stars, 0, last)]
	attempts_left += earned

	# cleared so it only ever pays out once
	game_state.potion_done = false

	_refresh_attempts()

	_log("brew collected — %d stars, %d extra attempts, %d total"
		% [stars, earned, attempts_left])


## No walkthrough, no potion button, wheel live.
func _open_wheel() -> void:
	_restore_wheel()

	phase = Phase.READY
	_potion_button.visible = false
	_set_wheel_enabled(true)

	if _stargaze_button != null:
		_stargaze_button.disabled = false

	_show_dream_button()

	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.wheel_ready = true


# ─────────────────────────── the ending ───────────────────────────

## Lets the constellation finish before the ending arrives — the moment of
## seeing all four stars lit is the reward, and cutting away from it instantly
## throws that away.
func _win(stars: int) -> void:
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.won_stars = stars

	if not ResourceLoader.exists(win_scene):
		push_error("[story1] win_scene not found: " + win_scene)
		return

	var t := create_tween()
	t.tween_interval(win_delay)
	t.tween_callback(_go_to_win)


func _go_to_win() -> void:
	get_tree().change_scene_to_file(win_scene)


# ─────────────────────────── keeping the wheel ───────────────────────────

## Leaving this scene destroys the rings, so where they were left has to go
## somewhere that outlives it.
func _save_wheel() -> void:
	var game_state := get_node_or_null("/root/Game")
	if game_state == null:
		return

	var slots: Array[int] = []
	for ring in rings:
		slots.append(ring.current_symbol)

	game_state.wheel_slots = slots
	_log("wheel saved as %s" % str(slots))


## Puts them back exactly as they were. Silently does nothing the first time
## through, when there's nothing saved yet.
func _restore_wheel() -> void:
	var game_state := get_node_or_null("/root/Game")
	if game_state == null:
		return

	var slots: Array = game_state.wheel_slots
	if slots.is_empty():
		return

	if slots.size() != rings.size():
		push_warning("[story1] saved %d ring positions but the scene has %d — "
			% [slots.size(), rings.size()] + "leaving the wheel at zero.")
		return

	for i in rings.size():
		rings[i].set_slot(int(slots[i]))

	_log("wheel restored to %s" % str(slots))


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

	# A way back into the dream, in case they left before reading everything.
	# Bottom-left, out of the way of the wheel and the stargaze button.
	_dream_button = Button.new()
	_dream_button.text = dream_button_text
	_dream_button.focus_mode = Control.FOCUS_NONE
	_dream_button.custom_minimum_size = Vector2(230, 58)
	_dream_button.size = Vector2(230, 58)
	_dream_button.position = Vector2(40.0, screen.y - 90.0)
	_dream_button.add_theme_color_override("font_color", NAVY)
	_dream_button.add_theme_color_override("font_hover_color", NAVY)
	_dream_button.add_theme_color_override("font_pressed_color", NAVY)
	_dream_button.add_theme_font_size_override("font_size", 21)
	_dream_button.add_theme_stylebox_override("normal", _pill(CREAM))
	_dream_button.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	_dream_button.add_theme_stylebox_override("pressed", _pill(GOLD))
	_dream_button.pressed.connect(_on_dream_pressed)
	_dream_button.visible = false
	_dream_button.modulate.a = 0.7           # quieter than the real actions
	ui.add_child(_dream_button)

	_build_attempt_meter(ui)


# ─────────────────────────── stargazes left ───────────────────────────

## A star per stargaze, sitting above the stargaze button.
##
## Running out doesn't stop anything — the button stays live and the reading
## can still be solved. All it costs is the rating.
func _build_attempt_meter(ui: CanvasLayer) -> void:
	_star_lit = _star_texture(15, GOLD)
	_star_spent = _star_texture(15, Color(0.42, 0.44, 0.60))

	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	holder.offset_left = -290.0
	holder.offset_top = -318.0
	holder.offset_right = -20.0
	holder.offset_bottom = -270.0
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_theme_constant_override("separation", 2)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(holder)

	_attempt_row = HBoxContainer.new()
	_attempt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_attempt_row.add_theme_constant_override("separation", 6)
	_attempt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_attempt_row)

	_attempt_note = Label.new()
	_attempt_note.text = ""
	_attempt_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_attempt_note.add_theme_color_override("font_color", Color(CREAM, 0.7))
	_attempt_note.add_theme_font_size_override("font_size", 15)
	_attempt_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_attempt_note)

	_refresh_attempts()


## Rebuilt rather than tweaked, because a clean brew can raise the total after
## the row already exists.
func _refresh_attempts() -> void:
	if _attempt_row == null:
		return

	for pip in _attempt_row.get_children():
		pip.queue_free()

	var total: int = maxi(max_attempts, attempts_left)
	for i in total:
		var pip := TextureRect.new()
		pip.texture = _star_lit if i < attempts_left else _star_spent
		pip.custom_minimum_size = Vector2(30, 30)
		pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_attempt_row.add_child(pip)

	_attempt_note.text = "" if attempts_left > 0 else "no stars for this reading"


## What the reading is worth if solved right now. Three on the first look,
## dropping by one each time, and nothing once the stars are gone — but never
## a locked door.
func reading_stars() -> int:
	return clampi(attempts_left + 1, 0, 3)


func _star_texture(radius: int, colour: Color) -> ImageTexture:
	var d: int = radius * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(radius), float(radius))
	for y in d:
		for x in d:
			var v: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var spike: float = absf(cos(2.0 * v.angle()))
			var edge: float = float(radius) * (0.16 + 0.84 * pow(spike, 3.0))
			var a: float = clampf((edge - v.length()) / 1.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(colour.r, colour.g, colour.b, a))
	return ImageTexture.create_from_image(img)


## Only offered once she's woken up — before that there's no dream to go back to.
func _show_dream_button() -> void:
	if _dream_button == null:
		return
	_dream_button.visible = true


func _on_dream_pressed() -> void:
	if phase != Phase.READY:
		return
	if not ResourceLoader.exists(dream_scene):
		push_error("[story1] dream_scene not found: " + dream_scene)
		return

	Sfx.play("ui_click")
	_save_wheel()
	_log("going back into the dream")
	get_tree().change_scene_to_file(dream_scene)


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

	Sfx.play("ui_click")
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


## She drinks it and falls asleep, so the dream is the next scene. The reward
## isn't handed out here — it's stored and collected when she wakes back up at
## the wheel, since nothing on this node survives a scene change.
func _on_potion_done(score: int, stars: int, misses: int) -> void:
	_potion = null
	_log("potion done — %d points, %d stars, %d missed" % [score, stars, misses])

	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.potion_stars = stars
		game_state.potion_done = true

		# a perfect brew also steadies her hands next time
		if stars >= 3:
			game_state.skills_unlocked = mini(3, game_state.skills_unlocked + 1)
	else:
		push_warning("[wheel] No Game autoload — the brew's stars will be lost.")

	phase = Phase.DREAMING

	if not ResourceLoader.exists(dream_scene):
		push_error("[wheel] dream_scene not found: " + dream_scene)
		return

	_save_wheel()
	_log("sleeping — loading %s" % dream_scene)
	get_tree().change_scene_to_file(dream_scene)


# ─────────────────────────── highlights ───────────────────────────

## Called from the dialogue:  do highlight("wheel")
func highlight(target: String) -> void:
	if target == "" or target == "none":
		_highlight.clear()
		return

	if target == "stargaze":
		if _stargaze_button == null:
			push_warning("[story1] stargaze_button_path isn't pointing at anything.")
			_highlight.clear()
			return
		_highlight.show_rect(_stargaze_button.get_global_rect())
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

	var earned: int = reading_stars()
	attempts_left -= 1
	_refresh_attempts()

	var correct: int = check_guess()
	$stargaze.visible = true
	$stargaze.show_result(correct)

	if correct == rings.size():
		phase = Phase.SOLVED
		_set_wheel_enabled(false)
		if _stargaze_button != null:
			_stargaze_button.disabled = true

		_log("solved — worth %d stars" % earned)
		_win(earned)
		return

	# Out of stargazes is not out of the game. The button stays live and the
	# reading can still be got right; all that's gone is the rating.
	if attempts_left <= 0:
		_log("stars spent — stargazing still open, reading now unrated")
