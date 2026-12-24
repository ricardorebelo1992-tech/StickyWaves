class_name BookshelfScreen
extends NotebookScreen
## The Bookshelf: the map of the game. A shelf with one spine per Book (finished ones get a
## gold ribbon, the current one sticks out, locked ones are grey with a "?"). Tap a spine to
## open that Book: its 10 pages, its boss on the last page and the Scribbles met there.

const BUILT_EXTRA := 1 ## Locked spines shown past the furthest Book.

var _selected := -1 ## The Book being looked at (-1 = the one you're on).
var _story_open := {} ## Book number -> true for the Story entries unfolded right now.


func _init() -> void:
	super("The Bookshelf")
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	GameState.page_started.connect(mark_dirty)
	Sketchbook.stars_changed.connect(mark_dirty)
	visibility_changed.connect(func() -> void:
		if visible:
			_selected = -1
			_story_open.clear())


static func best_line() -> int:
	return maxi(Sketchbook.best_line_ever, GameState.best_line)


## How many spines to show: every Book reached so far, every built world, and one locked one.
static func shelf_size() -> int:
	return maxi(GameState.book_of(best_line()), Balance.data.get("worlds", []).size()) + BUILT_EXTRA


static func unlocked(book: int) -> bool:
	return book <= GameState.book_of(best_line())


func rebuild() -> void:
	var book := _selected if _selected > 0 else GameState.book_of(GameState.line)
	add_note("You're on %s · %s. Best ever: %s. Stars: %d." % [GameState.page_words(GameState.line),
		GameState.edition_name(Sketchbook.pages), GameState.page_words(best_line()), Sketchbook.total_stars()], 1.0)
	var shelf := Shelf.new()
	shelf.selected = book
	shelf.picked.connect(func(b: int) -> void:
		Audio.play("page")
		_selected = b
		mark_dirty())
	body.add_child(shelf)

	var first_line := (book - 1) * GameState.PAGES_PER_BOOK + 1
	var w := GameState.world(first_line)
	var title := "Book %d: %s" % [book, String(w.get("name", "?"))]
	if book > Balance.data.get("worlds", []).size() and unlocked(book):
		title += ", continued"
	add_section(title if unlocked(book) else "Book %d: ???" % book)
	if not unlocked(book):
		add_note("Locked. Beat the boss on the last page of Book %d to open it." % (book - 1))
	else:
		_add_book_details(book, w, first_line)
	_add_story()


func _add_book_details(book: int, w: Dictionary, first_line: int) -> void:
	var pages := PageGrid.new()
	pages.book = book
	pages.book_theme = BookTheme.of_line(first_line)
	body.add_child(pages)

	var boss_id := String(w.get("boss", ""))
	var boss_line := book * GameState.PAGES_PER_BOOK
	var boss_def := Balance.enemy(boss_id)
	var boss_name := String(boss_def.get("name", "?")) if Sketchbook.met.has(boss_id) else "???"
	var beaten := GameState.line > boss_line or Sketchbook.best_line_ever > boss_line
	add_note("Boss on Page 10: %s%s" % [boss_name, "  (beaten)" if beaten else ""], 0.9)
	var star_list := StarList.new()
	star_list.book = book
	body.add_child(star_list)

	# Scribbles that first turn up in this Book.
	var names: Array[String] = []
	var unknown := 0
	for id: String in Balance.data.get("enemies", {}):
		var def: Dictionary = Balance.data["enemies"][id]
		if def.get("boss", false):
			continue
		var at := int(def.get("guide_line", def.get("first_line", 9999)))
		if at < first_line or at > boss_line:
			continue
		if Sketchbook.met.has(id):
			names.append(String(def.get("name", id)))
		else:
			unknown += 1
	if names.is_empty() and unknown == 0:
		add_note("No new Scribbles here: the ones from earlier Books just keep coming.")
	else:
		var text := "New Scribbles here: " + (", ".join(names) if not names.is_empty() else "")
		if unknown > 0:
			text += ("" if names.is_empty() else ", ") + ("%d not met yet" % unknown)
		add_note(text)


## Whether the player has reached this world's first page (only then is its story readable).
static func story_reached(w: Dictionary) -> bool:
	return Sketchbook.best_line_ever >= int(w.get("from_line", 1))


## The story so far: every reached Book's comic strips to watch again (its opening, its boss
## once met, its ending once the boss has fallen). One foldable entry per Book; locked Books
## give nothing away.
func _add_story() -> void:
	var worlds: Array = Balance.data.get("worlds", [])
	if worlds.is_empty() or not story_reached(worlds[0]):
		return
	add_section("The Story So Far")
	var heading_done := {}
	for w: Dictionary in worlds:
		if not story_reached(w):
			continue
		var endless := bool(w.get("endless", false))
		if endless and "volume_1_end" in Sketchbook.hints_seen and not heading_done.has("end"):
			heading_done["end"] = true
			_add_volume_end_button()
		var vol := "The Last Page" if endless else "Volume 1"
		if not heading_done.has(vol):
			heading_done[vol] = true
			_add_volume_heading(vol)
		_add_story_entry(w)
	if "volume_1_end" in Sketchbook.hints_seen and not heading_done.has("end"):
		_add_volume_end_button()


