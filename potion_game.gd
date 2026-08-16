class_name PotionGame extends Node2D

signal finished(score: int, stars: int, misses: int)

enum Difficulty { GENTLE, ORDINARY, RESTLESS }

const SETTINGS := {
	Difficulty.GENTLE: {
		"motes": 12, "fall": 95.0, "spawn": 0.80, "heavy": 1.6,
		"floor": 1.8, "radius": 52.0, "sun": 0.22,
	},
	Difficulty.ORDINARY: {
		"motes": 18, "fall": 130.0, "spawn": 0.58, "heavy": 2.4,
		"floor": 1.0, "radius": 42.0, "sun": 0.34,
	},
	Difficulty.RESTLESS: {
		"motes": 24, "fall": 165.0, "spawn": 0.44, "heavy": 3.0,
		"floor": 0.7, "radius": 36.0, "sun": 0.44,
	},
}

const DIFFICULTY_NAMES := ["gentle", "ordinary", "restless"]

## Extra stargazes earned, indexed by star count. story1 reads this same table
## so the promise on the card and the reward that lands can't drift apart.
const STAR_REWARDS := [0, 0, 1, 2]

## suns fall faster, so they arrive before you've finished deciding
const SUN_SPEED := 1.25
## how many spawns a bag covers — bigger is more random, smaller is more even
const BAG_SIZE := 10
## screen is split into this many columns so motes don't clump on one side
const COLUMNS := 5
## the art has transparent margin around it, so its useful radius is smaller
## than half its width
const ART_SOLID := 0.62

@export var difficulty: Difficulty = Difficulty.ORDINARY
## Which reading this is. Adds motes and speed. 0 for the first.
@export var reading_index: int = 0
## 1 = Steady Hand only. Bump it when the player earns three stars.
@export var skills_unlocked: int = 1
## Show the walkthrough. Turn off for later readings.
@export var tutorial: bool = true
## Title shown on the opening card.
@export var intro_title: String = "prepare your sleeping potion!"
@export var intro_line: String = "catch the moons.\nlet the suns fall."
## What an extra attempt is called, so the wording matches the wheel scene.
@export var reward_noun: String = "stargaze"
@export var reward_noun_plural: String = "stargazes"

@export_group("Feel")
## How quickly an empty bottle answers the mouse. Lower drags more.
@export_range(1.0, 14.0, 0.25) var base_follow: float = 6.0
## Scales all of it at once. 0.5 is twice as sluggish, 2.0 twice as sharp.
@export_range(0.2, 2.0, 0.05) var responsiveness: float = 1.0
## How the weight builds across the run. 1.0 is a straight line. Below 1 it
## gets heavy early; above 1 it stays light and then lands on you at the end.
@export_range(0.4, 3.0, 0.1) var weight_curve: float = 1.7
## Seconds of play before the give-up button appears.
@export_range(0.0, 60.0, 1.0) var skip_delay: float = 14.0
@export_group("")

@export_group("Scoring")
## Fractions of a flawless run. Par assumes a perfect unbroken streak, which
## nobody actually manages, so these sit well below 1.0.
@export_range(0.2, 0.95, 0.01) var two_star_at: float = 0.45
@export_range(0.3, 1.00, 0.01) var three_star_at: float = 0.72
## Misses forgiven before the streak starts taking damage.
@export_range(0, 5, 1) var free_misses: int = 1
## Prints score against par at the end. Turn on while tuning the thresholds.
@export var debug_score: bool = false
@export_group("")

@export_group("Art")
## Drag the same font the dialogue uses in here.
@export var ui_font: Font
@export var bottle_texture: Texture2D
@export var mote_texture: Texture2D
@export var sun_texture: Texture2D
## Moons and suns are drawn at 128px. This shrinks them on screen.
@export_range(0.2, 1.5, 0.05) var mote_scale: float = 0.55
@export var skill_hand_icon: Texture2D
@export var skill_moon_icon: Texture2D
@export var skill_mouth_icon: Texture2D
@export_group("")

## Checked in order if nothing is dragged into ui_font.
const FONT_PATHS: Array[String] = [
	"res://fonts/ui_font.ttf",
	"res://fonts/game_font.ttf",
	"res://fonts/main.ttf",
	"res://ui_font.ttf",
]

const NAVY := Color("1a2278")
const CREAM := Color("faf0dc")
const CYAN := Color("c9f3f9")
const GOLD := Color("ffd778")
const EMBER := Color("e0602f")
const DIM_STAR := Color(0.62, 0.62, 0.70)

const LIQUID_TOP := Color(0.55, 0.68, 1.0)
const LIQUID_BOTTOM := Color(0.30, 0.42, 0.88)

const SCREEN := Vector2(1280, 720)
const BOTTLE_Y := 540.0
## fallback only — a bottle texture's real size is used instead
const BOTTLE_SIZE := Vector2(120, 180)
const SWAY := 40.0
const MAX_DESAT := 0.75

