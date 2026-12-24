class_name StickerSheet
extends MarginContainer
## The loose stickers as a real sticker sheet: each one a round sticker with "×2" when you have
## more. Tap one to peel it up (it lifts and wiggles), then tap a weapon to stick it on. With a
## weapon already picked up, a tap sticks it straight on. Until the first sticker is stuck, a
## finger shows it: tap a sticker, carry it up to the ring.

signal picked(kind: String)

const HINT := "margin_sticker" ## Sketchbook.hints_seen id: the finger stops after the first sticker.
const SIZE := Vector2(112, 112)
const LOOP := 2.4 ## Seconds per demo.

var held := "" ## The peeled-up sticker kind, or "".
var room := true ## False: the picked-up weapon has no free sticker slot (the stickers fade).
var _first: PicButton
var _finger: MarginPics.Finger
var _t := 0.0


## `demo`: show the finger (only when no weapon is picked up, since then a tap sticks straight on).
func _init(sheet: Dictionary, held_kind := "", has_room := true, demo := true) -> void:
	held = held_kind
	room = has_room
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 14)
	draw.connect(_draw_sheet)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	add_child(flow)
	for kind: String in sheet:
		var d := GameState.sticker_def(kind)
		var b := PicButton.new(SIZE, _paint.bind(kind, int(sheet[kind])),
			"%s ×%d\n%s" % [d.get("name", kind), int(sheet[kind]), d.get("desc", "")])
		b.name = "Sticker_" + kind
		b.disabled = not room
		b.pressed.connect(func() -> void: picked.emit(kind))
		flow.add_child(b)
		if _first == null:
			_first = b
	if demo and show_finger() and room and held == "":
		_finger = MarginPics.Finger.new()
		add_child(_finger)


## True until the first sticker has been stuck on from the sheet.
static func show_finger() -> bool:
	return not HINT in Sketchbook.hints_seen


static func mark_used() -> void:
	if show_finger():
		Sketchbook.hints_seen.append(HINT)


func _process(delta: float) -> void:
	_t += delta
	if _finger == null or _first == null:
		return
	# Tap the first sticker (0.25), then carry it up off the sheet toward the ring.
	var k := fmod(_t, LOOP) / LOOP
	var at: Vector2 = _first.position + (_first.get_parent() as Control).position + SIZE * 0.5
	var up := smoothstep(0.35, 0.8, k)
	_finger.position = at + Vector2(10, 10) + Vector2(0, -at.y - 90.0) * up
	_finger.press = clampf(1.0 - absf(k - 0.25) / 0.07, 0.0, 1.0)
	_finger.carry = _first.name.trim_prefix("Sticker_") if k > 0.27 else ""
	_finger.alpha = smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.8, 0.95, k))
	_finger.queue_redraw()
	_first.modulate.a = 0.35 if k > 0.27 and k < 0.95 else 1.0 # The demo's sticker has left the sheet.


func _draw_sheet() -> void:
	var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.15))
	Pics.paper(self, r, MarginPics.SHEET, Color(MarginPics.INK, 0.6), 91, 2.5)
	# The backing's die-cut grid, faint.
	for x in range(int(r.position.x + SIZE.x + 14), int(r.end.x), int(SIZE.x + 4)):
		draw_line(Vector2(x - 2, r.position.y + 10), Vector2(x - 2, r.end.y - 10), Color(0.45, 0.62, 0.85, 0.18), 1.5)


func _paint(b: Button, t: float, kind: String, count: int) -> void:
	var c := b.size * 0.5
	var lift := kind == held
	var alpha := 0.35 if b.disabled else 1.0
	if lift:
		# Peeled up: it floats a bit higher, wiggling, over a pale outline of where it was.
		Ink.circle(b, c, 38.0, Color(MarginPics.INK, 0.25), 2.0, 5, 0.6)
		Ink.glow_dot(b, c + Vector2(0, -10), 40.0, Ink.HIGHLIGHT, 0.6 + 0.3 * sin(t * 6.0))
		b.draw_set_transform(c + Vector2(0, -12), sin(t * 7.0) * 0.12, Vector2.ONE * 1.12)
		MarginPics.sticker(b, kind, Vector2.ZERO, 40.0, 41)
		b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		MarginPics.sticker(b, kind, c, 40.0, 41, alpha)
	if count > 1:
		var at := Vector2(b.size.x - 30, b.size.y - 8)
		b.draw_string_outline(Ink.FONT, at, "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color.WHITE)
		b.draw_string(Ink.FONT, at, "×%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(MarginPics.INK, alpha))
