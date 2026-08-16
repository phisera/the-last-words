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


@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	sprite.texture = ring_texture
	#print(name, " → inner: ", inner_radius, " outer: ", outer_radius)
	var step = TAU / slot_count
	var mid_radius = (inner_radius + outer_radius) / 2.0

	for i in slot_count:
		var s = Sprite2D.new()
		s.texture = symbol_textures[i]
		var angle = -PI/2 + i * step
		s.position = Vector2.from_angle(angle) * mid_radius
		s.scale = Vector2.ONE * ((outer_radius - inner_radius) * 0.6 / 128.0)
		add_child(s)

func _process(_delta: float) -> void:
	for child in get_children():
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
		else:
			if dragging:
				dragging = false
				var step = TAU / slot_count
				var steps_turned = int(round(rotation / step))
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