## how far the cards sit above the middle of the screen, so they clear the bottle
const CARD_RISE := 240.0
## cards are this wide unless something forces them wider
const CARD_WIDTH := 620.0

const STEADY_TIME := 3.0
const SLOW_TIME := 4.0
const WIDE_TIME := 5.0

# scoring
const POINTS_BASE := 100
## how much each unbroken catch adds to the multiplier — a bigger step means a
## faster climb back after a break
const STREAK_STEP := 0.34
const STREAK_CAP := 3.0
const SUN_PENALTY := 250

enum Mode { INTRO, SETTINGS, TUTORIAL, PLAY, ENDING }
enum Step { MOVE, CATCH, DODGE, READY }

var _mode: Mode = Mode.INTRO
var _step: Step = Step.MOVE

var _theme: Theme
var _bottle: Sprite2D
var _bottle_size: Vector2 = BOTTLE_SIZE
var _liquid: Sprite2D
var _liquid_full: Vector2 = Vector2.ZERO
var _fill_ratio: float = 0.0
var _motes: Array = []
var _drain: ColorRect
var _flash: ColorRect
var _lid_top: ColorRect
var _lid_bottom: ColorRect
var _skill_buttons: Array = []
var _score_label: Label
var _streak_label: Label
var _tip: Label
var _tip_box: PanelContainer
var _hud_row: HBoxContainer

var _intro_panel: PanelContainer
var _settings_panel: PanelContainer
var _skip_button: Button
var _difficulty_buttons: Array = []
var _tutorial_button: Button

var _star_lit: ImageTexture
var _star_dim: ImageTexture
var _star_small_lit: ImageTexture
var _star_small_dim: ImageTexture

var _needed: int = 8
var _caught: int = 0
var _misses: int = 0
var _suns_taken: int = 0
var _score: int = 0
var _streak: int = 0
var _par: float = 1.0
var _heaviness: float = 0.0
## penalty weight from caught suns, added on top of the ramp
var _sun_weight: float = 0.0
var _play_started: float = 0.0
var _follow: float = 6.0
var _spawn_timer: float = 0.0
var _elapsed: float = 0.0

var _steady_left: float = 0.0
var _slow_left: float = 0.0
var _wide_left: float = 0.0
var _used: Array[bool] = [false, false, false]

var _sun_bag: Array = []
var _column_bag: Array = []

var _moved: float = 0.0
var _last_mouse_x: float = -1.0
var _step_timer: float = 0.0


func _ready() -> void:
	_build_theme()
	_build_star_textures()
	_recalculate()
	_build()
	_show_intro()
	Sfx.music("music_potion")


## One theme on the root Control of each layer. Every button and label under it
## picks the font up, so there's a single place to change it.
func _build_theme() -> void:
	_theme = Theme.new()

	var font: Font = ui_font
	if font == null:
		for p in FONT_PATHS:
			if ResourceLoader.exists(p):
				font = load(p)
				break

	if font != null:
		_theme.default_font = font
	else:
		push_warning("[potion] No font set. Drag one into ui_font in the Inspector.")

	_theme.default_font_size = 24


## drawn once, reused by the legend and the results screen
func _build_star_textures() -> void:
	_star_lit = _star_texture(46, GOLD)
	_star_dim = _star_texture(46, Color(0.35, 0.38, 0.55))
	_star_small_lit = _star_texture(13, GOLD)
	_star_small_dim = _star_texture(13, DIM_STAR)


## difficulty can change from the settings panel, so this is its own function
func _recalculate() -> void:
	_needed = int(SETTINGS[difficulty]["motes"]) + reading_index
	_par = _clean_run_score()
	_sun_bag.clear()
	_column_bag.clear()


func _process(delta: float) -> void:
	if _mode == Mode.ENDING:
		return

	_elapsed += delta

	# the bottle follows the cursor even on the title card, so the weight of it
	# is the first thing anyone feels
	_move_bottle(delta)

	if _mode == Mode.INTRO or _mode == Mode.SETTINGS:
		return

	_steady_left = maxf(0.0, _steady_left - delta)
	_slow_left = maxf(0.0, _slow_left - delta)
	_wide_left = maxf(0.0, _wide_left - delta)

	if _steady_left == 0.0 and _bottle.modulate != Color.WHITE:
		_bottle.modulate = Color.WHITE

	# offered during the walkthrough too — someone stuck on step two is exactly
	# the person who wants a way out
	_maybe_offer_skip()

	if _mode == Mode.TUTORIAL:
		_tutorial(delta)
	else:
		_spawn(delta)

	_move_motes(delta)


## The way out only appears once they've had a real go at it. Offering it from
## the first second reads as "this is going to be unpleasant".
func _maybe_offer_skip() -> void:
	if _skip_button == null or _skip_button.visible:
		return
	if _elapsed - _play_started < skip_delay:
		return

	_skip_button.visible = true
	_skip_button.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_skip_button, "modulate:a", 0.55, 0.6)


# ─────────────────────────── rewards ───────────────────────────

