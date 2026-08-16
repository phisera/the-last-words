class_name Balloon extends CanvasLayer

## A basic dialogue balloon for use with Dialogue Manager.
## Canvas is 1280 x 720.

## The dialogue resource
@export var dialogue_resource: DialogueResource

## Start from a given title when using balloon as a [Node] in a scene.
@export var start_from_title: String = ""

## If running as a [Node] in a scene then auto start the dialogue.
@export var auto_start: bool = false

## If all other input is blocked as long as dialogue is shown.
@export var will_block_other_input: bool = true

## The action to use for advancing the dialogue
@export var next_action: StringName = &"ui_accept"

## The action to use to skip typing the dialogue
@export var skip_action: StringName = &"ui_cancel"


enum Layout { INTRO, WHEEL }

## Set this from scene before calling start():
##   balloon.layout = Balloon.Layout.WHEEL
@export var layout: Layout = Layout.INTRO

const STAR_TEX_PATH := "res://assets/box_cream.png"
const MC_TEX_PATH := "res://assets/box_cyan.png"

## How much of the PNG's edge is treated as the un-stretchable border.
const NINE_SLICE_MARGIN := 56.0
## Padding between the bubble's edge and the text.
const CONTENT_PADDING := 30.0
## Extra padding at the top, to sit under the character name.
const CONTENT_PADDING_TOP := 20.0

const NAVY := Color("1a2278")
const CYAN := Color("c9f3f9")
const CREAM := Color("faf0dc")

## Turn off once the bubble is behaving.
@export var debug_bubble: bool = false

const STAR_NAMES: Array[String] = ["Star", "Mother", "???"]
const PLAYER_NAMES: Array[String] = ["Player", "Cartomancer", "You", "MC"]
## Capitalise whatever they typed. Turn off if it mangles anything.
const TIDY_PLAYER_NAME := true

# Intro pos.
const INTRO_STAR_WIDTH := 420.0
const INTRO_STAR_POS := Vector2(600.0, 80.0)
const INTRO_MC_WIDTH := 380.0
const INTRO_MC_LEFT := 70.0
const INTRO_MC_BOTTOM := 395.0
const INTRO_MC_PIVOT_X := 140.0

# tutorial pos.
const WHEEL_STAR_WIDTH := 420.0
const WHEEL_STAR_POS := Vector2(600.0, 95.0)
const WHEEL_MC_WIDTH := 380.0
const WHEEL_MC_LEFT := 430.0
const WHEEL_MC_BOTTOM := 548.0
const WHEEL_MC_PIVOT_X := 130.0

## Never let a long line push a bubble off the top of the screen.
const TOP_LIMIT := 20.0

## How long the pop takes.
const POP_TIME := 0.22

## The node we move and scale.
@onready var bubble: Control = $Balloon/MarginContainer
## The node we re-skin.
@onready var bubble_panel: Control = $Balloon/MarginContainer/PanelContainer

var star_style: StyleBox
var mc_style: StyleBox
var _bubble_tween: Tween
# ──────────────────────────────────────────────────────────────


## A sound player for voice lines (if they exist).
@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer

## Temporary game states
var temporary_game_states: Array = []

## See if we are waiting for the player
var is_waiting_for_input: bool = false

## See if we are running a long mutation and should hide the balloon
var will_hide_balloon: bool = false

## A dictionary to store any ephemeral variables
var locals: Dictionary = {}

var _locale: String = TranslationServer.get_locale()

## The current line
var dialogue_line: DialogueLine:
	set(value):
		if value:
			dialogue_line = value
			apply_dialogue_line()
		else:
			# The dialogue has finished so close the balloon
			if owner == null:
				queue_free()
			else:
				hide()
	get:
		return dialogue_line

## A cooldown timer for delaying the balloon hide when encountering a mutation.
var mutation_cooldown: Timer = Timer.new()

## The base balloon anchor
@onready var balloon: Control = %Balloon

## The label showing the name of the currently speaking character
@onready var character_label: RichTextLabel = %CharacterLabel

## The label showing the currently spoken dialogue
@onready var dialogue_label: DialogueLabel = %DialogueLabel

