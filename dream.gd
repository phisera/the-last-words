class_name DreamScene extends Control

signal done(found: int, total: int)

## Back to the wheel.
@export_file("*.tscn") var wheel_scene: String = "res://scenes/story1.tscn"
## Drag the game font in so the buttons match everything else.
@export var ui_font: Font
@export var wake_text: String = "wake up"
@export var music_key: String = "music_wheel"
## The room art. Zoom clues crop straight into this, so they need no art of
## their own. Leave it as "background" if that's the node's name.
@export var background_path: NodePath = ^"background"
## Prints every click. Handy while placing hotspots.
@export var debug_flow: bool = true

const ART_DIR := "res://story1_clues/"
## Tried in order, so it doesn't matter what the art was exported as.
const ART_EXTENSIONS: Array[String] = [".png", ".jpg", ".jpeg", ".webp"]

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const GOLD := Color("ffd778")


const CLUES := {
	"tv": {
		"pages": ["tv_1995", "tv_1997a", "tv_1997b"],
		"next_rect": Rect2(930, 540, 350, 180),      # the remote, bottom right
		"loops": true,
		"next_sound": "tv_change",
		"ambience": "tv_static",
	},
	"flower_pot": {
		"pages": ["flower_pot"],
		"next_rect": Rect2(430, 200, 420, 380),      # the pot itself
		"next_sound": "book_hover",
	},
	# things she reads
	"certificate": { "pages": ["certificate"] },
	"acceptance": { "pages": ["acceptance"] },
	"restraining_order": { "pages": ["restraining_order"] },
	"drawer": { "pages": ["drawer"] },
	
	# things she just looks harder at. The number is how far in, centred on
	# wherever you clicked. "line" is what she says once it settles — one
	# string, or an array with one per page.
	"fridge": {
		"zoom": 3.0,
		# a string literal can't run onto a second line — \n inside the quotes
		"line": "Spelling tests. Gold stars. A drawing of a house. Underneath all of it, magnets from places with palm trees.\nInside the fridge, dirty mugs.",
	},
	"cabinet": {
		"zoom": 2.4,
		"line": "Elementary. Middle school. High school. Somebody in this house was very good at sports.",
	},
	"money_jar": {
		"zoom": 3.2,
		"line": "A lot of crumpled up money. Mostly 1's and 2's saved up. I wonder what it was for.",
	},
}

## How long the push-in takes.
const ZOOM_TIME := 0.5

## One blip per this many characters of a line. Every letter turns into a buzz.
const BLIP_EVERY := 3

## How loud looping room tone sits under everything else.
const AMBIENCE_VOLUME := 0.35
const AMBIENCE_FADE := 0.5

const DESIGN := Vector2(1280, 720)

var _theme: Theme
var _found: Dictionary = {}

var _overlay: Control
var _art: TextureRect
var _next_area: Control
var _wake: Button
var _hud: Control

var _open_clue: String = ""
var _page: int = 0

## Room tone that runs while a clue is open. Needs its own player because
## Sfx.play() is one-shot — it has no way to loop anything.
var _ambience_player: AudioStreamPlayer
var _ambience: String = ""

## Art bigger than the screen is shown at full size and dragged around, so a
## detailed drawing stays readable instead of being squashed to fit.
var _view: Control
var _art_size: Vector2 = Vector2.ZERO
var _pan: Vector2 = Vector2.ZERO
var _panning: bool = false
var _drag_from: Vector2
var _pan_from: Vector2
var _hint: Label
## next_rect in the art's own coordinates, so it can ride along with the pan
var _next_rect: Rect2 = Rect2()

var _line_box: PanelContainer
var _line: Label
var _typed: int = 0

var _zoom_atlas := AtlasTexture.new()
var _zoom_from: Rect2
var _zoom_to: Rect2
## Where she clicked. A zoom centres on this.
var _click_point: Vector2 = DESIGN * 0.5


func _ready() -> void:
	Sfx.music(music_key)
	_build_theme()
	_build_ui()
	_wire_hotspots()
	_refresh_counter()


func _build_theme() -> void:
	_theme = Theme.new()
	if ui_font != null:
		_theme.default_font = ui_font
	_theme.default_font_size = 21