func reward_for(stars: int) -> int:
	return STAR_REWARDS[clampi(stars, 0, STAR_REWARDS.size() - 1)]


func _reward_phrase(count: int) -> String:
	if count == 0:
		return "no extra " + reward_noun_plural
	if count == 1:
		return "1 extra " + reward_noun
	return "%d extra %s" % [count, reward_noun_plural]


# ─────────────────────────── opening card ───────────────────────────

func _show_intro() -> void:
	_mode = Mode.INTRO
	_intro_panel.visible = true
	_settings_panel.visible = false
	_hud_row.visible = false
	_pop_in(_intro_panel)


func _on_start_pressed() -> void:
	_intro_panel.visible = false
	_hud_row.visible = true
	# counted from here, not from _begin_play, so a slow tutorial doesn't push
	# the way out even further away
	_play_started = _elapsed

	if tutorial:
		_mode = Mode.TUTORIAL
		_step = Step.MOVE
		_moved = 0.0
		_last_mouse_x = -1.0
		_set_tip("move the bottle")
	else:
		_begin_play()


func _on_settings_pressed() -> void:
	_mode = Mode.SETTINGS
	_intro_panel.visible = false
	_settings_panel.visible = true
	_refresh_settings()
	_pop_in(_settings_panel)


func _on_settings_back() -> void:
	_settings_panel.visible = false
	_show_intro()


func _on_difficulty_chosen(index: int) -> void:
	difficulty = index as Difficulty
	_recalculate()
	_refresh_settings()


func _on_tutorial_toggled() -> void:
	tutorial = not tutorial
	_refresh_settings()


func _on_skip_pressed() -> void:
	# some people are here for the letters, not the catching
	_mode = Mode.ENDING
	finished.emit(0, 1, 0)


## Giving up mid-run. They keep whatever they scored, but it's worth one star —
## no extra stargazes. Nobody should be stuck at a minigame they've stopped
## enjoying, and nobody should be able to farm the reward by quitting either.
func _on_give_up_pressed() -> void:
	if _mode != Mode.PLAY and _mode != Mode.TUTORIAL:
		return
	_mode = Mode.ENDING
	Sfx.play("ui_back")
	finished.emit(_score, 1, _misses)


func _refresh_settings() -> void:
	for i in _difficulty_buttons.size():
		var b: Button = _difficulty_buttons[i]
		b.add_theme_stylebox_override("normal", _pill(GOLD if i == difficulty else CREAM))
	_tutorial_button.text = "walkthrough: on" if tutorial else "walkthrough: off"


# ─────────────────────────── tutorial ───────────────────────────

func _tutorial(delta: float) -> void:
	match _step:
		Step.MOVE:
			var mx: float = get_global_mouse_position().x
			if _last_mouse_x >= 0.0:
				_moved += absf(mx - _last_mouse_x)
			_last_mouse_x = mx
			if _moved > 260.0:
				_step = Step.CATCH
				_set_tip("catch the moons")

		Step.CATCH:
			if _motes.is_empty():
				_spawn_one(false)

		Step.DODGE:
			if _motes.is_empty():
				_spawn_one(true)

		Step.READY:
			_step_timer -= delta
			if _step_timer <= 0.0:
				_begin_play()


func _tutorial_caught(is_sun: bool) -> void:
	if is_sun:
		_set_tip("not that one")
		_punish_flash()
		return

	if _step == Step.CATCH:
		_step = Step.DODGE
		_set_tip("suns wake you up. don't catch those")


func _tutorial_missed(is_sun: bool) -> void:
	if is_sun and _step == Step.DODGE:
		_step = Step.READY
		_step_timer = 1.1
		if skills_unlocked > 0:
			_set_tip("press 1 when the bottle gets heavy")
		else:
			_set_tip("fill the bottle")


func _begin_play() -> void:
	_mode = Mode.PLAY
	_caught = 0
	_misses = 0
	_score = 0
	_streak = 0
	_heaviness = 0.0
	_sun_weight = 0.0
	_spawn_timer = 0.35
	_hud_row.visible = true
	_update_fill()
	_refresh_hud()
	_hide_tip()


# ─────────────────────────── the bottle ───────────────────────────

func _move_bottle(delta: float) -> void:
	# steady hand suspends the heaviness rather than reducing it, so it feels
	# like a moment of clarity instead of an upgrade
	_follow = base_follow
	if _steady_left <= 0.0:
		var floor_speed: float = SETTINGS[difficulty]["floor"]
		_follow = maxf(floor_speed, base_follow - _heaviness)

	_follow *= responsiveness

	var target_x: float = clampf(get_global_mouse_position().x, 70.0, SCREEN.x - 70.0)
	_bottle.position.x = lerpf(_bottle.position.x, target_x, minf(1.0, _follow * delta))

	# the liquid has to keep up every frame, not only when something is caught
	_sync_liquid()


func _neck() -> Vector2:
	return _bottle.position + Vector2(0.0, -_bottle_size.y * 0.40)


