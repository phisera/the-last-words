@tool

extends Node2D

var dragging: bool = false
var last_angle: float = 0.0

@export var inner_radius: float = 350.0
@export var outer_radius: float = 500.0
@export var slot_count: int = 18
@export var ring_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	sprite.texture = ring_texture
	print(name, " → inner: ", inner_radius, " outer: ", outer_radius)

func _input(event: InputEvent) -> void:
	# mouse button pressed or released
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var dist = get_global_mouse_position().distance_to(global_position)
			if dist > inner_radius and dist < outer_radius:
				dragging = true
				last_angle = (get_global_mouse_position() - global_position).angle()
		else:
			dragging = false

	# mouse moved
	if event is InputEventMouseMotion and dragging:
		var current_angle = (get_global_mouse_position() - global_position).angle()
		rotate(current_angle - last_angle)
		last_angle = current_angle
