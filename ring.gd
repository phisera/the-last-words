extends Node2D

var dragging: bool = false
var last_angle: float = 0.0
var current_symbol: int = 0

var _last_slot: int = 0

@export var inner_radius: float = 350.0
@export var outer_radius: float = 500.0
@export var slot_count: int = 18
@export var ring_texture: Texture2D
@export var symbol_textures: Array[Texture2D]

## How much of a slot a card fills. 1.0 would have neighbours touching.
@export_range(0.4, 1.0, 0.02) var symbol_fill: float = 0.82

## Nudges the fitted size afterwards. The fit keeps a card inside its band,
## which is right for the crowded outer rings and far too timid for the
## two-slot one — the sun and moon end up tiny in a lot of empty space. Push
## this past 1 there and they're allowed to spill over the band a little.
@export_range(0.5, 3.0, 0.05) var symbol_scale: float = 1.0

## For art drawn as a whole slice of the wheel rather than a card sitting
## inside one — the sun and moon halves on the two-slot ring. A wedge is
## anchored at the middle of the wheel instead of out in the band, scaled so
## it reaches the outer edge, and turned with the ring so its notch always
## faces the centre. Which way round it goes is read off the art itself: the
## flat, notched edge is the one that meets the middle.
@export var symbols_are_wedges: bool = false

@export_group("Blending")
## Knock each card's flat background out so the ring shows through and only
## the drawing sits on top. This is what stops them reading as rectangles.
@export var strip_card_background: bool = true
## How far from the card's own fill colour still counts as background.
@export_range(0.05, 0.6, 0.01) var key_tolerance: float = 0.22
## Turn the cards with the wheel instead of keeping them upright. Truer to a
## real wheel, harder to read at the bottom — worth trying both.
@export var symbols_upright: bool = true
@export_group("")

## Prints why a click did or didn't grab the ring, and how far it actually
## turned before snapping. Tick it on the ring that's misbehaving.
@export var debug_drag: bool = false

const CARD_SHADER := preload("res://card_mask.gdshader")

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	sprite.texture = ring_texture

	var step = TAU / slot_count
	var mid_radius = (inner_radius + outer_radius) / 2.0

	# How much room one slot actually has: the width of the band radially, and
	# the length of its arc at the middle of the band tangentially.
	var band: float = outer_radius - inner_radius
	var arc: float = TAU * mid_radius / float(slot_count)
	var room := Vector2(arc, band) * symbol_fill

	for i in slot_count:
		if i >= symbol_textures.size():
			push_warning("%s wants %d symbols but only has %d — slot %d is empty."
				% [name, slot_count, symbol_textures.size(), i])
			continue

		var tex: Texture2D = symbol_textures[i]
		if tex == null:
			continue

		var s = Sprite2D.new()
		s.texture = tex

		if symbols_are_wedges:
			# already transparent, and keying off a transparent corner would
			# start eating the drawing itself
			_place_wedge(s, tex)
			add_child(s)
			continue

		if strip_card_background:
			s.material = _mask_material(tex)

		var angle = -PI/2 + i * step
		s.position = Vector2.from_angle(angle) * mid_radius

		# printed on the wheel rather than laid on it
		if not symbols_upright:
			s.rotation = angle + PI / 2.0

		# Fit the art to the slot instead of assuming it's 128 square. The old
		# figure was right for the icons and about 3.5x too big for the cards.
		var size: Vector2 = tex.get_size()
		var fit: float = minf(room.x / size.x, room.y / size.y)
		s.scale = Vector2.ONE * fit * symbol_scale

		add_child(s)


## A wedge is drawn in wheel space — the sun is already the top half and the
## moon already the bottom — so it needs no angle of its own. It only has to
## be trimmed of its empty margins, sat on the middle of the wheel with its
## flat edge, and grown until it reaches the rim.
func _place_wedge(s: Sprite2D, tex: Texture2D) -> void:
	var img: Image = _readable(tex)
	if img == null:
		return

	var art: Rect2i = img.get_used_rect()
	if art.size.x <= 0 or art.size.y <= 0:
		return

	# ignore the transparent margins around the drawing
	s.region_enabled = true
	s.region_rect = Rect2(art)

	# the wedge is half a circle, so its width is the ring's full diameter
	var fit: float = (outer_radius * 2.0) / float(art.size.x)
	s.scale = Vector2.ONE * fit * symbol_scale

	# offset is in unscaled pixels from the middle of the region, so half its
	# height puts one edge on the origin and the drawing on the other side
	var half: float = float(art.size.y) * 0.5
	s.offset = Vector2(0.0, -half if _flat_edge_is_bottom(img, art) else half)
	s.position = Vector2.ZERO
	s.rotation = 0.0


