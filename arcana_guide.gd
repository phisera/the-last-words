class_name ArcanaGuide extends CanvasLayer

# The book. All twenty-two Major Arcana, upright and reversed.
#
# The LOOK lives in scenes/arcana_guide.tscn and scenes/arcana_entry.tscn —
# edit those in the editor. This script only fills in text and textures; it
# doesn't create or position a single visual node.
#
# Deliberately not tied to the wheel: most of these never appear on a ring.
#
# Card art goes in res://arcana_cards/ as <key>_up.png and <key>_rev.png.
# Anything missing leaves that card blank rather than breaking the layout.

signal closed()

const CARD_DIR := "res://arcana_cards/"
const CARD_EXTENSIONS: Array[String] = [".png", ".jpg", ".webp"]

## One arcana. Duplicated once per card and filled in.
@export var entry_scene: PackedScene
@export var ui_font: Font
@export var ui_font_bold: Font

## Turn reversed cards upside down. Off by default — in a reference book the
## title ends up unreadable, and the rust ink already says which face it is.
## A borrowed upright is flipped regardless; see _fill_face.
@export var flip_reversed: bool = false

## The innermost ring — two cards, not a pair. Shown first.
const TONE := [
	{"key": "good", "name": "GOOD", "desc": "taken whole, a good person"},
	{"key": "bad", "name": "BAD", "desc": "taken whole, a bad person"},
]

## All twenty-two, in order. "key" is the art filename stem.
const ARCANA := [
	{"key": "fool", "name": "The Fool",
		"up": ["IDEALISM", "optimistic for better circumstances"],
		"rev": ["IMPULSIVE", "not thinking clearly; in a rush"]},
	{"key": "magician", "name": "The Magician",
		"up": ["SKILLFUL", "possessing great ability"],
		"rev": ["INEPT", "unskillful and unwilling to learn"]},
	{"key": "high_priestess", "name": "The High Priestess",
		"up": ["SPIRITUAL", "filled with personal revelation"],
		"rev": ["ALOOF", "detached from the world and themself"]},
	{"key": "empress", "name": "The Empress",
		"up": ["NURTURING", "caring for others or ideas"],
		"rev": ["OVERBEARING", "unable to hand off control"]},
	{"key": "emperor", "name": "The Emperor",
		"up": ["AUTHORITATIVE", "high in status; commanding others"],
		"rev": ["SUBJUGATED", "put under another's control"]},
	{"key": "hierophant", "name": "The Hierophant",
		"up": ["CONFORMITY", "unable to make own decisions; a crowd-follower"],
		"rev": ["DIVERGENT", "not following the normalcies of society"]},
	{"key": "lovers", "name": "The Lovers",
		"up": ["UNITY", "being connected to another"],
		"rev": ["INDEPENDENT", "not relying on another"]},
	{"key": "chariot", "name": "The Chariot",
		"up": ["PERSEVERANCE", "having survived great struggle"],
		"rev": ["COWARDICE", "afraid to move on and challenge the self"]},
	{"key": "strength", "name": "Strength",
		"up": ["COURAGE", "not afraid to face challenges"],
		"rev": ["WEAK", "lacking in mental, physical and spiritual attributes"]},
	{"key": "hermit", "name": "The Hermit",
		"up": ["REFLECTION", "focused on the inner self"],
		"rev": ["SOLITUDE", "physically and mentally away from others"]},
	{"key": "wheel_of_fortune", "name": "Wheel of Fortune",
		"up": ["LUCKY", "great blessings from an unknown force"],
		"rev": ["UNLUCKY", "horrendous misfortune from an unknown force"]},
	{"key": "justice", "name": "Justice",
		"up": ["KARMIC", "receiving what they deserve"],
		"rev": ["REALITY", "unpredictable and unfair"]},
	{"key": "hanged_man", "name": "The Hanged Man",
		"up": ["MARTYRIAL", "sacrificing oneself to a cause wholly"],
		"rev": ["SELFISH", "self-centred; only thinking of oneself"]},
	{"key": "death", "name": "Death",
		"up": ["RESOLUTION", "the end"],
		"rev": ["EXPOSITION", "the beginning"]},
	{"key": "temperance", "name": "Temperance",
		"up": ["TRANQUILITY", "a state of peace"],
		"rev": ["DISCORD", "chaos"]},
	{"key": "devil", "name": "The Devil",
		"up": ["ADDICTION", "unable to depart from a feeling, item or action"],
		"rev": ["LIBERATION", "free"]},
	{"key": "tower", "name": "The Tower",
		"up": ["PRIDE", "thinking oneself above all"],
		"rev": ["INSECURE", "not approving of oneself, fully or partially"]},
	{"key": "star", "name": "The Star",
		"up": ["HEALING", "recovering from a tragic incident"],
		"rev": ["DESPAIR", "lack of hope; despondent"]},
	{"key": "moon", "name": "The Moon",
		"up": ["SECRETIVE", "hiding something"],
		"rev": ["ILLUSION", "misunderstanding; being mistaken"]},
	{"key": "sun", "name": "The Sun",
		"up": ["SUCCESS", "achieving the goals of common man or one's own"],
		"rev": ["DESPICABLE", "evil by most standards"]},
	{"key": "judgement", "name": "Judgement",
		"up": ["REPENTANCE", "regretted and achieved forgiveness"],
		"rev": ["IMPENITENCE", "refusing to apologise or acknowledge wrongdoing"]},
	{"key": "world", "name": "The World",
		"up": ["GALAXY", "involving everything and more"],
		"rev": ["VOID", "nothing"]},
]