func _log(msg: String) -> void:
	if debug_flow:
		print("[dream] ", msg)


# ─────────────────────────── hotspots ───────────────────────────

func _wire_hotspots() -> void:
	var all := _all_hotspots(self)
	for node in all:
		node.picked.connect(_on_picked)
	_log("wired %d hotspots" % all.size())


func _all_hotspots(from: Node) -> Array[Hotspot]:
	var out: Array[Hotspot] = []
	for child in from.get_children():
		if child is Hotspot:
			out.append(child)
		out.append_array(_all_hotspots(child))
	return out


func _on_picked(id: String) -> void:
	if _overlay.visible:
		return                                   # already looking at something

	if not CLUES.has(id):
		push_warning("[dream] No clue called '" + id + "'. Check the hotspot's id.")
		return

	# grabbed here rather than passed through the signal, because this runs on
	# the click itself — the cursor hasn't moved yet
	_click_point = get_global_mouse_position()

	_log("opened '%s' at %s" % [id, _click_point])
	Sfx.play("ui_click", 1.0, 0.7)
	_open(id, 0)
	_record(id)


func _record(id: String) -> void:
	if _found.has(id):
		return
	_found[id] = true

	for h in _all_hotspots(self):
		if h.id == id:
			h.mark_found()

	_refresh_counter()


## Counted straight off CLUES, so adding or removing a clue can't leave a
## separate list out of date and the wake button never turning gold.
func _seen_count() -> int:
	var n: int = 0
	for id in CLUES:
		if _found.has(id):
			n += 1
	return n


func _refresh_counter() -> void:
	# No number on screen, but the wake button warms to gold once she's seen
	# everything — a nudge rather than a score.
	_wake.add_theme_stylebox_override("normal",
		_pill(GOLD if _seen_count() >= CLUES.size() else CREAM))


# ─────────────────────────── the overlay ───────────────────────────

func _open(id: String, page: int) -> void:
	var clue: Dictionary = CLUES[id]

	# a zoom is the room itself, cropped — no painting involved
	if clue.has("zoom"):
		_open_clue = id
		_next_area.visible = false
		_set_ambience(str(clue.get("ambience", "")))
		_zoom_into(float(clue["zoom"]), _click_point)
		# she speaks once the push-in has settled, not over the movement
		_show_line(_line_for(clue, 0), ZOOM_TIME * 0.8)
		if not _overlay.visible:
			_show_overlay()
		return

	var pages: Array = clue.get("pages", [])
	if pages.is_empty():
		push_warning("[dream] '" + id + "' has no pages or zoom.")
		return

	_open_clue = id
	_page = clampi(page, 0, pages.size() - 1)
	_set_ambience(str(clue.get("ambience", "")))

	var tex: Texture2D = _art_texture(str(pages[_page]))
	if tex == null:
		push_warning("[dream] No art called '" + str(pages[_page]) + "' in " + ART_DIR)
	_art.texture = tex
	_fit_art(tex)

	# the clickable region only exists while there's somewhere left to go
	var rect: Rect2 = clue.get("next_rect", Rect2())
	var loops: bool = clue.get("loops", false)
	var has_next: bool = rect.size != Vector2.ZERO \
		and (loops or _page < pages.size() - 1)

	_next_rect = rect
	_next_area.visible = has_next
	if has_next:
		_apply_pan()

	# no push-in to wait for on a painting, just a beat so it isn't instant
	_show_line(_line_for(clue, _page), 0.15)

	if not _overlay.visible:
		_show_overlay()


## Clicking the remote, or the pot. Advances to the next page of the same clue.
func _on_next_area_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _open_clue == "":
		return

	var clue: Dictionary = CLUES[_open_clue]
	var pages: Array = clue.get("pages", [])
	var loops: bool = clue.get("loops", false)

	var next: int = _page + 1
	if next >= pages.size():
		if not loops:
			return
		next = 0

	Sfx.play(str(clue.get("next_sound", "ui_click")))
	_log("'%s' page %d" % [_open_clue, next])
	_open(_open_clue, next)