func _catch_radius() -> float:
	var r: float = SETTINGS[difficulty]["radius"]
	return r * 2.0 if _wide_left > 0.0 else r


# ─────────────────────────── the liquid ───────────────────────────

# A rectangle can't fill a bottle, which is why a ColorRect never looked right.
# This works out the hollow interior from the bottle texture itself and fills
# that exact shape, revealed from the bottom with region_rect.

func _interior_image(tex: Texture2D) -> Image:
	var src: Image = tex.get_image()
	src.convert(Image.FORMAT_RGBA8)
	var w: int = src.get_width()
	var h: int = src.get_height()
	var data: PackedByteArray = src.get_data()

	# flood inward from every edge; transparent pixels the flood can't reach
	# are enclosed by the outline, so they're inside the glass
	var outside := PackedByteArray()
	outside.resize(w * h)

	var stack := PackedInt32Array()
	for x in w:
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in h:
		stack.append(y * w)
		stack.append(y * w + w - 1)

	while stack.size() > 0:
		var i: int = stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		if outside[i] == 1:
			continue
		if data[i * 4 + 3] > 90:            # hit the outline
			continue
		outside[i] = 1

		var x: int = i % w
		var y: int = i / w
		if x > 0: stack.append(i - 1)
		if x < w - 1: stack.append(i + 1)
		if y > 0: stack.append(i - w)
		if y < h - 1: stack.append(i + w)

	var out := PackedByteArray()
	out.resize(w * h * 4)
	var inside_count: int = 0

	for y in h:
		var t: float = float(y) / float(h)
		var c: Color = LIQUID_TOP.lerp(LIQUID_BOTTOM, t)
		var r8: int = int(c.r * 255.0)
		var g8: int = int(c.g * 255.0)
		var b8: int = int(c.b * 255.0)
		for x in w:
			var i: int = y * w + x
			var o: int = i * 4
			if outside[i] == 0 and data[o + 3] <= 90:
				out[o] = r8
				out[o + 1] = g8
				out[o + 2] = b8
				out[o + 3] = 235
				inside_count += 1
			else:
				out[o + 3] = 0

	if inside_count < (w * h) / 40:
		push_warning("[potion] the bottle's interior looks tiny — is the outline closed?")

	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


func _build_liquid() -> void:
	_liquid = Sprite2D.new()
	_liquid.centered = false
	_liquid.region_enabled = true

	var img: Image = _interior_image(_bottle.texture)
	_liquid.texture = ImageTexture.create_from_image(img)
	_liquid_full = Vector2(float(img.get_width()), float(img.get_height()))
	_liquid.region_rect = Rect2(0.0, _liquid_full.y, _liquid_full.x, 0.0)
	add_child(_liquid)
	move_child(_liquid, 0)              # behind the bottle


func _sync_liquid() -> void:
	if _liquid == null:
		return

	var fill_h: float = _liquid_full.y * _fill_ratio
	_liquid.region_rect = Rect2(0.0, _liquid_full.y - fill_h, _liquid_full.x, fill_h)

	var top_left: Vector2 = _bottle.position - _bottle_size * 0.5
	_liquid.position = top_left + Vector2(0.0, _liquid_full.y - fill_h)


func _update_fill() -> void:
	_fill_ratio = clampf(float(_caught) / float(_needed), 0.0, 1.0)
	_update_heaviness()
	_sync_liquid()
	_drain.color.a = MAX_DESAT * _fill_ratio


## The weight is a function of how full the bottle is, not of how many catches
## have happened. That way the ramp always spans the whole run — make the run
## twice as long and it still ends at exactly the same maximum drag, instead of
## bottoming out a third of the way in.
func _update_heaviness() -> void:
	var floor_speed: float = SETTINGS[difficulty]["floor"]
	var span: float = maxf(0.0, base_follow - floor_speed)
	_heaviness = span * pow(_fill_ratio, weight_curve) + _sun_weight


# ─────────────────────────── motes ───────────────────────────

# Both of these draw from shuffled bags rather than rolling dice each time.
# Pure random clumps — five suns in a row, or every mote on the left — and at
# these speeds a clump reads as unfair rather than unlucky.

func _next_is_sun() -> bool:
	if _sun_bag.is_empty():
		var chance: float = SETTINGS[difficulty]["sun"]
		var suns: int = int(round(chance * float(BAG_SIZE)))
		for i in BAG_SIZE:
			_sun_bag.append(i < suns)
		_sun_bag.shuffle()
	return _sun_bag.pop_back()


func _next_x() -> float:
	if _column_bag.is_empty():
		for i in COLUMNS:
			_column_bag.append(i)
		_column_bag.shuffle()
	var col: int = _column_bag.pop_back()
	var usable: float = SCREEN.x - 300.0
	var band: float = usable / float(COLUMNS)
	return 150.0 + band * (float(col) + randf())


