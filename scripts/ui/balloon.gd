class_name Balloon extends CanvasLayer


@export var dialogue_resource: DialogueResource

@export var start_from_title: String = ""

@export var auto_start: bool = false

@export var will_block_other_input: bool = true

@export var next_action: StringName = &"ui_accept"

@export var skip_action: StringName = &"ui_cancel"


enum Layout { INTRO, WHEEL }

@export var layout: Layout = Layout.INTRO

const STAR_TEX_PATH := "res://assets/box_cream.png"
const MC_TEX_PATH := "res://assets/box_cyan.png"

const NINE_SLICE_MARGIN := 56.0
const CONTENT_PADDING := 30.0
const CONTENT_PADDING_TOP := 20.0

const NAVY := Color("1a2278")
const CYAN := Color("c9f3f9")
const CREAM := Color("faf0dc")

@export var debug_bubble: bool = false

const STAR_NAMES: Array[String] = ["Star", "Mother", "???"]
const PLAYER_NAMES: Array[String] = ["Player", "Cartomancer", "You", "MC"]
const TIDY_PLAYER_NAME := true

const INTRO_STAR_WIDTH := 420.0
const INTRO_STAR_POS := Vector2(600.0, 80.0)
const INTRO_MC_WIDTH := 380.0
const INTRO_MC_LEFT := 70.0
const INTRO_MC_BOTTOM := 395.0
const INTRO_MC_PIVOT_X := 140.0

const WHEEL_STAR_WIDTH := 420.0
const WHEEL_STAR_POS := Vector2(600.0, 95.0)
const WHEEL_MC_WIDTH := 380.0
const WHEEL_MC_LEFT := 430.0
const WHEEL_MC_BOTTOM := 548.0
const WHEEL_MC_PIVOT_X := 130.0

const TOP_LIMIT := 20.0

const POP_TIME := 0.22

@onready var bubble: Control = $Balloon/MarginContainer
@onready var bubble_panel: Control = $Balloon/MarginContainer/PanelContainer

var star_style: StyleBox
var mc_style: StyleBox
var _bubble_tween: Tween


@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer

var temporary_game_states: Array = []

var is_waiting_for_input: bool = false

var will_hide_balloon: bool = false

var locals: Dictionary = {}

var _locale: String = TranslationServer.get_locale()

var dialogue_line: DialogueLine:
	set(value):
		if value:
			dialogue_line = value
			apply_dialogue_line()
		else:
			if owner == null:
				queue_free()
			else:
				hide()
	get:
		return dialogue_line

var mutation_cooldown: Timer = Timer.new()

@onready var balloon: Control = %Balloon

@onready var character_label: RichTextLabel = %CharacterLabel

@onready var dialogue_label: DialogueLabel = %DialogueLabel

@onready var responses_menu: DialogueResponsesMenu = %ResponsesMenu

@onready var progress: Polygon2D = %Progress


func _ready() -> void:
	balloon.hide()

	_build_bubble_styles()
	_trim_inner_padding()

	if bubble != null:
		bubble.set_anchors_preset(Control.PRESET_TOP_LEFT, false)

	Engine.get_singleton("DialogueManager").mutated.connect(_on_mutated)

	if responses_menu.next_action.is_empty():
		responses_menu.next_action = next_action

	mutation_cooldown.timeout.connect(_on_mutation_cooldown_timeout)
	add_child(mutation_cooldown)

	dialogue_label.spoke.connect(_on_spoke)

	if auto_start:
		if not is_instance_valid(dialogue_resource):
			assert(false, DMConstants.get_error_message(DMConstants.ERR_MISSING_RESOURCE_FOR_AUTOSTART))
		start()


func _process(_delta: float) -> void:
	if is_instance_valid(dialogue_line):
		progress.visible = not dialogue_label.is_typing and dialogue_line.responses.size() == 0 and not dialogue_line.has_tag("voice")


func _unhandled_input(_event: InputEvent) -> void:
	if will_block_other_input:
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _locale != TranslationServer.get_locale() and is_instance_valid(dialogue_label):
		_locale = TranslationServer.get_locale()
		var visible_ratio: float = dialogue_label.visible_ratio
		dialogue_line = await dialogue_resource.get_next_dialogue_line(dialogue_line.id)
		if visible_ratio < 1:
			dialogue_label.skip_typing()


func start(with_dialogue_resource: DialogueResource = null, title: String = "", extra_game_states: Array = []) -> void:
	temporary_game_states = [self] + extra_game_states
	is_waiting_for_input = false
	if is_instance_valid(with_dialogue_resource):
		dialogue_resource = with_dialogue_resource
	if not title.is_empty():
		start_from_title = title
	dialogue_line = await dialogue_resource.get_next_dialogue_line(start_from_title, temporary_game_states)
	show()