## Pushes in on the room, centred on wherever she clicked. An AtlasTexture does
## the cropping, so the background node itself is never touched — the hotspots
## underneath stay exactly where they were.
func _zoom_into(amount: float, screen_point: Vector2) -> void:
	var room: Texture2D = _room_texture()
	if room == null:
		push_warning("[dream] No room texture at background_path — can't zoom.")
		return

	# the art might not be exactly 1280x720, so convert the click into texture
	# pixels rather than assuming they're the same
	var room_size := Vector2(room.get_width(), room.get_height())
	var centre: Vector2 = screen_point * (room_size / DESIGN)

	var view: Vector2 = room_size / maxf(1.01, amount)
	var pos: Vector2 = centre - view * 0.5

	# a click near an edge would otherwise show the void outside the picture
	pos.x = clampf(pos.x, 0.0, maxf(0.0, room_size.x - view.x))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, room_size.y - view.y))

	_zoom_from = Rect2(Vector2.ZERO, room_size)
	_zoom_to = Rect2(pos, view)
	_log("zoom x%.1f at %s -> %s" % [amount, screen_point, _zoom_to])

	_zoom_atlas.atlas = room
	_zoom_atlas.region = _zoom_from
	_art.texture = _zoom_atlas

	# a zoom always fills the screen exactly, so there's nothing to drag
	_art_size = DESIGN
	_pan = Vector2.ZERO
	_apply_pan()
	_show_hint(false)

	var t := create_tween()
	t.tween_method(_set_zoom, 0.0, 1.0, ZOOM_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _set_zoom(t: float) -> void:
	_zoom_atlas.region = Rect2(
		_zoom_from.position.lerp(_zoom_to.position, t),
		_zoom_from.size.lerp(_zoom_to.size, t))


func _room_texture() -> Texture2D:
	if background_path.is_empty():
		return null
	var node := get_node_or_null(background_path)
	if node is TextureRect:
		return (node as TextureRect).texture
	if node is Sprite2D:
		return (node as Sprite2D).texture
	return null


func _show_overlay() -> void:
	_overlay.visible = true
	_hud.visible = false
	_overlay.modulate.a = 0.0

	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.18)


func _close_overlay() -> void:
	if not _overlay.visible:
		return

	Sfx.play("ui_back")
	_open_clue = ""
	_panning = false
	_line_box.visible = false
	_hint.visible = false
	_set_ambience("")

	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 0.0, 0.16)
	t.tween_callback(_hide_overlay)


func _hide_overlay() -> void:
	_overlay.visible = false
	_hud.visible = true


## Page names are filenames without the extension. Spaces are fine — but if a
## name has underscores and the file has spaces (or the other way round) this
## finds it anyway, which saves a lot of squinting at the FileSystem dock.
func _art_texture(art_name: String) -> Texture2D:
	var candidates: Array[String] = [art_name]
	if art_name.contains("_"):
		candidates.append(art_name.replace("_", " "))
	elif art_name.contains(" "):
		candidates.append(art_name.replace(" ", "_"))

	# not "name" — every Node already has one, and shadowing it is a warning
	for candidate in candidates:
		for ext in ART_EXTENSIONS:
			var path: String = ART_DIR + candidate + ext
			if ResourceLoader.exists(path):
				return load(path)
	return null


# ─────────────────────────── what she says ───────────────────────────

## A clue's "line" is either one string, or an array with one per page.
func _line_for(clue: Dictionary, page: int) -> String:
	if not clue.has("line"):
		return ""
	var value = clue["line"]
	if value is Array:
		return str(value[page]) if page < value.size() else ""
	return str(value)


## Held back until the push-in has settled, so the line lands on the thing
## rather than over the movement.
func _show_line(text: String, delay: float) -> void:
	_line_box.visible = false
	if text == "":
		return

	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(_type_line.bind(text))


func _type_line(text: String) -> void:
	_line.text = text
	_line.visible_ratio = 0.0
	_typed = 0

	_line_box.visible = true
	_line_box.modulate.a = 0.0

	# longer lines take longer, but nothing drags past four seconds
	var seconds: float = clampf(float(text.length()) * 0.028, 0.5, 4.0)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_line_box, "modulate:a", 1.0, 0.2)
	t.tween_method(_reveal_line, 0.0, 1.0, seconds)


