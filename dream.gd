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
	},
	"flower_pot": {
		"pages": ["flower_pot", "flower_pot_note"],
		"next_rect": Rect2(430, 200, 420, 380),      # the pot itself
		"next_sound": "book_hover",
	},
	# things she reads
	"certificate": { "pages": ["certificate"] },
	"acceptance": { "pages": ["acceptance"] },
	"restraining_order": { "pages": ["restraining_order"] },
	"drawer": { "pages": ["drawer"] },

	
	"fridge": { "zoom": 3.0 },
	"cabinet": { "zoom": 2.4 },
	"best_mom": { "zoom": 4.0 },
}

## How long the push-in takes.
const ZOOM_TIME := 0.5

## Which clues count toward "you've seen everything".
const COUNTED: Array[String] = [
	"certificate", "acceptance", "tv", "restraining_order", "bottles",
	"fridge", "cabinet", "drawer", "best_mom", "flower_pot",
]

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


func _refresh_counter() -> void:
	var n: int = 0
	for id in COUNTED:
		if _found.has(id):
			n += 1

	# No number on screen, but the wake button warms to gold once she's seen
	# everything — a nudge rather than a score.
	_wake.add_theme_stylebox_override("normal",
		_pill(GOLD if n >= COUNTED.size() else CREAM))


# ─────────────────────────── the overlay ───────────────────────────

func _open(id: String, page: int) -> void:
	var clue: Dictionary = CLUES[id]

	# a zoom is the room itself, cropped — no painting involved
	if clue.has("zoom"):
		_open_clue = id
		_next_area.visible = false
		_zoom_into(float(clue["zoom"]), _click_point)
		if not _overlay.visible:
			_show_overlay()
		return

	var pages: Array = clue.get("pages", [])
	if pages.is_empty():
		push_warning("[dream] '" + id + "' has no pages or zoom.")
		return

	_open_clue = id
	_page = clampi(page, 0, pages.size() - 1)

	var tex: Texture2D = _art_texture(str(pages[_page]))
	if tex == null:
		push_warning("[dream] No art called '" + str(pages[_page]) + "' in " + ART_DIR)
	_art.texture = tex

	# the clickable region only exists while there's somewhere left to go
	var rect: Rect2 = clue.get("next_rect", Rect2())
	var loops: bool = clue.get("loops", false)
	var has_next: bool = rect.size != Vector2.ZERO \
		and (loops or _page < pages.size() - 1)

	_next_area.visible = has_next
	if has_next:
		_next_area.position = rect.position
		_next_area.size = rect.size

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

	for name in candidates:
		for ext in ART_EXTENSIONS:
			var path: String = ART_DIR + name + ext
			if ResourceLoader.exists(path):
				return load(path)
	return null


# ─────────────────────────── leaving ───────────────────────────

func _on_wake_pressed() -> void:
	var n: int = 0
	for id in COUNTED:
		if _found.has(id):
			n += 1
	done.emit(n, COUNTED.size())

	# so the wheel knows not to replay the walkthrough
	var game_state := get_node_or_null("/root/Game")
	if game_state != null:
		game_state.wheel_ready = true

	Sfx.play("ui_back")
	_log("waking with %d / %d" % [n, COUNTED.size()])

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

	_art = TextureRect.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_art)

	# invisible, sits over whatever bit of the painting is clickable
	_next_area = Control.new()
	_next_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_next_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_area.gui_input.connect(_on_next_area_input)
	_next_area.visible = false
	_overlay.add_child(_next_area)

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