## The menu of responses
@onready var responses_menu: DialogueResponsesMenu = %ResponsesMenu

## Indicator to show that player can progress dialogue.
@onready var progress: Polygon2D = %Progress


func _ready() -> void:
	balloon.hide()

	_build_bubble_styles()
	_trim_inner_padding()

	# The bubble inherits Full Rect anchors from the example layout, which makes
	# Godot recompute its size every layout pass and discard anything we set.
	# Top Left frees position and size for us to drive.
	if bubble != null:
		bubble.set_anchors_preset(Control.PRESET_TOP_LEFT, false)

	Engine.get_singleton("DialogueManager").mutated.connect(_on_mutated)

	# If the responses menu doesn't have a next action set, use this one
	if responses_menu.next_action.is_empty():
		responses_menu.next_action = next_action

	mutation_cooldown.timeout.connect(_on_mutation_cooldown_timeout)
	add_child(mutation_cooldown)

	# Dialogue Manager fires this once per revealed character.
	dialogue_label.spoke.connect(_on_spoke)

	if auto_start:
		if not is_instance_valid(dialogue_resource):
			assert(false, DMConstants.get_error_message(DMConstants.ERR_MISSING_RESOURCE_FOR_AUTOSTART))
		start()


func _process(_delta: float) -> void:
	if is_instance_valid(dialogue_line):
		progress.visible = not dialogue_label.is_typing and dialogue_line.responses.size() == 0 and not dialogue_line.has_tag("voice")


func _unhandled_input(_event: InputEvent) -> void:
	# Only the balloon is allowed to handle input while it's showing
	if will_block_other_input:
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	## Detect a change of locale and update the current dialogue line to show the new language
	if what == NOTIFICATION_TRANSLATION_CHANGED and _locale != TranslationServer.get_locale() and is_instance_valid(dialogue_label):
		_locale = TranslationServer.get_locale()
		var visible_ratio: float = dialogue_label.visible_ratio
		dialogue_line = await dialogue_resource.get_next_dialogue_line(dialogue_line.id)
		if visible_ratio < 1:
			dialogue_label.skip_typing()


## Start some dialogue
func start(with_dialogue_resource: DialogueResource = null, title: String = "", extra_game_states: Array = []) -> void:
	temporary_game_states = [self] + extra_game_states
	is_waiting_for_input = false
	if is_instance_valid(with_dialogue_resource):
		dialogue_resource = with_dialogue_resource
	if not title.is_empty():
		start_from_title = title
	dialogue_line = await dialogue_resource.get_next_dialogue_line(start_from_title, temporary_game_states)
	show()


## Apply any changes to the balloon given a new [DialogueLine].
func apply_dialogue_line() -> void:
	mutation_cooldown.stop()

	progress.hide()

	is_waiting_for_input = false
	balloon.focus_mode = Control.FOCUS_ALL
	balloon.grab_focus()

	character_label.visible = not dialogue_line.character.is_empty()
	# ── CUSTOM: show the player's typed name instead of "Player" ──
	character_label.text = display_name(dialogue_line.character)

	dialogue_label.hide()
	dialogue_label.dialogue_line = dialogue_line

	responses_menu.hide()
	responses_menu.responses = dialogue_line.responses

	# Show our balloon
	balloon.show()
	will_hide_balloon = false
	dialogue_label.show()

	# ── CUSTOM ──
	# Label visible but with no characters revealed, so the bubble can measure
	# itself against the full text without the player seeing it flash.
	dialogue_label.visible_ratio = 0.0
	await apply_bubble(dialogue_line.character)

	Sfx.play_varied("bubble_pop", 0.06, 0.8)

	if not dialogue_line.text.is_empty():
		dialogue_label.type_out()
		await dialogue_label.finished_typing

	# Wait for next line
	if dialogue_line.has_tag("voice"):
		audio_stream_player.stream = load(dialogue_line.get_tag_value("voice"))
		audio_stream_player.play()
		await audio_stream_player.finished
		next(dialogue_line.next_id)
	elif dialogue_line.responses.size() > 0:
		balloon.focus_mode = Control.FOCUS_NONE
		responses_menu.show()
		_wire_response_sounds(responses_menu)
	elif dialogue_line.time != "":
		var time: float = dialogue_line.text.length() * 0.02 if dialogue_line.time == "auto" else dialogue_line.time.to_float()
		await get_tree().create_timer(time).timeout
		next(dialogue_line.next_id)
	else:
		is_waiting_for_input = true
		balloon.focus_mode = Control.FOCUS_ALL
		balloon.grab_focus()


