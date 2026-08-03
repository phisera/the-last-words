extends Node2D

var dragging: bool = false
var last_angle: float = 0.0

func _input(event: InputEvent) -> void:
	# --- mouse button pressed or released ---
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var dist = get_global_mouse_position().distance_to(global_position)
			if dist > 350 and dist < 500:
				dragging = true
				last_angle = (get_global_mouse_position() - global_position).angle()
		else:
			dragging = false

	# --- mouse moved ---
	if event is InputEventMouseMotion and dragging:
		var current_angle = (get_global_mouse_position() - global_position).angle()
		rotate(current_angle - last_angle)
		last_angle = current_angle
