extends Node

var player_name: String = "you"

var current_reading: int = 0

var skills_unlocked: int = 1

var potion_done: bool = false

var potion_stars: int = 0

var wheel_ready: bool = false

var wheel_slots: Array = []

var won_stars: int = 0

var recipient: String = ""

var recipient_name: String = ""

var recipient_right: bool = false


func reset_run() -> void:
	wheel_ready = false
	wheel_slots.clear()
	potion_done = false
	potion_stars = 0
	won_stars = 0
	recipient = ""
	recipient_name = ""
	recipient_right = false
	skills_unlocked = 1