## Letter by letter, with a blip every few characters — the same voice she has
## in the dialogue balloons.
func _reveal_line(ratio: float) -> void:
	_line.visible_ratio = ratio

	var shown: int = int(ratio * float(_line.text.length()))
	if shown > _typed:
		if shown / BLIP_EVERY != _typed / BLIP_EVERY:
			Sfx.play_varied("blip_mc", 0.12, 0.55)
		_typed = shown


# ─────────────────────────── looking around ───────────────────────────

## Works out how big to draw the art and where to start it.
##
## Anything larger than the screen is shown 1:1 and can be dragged. Anything
## smaller is scaled up just enough to cover, because a gap at the edge of a
## full-screen clue looks like a mistake.
func _fit_art(tex: Texture2D) -> void:
	if tex == null:
		_art_size = DESIGN
		_pan = Vector2.ZERO
		_apply_pan()
		return

	var ts: Vector2 = tex.get_size()
	var scale: float = 1.0
	if ts.x < DESIGN.x or ts.y < DESIGN.y:
		scale = maxf(DESIGN.x / ts.x, DESIGN.y / ts.y)

	_art_size = ts * scale
	_pan = _clamp_pan((DESIGN - _art_size) * 0.5)      # start in the middle
	_apply_pan()

	var pannable: bool = _art_size.x > DESIGN.x + 1.0 or _art_size.y > DESIGN.y + 1.0
	_show_hint(pannable)


func _apply_pan() -> void:
	_art.size = _art_size
	_art.position = _pan

	# the clickable bit of the painting has to travel with the painting
	if _next_area.visible:
		_next_area.position = _next_rect.position + _pan
		_next_area.size = _next_rect.size


## Keeps the art covering the screen — you can never drag past its edge.
func _clamp_pan(p: Vector2) -> Vector2:
	var lowest: Vector2 = DESIGN - _art_size          # zero or negative
	return Vector2(
		clampf(p.x, minf(lowest.x, 0.0), 0.0),
		clampf(p.y, minf(lowest.y, 0.0), 0.0))


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_panning = event.pressed
		_drag_from = event.position
		_pan_from = _pan
		_view.mouse_default_cursor_shape = (
			Control.CURSOR_DRAG if _panning else Control.CURSOR_POINTING_HAND)

	elif event is InputEventMouseMotion and _panning:
		_pan = _clamp_pan(_pan_from + (event.position - _drag_from))
		_apply_pan()
		if _hint.visible:
			_fade_hint_out()


func _show_hint(pannable: bool) -> void:
	_hint.visible = pannable
	if not pannable:
		return
	_hint.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_property(_hint, "modulate:a", 0.75, 0.3)
	t.tween_interval(4.0)
	t.tween_property(_hint, "modulate:a", 0.0, 0.5)
	t.tween_callback(_hide_hint)


func _fade_hint_out() -> void:
	var t := create_tween()
	t.tween_property(_hint, "modulate:a", 0.0, 0.25)
	t.tween_callback(_hide_hint)


func _hide_hint() -> void:
	_hint.visible = false


# ─────────────────────────── room tone ───────────────────────────

## Starts, swaps or stops the loop under the current clue. Calling it with the
## key that's already running does nothing, so paging through the TV channels
## doesn't restart the static.
func _set_ambience(key: String) -> void:
	if key == _ambience:
		return
	_ambience = key

	if key == "":
		_fade_out_ambience()
		return

	var stream: AudioStream = Sfx.stream_for(key)
	if stream == null:
		return

	# the file was almost certainly imported without looping, since everything
	# else in the audio folder is a one-shot
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD

	_ambience_player.stream = stream
	_ambience_player.volume_db = linear_to_db(0.001)
	_ambience_player.play()

	var t := create_tween()
	t.tween_property(_ambience_player, "volume_db",
		linear_to_db(AMBIENCE_VOLUME * Sfx.sfx_volume), AMBIENCE_FADE)


