extends Node

const AUDIO_DIR := "res://audio/"
## checked in order, so it doesn't matter which format you exported
const EXTENSIONS: Array[String] = [".ogg", ".wav", ".mp3"]
## how many sounds can overlap before the oldest gets cut off
const VOICES := 10
const MUSIC_FADE := 1.2

var music_volume: float = 0.7:
	set(value):
		music_volume = clampf(value, 0.0, 1.0)
		if _music != null and _current_music != "":
			_music.volume_db = _to_db(music_volume)

var sfx_volume: float = 0.9:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music: String = ""
var _cache: Dictionary = {}
var _warned: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # keeps playing through pauses

	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	_music = AudioStreamPlayer.new()
	add_child(_music)

	_music_b = AudioStreamPlayer.new()
	add_child(_music_b)


# ─────────────────────────── sound effects ───────────────────────────

## pitch defaults to 1.0. Pass a range to get variety out of one file —
## repeated identical clicks are what make a game sound cheap.
func play(key: String, pitch: float = 1.0, volume_scale: float = 1.0) -> void:
	var stream: AudioStream = _load(key)
	if stream == null:
		return

	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES

	p.stream = stream
	p.pitch_scale = maxf(0.01, pitch)
	p.volume_db = _to_db(sfx_volume * volume_scale)
	p.play()


## Small random wobble around a pitch. Good for anything that fires in bursts —
## the ring ticks, the falling motes, the dialogue blips.
func play_varied(key: String, spread: float = 0.08, volume_scale: float = 1.0) -> void:
	play(key, 1.0 + randf_range(-spread, spread), volume_scale)


## Pitched by step, for ascending sequences like a streak counter.
func play_step(key: String, step: int, per_step: float = 0.12) -> void:
	play(key, 1.0 + per_step * float(step))


func stop_all() -> void:
	for p in _players:
		p.stop()


## The raw stream behind a key, for anything that needs its own player —
## looping room tone, mostly. play() is one-shot only.
func stream_for(key: String) -> AudioStream:
	return _load(key)


# ─────────────────────────── music ───────────────────────────

## Crossfades if something else is already playing. Calling it with the track
## that's already on does nothing, so it's safe to call from _ready().
func music(key: String, fade: float = MUSIC_FADE) -> void:
	if key == _current_music:
		return

	var stream: AudioStream = _load(key)
	if stream == null:
		return

	_current_music = key

	# swap which player is "current" so the old one can fade out underneath
	var outgoing: AudioStreamPlayer = _music
	_music = _music_b
	_music_b = outgoing

	_music.stream = stream
	_music.volume_db = _to_db(0.001)
	_music.play()

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_music, "volume_db", _to_db(music_volume), fade)
	if outgoing.playing:
		t.tween_property(outgoing, "volume_db", _to_db(0.001), fade)
		t.chain().tween_callback(outgoing.stop)


func music_stop(fade: float = MUSIC_FADE) -> void:
	_current_music = ""
	if not _music.playing:
		return
	var t := create_tween()
	t.tween_property(_music, "volume_db", _to_db(0.001), fade)
	t.tween_callback(_music.stop)


# ─────────────────────────── loading ───────────────────────────

func _load(key: String) -> AudioStream:
	if key == "":
		return null
	if _cache.has(key):
		return _cache[key]

	for ext in EXTENSIONS:
		var path: String = AUDIO_DIR + key + ext
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			_cache[key] = stream
			return stream

	# warn once per key, not once per frame
	if not _warned.has(key):
		_warned[key] = true
		print("[sfx] nothing found for '", key, "' in ", AUDIO_DIR)

	_cache[key] = null
	return null


func _to_db(linear: float) -> float:
	return linear_to_db(maxf(0.0001, linear))