## Go to the next line
func next(next_id: String) -> void:
	dialogue_line = await dialogue_resource.get_next_dialogue_line(next_id, temporary_game_states)


# ─────────────────────────── CUSTOM ───────────────────────────

## What to print above the bubble. Swaps any of PLAYER_NAMES for the name the
## player typed in the intro. The raw name is still used for bubble styling, so
## this can't accidentally change which box colour a line gets.
func display_name(who: String) -> String:
	if who in PLAYER_NAMES:
		var game := get_node_or_null("/root/Game")
		if game != null and game.player_name != "":
			var n: String = game.player_name
			return n.capitalize() if TIDY_PLAYER_NAME else n
	return tr(who, "dialogue")


func _build_bubble_styles() -> void:
	star_style = _style_from(STAR_TEX_PATH, CREAM)
	mc_style = _style_from(MC_TEX_PATH, CYAN)

	if debug_bubble:
		print("[bubble] layout = ", layout)
		print("[bubble] star_style = ", star_style)
		print("[bubble] mc_style   = ", mc_style)


## Nine-sliced texture if the PNG is there, otherwise a flat coloured box.
func _style_from(texture_path: String, fallback_colour: Color) -> StyleBox:
	var sb: StyleBox

	if ResourceLoader.exists(texture_path):
		var tex: Texture2D = load(texture_path)
		if tex != null:
			var tsb := StyleBoxTexture.new()
			tsb.texture = tex
			tsb.texture_margin_left = NINE_SLICE_MARGIN
			tsb.texture_margin_top = NINE_SLICE_MARGIN
			tsb.texture_margin_right = NINE_SLICE_MARGIN
			tsb.texture_margin_bottom = NINE_SLICE_MARGIN
			sb = tsb

	if sb == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = fallback_colour
		flat.border_color = NAVY
		flat.set_border_width_all(6)
		flat.set_corner_radius_all(28)
		sb = flat

	# StyleBoxTexture defaults its content inset to match the texture margins,
	# which would be 56px of padding on every side. Set it explicitly.
	sb.content_margin_left = CONTENT_PADDING
	sb.content_margin_right = CONTENT_PADDING
	sb.content_margin_top = CONTENT_PADDING_TOP
	sb.content_margin_bottom = CONTENT_PADDING

	return sb


## The example balloon nests MarginContainers that add their own padding on top
## of the stylebox. Zero them so CONTENT_PADDING is the only thing in play.
func _trim_inner_padding() -> void:
	if bubble_panel == null:
		return
	for child in bubble_panel.get_children():
		if child is MarginContainer:
			for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
				child.add_theme_constant_override(side, 0)


