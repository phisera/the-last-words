class_name DreamScene extends Control

signal done(found: int, total: int)

@export_file("*.tscn") var wheel_scene: String = "res://scenes/story1.tscn"
@export var ui_font: Font
@export var wake_text: String = "wake up"
@export var music_key: String = "music_wheel"
@export var background_path: NodePath = ^"background"
@export var debug_flow: bool = true

const ART_DIR := "res://assets/story1_clues/"
const ART_EXTENSIONS: Array[String] = [".png", ".jpg", ".jpeg", ".webp"]

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const GOLD := Color("ffd778")


const CLUES := {
	"tv": {
		"pages": ["tv_1995", "tv_1997a", "tv_1997b"],
		"next_rect": Rect2(930, 540, 350, 180),
		"loops": true,
		"next_sound": "tv_change",
		"ambience": "tv_static",
	},
	"flower_pot": {
		"pages": ["flower_pot"],
		"next_rect": Rect2(430, 200, 420, 380),
		"next_sound": "book_hover",
	},
	"acceptance": { "pages": ["acceptance"] },
	"restraining_order": { "pages": ["restraining_order"] },
	
	"fridge": {
		"zoom": 3.0,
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

const ZOOM_TIME := 0.5

const BLIP_EVERY := 3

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

var _ambience_player: AudioStreamPlayer
var _ambience: String = ""

var _view: Control
var _art_size: Vector2 = Vector2.ZERO
var _pan: Vector2 = Vector2.ZERO
var _panning: bool = false
var _drag_from: Vector2
var _pan_from: Vector2
var _hint: Label
var _next_rect: Rect2 = Rect2()

var _line_box: PanelContainer
var _line: Label
var _typed: int = 0

var _zoom_atlas := AtlasTexture.new()
var _zoom_from: Rect2
var _zoom_to: Rect2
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
		return

	if not CLUES.has(id):
		push_warning("[dream] No clue called '" + id + "'. Check the hotspot's id.")
		return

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


func _seen_count() -> int:
	var n: int = 0
	for id in CLUES:
		if _found.has(id):
			n += 1
	return n


func _refresh_counter() -> void:
	_wake.add_theme_stylebox_override("normal",
		_pill(GOLD if _seen_count() >= CLUES.size() else CREAM))


func _open(id: String, page: int) -> void:
	var clue: Dictionary = CLUES[id]

	if clue.has("zoom"):
		_open_clue = id
		_next_area.visible = false
		_set_ambience(str(clue.get("ambience", "")))
		_zoom_into(float(clue["zoom"]), _click_point)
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

	var rect: Rect2 = clue.get("next_rect", Rect2())
	var loops: bool = clue.get("loops", false)
	var has_next: bool = rect.size != Vector2.ZERO \
		and (loops or _page < pages.size() - 1)

	_next_rect = rect
	_next_area.visible = has_next
	if has_next:
		_apply_pan()

	_show_line(_line_for(clue, _page), 0.15)

	if not _overlay.visible:
		_show_overlay()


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


func _zoom_into(amount: float, screen_point: Vector2) -> void:
	var room: Texture2D = _room_texture()
	if room == null:
		push_warning("[dream] No room texture at background_path — can't zoom.")
		return

	var room_size := Vector2(room.get_width(), room.get_height())
	var centre: Vector2 = screen_point * (room_size / DESIGN)

	var view: Vector2 = room_size / maxf(1.01, amount)
	var pos: Vector2 = centre - view * 0.5

	pos.x = clampf(pos.x, 0.0, maxf(0.0, room_size.x - view.x))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, room_size.y - view.y))

	_zoom_from = Rect2(Vector2.ZERO, room_size)
	_zoom_to = Rect2(pos, view)
	_log("zoom x%.1f at %s -> %s" % [amount, screen_point, _zoom_to])

	_zoom_atlas.atlas = room
	_zoom_atlas.region = _zoom_from
	_art.texture = _zoom_atlas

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


func _art_texture(art_name: String) -> Texture2D:
	var candidates: Array[String] = [art_name]
	if art_name.contains("_"):
		candidates.append(art_name.replace("_", " "))
	elif art_name.contains(" "):
		candidates.append(art_name.replace(" ", "_"))

	for candidate in candidates:
		for ext in ART_EXTENSIONS:
			var path: String = ART_DIR + candidate + ext
			if ResourceLoader.exists(path):
				return load(path)
	return null


func _line_for(clue: Dictionary, page: int) -> String:
	if not clue.has("line"):
		return ""
	var value = clue["line"]
	if value is Array:
		return str(value[page]) if page < value.size() else ""
	return str(value)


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

	var seconds: float = clampf(float(text.length()) * 0.028, 0.5, 4.0)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_line_box, "modulate:a", 1.0, 0.2)
	t.tween_method(_reveal_line, 0.0, 1.0, seconds)


func _reveal_line(ratio: float) -> void:
	_line.visible_ratio = ratio

	var shown: int = int(ratio * float(_line.text.length()))
	if shown > _typed:
		if shown / BLIP_EVERY != _typed / BLIP_EVERY:
			Sfx.play_varied("blip_mc", 0.12, 0.55)
		_typed = shown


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
	_pan = _clamp_pan((DESIGN - _art_size) * 0.5)
	_apply_pan()

	var pannable: bool = _art_size.x > DESIGN.x + 1.0 or _art_size.y > DESIGN.y + 1.0
	_show_hint(pannable)


func _apply_pan() -> void:
	_art.size = _art_size
	_art.position = _pan

	if _next_area.visible:
		_next_area.position = _next_rect.position + _pan
		_next_area.size = _next_rect.size


func _clamp_pan(p: Vector2) -> Vector2:
	var lowest: Vector2 = DESIGN - _art_size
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


func _on_wake_pressed() -> void:
	var n: int = _seen_count()
	done.emit(n, CLUES.size())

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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _overlay.visible:
		_close_overlay()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_ambience_player = AudioStreamPlayer.new()
	add_child(_ambience_player)

	_hud = _themed_layer(4)

	_wake = _button(wake_text, 220.0, _on_wake_pressed)
	_wake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_wake.offset_left = -260.0
	_wake.offset_top = -108.0
	_wake.offset_right = -40.0
	_wake.offset_bottom = -46.0
	_hud.add_child(_wake)

	_overlay = _themed_layer(6)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false

	var backing := ColorRect.new()
	backing.color = Color(0.02, 0.02, 0.05)
	backing.set_anchors_preset(Control.PRESET_FULL_RECT)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(backing)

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

	_next_area = Control.new()
	_next_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_next_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_area.gui_input.connect(_on_next_area_input)
	_next_area.visible = false
	_overlay.add_child(_next_area)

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