## Which end of the wedge meets the middle of the wheel. The flat, notched
## edge is nearly solid across; the curved rim only touches at its apex, so
## whichever end has more drawing in it is the flat one. Inset a couple of
## rows so anti-aliasing at the very edge doesn't decide it.
func _flat_edge_is_bottom(img: Image, art: Rect2i) -> bool:
	var top: int = _solid_in_row(img, art, art.position.y + 2)
	var bottom: int = _solid_in_row(img, art, art.position.y + art.size.y - 3)
	return bottom >= top


func _solid_in_row(img: Image, art: Rect2i, y: int) -> int:
	if y < 0 or y >= img.get_height():
		return 0

	var found: int = 0
	for x in range(art.position.x, art.position.x + art.size.x):
		if img.get_pixel(x, y).a > 0.04:
			found += 1
	return found


## Textures import compressed, and a compressed image answers nothing useful
## about its own pixels. Convert first — doing it the other way round fails
## quietly and leaves you debugging the wrong thing.
func _readable(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null:
		return null

	img = img.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Each card's own fill colour, read straight off its corner. Uprights are
## periwinkle and reversed are cream, so there's no single value to hardcode.
func _mask_material(tex: Texture2D) -> ShaderMaterial:
	var img: Image = tex.get_image()
	if img == null:
		return null

	img = img.duplicate()
	img.convert(Image.FORMAT_RGBA8)

	var key: Color = img.get_pixel(1, 1)

	var mat := ShaderMaterial.new()
	mat.shader = CARD_SHADER
	mat.set_shader_parameter("key_colour", key)
	mat.set_shader_parameter("tolerance", key_tolerance)
	return mat


## Puts the ring on a given slot without animating.
##
## current_symbol is posmod(-steps, slot_count), so going the other way the
## steps we need are posmod(-slot, slot_count).
func set_slot(slot: int) -> void:
	if slot_count <= 0:
		return

	var steps: int = posmod(-slot, slot_count)
	rotation = steps * (TAU / slot_count)
	current_symbol = posmod(-steps, slot_count)
	_last_slot = steps


func _process(_delta: float) -> void:
	# a wedge has to turn with the wheel — held upright its notch would end up
	# pointing at the rim
	if symbols_are_wedges or not symbols_upright:
		return

	# the ring's own art is a Sprite2D too, and it has to turn with the wheel —
	# counter-rotating it cancels the drag out exactly and nothing appears to
	# move. Invisible on a plain band, obvious the moment the art isn't
	# symmetrical.
	for child in get_children():
		if child == sprite:
			continue
		if child is Sprite2D:
			child.rotation = -rotation


func _unhandled_input(event: InputEvent) -> void:
# mouse button pressed or released
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var dist = get_global_mouse_position().distance_to(global_position)
			if dist > inner_radius and dist < outer_radius:
				dragging = true
				last_angle = (get_global_mouse_position() - global_position).angle()
				_last_slot = int(round(rotation / (TAU / slot_count)))
				Sfx.play("ring_grab", 1.0, 0.7)
			elif debug_drag:
				print("[%s] click %.0f from the middle, band is %.0f-%.0f"
					% [name, dist, inner_radius, outer_radius])
		else:
			if dragging:
				dragging = false
				var step = TAU / slot_count
				var steps_turned = int(round(rotation / step))
				if debug_drag:
					print("[%s] turned %.0f deg, snapping to %.0f (a slot is %.0f deg)"
						% [name, rad_to_deg(rotation), rad_to_deg(steps_turned * step),
							rad_to_deg(step)])
				rotation = steps_turned * step
				current_symbol = posmod(-steps_turned, slot_count)
				Sfx.play("ring_release", 1.0, 0.8)
				print(name, " landed on slot ", current_symbol)
# mouse moved
	if event is InputEventMouseMotion and dragging:
		var current_angle = (get_global_mouse_position() - global_position).angle()
		rotate(current_angle - last_angle)
		last_angle = current_angle

		var slot = int(round(rotation / (TAU / slot_count)))
		if slot != _last_slot:
			_last_slot = slot
			Sfx.play_varied("ring_tick", 0.07, 0.55)