func _add_volume_heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.modulate.a = 0.85
	body.add_child(l)


func _add_volume_end_button() -> void:
	body.add_child(make_button("Read: The End of Volume 1", func() -> void:
		Audio.play("page")
		GameState.story_page_requested.emit(GameState.VOLUME_1_END)))


func _add_story_entry(w: Dictionary) -> void:
	var book := GameState.book_of(int(w.get("from_line", 1)))
	var open := bool(_story_open.get(book, false))
	var toggle := Button.new()
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.text = "%s  Book %d: %s" % ["-" if open else "+", book, String(w.get("name", "?"))]
	toggle.add_theme_font_size_override("font_size", 28)
	# A plain line of text, not a boxed button, so the list of Books stays tight.
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = 4.0
	bare.content_margin_top = 0.0
	bare.content_margin_bottom = 0.0
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		toggle.add_theme_stylebox_override(st, bare)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		toggle.add_theme_color_override(c, Ink.PLAYER)
	toggle.pressed.connect(func() -> void:
		Audio.play("page")
		_story_open[book] = not open
		mark_dirty())
	body.add_child(toggle)
	if not open:
		return
	var id := String(w["id"])
	var boss := String(w.get("boss", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var watch := func(label: String, strip: Dictionary) -> void:
		var b := make_button(label, func() -> void:
			Audio.play("page")
			GameState.story_strip_requested.emit(strip))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	watch.call("Opening", {"kind": "open", "world": id})
	if "boss_" + boss in Sketchbook.hints_seen or ending_seen(w):
		watch.call("Boss", {"kind": "boss", "world": id, "boss": boss})
	if bool(w.get("endless", false)):
		return
	if ending_seen(w):
		watch.call("Ending", {"kind": "outro", "world": id})
	else:
		add_note(_beat_to_read(w), 0.55)


## Whether this Book's ending strip has been shown (older saves: the end of Volume 1 counts
## for the Ink Kraken's Book).
static func ending_seen(w: Dictionary) -> bool:
	if "outro_" + String(w.get("id", "")) in Sketchbook.hints_seen:
		return true
	return String(w.get("boss", "")) == "ink_kraken" and "volume_1_end" in Sketchbook.hints_seen


static func _beat_to_read(w: Dictionary) -> String:
	var boss_id := String(w.get("boss", ""))
	var boss := String(Balance.enemy(boss_id).get("name", "")) if Sketchbook.met.has(boss_id) else ""
	return "Beat %s to see how this Book ends." % (boss if boss != "" else "the boss on Page 10")


## The shelf: one spine per Book, drawn in ink. Tapping a spine picks that Book.
class Shelf extends Control:
	signal picked(book: int)
	const SPINE_W := 52.0
	const GAP := 10.0
	var selected := 1

	func _init() -> void:
		custom_minimum_size = Vector2(0, 270)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _spine_rect(i: int) -> Rect2:
		var n := BookshelfScreen.shelf_size()
		var total := n * SPINE_W + (n - 1) * GAP
		var x0 := maxf(8.0, (size.x - total) * 0.5)
		var book := i + 1
		var current := book == GameState.book_of(GameState.line)
		var h := 170.0 + float((book * 37) % 3) * 12.0 + (16.0 if current else 0.0)
		return Rect2(x0 + i * (SPINE_W + GAP), 226.0 - h, SPINE_W, h)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			for i in BookshelfScreen.shelf_size():
				if _spine_rect(i).grow(4.0).has_point(event.position):
					picked.emit(i + 1)
					accept_event()
					return

	func _draw() -> void:
		var ink := Ink.PLAYER
		var s := 17
		var worlds: Array = Balance.data.get("worlds", [])
		for i in BookshelfScreen.shelf_size():
			var book := i + 1
			var r := _spine_rect(i)
			var open := BookshelfScreen.unlocked(book)
			var col := BookTheme.spine(BookTheme.of_line((book - 1) * GameState.PAGES_PER_BOOK + 1))
			if not open:
				col = Color(0.72, 0.72, 0.74)
			elif book > worlds.size():
				col = col.darkened(0.15)
			draw_rect(r, Color(col, 0.85))
			Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
				Vector2(r.position.x, r.end.y), r.position]), ink, 2.2, s + i, 0.8)
			# Two bands across the spine, like a real book.
			for y in [r.position.y + 16.0, r.end.y - 22.0]:
				Ink.stroke(self, PackedVector2Array([Vector2(r.position.x + 3, y), Vector2(r.end.x - 3, y)]), Color(ink, 0.5), 1.4, s + 30 + i, 0.6)
			var label := str(book) if open else "?"
			Ink.text(self, Vector2(r.get_center().x, r.get_center().y + 12.0), label, 34, ink)
			var done := GameState.book_of(BookshelfScreen.best_line()) > book
			if done:
				# A gold bookmark ribbon hanging out of the top.
				var rx := r.end.x - 14.0
				Ink.fill(self, PackedVector2Array([Vector2(rx, r.position.y - 2), Vector2(rx + 9, r.position.y - 2),
					Vector2(rx + 9, r.position.y + 30), Vector2(rx + 4.5, r.position.y + 24), Vector2(rx, r.position.y + 30)]), Color("e8b923"))
			if open:
				# The Book's 3 stars under its spine, below the shelf board.
				for k in Sketchbook.star_defs().size():
					var sc := Vector2(r.get_center().x + (k - 1) * 17.0, 252.0)
					BookshelfScreen.draw_star(self, sc, 8.0, Sketchbook.has_star(book, String(Sketchbook.star_defs()[k]["id"])))
			if book == selected:
				# A little red arrow pointing down at the open Book.
				var tip := Vector2(r.get_center().x, r.position.y - 8.0)
				Ink.fill(self, PackedVector2Array([tip + Vector2(-11, -16), tip + Vector2(11, -16), tip]), Ink.HIT)
		# The shelf board.
		var board := Rect2(4, 226, size.x - 8, 12)
		draw_rect(board, Color("b8875a", 0.9))
		Ink.stroke(self, PackedVector2Array([board.position, Vector2(board.end.x, board.position.y), board.end,
			Vector2(board.position.x, board.end.y), board.position]), ink, 2.0, s + 90, 0.8)