@onready var _dim: ColorRect = $dim
@onready var _page: PanelContainer = $centre/page
@onready var _list: VBoxContainer = $centre/page/column/scroll/list
@onready var _close_button: Button = $centre/page/column/close

var _missing: int = 0


func _ready() -> void:
	_close_button.pressed.connect(close)
	_dim.gui_input.connect(_on_dim_input)

	_fill()

	if _missing > 0:
		print("[book] %d of 46 card images missing from %s" % [_missing, CARD_DIR])

	_open()


# ─────────────────────────── filling the page ───────────────────────────

func _fill() -> void:
	if entry_scene == null:
		push_error("[book] No entry_scene set on the ArcanaGuide node.")
		return

	# whatever's sitting in the list in the editor is a preview, not content
	for child in _list.get_children():
		child.queue_free()

	# good and bad aren't a reversal of each other, so neither gets flipped
	_list.add_child(_make_entry({
		"key": "", "name": "The innermost ring",
		"up": [str(TONE[0]["name"]), str(TONE[0]["desc"])],
		"rev": [str(TONE[1]["name"]), str(TONE[1]["desc"])],
	}, str(TONE[0]["key"]), str(TONE[1]["key"]), "", "", false))

	for card in ARCANA:
		var key: String = str(card["key"])
		_list.add_child(_make_entry(card, key + "_up", key + "_rev",
			"upright", "reversed", flip_reversed))


## Takes a copy of arcana_entry.tscn and writes into the nodes that are
## already there. Nothing here decides where anything sits.
func _make_entry(card: Dictionary, up_stem: String, rev_stem: String,
		up_tag: String, rev_tag: String, flip: bool) -> Control:
	var entry: Control = entry_scene.instantiate()

	_set_text(entry, "card_name", str(card["name"]))
	_fill_face(entry, "faces/upright", card["up"], up_stem, up_tag, false, "")
	_fill_face(entry, "faces/reversed", card["rev"], rev_stem, rev_tag, flip, up_stem)

	return entry


## Writes one face. If the reversed art hasn't been drawn yet it borrows the
## upright and turns it over, which is what a reversed card is anyway — so a
## half-finished deck still reads correctly.
func _fill_face(entry: Control, path: String, pair: Array, stem: String,
		tag: String, flip: bool, fallback_stem: String) -> void:
	_set_text(entry, path + "/tag", tag)
	_set_text(entry, path + "/trait", str(pair[0]))
	_set_text(entry, path + "/meaning", str(pair[1]))

	var art := entry.get_node_or_null(path + "/card") as TextureRect
	if art == null:
		return

	var tex: Texture2D = _texture(stem)
	var borrowed: bool = false

	if tex == null:
		_missing += 1
		if fallback_stem != "":
			tex = _texture(fallback_stem)
			borrowed = tex != null

	art.texture = tex

	# A borrowed upright has to be turned over or it's identical to the upright
	# next to it. Real reversed art is left alone unless flip_reversed is on.
	var turn: bool = flip or borrowed

	# both axes together is a 180 turn. Doing it on the TextureRect rather than
	# with rotation keeps the container in charge of size and position.
	art.flip_h = turn
	art.flip_v = turn


func _set_text(from: Node, path: String, value: String) -> void:
	var label := from.get_node_or_null(path) as Label
	if label == null:
		push_warning("[book] arcana_entry.tscn has no Label at '" + path + "'")
		return
	label.text = value
	label.visible = value != ""


func _texture(stem: String) -> Texture2D:
	if stem == "":
		return null
	for ext in CARD_EXTENSIONS:
		var path: String = CARD_DIR + stem + ext
		if ResourceLoader.exists(path):
			return load(path)
	return null


# ─────────────────────────── opening and closing ───────────────────────────

func _open() -> void:
	Sfx.play("book_hover", 0.9, 0.8)

	var target: float = _dim.color.a
	_dim.color.a = 0.0
	var fade := create_tween()
	fade.tween_property(_dim, "color:a", target, 0.2)

	await get_tree().process_frame
	_page.pivot_offset = _page.size * 0.5
	_page.scale = Vector2(0.94, 0.94)
	var pop := create_tween()
	pop.tween_property(_page, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	Sfx.play("ui_back")
	closed.emit()

	var fade := create_tween()
	fade.tween_property(_dim, "color:a", 0.0, 0.18)
	fade.parallel().tween_property(_page, "modulate:a", 0.0, 0.18)
	fade.tween_callback(queue_free)


## Anywhere outside the page shuts it. The page sits over the book button, so a
## guide left open reads exactly like a button that stopped working.
func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