func apply_dialogue_line() -> void:
	mutation_cooldown.stop()

	progress.hide()

	is_waiting_for_input = false
	balloon.focus_mode = Control.FOCUS_ALL
	balloon.grab_focus()

	character_label.visible = not dialogue_line.character.is_empty()
	character_label.text = display_name(dialogue_line.character)

	dialogue_label.hide()
	dialogue_label.dialogue_line = dialogue_line

	responses_menu.hide()
	responses_menu.responses = dialogue_line.responses

	balloon.show()
	will_hide_balloon = false
	dialogue_label.show()

	dialogue_label.visible_ratio = 0.0
	await apply_bubble(dialogue_line.character)

	Sfx.play_varied("bubble_pop", 0.06, 0.8)

	if not dialogue_line.text.is_empty():
		dialogue_label.type_out()
		await dialogue_label.finished_typing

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


func next(next_id: String) -> void:
	dialogue_line = await dialogue_resource.get_next_dialogue_line(next_id, temporary_game_states)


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

	sb.content_margin_left = CONTENT_PADDING
	sb.content_margin_right = CONTENT_PADDING
	sb.content_margin_top = CONTENT_PADDING_TOP
	sb.content_margin_bottom = CONTENT_PADDING

	return sb


func _trim_inner_padding() -> void:
	if bubble_panel == null:
		return
	for child in bubble_panel.get_children():
		if child is MarginContainer:
			for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
				child.add_theme_constant_override(side, 0)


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

	if _bubble_tween != null and _bubble_tween.is_valid():
		_bubble_tween.kill()

	bubble.scale = Vector2.ZERO

	if is_star:
		bubble.size.x = WHEEL_STAR_WIDTH if on_wheel else INTRO_STAR_WIDTH
	else:
		bubble.size.x = WHEEL_MC_WIDTH if on_wheel else INTRO_MC_WIDTH

	await get_tree().process_frame

	if not is_inside_tree():
		return

	bubble.size.y = bubble.get_combined_minimum_size().y

	if is_star:
		bubble.position = WHEEL_STAR_POS if on_wheel else INTRO_STAR_POS
		bubble.pivot_offset = Vector2(bubble.size.x, 0.0)
	else:
		var mc_left: float = WHEEL_MC_LEFT if on_wheel else INTRO_MC_LEFT
		var mc_bottom: float = WHEEL_MC_BOTTOM if on_wheel else INTRO_MC_BOTTOM
		var pivot_x: float = WHEEL_MC_PIVOT_X if on_wheel else INTRO_MC_PIVOT_X

		var y: float = max(TOP_LIMIT, mc_bottom - bubble.size.y)
		bubble.position = Vector2(mc_left, y)
		bubble.pivot_offset = Vector2(pivot_x, bubble.size.y)

	_bubble_tween = create_tween()
	_bubble_tween.tween_property(bubble, "scale", Vector2.ONE, POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(POP_TIME).timeout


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
	if dialogue_label.is_typing:
		var mouse_was_clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
		var skip_button_was_pressed: bool = event.is_action_pressed(skip_action)
		if mouse_was_clicked or skip_button_was_pressed:
			get_viewport().set_input_as_handled()
			dialogue_label.skip_typing()
			return

	if not is_waiting_for_input: return
	if dialogue_line.responses.size() > 0: return

	get_viewport().set_input_as_handled()

	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		next(dialogue_line.next_id)
	elif event.is_action_pressed(next_action) and get_viewport().gui_get_focus_owner() == balloon:
		next(dialogue_line.next_id)


func _on_responses_menu_response_selected(response: DialogueResponse) -> void:
	Sfx.play("choice_pick")
	next(response.next_id)


const BLIP_EVERY := 3


func _on_spoke(letter: String, letter_index: int, _speed: float) -> void:
	if letter.strip_edges() == "":
		return
	if letter_index % BLIP_EVERY != 0:
		return
	if not is_instance_valid(dialogue_line):
		return

	var is_star: bool = dialogue_line.character in STAR_NAMES
	Sfx.play_varied("blip_star" if is_star else "blip_mc", 0.12, 0.85)


func _wire_response_sounds(from: Node) -> void:
	for child in from.get_children():
		if child is BaseButton and not child.mouse_entered.is_connected(_on_choice_hover):
			child.mouse_entered.connect(_on_choice_hover)
		_wire_response_sounds(child)


func _on_choice_hover() -> void:
	Sfx.play("choice_hover", 1.0, 0.6)
