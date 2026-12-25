class_name LockPics
extends RefCounted
## "Where does this open?" as a picture instead of "Book 3, Page 10": a little closed book with
## its number on the cover and a dog-eared page with the page number tucked in front of it. A
## lock that waits for a New Edition shows the next edition's book with a curly "start again"
## arrow going round it. Used by the Pencil Case padlocks and the New Edition button.


## Where `w`'s next rarity opens: {} if it's open (or the top), {"edition": true} for "after your
## first New Edition", else {"book": 3, "page": 10}.
static func weapon_target(w: Dictionary) -> Dictionary:
	if w.is_empty():
		return {}
	var tier := Balance.rarity_index(w["rarity"]) + 1
	if tier >= Balance.rarity_count() or GameState.rarity_lock_reason(tier) == "":
		return {}
	var id := String(Balance.rarity_at(tier)["id"])
	var gates := Balance.section("rarity_gates")
	if id == "mythic" and bool(gates.get("mythic_needs_new_page", false)) and Sketchbook.pages < 2:
		return {"edition": true}
	return line_target(GameState.rarity_unlock_line(id))


## {"book": B, "page": P} for a Line.
static func line_target(at_line: int) -> Dictionary:
	return {"book": GameState.book_of(at_line), "page": GameState.page_of(at_line)}


## Draws a target from `weapon_target` / `line_target`, about `h` tall, centred on `c`.
static func target(ci: CanvasItem, tgt: Dictionary, c: Vector2, h: float, s: int, t := 0.0, alpha := 1.0) -> void:
	if tgt.get("edition", false):
		new_edition(ci, c, h, s, t, alpha)
	elif tgt.has("book"):
		book_page(ci, c, h, int(tgt["book"]), int(tgt["page"]), s, alpha)


## A closed book with `book` on its cover and a dog-eared page with `page` on it, `h` tall.
static func book_page(ci: CanvasItem, c: Vector2, h: float, book: int, page: int, s: int, alpha := 1.0) -> void:
	var ink := Color(Ink.DARK_INK, alpha)
	# The book, leaning a touch left.
	var bw := h * 0.62
	var bh := h * 0.86
	var br := Rect2(c + Vector2(-h * 0.62, -h * 0.5), Vector2(bw, bh))
	Pics.paper(ci, br, Color(book_color(book), alpha), ink, Ink.boil_seed(s), maxf(2.0, h * 0.045))
	Ink.stroke(ci, PackedVector2Array([br.position + Vector2(bw * 0.18, 2), Vector2(br.position.x + bw * 0.18, br.end.y - 2)]),
		ink, maxf(1.6, h * 0.035), Ink.boil_seed(s + 1), 0.3)
	var fs := roundi(h * 0.46)
	Ink.text(ci, Vector2(br.position.x + bw * 0.58, br.position.y + bh * 0.5 + fs * 0.36), str(book), fs, ink)
	# The page in front of it, its top-right corner folded down.
	var pw := h * 0.56
	var ph := h * 0.72
	var o := c + Vector2(-h * 0.08, -h * 0.26)
	var fold := pw * 0.3
	var sheet := PackedVector2Array([o, o + Vector2(pw - fold, 0), o + Vector2(pw, fold), o + Vector2(pw, ph), o + Vector2(0, ph)])
	Ink.fill(ci, sheet, Color(Pics.CREAM, alpha))
	var edge := sheet.duplicate()
	edge.append(sheet[0])
	Ink.stroke(ci, edge, ink, maxf(1.8, h * 0.04), Ink.boil_seed(s + 2), 0.4)
	var flap := PackedVector2Array([o + Vector2(pw - fold, 0), o + Vector2(pw - fold, fold), o + Vector2(pw, fold)])
	Ink.fill(ci, flap, Color(Pics.CREAM.darkened(0.15), alpha))
	Ink.stroke(ci, flap, ink, maxf(1.4, h * 0.03), Ink.boil_seed(s + 3), 0.3)
	# Two faint ruled lines, then the page number.
	for k in 2:
		var y := o.y + ph * (0.3 + 0.16 * k)
		Ink.stroke(ci, PackedVector2Array([Vector2(o.x + pw * 0.14, y), Vector2(o.x + pw * (0.55 if k == 0 else 0.8), y)]),
			Color(ink, 0.25 * alpha), 1.2, Ink.boil_seed(s + 4 + k), 0.2)
	var pf := roundi(h * 0.4)
	Ink.text(ci, Vector2(o.x + pw * 0.52, o.y + ph * 0.92), str(page), pf, ink)


## The next edition's book with a curly arrow going round it ("start again"), `h` tall.
static func new_edition(ci: CanvasItem, c: Vector2, h: float, s: int, t := 0.0, alpha := 1.0) -> void:
	var ink := Color(Ink.DARK_INK, alpha)
	var bw := h * 0.5
	var bh := h * 0.68
	var br := Rect2(c - Vector2(bw, bh) * 0.5, Vector2(bw, bh))
	Pics.paper(ci, br, Color("7fb4e6", alpha), ink, Ink.boil_seed(s), maxf(2.0, h * 0.045))
	Ink.stroke(ci, PackedVector2Array([br.position + Vector2(bw * 0.18, 2), Vector2(br.position.x + bw * 0.18, br.end.y - 2)]),
		ink, maxf(1.6, h * 0.035), Ink.boil_seed(s + 1), 0.3)
	var next := GameState.edition_name(Sketchbook.pages + 1).get_slice(" ", 0) # "2nd"
	Ink.text(ci, Vector2(br.position.x + bw * 0.58, c.y + h * 0.1), next, roundi(h * 0.24), ink)
	# The arrow goes round and round, slowly.
	var r := h * 0.5
	var spin := t * 1.5
	var arc := PackedVector2Array()
	for i in 15:
		var a := spin - PI * 0.15 + (PI * 1.45) * i / 14.0
		arc.append(c + Vector2(cos(a), sin(a)) * r)
	var green := Color(Pics.GREEN, alpha)
	Ink.stroke(ci, arc, green, maxf(2.4, h * 0.06), Ink.boil_seed(s + 2), 0.3)
	var end_a := spin - PI * 0.15 + PI * 1.45
	var tip := c + Vector2(cos(end_a), sin(end_a)) * r
	var along := Vector2(-sin(end_a), cos(end_a))
	var side := Vector2(cos(end_a), sin(end_a))
	var hs := h * 0.14
	Ink.stroke(ci, PackedVector2Array([tip - along * hs + side * hs, tip + along * hs * 0.4, tip - along * hs - side * hs]),
		green, maxf(2.4, h * 0.06), Ink.boil_seed(s + 3), 0.2)


## A book's cover colour, a different pastel per Book so "Book 3" and "Book 4" look different.
static func book_color(book: int) -> Color:
	const COVERS := ["e8a0a0", "9fc6ef", "a8d8a0", "f2cf7a", "c7a8e8", "f0b48a", "9ad6cf"]
	return Color(COVERS[(maxi(book, 1) - 1) % COVERS.size()])