func _fade_out_ambience() -> void:
	if not _ambience_player.playing:
		return
	var t := create_tween()
	t.tween_property(_ambience_player, "volume_db", linear_to_db(0.001), AMBIENCE_FADE)
	t.tween_callback(_ambience_player.stop)


# ─────────────────────────── leaving ───────────────────────────

func _on_wake_pressed() -> void:
	var n: int = _seen_count()
	done.emit(n, CLUES.size())

	# so the wheel knows not to replay the walkthrough
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.wheel_ready = true

	_set_ambience("")
	Sfx.play("ui_back")
	_log("waking with %d / %d" % [n, CLUES.size()])

	if not ResourceLoader.exists(wheel_scene):
		push_error("[dream] wheel_scene not found: " + wheel_scene)
		return
	get_tree().change_scene_to_file(wheel_scene)


## Escape backs out of a clue, and only that — it won't drop her out of the
## dream by accident.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _overlay.visible:
		_close_overlay()
		get_viewport().set_input_as_handled()


# ─────────────────────────── construction ───────────────────────────

func _build_ui() -> void:
	_ambience_player = AudioStreamPlayer.new()
	add_child(_ambience_player)

	# ── the room HUD ──
	_hud = _themed_layer(4)

	_wake = _button(wake_text, 220.0, _on_wake_pressed)
	_wake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_wake.offset_left = -260.0
	_wake.offset_top = -108.0
	_wake.offset_right = -40.0
	_wake.offset_bottom = -46.0
	_hud.add_child(_wake)

	# ── the clue, over everything ──
	_overlay = _themed_layer(6)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind it clicks
	_overlay.visible = false

	# black behind the art, in case a painting doesn't reach every edge
	var backing := ColorRect.new()
	backing.color = Color(0.02, 0.02, 0.05)
	backing.set_anchors_preset(Control.PRESET_FULL_RECT)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(backing)

	# a window onto the art. clip_contents is what stops an oversized drawing
	# spilling over the buttons when it's dragged
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view.gui_input.connect(_on_view_input)
	_overlay.add_child(_view)

	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_art)

	_hint = Label.new()
	_hint.text = "drag to look around"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_color", CREAM)
	_hint.add_theme_font_size_override("font_size", 19)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 34.0
	_hint.offset_bottom = 62.0
	_hint.visible = false
	_overlay.add_child(_hint)

	# invisible, sits over whatever bit of the painting is clickable
	_next_area = Control.new()
	_next_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_next_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_area.gui_input.connect(_on_next_area_input)
	_next_area.visible = false
	_overlay.add_child(_next_area)

	# what she says about it — bottom of the screen, above the back button
	var line_holder := CenterContainer.new()
	line_holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	line_holder.offset_top = -220.0
	line_holder.offset_bottom = -120.0
	line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(line_holder)

	_line_box = PanelContainer.new()
	var box := _pill(CREAM)
	box.set_content_margin_all(22)
	_line_box.add_theme_stylebox_override("panel", box)
	_line_box.custom_minimum_size = Vector2(820.0, 0.0)
	_line_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_box.visible = false
	line_holder.add_child(_line_box)

	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_color_override("font_color", NAVY)
	_line.add_theme_font_size_override("font_size", 22)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_box.add_child(_line)

	var back := _button("back", 190.0, _close_overlay)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.offset_left = 40.0
	back.offset_top = -104.0
	back.offset_right = 230.0
	back.offset_bottom = -44.0
	_overlay.add_child(back)


## A CanvasLayer can't hold a theme, so each gets a full-screen Control.
func _themed_layer(index: int) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = index
	add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	layer.add_child(root)
	return root


func _pill(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = NAVY
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(26)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	return sb


func _button(text: String, width: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 56)
	b.add_theme_color_override("font_color", NAVY)
	b.add_theme_color_override("font_hover_color", NAVY)
	b.add_theme_color_override("font_pressed_color", NAVY)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _pill(CREAM))
	b.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	b.add_theme_stylebox_override("pressed", _pill(GOLD))
	b.pressed.connect(on_press)
	b.mouse_entered.connect(_on_button_hover)
	return b


func _on_button_hover() -> void:
	Sfx.play("ui_hover", 1.0, 0.6)
