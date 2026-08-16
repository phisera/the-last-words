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
