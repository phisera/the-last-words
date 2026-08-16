extends Node

## What the player typed in the intro.
var player_name: String = "you"

## Which reading they're on. 0 = the first.
var current_reading: int = 0

## How many potion skills are available. Goes up on a three-star brew.
var skills_unlocked: int = 1

## True while story1 is being reloaded straight after a brew. It's how the
## scene knows to skip the walkthrough and go straight to the wheel, since
## changing scenes throws away everything the old instance knew.
var potion_done: bool = false

## Stars from that brew, read once on the way back in.
var potion_stars: int = 0

## Once the wheel has been unlocked it stays unlocked, so revisiting the dream
## and coming back doesn't replay the walkthrough.
var wheel_ready: bool = false

## Which slot each ring was left on. Visiting the dream reloads the whole wheel
## scene, so without this every ring snaps back to zero and the player loses
## the arrangement they were part way through.
##
## Deliberately a plain Array rather than Array[int]. Everything reaching this
## autoload does so through get_node_or_null, which returns a Node, so writes
## land as dynamic property sets — and those refuse to convert an untyped []
## into a typed array, throwing instead of assigning.
var wheel_slots: Array = []

## Stars left when the reading was solved. Read once by the ending.
var won_stars: int = 0

## Who she sent the letter to — the id from the PEOPLE list in recipient.gd.
var recipient: String = ""

## The same person, spelled the way the ending should say it.
var recipient_name: String = ""

## Whether that was the person the reading pointed at.
var recipient_right: bool = false


## Wipes everything belonging to one playthrough. Lives here so the clearing
## happens inside the script that owns the variables, where the types are known
## and nothing has to go through a dynamic property set to reach them.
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