## A five-pointed star: gold if earned, a faint outline if not.
static func draw_star(ci: CanvasItem, c: Vector2, r: float, earned: bool) -> void:
	var pts := PackedVector2Array([c])
	for k in 11:
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * rr)
	if earned:
		Ink.fill(ci, pts, Color("f2c230"))
	var outline := pts.slice(1)
	Ink.line(ci, outline, Color(Ink.PLAYER, 0.85 if earned else 0.35), 1.6 if r < 12.0 else 2.2)


## The Book's 3 stars, each with how to earn it.
class StarList extends Control:
	var book := 1
	const ROW := 46.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, ROW * 3 + 8)

	func _draw() -> void:
		var defs := Sketchbook.star_defs()
		for k in defs.size():
			var y := 8.0 + k * ROW
			var got := Sketchbook.has_star(book, String(defs[k]["id"]))
			BookshelfScreen.draw_star(self, Vector2(26, y + 18), 16.0, got)
			draw_string(Ink.FONT, Vector2(56, y + 28), String(defs[k]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
				Color(Ink.PLAYER, 0.9 if got else 0.55))


## A Book's 10 pages as little sheets of its paper: ticked when done (this Edition), a bookmark
## on the one you're on, the boss's face on the last.
class PageGrid extends Control:
	var book := 1
	var book_theme: Dictionary = {}
	const COLS := 5
	const CELL := Vector2(96, 118)

	func _init() -> void:
		custom_minimum_size = Vector2(0, CELL.y * 2 + 30)

	func _draw() -> void:
		var ink := Ink.PLAYER
		var gap := (size.x - CELL.x * COLS) / (COLS - 1)
		var now := GameState.line
		for i in GameState.PAGES_PER_BOOK:
			var line := (book - 1) * GameState.PAGES_PER_BOOK + i + 1
			var r := Rect2(Vector2((i % COLS) * (CELL.x + gap), (i / COLS) * (CELL.y + 22)), CELL)
			BookTheme.draw_page(self, r, book_theme, 0.32)
			Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
				Vector2(r.position.x, r.end.y), r.position]), Color(ink, 0.8), 1.8, 200 + i, 0.6)
			var c := r.get_center()
			if i + 1 == GameState.PAGES_PER_BOOK:
				# The boss page: an angry face (faded once it's beaten).
				var face := Color(Ink.HIT, 0.3 if line < now else 1.0)
				Ink.circle(self, c + Vector2(0, -6), 24.0, face, 2.4, 300 + book, 1.2)
				draw_line(c + Vector2(-13, -16), c + Vector2(-4, -11), face, 2.2, true)
				draw_line(c + Vector2(13, -16), c + Vector2(4, -11), face, 2.2, true)
				draw_line(c + Vector2(-9, 4), c + Vector2(9, 4), face, 2.2, true)
			Ink.text(self, Vector2(c.x, r.end.y - 10), str(i + 1), 24, Color(ink, 0.8))
			if line < now:
				Ink.stroke(self, PackedVector2Array([c + Vector2(-18, 2), c + Vector2(-5, 16), c + Vector2(20, -18)]), Color("2e8b57"), 4.0, 400 + i, 0.6)
			elif line == now:
				# A red bookmark ribbon hanging over the top edge.
				var bx := r.end.x - 26.0
				Ink.fill(self, PackedVector2Array([Vector2(bx, r.position.y - 8), Vector2(bx + 16, r.position.y - 8),
					Vector2(bx + 16, r.position.y + 40), Vector2(bx + 8, r.position.y + 31), Vector2(bx, r.position.y + 40)]), Ink.HIT)
