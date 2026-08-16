extends Control

# The ending.
#
# The look lives in scenes/win.tscn — restyle it, move things, rewrite the
# copy. This fills in the star count, says who she chose, and opens the letter
# on top of the screen rather than taking her somewhere else.

## The letter. Write it here — bbcode works, so [b]bold[/b] and [i]italics[/i]
## and blank lines all come through. {who} is replaced with the name she
## picked, {name} with the player's name, {stars} with the star count.
@export_multiline var letter_text: String = """Dear {who},

Following the years after my acting dreams died out, all I am is a mom. Spending every waking moment with my child has tied my identity to her and made me unable to see myself. I never felt more alone than when somebody was always by my side.

The only time I feel like myself is when I'm with you. You truly see past my mistakes and my success to see the true me. I was never expected to be anyone but myself. My love, you are my best friend.

I wish you happiness for the rest of your life. I wish I could've cared for you more while I was still living but I know you will be fine because of how kind you are.

Chase your dreams,
Alina"""

## The line under the heading. {stars} is replaced with the number, or with
## "no stars" when there aren't any, so it reads as a sentence either way.
@export var stars_line: String = "You read her right, with {stars} left."
## What one and more than one are called.
@export var star_noun: String = "star"
@export var star_noun_plural: String = "stars"

## What the middle of the screen says once she's chosen. Leave either of these
## empty to keep whatever the scene already has written in it. {who} becomes
## the name.
@export_multiline var body_right: String = ""
@export_multiline var body_wrong: String = ""

## Where the last button goes. It used to quit, which a web build can't do
## and which is a rude way to end a story anyway.
@export_file("*.tscn") var menu_scene: String = "res://scenes/title.tscn"
@export var menu_button_text: String = "return to menu"

@export var music_key: String = "music_title"

@onready var _panel: PanelContainer = $centre/panel
@onready var _stars_label: Label = $centre/panel/column/stars_line
@onready var _body: Label = $centre/panel/column/body
@onready var _buttons: HBoxContainer = $centre/panel/column/buttons
@onready var _quit: Button = $centre/panel/column/buttons/quit

# These four are made here if the scene hasn't got them. Build them in the
# editor whenever you want a different letter — matching node names is all it
# takes, and this stops touching them.
var _letter: Button
var _box: Control
var _page: PanelContainer
var _page_text: RichTextLabel
var _close: Button


func _ready() -> void:
	Sfx.music(music_key)

	_stars_label.text = _fill(stars_line)
	_apply_body()

	_find_letter_button()
	_find_letter_box()

	_letter.pressed.connect(_open_letter)
	_quit.pressed.connect(_on_quit)
	_close.pressed.connect(_close_letter)
	_letter.mouse_entered.connect(_on_hover)
	_quit.mouse_entered.connect(_on_hover)
	_close.mouse_entered.connect(_on_hover)

	_page_text.text = _fill(letter_text)
	_box.visible = false

	_quit.text = menu_button_text
	_quit.custom_minimum_size.x = maxf(_quit.custom_minimum_size.x, 240.0)

	_appear()


# ─────────────────────────── building what's missing ───────────────────────────

## The font the rest of the panel is set in, so anything made here matches
## instead of falling back to the engine default.
func _panel_font() -> Font:
	var font: Font = _stars_label.get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	return font


func _find_letter_button() -> void:
	_letter = _buttons.get_node_or_null("letter") as Button
	if _letter != null:
		return

	_letter = Button.new()
	_letter.name = "letter"
	_letter.text = "read the letter"
	_letter.custom_minimum_size = Vector2(240, 58)
	_letter.add_theme_font_override("font", _panel_font())
	_letter.add_theme_font_size_override("font_size", 22)
	_buttons.add_child(_letter)
	_buttons.move_child(_letter, 0)


