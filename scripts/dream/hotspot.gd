@tool
class_name Hotspot extends Control

signal picked(id: String)

@export var id: String = "":
	set(value):
		id = value
		queue_redraw()

@export var enabled: bool = true

@export var show_bounds: bool = true:
	set(value):
		show_bounds = value
		queue_redraw()

const OUTLINE := Color("ffd778")
const EDITOR_FILL := Color(1.0, 0.84, 0.47, 0.18)

var _hover: bool = false
var _found: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if Engine.is_editor_hint():
		return
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)


func _on_enter() -> void:
	if not enabled:
		return
	_hover = true
	Sfx.play("ui_hover", 1.0, 0.4)
	queue_redraw()


func _on_exit() -> void:
	_hover = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not enabled:
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(id)
		accept_event()


func mark_found() -> void:
	_found = true
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)

	if Engine.is_editor_hint():
		if not show_bounds:
			return
		draw_rect(r, EDITOR_FILL, true)
		draw_rect(r, OUTLINE, false, 2.0)
		var font: Font = get_theme_default_font()
		if font != null and id != "":
			draw_string(font, Vector2(6, 20), id, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, OUTLINE)
		return

	if _hover:
		draw_rect(r, Color(OUTLINE, 0.10), true)
		draw_rect(r, Color(OUTLINE, 0.35 if _found else 0.9), false, 3.0)
