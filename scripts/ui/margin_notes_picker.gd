class_name MarginNotesPicker
extends Control
## "Margin Notes: pick one": three sticky notes stuck in the margin, each a perk that lasts
## until the next New Edition. The fight pauses; tap one. If nobody taps (idle play), a pencil
## line runs down and the note you've picked most often (or the first) is taken for you.

const CARD := Vector2(560, 168)
const COLORS := [Color("fff3a6"), Color("ffd6e0"), Color("cdeccf")]

var _choices: Array = []
var _t := 0.0
var _picked := ""
var _out := 0.0 ## Fade-out timer after a pick.
var _reveal: RareReveal


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_reveal = get_parent().get_node_or_null("RareReveal")
	_connect()


# What's offered, and what happens on a pick. The path fork (PathPicker) overrides these.
func _connect() -> void:
	GameState.notes_offered.connect(_on_offered)


func _waits_for() -> bool:
	return false


func _take(id: String) -> void:
	var rings := GameState.extra_rings()
	GameState.take_note(id)
	if GameState.extra_rings() > rings:
		Audio.play("ring_grow", 0.0) # Second Circle: a new ring grows out (the zoom out follows)


func _auto(choices: Array) -> String:
	return GameState.auto_note(choices)


func _heading() -> PackedStringArray:
	return PackedStringArray(["Margin Notes: pick one", ""])


func _card_color(i: int, _id: String) -> Color:
	return COLORS[i % COLORS.size()]


func _card_text(id: String) -> PackedStringArray:
	var def := GameState.note_def(id)
	var stacked := GameState.notes.count(id)
	return PackedStringArray([String(def.get("name", id)) + ("  ×%d" % (stacked + 1) if stacked > 0 else ""), String(def.get("desc", ""))])


## What the card does, as pictures (icon, arrow, number) instead of its sentence.
func _card_chips(id: String) -> Array:
	return StatChips.for_note(id)


## Draws the card's picture on the left (the path fork has none). Returns true if it drew one.
func _card_icon(id: String, at: Vector2, _a: float) -> bool:
	NoteIcon.draw(self, id, at, 46.0, 31)
	return true


## The picture a card shows in place of its sentence when it has no stat chips.
func _card_picture(id: String, at: Vector2, _a: float) -> void:
	NoteIcon.effect(self, NoteIcon.main_effect(id), at, 26.0, 47)


## A note told only by a moving picture (no words): Second Circle's ring growing out of the ring.
## Returns true if it drew the whole card.
func _card_film(id: String, local: Rect2, a: float) -> bool:
	if NoteIcon.main_effect(id) != "rings":
		return false
	NoteIcon.rings(self, Vector2(0, 2), local.size.y * 0.46, _t, 31, a)
	# Little Scribbles at the card's ends: the wider view takes them in too.
	var grow := smoothstep(0.08, 0.42, fmod(_t, 3.2) / 3.2)
	for side in [-1.0, 1.0]:
		var p := Vector2(side * lerpf(local.size.x * 0.56, local.size.x * 0.32, grow), 10.0)
		Ink.scribble_fill(self, p, 16.0 * lerpf(1.2, 1.0, grow), Color(Ink.HIT, a * grow), 2.5, 90 + int(side))
	var stacked := GameState.notes.count(id)
	if stacked > 0:
		var t := "×%d" % (stacked + 1)
		var at := Vector2(local.end.x - 70, local.position.y + 44)
		draw_string_outline(Ink.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color(Color.WHITE, a))
		draw_string(Ink.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(Ink.HIT, a))
	return true


func _on_offered(choices: Array) -> void:
	_choices = choices
	_picked = ""
	_t = 0.0
	_out = 0.0


func _auto_seconds() -> float:
	return float(Balance.section("margin_notes").get("auto_pick_seconds", 8.0))


func showing() -> bool:
	return not _choices.is_empty()


func _process(delta: float) -> void:
	if _choices.is_empty():
		return
	# A big weapon find goes first; the notes wait for it.
	var strip := get_parent().get_node_or_null("StoryStrip") as StoryStrip
	if (_reveal and _reveal.showing()) or (strip and strip.showing()) or _waits_for():
		return
	if not visible:
		visible = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		_set_paused(true)
		Audio.play(_open_sound())
	if _picked != "":
		_out += delta
		if _out >= 0.45:
			_take(_picked)
			_choices = []
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			_set_paused(false)
	else:
		_t += delta
		if _t >= _auto_seconds():
			_pick(_auto(_choices))
	queue_redraw()


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _card_rect(i: int) -> Rect2:
	var top := size.y * 0.44 - (CARD.y * 3 + 40.0) * 0.5 + 80.0
	return Rect2(Vector2((size.x - CARD.x) * 0.5, top + i * (CARD.y + 20.0)), CARD)


func _gui_input(event: InputEvent) -> void:
	if _picked != "" or _t < 0.35: # a stray tap from the fight can't pick by accident
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		for i in _choices.size():
			if _card_rect(i).has_point(event.position):
				_pick(String(_choices[i]))
				accept_event()
				return