func _find_letter_box() -> void:
	_box = get_node_or_null("letter_box") as Control
	if _box != null:
		_page = _box.get_node_or_null("centre/page") as PanelContainer
		_page_text = _box.get_node_or_null("centre/page/column/scroll/text") as RichTextLabel
		_close = _box.get_node_or_null("centre/page/column/close") as Button
		if _page != null and _page_text != null and _close != null:
			return
		# half a box is worse than none — start over
		_box.queue_free()

	_box = Control.new()
	_box.name = "letter_box"
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_box)

	var dim := ColorRect.new()
	dim.color = Color(0.039, 0.051, 0.157, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.add_child(dim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(centre)

	_page = PanelContainer.new()
	_page.name = "page"
	_page.custom_minimum_size = Vector2(660, 520)
	_page.add_theme_stylebox_override("panel", _paper())
	centre.add_child(_page)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_page.add_child(column)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_page_text = RichTextLabel.new()
	_page_text.bbcode_enabled = true
	_page_text.fit_content = true
	_page_text.scroll_active = false
	_page_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_text.add_theme_font_override("normal_font", _panel_font())
	_page_text.add_theme_font_size_override("normal_font_size", 21)
	_page_text.add_theme_color_override("default_color", Color(0.102, 0.133, 0.471, 0.92))
	scroll.add_child(_page_text)

	_close = Button.new()
	_close.name = "close"
	_close.text = "fold it back up"
	_close.custom_minimum_size = Vector2(0, 52)
	_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close.add_theme_font_override("font", _panel_font())
	_close.add_theme_font_size_override("font_size", 20)
	column.add_child(_close)


## Cream paper with a thin navy edge, to match the panel behind it.
func _paper() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.992, 0.976, 0.929)
	box.border_color = Color(0.102, 0.133, 0.471, 0.45)
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	box.content_margin_left = 40.0
	box.content_margin_right = 40.0
	box.content_margin_top = 34.0
	box.content_margin_bottom = 30.0
	box.shadow_color = Color(0, 0, 0, 0.5)
	box.shadow_size = 26
	return box


## Swaps the placeholders in any of the writing.
func _fill(line: String) -> String:
	var who: String = "her"
	var player: String = "you"
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		if String(game_state.recipient_name) != "":
			who = String(game_state.recipient_name)
		if String(game_state.player_name) != "":
			player = String(game_state.player_name)

	return line \
		.replace("{stars}", _stars_phrase()) \
		.replace("{who}", who) \
		.replace("{name}", player)


func _apply_body() -> void:
	var right: bool = true
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		right = bool(game_state.recipient_right)

	var written: String = body_right if right else body_wrong
	if written.strip_edges() == "":
		return
	_body.text = _fill(written)


## "2 stars", "1 star", "no stars" — never "0 stars left", which reads like an
## error rather than an ending.
func _stars_phrase() -> String:
	var stars: int = 0
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		stars = maxi(0, game_state.won_stars)

	if stars == 0:
		return "no " + star_noun_plural
	if stars == 1:
		return "1 " + star_noun
	return "%d %s" % [stars, star_noun_plural]


func _appear() -> void:
	await get_tree().process_frame

	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	_panel.modulate.a = 0.0

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "modulate:a", 1.0, 0.3)


# ─────────────────────────── the letter ───────────────────────────

func _open_letter() -> void:
	if _box.visible:
		return

	Sfx.play("ui_click")
	_page_text.text = _fill(letter_text)
	_box.visible = true
	_box.modulate.a = 0.0

	_page.pivot_offset = _page.size * 0.5
	_page.scale = Vector2(0.96, 0.96)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_box, "modulate:a", 1.0, 0.25)
	t.tween_property(_page, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_close.grab_focus()


func _close_letter() -> void:
	if not _box.visible:
		return

	Sfx.play("ui_back")

	var t := create_tween()
	t.tween_property(_box, "modulate:a", 0.0, 0.2)
	t.tween_callback(func() -> void: _box.visible = false)

	_letter.grab_focus()


## Escape folds it back up, since a box with no way out is a trap.
func _unhandled_input(event: InputEvent) -> void:
	if not _box.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close_letter()
		get_viewport().set_input_as_handled()


# ─────────────────────────── leaving ───────────────────────────

## Back to the title, with the playthrough wiped — otherwise Start would drop
## her onto an already-solved wheel.
func _on_quit() -> void:
	Sfx.play("ui_back")

	if not ResourceLoader.exists(menu_scene):
		push_error("[win] menu_scene not found: " + menu_scene)
		return

	await get_tree().create_timer(0.12).timeout
	reset_run(get_tree())

	var failed: int = get_tree().change_scene_to_file(menu_scene)
	if failed != OK:
		push_error("[win] couldn't load %s (error %d)" % [menu_scene, failed])


func _on_hover() -> void:
	Sfx.play("ui_hover", 1.0, 0.6)


## Wipes the state that belongs to one playthrough. Call this if you ever add a
## way back to the title, or she'll land on an already-solved wheel.
static func reset_run(tree: SceneTree) -> void:
	var game_state := tree.root.get_node_or_null("Game")
	if game_state == null:
		return

	game_state.reset_run()