## Skin, size, position and pop the bubble for whoever is speaking.
func apply_bubble(who: String) -> void:
	if bubble == null or bubble_panel == null:
		return

	var is_star: bool = who in STAR_NAMES
	var style: StyleBox = star_style if is_star else mc_style
	var on_wheel: bool = layout == Layout.WHEEL

	if debug_bubble:
		print("[bubble] who='", who, "'  is_star=", is_star, "  layout=", layout)

	if style != null:
		bubble_panel.add_theme_stylebox_override("panel", style)

	# Cancel any pop still running, so they can't stack.
	if _bubble_tween != null and _bubble_tween.is_valid():
		_bubble_tween.kill()

	# Hide instantly — no frame of a full-size bubble in the old position.
	bubble.scale = Vector2.ZERO

	# Fix the width, wait a frame for the text to rewrap at that width,
	# then take the height the wrapped text needs.
	if is_star:
		bubble.size.x = WHEEL_STAR_WIDTH if on_wheel else INTRO_STAR_WIDTH
	else:
		bubble.size.x = WHEEL_MC_WIDTH if on_wheel else INTRO_MC_WIDTH

	await get_tree().process_frame

	if not is_inside_tree():
		return

	bubble.size.y = bubble.get_combined_minimum_size().y

	if is_star:
		# Top-left anchored, clear of the star sprite.
		bubble.position = WHEEL_STAR_POS if on_wheel else INTRO_STAR_POS
		# Pop out from the corner nearest the star.
		bubble.pivot_offset = Vector2(bubble.size.x, 0.0)
	else:
		# Bottom anchored, so it always sits just above her head no matter how
		# many lines the text wraps to.
		var mc_left: float = WHEEL_MC_LEFT if on_wheel else INTRO_MC_LEFT
		var mc_bottom: float = WHEEL_MC_BOTTOM if on_wheel else INTRO_MC_BOTTOM
		var pivot_x: float = WHEEL_MC_PIVOT_X if on_wheel else INTRO_MC_PIVOT_X

		var y: float = max(TOP_LIMIT, mc_bottom - bubble.size.y)
		bubble.position = Vector2(mc_left, y)
		# Pop out from just above her head rather than the middle.
		bubble.pivot_offset = Vector2(pivot_x, bubble.size.y)

	_bubble_tween = create_tween()
	_bubble_tween.tween_property(bubble, "scale", Vector2.ONE, POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Timer rather than tween.finished — a killed tween never emits it, which
	# would leave the dialogue stuck forever.
	await get_tree().create_timer(POP_TIME).timeout

# ──────────────────────────────────────────────────────────────


#region Signals


func _on_mutation_cooldown_timeout() -> void:
	if will_hide_balloon:
		will_hide_balloon = false
		balloon.hide()


func _on_mutated(mutation: Dictionary) -> void:
	if not mutation.is_inline:
		is_waiting_for_input = false
		will_hide_balloon = true
		mutation_cooldown.start(0.1)


func _on_balloon_gui_input(event: InputEvent) -> void:
	# See if we need to skip typing of the dialogue
	if dialogue_label.is_typing:
		var mouse_was_clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
		var skip_button_was_pressed: bool = event.is_action_pressed(skip_action)
		if mouse_was_clicked or skip_button_was_pressed:
			get_viewport().set_input_as_handled()
			dialogue_label.skip_typing()
			return

	if not is_waiting_for_input: return
	if dialogue_line.responses.size() > 0: return

	# When there are no response options the balloon itself is the clickable thing
	get_viewport().set_input_as_handled()

	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		next(dialogue_line.next_id)
	elif event.is_action_pressed(next_action) and get_viewport().gui_get_focus_owner() == balloon:
		next(dialogue_line.next_id)


func _on_responses_menu_response_selected(response: DialogueResponse) -> void:
	Sfx.play("choice_pick")
	next(response.next_id)


#region Sound

## One blip per few characters. Every single one turns into a buzz, and spaces
## and punctuation shouldn't make a sound at all.
const BLIP_EVERY := 3


func _on_spoke(letter: String, letter_index: int, _speed: float) -> void:
	if letter.strip_edges() == "":
		return
	if letter_index % BLIP_EVERY != 0:
		return
	if not is_instance_valid(dialogue_line):
		return

	# the star and the cartomancer get the same file at different pitches, which
	# is enough for the ear to tell them apart
	var is_star: bool = dialogue_line.character in STAR_NAMES
	Sfx.play_varied("blip_star" if is_star else "blip_mc", 0.12, 0.85)


## The responses menu rebuilds its buttons every time, so this runs each time
## it's shown rather than once at startup.
func _wire_response_sounds(from: Node) -> void:
	for child in from.get_children():
		if child is BaseButton and not child.mouse_entered.is_connected(_on_choice_hover):
			child.mouse_entered.connect(_on_choice_hover)
		_wire_response_sounds(child)


func _on_choice_hover() -> void:
	Sfx.play("choice_hover", 1.0, 0.6)

#endregion


#endregion