func _spawn(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	_spawn_timer = SETTINGS[difficulty]["spawn"]
	_spawn_one(_next_is_sun())


func _spawn_one(is_sun: bool) -> void:
	var m := Sprite2D.new()
	if is_sun:
		m.texture = sun_texture if sun_texture != null else _circle_texture(15, EMBER)
	else:
		m.texture = mote_texture if mote_texture != null else _circle_texture(14, CREAM)
	m.scale = Vector2(mote_scale, mote_scale)
	m.position = Vector2(_next_x(), -40.0)
	m.modulate = Color(1, 1, 1, 0.95)
	add_child(m)

	# the mote's own size counts toward a catch, so touching its edge is enough
	var art_w: float = float(m.texture.get_width()) * mote_scale
	var mote_r: float = art_w * 0.5 * ART_SOLID

	var base_fall: float = SETTINGS[difficulty]["fall"]
	var fall: float = base_fall * (1.0 + 0.12 * float(reading_index))
	if _mode == Mode.TUTORIAL:
		fall *= 0.65                       # slower while they're learning
	if is_sun:
		fall *= SUN_SPEED

	_motes.append({
		"node": m,
		"vy": fall + randf_range(-14.0, 14.0),
		"x0": m.position.x,
		"phase": randf() * TAU,
		"sun": is_sun,
		"r": mote_r,
	})


func _move_motes(delta: float) -> void:
	var slow: float = 0.45 if _slow_left > 0.0 else 1.0
	var neck: Vector2 = _neck()
	var radius: float = _catch_radius()

	for i in range(_motes.size() - 1, -1, -1):
		# the catch that fills the bottle calls _finish(), which empties this
		# array — so bail out rather than keep indexing into it
		if _mode == Mode.ENDING or i >= _motes.size():
			return

		var m: Dictionary = _motes[i]
		var node: Sprite2D = m["node"]
		var vy: float = m["vy"]
		var x0: float = m["x0"]
		var phase: float = m["phase"]
		var is_sun: bool = m["sun"]
		var mote_r: float = m["r"]

		node.position.y += vy * slow * delta
		node.position.x = x0 + sin(_elapsed * 1.6 + phase) * SWAY

		# two circles touching, not the mote's centre reaching a point — that's
		# why it used to need a dead-on hit
		if node.position.distance_to(neck) <= radius + mote_r:
			_motes.remove_at(i)
			_pop(node, true)
			if _mode == Mode.TUTORIAL:
				_tutorial_caught(is_sun)
			elif is_sun:
				_on_sun()
			else:
				_on_caught()

		elif node.position.y > SCREEN.y + 40.0:
			_motes.remove_at(i)
			node.queue_free()
			if _mode == Mode.TUTORIAL:
				_tutorial_missed(is_sun)
			elif not is_sun:
				# letting a sun fall is the correct play, so it costs nothing
				_on_missed()


func _pop(node: Sprite2D, grew: bool) -> void:
	var target: Vector2 = node.scale * (1.6 if grew else 0.3)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(node, "scale", target, 0.2)
	t.tween_property(node, "modulate:a", 0.0, 0.2)
	t.chain().tween_callback(node.queue_free)


func _on_caught() -> void:
	var heavy: float = SETTINGS[difficulty]["heavy"]

	_caught += 1
	_streak += 1

	# the catch itself, then the streak pip climbing a step behind it
	Sfx.play_varied("moon_catch", 0.10)
	if _streak >= 2:
		Sfx.play_step("streak_up", mini(_streak - 2, 8), 0.09)

	_score += _points_for_catch()
	_refresh_hud()
	_update_fill()

	if _caught >= _needed:
		_finish()


# catching a sun costs a filled slot, the streak and points — but the heaviness
# stays, so a greedy grab makes the rest of the run worse
func _on_sun() -> void:
	_suns_taken += 1
	_caught = maxi(0, _caught - 1)
	_streak = 0
	_score = maxi(0, _score - SUN_PENALTY)

	# the extra weight from a sun sits on top of the ramp and never comes off,
	# so a greedy grab makes everything after it worse
	var heavy: float = SETTINGS[difficulty]["heavy"]
	_sun_weight += heavy * 0.5

	Sfx.play("sun_catch")

	_refresh_hud()
	_update_fill()
	_punish_flash()


## A dropped mote used to wipe the streak, which meant one slip in an eighteen
## mote run put three stars out of reach. Now the first few are free and after
## that it halves instead of resetting — sloppiness still costs, but a single
## mistake isn't the whole run.
func _on_missed() -> void:
	_misses += 1

	if _misses > free_misses:
		_streak = _streak / 2

	Sfx.play_varied("mote_miss", 0.12, 0.5)
	_refresh_hud()


func _punish_flash() -> void:
	_flash.color.a = 0.30
	var f := create_tween()
	f.tween_property(_flash, "color:a", 0.0, 0.35)

	var shake := create_tween()
	shake.tween_property(_bottle, "position:y", BOTTLE_Y + 10.0, 0.06)
	shake.tween_property(_bottle, "position:y", BOTTLE_Y, 0.18) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ─────────────────────────── scoring ───────────────────────────

## A catch late in the run is worth more, because the bottle is harder to steer
## by then. Worked out from the ramp directly rather than from the current
## follow speed, so it matches the par below exactly.
func _points_for_catch() -> int:
	var streak_mult: float = minf(STREAK_CAP, 1.0 + STREAK_STEP * float(_streak - 1))
	var last: float = float(maxi(1, _needed - 1))
	var progress: float = clampf(float(_caught - 1) / last, 0.0, 1.0)
	var sluggish: float = 1.0 + pow(progress, weight_curve)
	return int(float(POINTS_BASE) * streak_mult * sluggish)


## What a flawless run scores. The star thresholds are fractions of this, so
## changing the mote count or the curve rescales them automatically.
func _clean_run_score() -> float:
	var total: float = 0.0
	var last: float = float(maxi(1, _needed - 1))
	for i in _needed:
		var streak_mult: float = minf(STREAK_CAP, 1.0 + STREAK_STEP * float(i))
		var sluggish: float = 1.0 + pow(float(i) / last, weight_curve)
		total += float(POINTS_BASE) * streak_mult * sluggish
	return total


func _stars() -> int:
	var frac: float = float(_score) / maxf(1.0, _par)

	if debug_score:
		print("[potion] score %d / par %d = %.2f  (2★ at %.2f, 3★ at %.2f)"
			% [_score, int(_par), frac, two_star_at, three_star_at])

	if frac >= three_star_at:
		return 3
	if frac >= two_star_at:
		return 2
	return 1


func _refresh_hud() -> void:
	_score_label.text = str(_score)
	if _streak >= 2:
		var mult: float = minf(STREAK_CAP, 1.0 + STREAK_STEP * float(_streak - 1))
		_streak_label.text = "x%.2f" % mult
		_streak_label.modulate.a = 1.0
	else:
		_streak_label.modulate.a = 0.0


# ─────────────────────────── skills ───────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _mode != Mode.PLAY:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: use_skill(0)
			KEY_2: use_skill(1)
			KEY_3: use_skill(2)


func use_skill(index: int) -> void:
	if index >= skills_unlocked or _used[index] or _mode != Mode.PLAY:
		return

	_used[index] = true
	Sfx.play("skill_use")
	if index < _skill_buttons.size():
		var b: TextureButton = _skill_buttons[index]
		b.disabled = true
		b.modulate.a = 0.35

	match index:
		0:
			_steady_left = STEADY_TIME
			_bottle.modulate = GOLD
		1: _slow_left = SLOW_TIME
		2: _wide_left = WIDE_TIME


# ─────────────────────────── ending ───────────────────────────

func _finish() -> void:
	_mode = Mode.ENDING

	if _skip_button != null:
		_skip_button.visible = false

	for m in _motes:
		var node: Sprite2D = m["node"]
		var t := create_tween()
		t.tween_property(node, "modulate:a", 0.0, 0.8)
		t.tween_callback(node.queue_free)
	_motes.clear()

	var stars: int = _stars()

	var seq := create_tween()
	seq.tween_property(_drain, "color:a", MAX_DESAT, 0.7)
	seq.tween_callback(_show_stars.bind(stars))
	seq.tween_interval(2.2)
	seq.set_parallel(true)
	seq.tween_property(_lid_top, "size:y", SCREEN.y * 0.52, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	seq.tween_property(_lid_bottom, "position:y", SCREEN.y * 0.48, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	seq.chain().tween_interval(0.35)
	seq.chain().tween_callback(_emit_finished.bind(stars))


func _emit_finished(stars: int) -> void:
	finished.emit(_score, stars, _misses)


func _show_stars(count: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	layer.add_child(root)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_top = -120.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)

	for i in 3:
		var s := TextureRect.new()
		s.texture = _star_lit if i < count else _star_dim
		s.custom_minimum_size = Vector2(92, 92)
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.pivot_offset = Vector2(46, 46)
		s.scale = Vector2.ZERO
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(s)

		var t := create_tween()
		t.tween_interval(0.18 * float(i))
		t.tween_property(s, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	col.add_child(_card_label(str(_score), 40, CREAM))

	# what those stars just bought
	var earned: int = reward_for(count)
	var reward := _card_label(_reward_phrase(earned), 28,
		GOLD if earned > 0 else Color(CREAM, 0.55))
	reward.modulate.a = 0.0
	col.add_child(reward)

	var fade := create_tween()
	fade.tween_interval(0.9)
	fade.tween_property(reward, "modulate:a", 1.0, 0.4)


# ─────────────────────────── construction ───────────────────────────

func _build() -> void:
	# bottle first, because the liquid's shape is derived from its texture
	_bottle = Sprite2D.new()
	_bottle.texture = bottle_texture if bottle_texture != null else _bottle_placeholder()
	if bottle_texture != null:
		_bottle_size = bottle_texture.get_size()
	_bottle.position = Vector2(SCREEN.x * 0.5, BOTTLE_Y)
	add_child(_bottle)

	_build_liquid()

	_drain = ColorRect.new()
	_drain.color = Color(0.10, 0.12, 0.28, 0.0)
	_drain.size = SCREEN
	_drain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drain)

	_flash = ColorRect.new()
	_flash.color = Color(0.55, 0.18, 0.30, 0.0)
	_flash.size = SCREEN
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	var lids := CanvasLayer.new()
	lids.layer = 8
	add_child(lids)

	_lid_top = ColorRect.new()
	_lid_top.color = Color(0.03, 0.03, 0.08)
	_lid_top.size = Vector2(SCREEN.x, 0.0)
	_lid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.add_child(_lid_top)

	_lid_bottom = ColorRect.new()
	_lid_bottom.color = Color(0.03, 0.03, 0.08)
	_lid_bottom.position = Vector2(0.0, SCREEN.y)
	_lid_bottom.size = Vector2(SCREEN.x, SCREEN.y * 0.55)
	_lid_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.add_child(_lid_bottom)

	_build_hud()
	_build_panels()
	_sync_liquid()


## A CanvasLayer isn't a Control, so it can't hold a theme. This gives each
## layer a full-screen Control to hang the font off instead.
func _themed_root(layer_index: int) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = layer_index
	add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme
	layer.add_child(root)
	return root


func _pill(bg: Color, radius: int = 26) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = NAVY
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(radius)
	return sb


func _make_button(text: String, width: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 62)
	b.add_theme_color_override("font_color", NAVY)
	b.add_theme_color_override("font_hover_color", NAVY)
	b.add_theme_color_override("font_pressed_color", NAVY)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_stylebox_override("normal", _pill(CREAM))
	b.add_theme_stylebox_override("hover", _pill(Color.WHITE))
	b.add_theme_stylebox_override("pressed", _pill(GOLD))
	b.pressed.connect(_on_card_button)
	b.pressed.connect(on_press)
	b.mouse_entered.connect(_on_card_hover)
	return b


func _on_card_button() -> void:
	Sfx.play("ui_click")


func _on_card_hover() -> void:
	Sfx.play("ui_hover", 1.0, 0.6)


func _pop_in(panel: Control) -> void:
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	var t := create_tween()
	t.tween_property(panel, "scale", Vector2.ONE, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _pill(CREAM, 34)
	sb.set_content_margin_all(30)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	return p


## A card positioned from a fixed left edge drifts off-centre the moment its
## text is wider than the width you guessed. A CenterContainer measures the
## card and centres it, whatever ends up inside.
func _centred_holder(parent: Control) -> CenterContainer:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.offset_top = -CARD_RISE          # lift the card clear of the bottle
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	return holder


func _card_label(text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", colour)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Three little stars, the first `lit` of them gold. Used in the reward legend
## so the player sees the shape they're aiming for rather than reading "2/3".
func _mini_stars(lit: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var s := TextureRect.new()
		s.texture = _star_small_lit if i < lit else _star_small_dim
		s.custom_minimum_size = Vector2(26, 26)
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(s)
	return row


## The whole promise: what each score is worth. Reads straight from
## STAR_REWARDS, so changing the table changes the card too.
func _reward_legend() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for stars in range(2, 4):
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 14)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(_mini_stars(stars))

		var text := _card_label(_reward_phrase(reward_for(stars)), 22, Color(NAVY, 0.85))
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(text)

		box.add_child(line)

	return box


func _divider() -> Panel:
	var d := Panel.new()
	d.custom_minimum_size = Vector2(0, 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(NAVY, 0.22)
	sb.set_corner_radius_all(2)
	d.add_theme_stylebox_override("panel", sb)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


func _build_panels() -> void:
	var root := _themed_root(5)

	# ── title card ──
	_intro_panel = _card()
	_centred_holder(root).add_child(_intro_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_intro_panel.add_child(col)

	col.add_child(_card_label(intro_title, 38, NAVY))
	col.add_child(_card_label(intro_line, 23, Color(NAVY, 0.75)))
	col.add_child(_divider())
	col.add_child(_reward_legend())
	col.add_child(_divider())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	row.add_child(_make_button("start", 190.0, _on_start_pressed))
	row.add_child(_make_button("settings", 190.0, _on_settings_pressed))

	# ── settings ──
	_settings_panel = _card()
	_settings_panel.visible = false
	_centred_holder(root).add_child(_settings_panel)

	var scol := VBoxContainer.new()
	scol.add_theme_constant_override("separation", 16)
	_settings_panel.add_child(scol)

	scol.add_child(_card_label("settings", 32, NAVY))

	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 12)
	drow.alignment = BoxContainer.ALIGNMENT_CENTER
	scol.add_child(drow)
	for i in 3:
		var b := _make_button(DIFFICULTY_NAMES[i], 170.0, _on_difficulty_chosen.bind(i))
		drow.add_child(b)
		_difficulty_buttons.append(b)

	_tutorial_button = _make_button("walkthrough: on", 300.0, _on_tutorial_toggled)
	_tutorial_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scol.add_child(_tutorial_button)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 16)
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	scol.add_child(srow)
	srow.add_child(_make_button("back", 190.0, _on_settings_back))
	srow.add_child(_make_button("skip brewing", 220.0, _on_skip_pressed))


func _build_hud() -> void:
	var root := _themed_root(4)

	_hud_row = HBoxContainer.new()
	_hud_row.add_theme_constant_override("separation", 18)
	_hud_row.position = Vector2(40, 40)
	root.add_child(_hud_row)

	var icons: Array[Texture2D] = [skill_hand_icon, skill_moon_icon, skill_mouth_icon]

	for i in 3:
		var b := TextureButton.new()
		b.custom_minimum_size = Vector2(64, 64)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_normal = icons[i] if icons[i] != null else _circle_texture(32, GOLD)
		b.disabled = i >= skills_unlocked
		b.modulate.a = 1.0 if i < skills_unlocked else 0.2
		b.pressed.connect(use_skill.bind(i))
		_hud_row.add_child(b)

		var l := Label.new()
		l.text = str(i + 1)
		l.add_theme_color_override("font_color", NAVY)
		l.position = Vector2(24, 20)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)

		_skill_buttons.append(b)

	# right-aligned, so a five-digit score doesn't run off the edge
	_score_label = _card_label("0", 38, CREAM)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.position = Vector2(SCREEN.x - 290.0, 38.0)
	_score_label.size = Vector2(250, 46)
	root.add_child(_score_label)

	_streak_label = _card_label("", 24, GOLD)
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_streak_label.position = Vector2(SCREEN.x - 290.0, 88.0)
	_streak_label.size = Vector2(250, 30)
	_streak_label.modulate.a = 0.0
	root.add_child(_streak_label)

	# tucked in the corner, half faded, deliberately not inviting
	_skip_button = _make_button("give up", 170.0, _on_give_up_pressed)
	_skip_button.add_theme_font_size_override("font_size", 19)
	_skip_button.custom_minimum_size = Vector2(170, 48)
	_skip_button.size = Vector2(170, 48)
	_skip_button.position = Vector2(SCREEN.x - 210.0, SCREEN.y - 78.0)
	_skip_button.visible = false
	_skip_button.mouse_entered.connect(_fade_skip.bind(1.0))
	_skip_button.mouse_exited.connect(_fade_skip.bind(0.55))
	root.add_child(_skip_button)

	# the tip pill is centred the same way the cards are
	var tip_holder := CenterContainer.new()
	tip_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tip_holder.offset_top = 130.0
	tip_holder.offset_bottom = 230.0
	tip_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tip_holder)

	_tip_box = PanelContainer.new()
	var sb := _pill(CREAM)
	sb.set_content_margin_all(18)
	_tip_box.add_theme_stylebox_override("panel", sb)
	_tip_box.custom_minimum_size = Vector2(420, 0)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_box.modulate.a = 0.0
	tip_holder.add_child(_tip_box)

	_tip = _card_label("", 26, NAVY)
	_tip_box.add_child(_tip)


## It sits faded until you actually reach for it.
func _fade_skip(to: float) -> void:
	if _skip_button == null or not _skip_button.visible:
		return
	var t := create_tween()
	t.tween_property(_skip_button, "modulate:a", to, 0.15)


func _set_tip(text: String) -> void:
	_tip.text = text
	var t := create_tween()
	t.tween_property(_tip_box, "modulate:a", 1.0, 0.25)


func _hide_tip() -> void:
	var t := create_tween()
	t.tween_property(_tip_box, "modulate:a", 0.0, 0.35)


# stand-ins until the real art lands
func _circle_texture(radius: int, colour: Color) -> ImageTexture:
	var d: int = radius * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(radius), float(radius))
	for y in d:
		for x in d:
			var dist: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			var a: float = clampf((float(radius) - dist) / 2.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(colour.r, colour.g, colour.b, a))
	return ImageTexture.create_from_image(img)


func _star_texture(radius: int, colour: Color) -> ImageTexture:
	var d: int = radius * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(radius), float(radius))
	for y in d:
		for x in d:
			var v: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var spike: float = absf(cos(2.0 * v.angle()))
			var edge: float = float(radius) * (0.16 + 0.84 * pow(spike, 3.0))
			var a: float = clampf((edge - v.length()) / 2.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(colour.r, colour.g, colour.b, a))
	return ImageTexture.create_from_image(img)


## closed on all sides, so the interior flood fill has somewhere to stop
func _bottle_placeholder() -> ImageTexture:
	var w: int = int(BOTTLE_SIZE.x)
	var h: int = int(BOTTLE_SIZE.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var frac: float = float(y) / float(h)
		var half: float = float(w) * (0.22 if frac < 0.30 else 0.46)
		for x in w:
			var dx: float = absf(float(x) - float(w) * 0.5)
			var on_side: bool = absf(dx - half) < 3.0
			var on_cap: bool = (y < 3 or y > h - 4) and dx < half
			if on_side or on_cap:
				img.set_pixel(x, y, CREAM)
	return ImageTexture.create_from_image(img)