func _pick(id: String) -> void:
	_picked = id
	_out = 0.0
	Audio.play(_pick_sound())


func _draw() -> void:
	if _choices.is_empty():
		return
	var fade := 1.0 - clampf(_out / 0.45, 0.0, 1.0)
	var appear := clampf(_t / 0.25, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45 * fade * appear))
	var ink := Ink.DARK_INK
	var head_y := _card_rect(0).position.y - 70.0
	var heading := _heading()
	Ink.text(self, Vector2(size.x * 0.5, head_y), heading[0], 46, Color(Color.WHITE, fade))
	if heading[1] != "":
		Ink.text(self, Vector2(size.x * 0.5, head_y + 36.0), heading[1], 26, Color(Color(1, 1, 1, 0.8), fade))
	for i in _choices.size():
		var id := String(_choices[i])
		var r := _card_rect(i)
		# Cards drop in one after another, with a little tilt like notes stuck on a page.
		var drop := clampf((_t - i * 0.08) / 0.25, 0.0, 1.0)
		var chosen := id == _picked
		var lift := (-10.0 if chosen else 0.0)
		var a := fade if not chosen else 1.0
		if _picked != "" and not chosen:
			a = fade * 0.4
		draw_set_transform(r.get_center() + Vector2(0, (1.0 - drop) * -60.0 + lift), (i - 1) * 0.025, Vector2.ONE * (1.06 if chosen else 1.0))
		var local := Rect2(-r.size * 0.5, r.size)
		draw_rect(Rect2(local.position + Vector2(5, 6), local.size), Color(0, 0, 0, 0.18 * a * drop))
		draw_rect(local, Color(_card_color(i, id), a * drop))
		draw_rect(Rect2(Vector2(-40, local.position.y - 10), Vector2(80, 22)), Color(1, 1, 1, 0.55 * a * drop)) # tape
		if not _card_film(id, local, a * drop):
			var text := _card_text(id)
			var tx := 0.0
			if drop > 0.5 and _card_icon(id, Vector2(local.position.x + 80.0, 0), a * drop):
				tx = 60.0
			Ink.text(self, Vector2(tx, -18), text[0], 40, Color(ink, a * drop))
			var chips := _card_chips(id)
			if chips.is_empty():
				# No numbers to show: a bigger, bobbing picture of what it does, never its sentence.
				_card_picture(id, Vector2(tx, 40.0 + sin(_t * 3.0 + i) * 4.0), a * drop)
			else:
				StatChips.draw_row(self, chips, Vector2(tx, 36), 50.0, _t + i, a, clampf((_t - 0.15 - i * 0.08) / 0.45, 0.0, 1.0), ink, 31 + i * 13)
		if chosen:
			# Ringed in red pen, with a tick in the corner.
			var o := local.grow(8.0)
			Ink.stroke(self, PackedVector2Array([o.position, Vector2(o.end.x, o.position.y), o.end,
				Vector2(o.position.x, o.end.y), o.position]), Ink.HIT, 4.0, 77, 2.0)
			var tk := Vector2(local.end.x - 46.0, local.position.y + 40.0)
			Ink.stroke(self, PackedVector2Array([tk + Vector2(-14, 0), tk + Vector2(-3, 13), tk + Vector2(18, -16)]), Ink.HIT, 5.0, 78, 0.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The idle timer: a pencil line that runs out, then a note is picked for you.
	if _picked == "":
		var left := 1.0 - clampf(_t / _auto_seconds(), 0.0, 1.0)
		var y := _card_rect(2).end.y + 46.0
		var w := CARD.x
		var x0 := (size.x - w) * 0.5
		draw_line(Vector2(x0, y), Vector2(x0 + w * left, y), Color(1, 1, 1, 0.8), 4.0, true)
		# A little clock running down and the seconds left, where the line ends.
		var clock := Vector2(x0 + w * left, y + 34.0)
		_clock(clock, 15.0, 1.0 - left, Color(1, 1, 1, 0.8))
		Ink.text(self, clock + Vector2(34, 9), str(ceili(_auto_seconds() - _t)), 32, Color(1, 1, 1, 0.8))
		# After a moment with no tap, a finger taps the middle card: "pick one".
		if _t > 1.6:
			var mid := _card_rect(1)
			HintPics.tap_finger(self, Vector2(mid.end.x - 60.0, mid.get_center().y + 20.0), 70.0, _t, 0.8)


## A clock face whose hand has gone round `k` (0..1) of the way.
func _clock(c: Vector2, r: float, k: float, col: Color) -> void:
	Ink.circle(self, c, r, col, 2.5, 91, 0.5)
	var ang := -PI * 0.5 + TAU * k
	draw_line(c, c + Vector2.from_angle(ang) * r * 0.75, col, 2.5, true)
	draw_line(c, c + Vector2(0, -r * 0.5), col, 2.0, true)


## The sounds as the cards come up and when one is picked (the Boss Rush's boons have their own).
func _open_sound() -> String:
	return "discover"


func _pick_sound() -> String:
	return "note_pick"
