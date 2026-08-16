extends Control

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const GOLD := Color("ffd778")

@export_multiline var credits_text: String = \
"""[font_size=34][color=#1a2278]Last Words[/color][/font_size]

[font_size=26][color=#1a2278]Made by[/color][/font_size]
Programming, Level Design, Poorly Drawn Assets — Soph
All Art Assets (except for the poorly drawn assets LOL) — Chloe

[font_size=26][color=#1a2278]Music[/color][/font_size]
Title: "Piano-Piano Music" by [url=https://pixabay.com/users/paulyudin-27739282/]Pavel Bekirov[/url] from [url=https://pixabay.com/]Pixabay[/url]
Reading: "Hopeful Love Piano – Romantic Loop" by [url=https://pixabay.com/users/sonican-38947841/]Dvir Silverstone[/url] from [url=https://pixabay.com/music/]Pixabay[/url]
Brewing: "Little Kids" by [url=https://pixabay.com/users/musicword-39191707/]Music Word[/url] from [url=https://pixabay.com/music/]Pixabay[/url]

[font_size=26][color=#1a2278]Sound[/color][/font_size]
Envelope: [url=https://pixabay.com/users/freesound_community-46691455/]freesound_community[/url] from [url=https://pixabay.com/sound-effects/]Pixabay[/url]
Typing: "Keyboard_Tactile_9" by [url=https://freesound.org/people/StavSounds/]StavSounds[/url]
Page turn: "Singular Page Turn" by [url=https://freesound.org/people/Flem0527/sounds/630019/]Flem0527[/url]
Stargaze: "Shop Bell" by [url=https://freesound.org/people/NachtmahrTV/sounds/556710/]NachtmahrTV[/url]
Potion drop: "Water Droplet Echoed" by [url=https://freesound.org/people/Blankened/sounds/612133/]Blankened[/url]
Miss: "whoosh.soft" by [url=https://freesound.org/people/junggle/sounds/73263/]junggle[/url]
Skill: "Select Magic" by [url=https://freesound.org/people/DAN2008/sounds/848506/]DAN2008[/url]
TV static: "tv static from wtic in 1957" by [url=https://freesound.org/people/joedeshon/sounds/78074/]joedeshon[/url]
TV remote: "Power Button on TV Remote" by [url=https://freesound.org/people/pfranzen/sounds/340453/]pfranzen[/url]

All other sound effects by [url=https://kenney.nl/assets/ui-audio]Kenney[/url]. My inspiration. Thank you so much!

[font_size=26][color=#1a2278]Built with[/color][/font_size]
Godot 4.4 · Dialogue Manager

[color=#1a2278aa]Thank you![/color]"""

## Drag the game font in so the credits match everything else.
@export var ui_font: Font

@onready var _credits_layer: CanvasLayer = $credits

var _credits_panel: PanelContainer
var _credits_dim: ColorRect
var _open: bool = false


func _ready() -> void:
	Sfx.music("music_title")

	_build_credits()
	_fix_credit_wiring()
	_wire_button_sounds(self)


## The scene file has credit.pressed connected to _on_quit_pressed, so pressing
## Credits closes the game. Drop whatever it's connected to and wire it here,
## which works whether or not the scene ever gets fixed in the editor.
func _fix_credit_wiring() -> void:
	var credit := get_node_or_null("credit") as BaseButton
	if credit == null:
		push_warning("[title] No button called 'credit' in the scene.")
		return

	for c in credit.pressed.get_connections():
		credit.pressed.disconnect(c["callable"])

	credit.pressed.connect(_on_credits_pressed)
	print("[title] credit button rewired to the credits page")


## The scene connects start's mouse_entered here. Hovers come from
## _wire_button_sounds, so this only exists to stop that connection erroring.
func _on_start_mouse_entered() -> void:
	pass


func _wire_button_sounds(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton and not child.mouse_entered.is_connected(_on_any_hover):
			child.mouse_entered.connect(_on_any_hover)
		_wire_button_sounds(child)


func _on_any_hover() -> void:
	Sfx.play("ui_hover", 1.0, 0.6)

func _on_start_pressed() -> void:
	if _open:
		return
	Sfx.play("game_start")
	# the cutscene hands off to the intro when it's done, or when it's skipped
	get_tree().change_scene_to_file("res://scenes/cutscene.tscn")


func _on_continue_pressed() -> void:
	if _open:
		return
	Sfx.play("ui_click")
	if Game.current_reading == 0:
		get_tree().change_scene_to_file("res://scenes/cutscene.tscn")
	elif Game.current_reading == 1:
		get_tree().change_scene_to_file("res://scenes/story1.tscn")


func _on_quit_pressed() -> void:
	if _open:
		return
	Sfx.play("ui_back")
	# let the click actually sound before the window goes
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()


func _on_credits_pressed() -> void:
	if _open:
		return
	_open = true
	Sfx.play("ui_click")

	_credits_layer.visible = true
	_credits_dim.color.a = 0.0

	var fade := create_tween()
	fade.tween_property(_credits_dim, "color:a", 0.72, 0.2)

	await get_tree().process_frame
	_credits_panel.pivot_offset = _credits_panel.size * 0.5
	_credits_panel.scale = Vector2(0.92, 0.92)
	var pop := create_tween()
	pop.tween_property(_credits_panel, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_credits() -> void:
	if not _open:
		return
	_open = false
	Sfx.play("ui_back")

	var fade := create_tween()
	fade.tween_property(_credits_dim, "color:a", 0.0, 0.18)
	fade.tween_callback(_hide_credits)


func _hide_credits() -> void:
	_credits_layer.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		_close_credits()
		get_viewport().set_input_as_handled()


## Opens links in the browser. Works in a web build too — it opens a new tab.
func _on_link_clicked(meta: Variant) -> void:
	OS.shell_open(str(meta))


func _build_credits() -> void:
	if _credits_layer == null:
		push_error("[title] No CanvasLayer called 'credits' in the scene.")
		return

	_credits_layer.layer = 10
	_credits_layer.visible = false

	var page_theme := Theme.new()
	if ui_font != null:
		page_theme.default_font = ui_font
	page_theme.default_font_size = 19

	# swallows clicks so the title buttons underneath can't be pressed
	_credits_dim = ColorRect.new()
	_credits_dim.color = Color(0.04, 0.05, 0.14, 0.0)
	_credits_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_credits_layer.add_child(_credits_dim)

	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.theme = page_theme
	_credits_layer.add_child(holder)

	_credits_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = NAVY
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(34)
	sb.set_content_margin_all(30)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	_credits_panel.add_theme_stylebox_override("panel", sb)
	_credits_panel.custom_minimum_size = Vector2(780, 560)
	holder.add_child(_credits_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	_credits_panel.add_child(col)

	# the scroll takes the leftover height, so the close button below it stays
	# put however long the text gets
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.text = credits_text
	text.fit_content = true
	text.scroll_active = false
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_color_override("default_color", Color(NAVY, 0.9))
	text.meta_underlined = true
	text.meta_clicked.connect(_on_link_clicked)
	scroll.add_child(text)

	var close := Button.new()
	close.text = "back"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(200, 56)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.add_theme_color_override("font_color", NAVY)
	close.add_theme_color_override("font_hover_color", NAVY)
	close.add_theme_color_override("font_pressed_color", NAVY)
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_stylebox_override("normal", _pill(CREAM))
	close.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	close.add_theme_stylebox_override("pressed", _pill(GOLD))
	close.pressed.connect(_close_credits)
	col.add_child(close)


func _pill(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = NAVY
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(26)
	return sb
