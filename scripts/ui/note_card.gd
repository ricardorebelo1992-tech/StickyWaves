class_name NoteCard
extends Control
## One Margin Note as a small taped sticky note: its picture, its number ("+15%") and short
## name, "×2" when stacked. `paint` is shared with NotesPanel's big notes.

const COLORS := [Color("fff3a6"), Color("ffd6e0"), Color("cdeccf"), Color("d6e6ff")]

var note_id := ""
var index := 0 ## Picks the paper colour and the tilt.


func _init(id: String, i: int) -> void:
	note_id = id
	index = i
	custom_minimum_size = Vector2(174, 136)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_set_transform(size * 0.5, ((index * 7) % 5 - 2) * 0.015, Vector2.ONE)
	paint(self, note_id, Vector2(size.x - 14, size.y - 16), index, GameState.notes.count(note_id))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws note `id` as a sticky note of `card` size centred on the current transform's origin.
## Everything scales with the card's height (220 px = NotesPanel's size).
static func paint(ci: CanvasItem, id: String, card: Vector2, i: int, count: int, alpha := 1.0) -> void:
	var k := card.y / 220.0
	var local := Rect2(-card * 0.5, card)
	ci.draw_rect(Rect2(local.position + Vector2(5, 6) * k, local.size), Color(0, 0, 0, 0.2 * alpha))
	ci.draw_rect(local, Color(COLORS[i % COLORS.size()], alpha))
	ci.draw_rect(Rect2(Vector2(-36 * k, local.position.y - 10 * k), Vector2(72, 22) * k), Color(1, 1, 1, 0.55 * alpha)) # tape
	NoteIcon.draw(ci, id, Vector2(0, -34 * k), 52.0 * k, 21 + i)
	var big := NotesPanel.headline(id)
	var name := String(GameState.note_def(id).get("name", id))
	if big != "":
		Ink.text(ci, Vector2(0, 62 * k), big, roundi(40 * k), Color(Ink.DARK_INK, alpha))
		Ink.text(ci, Vector2(0, 96 * k), name, roundi(maxf(22 * k, 17)), Color(Ink.DARK_INK, 0.7 * alpha))
	else:
		Ink.text(ci, Vector2(0, 74 * k), name, roundi(28 * k), Color(Ink.DARK_INK, alpha))
	if count > 1:
		var t := "×%d" % count
		var at := Vector2(local.end.x - 64 * k, local.position.y + 44 * k)
		ci.draw_string_outline(Ink.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(36 * k), 6, Color.WHITE)
		ci.draw_string(Ink.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(36 * k), Ink.HIT)
