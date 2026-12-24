class_name BookshelfScreen
extends NotebookScreen
## The Bookshelf: the map of the game, drawn, not listed. A wooden shelf holds Volume 1: one
## spine per Book in its own colours, with its number, its boss standing on a patch of its paper
## and its 3 stars. Locked Books are dusty grey with a padlock; the Book you're on is pulled out
## and glows. Tap a spine to open that Book (a BookSpread). Below, Volume 2's blank spines wait
## under a "coming soon" stamp.

var _selected := -1 ## The Book being looked at (-1 = the one you're on).


func _init() -> void:
	super("The Bookshelf")
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	GameState.page_started.connect(mark_dirty)
	Sketchbook.stars_changed.connect(mark_dirty)
	visibility_changed.connect(func() -> void:
		if visible:
			_selected = -1)


static func best_line() -> int:
	return maxi(Sketchbook.best_line_ever, GameState.best_line)


## Spines on the Volume 1 shelf: one per built world (the 12 Books and The Last Page).
static func shelf_size() -> int:
	return maxi(Balance.data.get("worlds", []).size(), 1)


static func unlocked(book: int) -> bool:
	return book <= GameState.book_of(best_line())


## The Book a spine stands for: the last spine (The Last Page) is every Book past Volume 1, so
## it opens the one you're on when you're out there.
static func book_for_spine(i: int) -> int:
	var book := i + 1
	if book == shelf_size():
		return maxi(book, GameState.book_of(GameState.line))
	return book


static func spine_of(book: int) -> int:
	return mini(book, shelf_size()) - 1


func rebuild() -> void:
	var book := _selected if _selected > 0 else GameState.book_of(GameState.line)
	var shelf := Shelf.new()
	shelf.selected = book
	shelf.picked.connect(func(b: int) -> void:
		Audio.play("page")
		_selected = b
		mark_dirty())
	body.add_child(shelf)
	var spread := BookSpread.new(book)
	body.add_child(spread)
	var next := Shelf.new()
	next.volume = 2
	body.add_child(next)


## Whether the player has reached this world's first page (only then is its story readable).
static func story_reached(w: Dictionary) -> bool:
	return Sketchbook.best_line_ever >= int(w.get("from_line", 1))


## Whether a Book's strip ("open", "boss" or "outro") can be watched again: the opening once the
## Book is reached, the boss once met, the ending once the boss has fallen.
static func strip_unlocked(w: Dictionary, kind: String) -> bool:
	match kind:
		"open":
			return story_reached(w)
		"boss":
			return "boss_" + String(w.get("boss", "")) in Sketchbook.hints_seen or ending_seen(w)
		"outro":
			return not bool(w.get("endless", false)) and ending_seen(w)
	return false


## The strip to replay: the Ink Kraken's ending runs on into the End of Volume 1 page.
static func strip_for(w: Dictionary, kind: String) -> Dictionary:
	var strip := {"kind": kind, "world": String(w.get("id", ""))}
	if kind == "boss":
		strip["boss"] = String(w.get("boss", ""))
	if kind == "outro" and String(w.get("boss", "")) == "ink_kraken" and "volume_1_end" in Sketchbook.hints_seen:
		strip["then"] = GameState.VOLUME_1_END
	return strip


## Whether this Book's ending strip has been shown (older saves: the end of Volume 1 counts
## for the Ink Kraken's Book).
static func ending_seen(w: Dictionary) -> bool:
	if "outro_" + String(w.get("id", "")) in Sketchbook.hints_seen:
		return true
	return String(w.get("boss", "")) == "ink_kraken" and "volume_1_end" in Sketchbook.hints_seen


## A five-pointed star: gold if earned, a faint outline if not.
static func draw_star(ci: CanvasItem, c: Vector2, r: float, earned: bool, ink := Ink.PLAYER) -> void:
	var pts := PackedVector2Array([c])
	for k in 11:
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * rr)
	if earned:
		Ink.fill(ci, pts, Color("f2c230"))
	Ink.line(ci, pts.slice(1), Color(ink, 0.85 if earned else 0.4), 1.6 if r < 12.0 else 2.2)


## Ink that reads on `col`: dark on light, light on dark.
static func ink_for(col: Color) -> Color:
	return StripScene.LIGHT_INK if col.get_luminance() < 0.45 else Ink.DARK_INK


## The wood of the shelves (a little darker on the night page).
static func wood(light := 0.0) -> Color:
	var c := Color("a8784c").lightened(light)
	return c.darkened(0.3) if Ink.night else c


## A wooden shelf of spines. Volume 1: the Books, tappable. Volume 2: blank spines, a stamp.
class Shelf extends Control:
	signal picked(book: int)
	const H := 300.0
	const BOARD := 252.0 ## The top of the shelf board: spines stand on it.
	const GAP := 5.0
	const SEP := 14.0 ## The gap before The Last Page, past the 12 Books.
	const DUSTY := Color("9a9894")
	var selected := 1
	var volume := 1
	var _t := 0.0
	var _bosses: Array[Enemy] = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(_place_bosses)

	func _ready() -> void:
		if volume != 1:
			return
		# Each Book's boss, tiny, on its spine (a grey shape until met; none on locked Books).
		var worlds: Array = Balance.data.get("worlds", [])
		for i in BookshelfScreen.shelf_size():
			var boss_id := String(worlds[i].get("boss", "")) if i < worlds.size() else ""
			if boss_id == "" or not BookshelfScreen.unlocked(i + 1):
				_bosses.append(null)
				continue
			var e := Enemy.new()
			e.setup(boss_id, 1)
			e.portrait = true
			e.move_speed = 0.0
			if not Sketchbook.met.has(boss_id):
				var m := ShaderMaterial.new()
				m.shader = GuideCard.SILHOUETTE
				m.set_shader_parameter("tint", Color(0.2, 0.2, 0.22))
				e.material = m
			add_child(e)
			_bosses.append(e)
		_place_bosses()

	func _process(delta: float) -> void:
		if volume != 1 or not is_visible_in_tree():
			return
		# The glow pulses at a pencil-boil pace: no need to redraw every frame.
		var step := int(_t * Ink.BOIL_FPS)
		_t += delta
		if int(_t * Ink.BOIL_FPS) != step:
			queue_redraw()

	func count() -> int:
		return BookshelfScreen.shelf_size() if volume == 1 else 12

	func spine_w() -> float:
		var n := count()
		return clampf((size.x - 24.0 - SEP - (n - 1) * GAP) / n, 30.0, 52.0)

	## Where spine `i` stands (the Book you're on sticks out: bigger, lower, in front).
	func spine_rect(i: int) -> Rect2:
		var n := count()
		var w := spine_w()
		var total := n * w + (n - 1) * GAP + SEP
		var x := (size.x - total) * 0.5 + i * (w + GAP) + (SEP if volume == 1 and i == n - 1 else 0.0)
		var h := 200.0 + float((i * 37 + 11) % 4) * 9.0
		var r := Rect2(x, BOARD - h, w, h)
		if volume == 1 and i == BookshelfScreen.spine_of(GameState.book_of(GameState.line)):
			r = r.grow_individual(5.0, 10.0, 5.0, 0.0)
			r.position.y += 16.0
		return r

	## The patch of the Book's paper on its spine, where its boss stands.
	func label_rect(r: Rect2) -> Rect2:
		return Rect2(r.position.x + 4.0, r.position.y + 48.0, r.size.x - 8.0, 66.0)

	func _place_bosses() -> void:
		for i in _bosses.size():
			var e := _bosses[i]
			if e == null:
				continue
			var lr := label_rect(spine_rect(i))
			var zoom := clampf(minf(lr.size.y * 0.8 / maxf(e.height, 1.0), lr.size.x * 0.75 / maxf(e.height, 1.0)), 0.08, 1.0)
			e.scale = Vector2.ONE * zoom
			e.position = Vector2(lr.get_center().x, lr.end.y - 4.0)

	func _gui_input(event: InputEvent) -> void:
		if volume != 1:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			for i in count():
				if spine_rect(i).grow(GAP * 0.5).has_point(event.position):
					picked.emit(BookshelfScreen.book_for_spine(i))
					accept_event()
					return

	func _draw() -> void:
		_draw_case()
		var now := BookshelfScreen.spine_of(GameState.book_of(GameState.line))
		if volume == 1:
			# The Book you're on glows softly behind the others.
			Ink.glow(self, _box(spine_rect(now).grow(4.0)), Color("ffd84a"), 16.0, 2.0 + 0.8 * (0.5 + 0.5 * sin(_t * 3.0)))
		for i in count():
			if volume == 1 and i == now:
				continue
			_draw_spine(i)
		if volume == 1:
			_draw_spine(now) # pulled out, in front of its neighbours
		_draw_board()
		if volume == 2:
			Pics.stamp(self, Vector2(size.x * 0.5, BOARD - 105.0), "COMING SOON", 40, Ink.HIT, -0.12, 77)

	## The back of the shelf and its two sides.
	func _draw_case() -> void:
		var back := Rect2(6, 8, size.x - 12, BOARD - 8)
		draw_rect(back, wood_back())
		for k in 7: # wood grain
			var y := back.position.y + 18.0 + k * 34.0
			Ink.stroke(self, PackedVector2Array([Vector2(back.position.x + 10, y), Vector2(back.end.x * 0.45, y + 4.0),
				Vector2(back.end.x - 10, y - 2.0)]), Color(0, 0, 0, 0.1), 1.6, 500 + k + volume * 20, 2.0)
		Ink.stroke(self, _box(back), Ink.PLAYER, 2.2, 520 + volume, 0.8)

	func wood_back() -> Color:
		return BookshelfScreen.wood().darkened(0.35)

	func _draw_board() -> void:
		var board := Rect2(0, BOARD, size.x, 22)
		draw_rect(board, BookshelfScreen.wood(0.12))
		Ink.stroke(self, PackedVector2Array([Vector2(8, BOARD + 9), Vector2(size.x - 8, BOARD + 11)]), Color(0, 0, 0, 0.15), 1.4, 530, 1.5)
		Ink.stroke(self, _box(board), Ink.PLAYER, 2.2, 531 + volume, 0.8)
		# A brass plate with the Volume's number.
		var plate := Rect2(size.x * 0.5 - 20.0, BOARD + 3.0, 40.0, 17.0)
		draw_rect(plate, Color("d8b25a"))
		Ink.stroke(self, _box(plate), Ink.DARK_INK, 1.4, 533 + volume, 0.4)
		Ink.text(self, Vector2(plate.get_center().x, plate.end.y - 2.0), "Vol " + str(volume), 15, Ink.DARK_INK)

	func _draw_spine(i: int) -> void:
		var r := spine_rect(i)
		var s := 600 + i * 7 + volume * 100
		if volume == 2:
			# A blank spine still to be written.
			draw_rect(r, Color(Ink.PAPER, 0.55))
			_dashed(r, Color(Ink.PLAYER, 0.45), s)
			Ink.text(self, Vector2(r.get_center().x, r.position.y + 42.0), "?", 26, Color(Ink.PLAYER, 0.3))
			return
		var book := i + 1
		var open := BookshelfScreen.unlocked(book)
		var theme := BookTheme.of_line((book - 1) * GameState.PAGES_PER_BOOK + 1)
		var col := BookTheme.spine(theme) if open else DUSTY
		var current := i == BookshelfScreen.spine_of(GameState.book_of(GameState.line))
		if current:
			# Pulled out: a shadow behind it.
			draw_rect(Rect2(r.position + Vector2(7, -4), r.size), Color(0, 0, 0, 0.3))
		draw_rect(r, col)
		var ink := BookshelfScreen.ink_for(col)
		# Bands at the top and bottom, like a real binding.
		for y in [r.position.y + 12.0, r.end.y - 14.0]:
			draw_rect(Rect2(r.position.x, y, r.size.x, 5.0), Color(ink, 0.25))
		Ink.text(self, Vector2(r.get_center().x, r.position.y + 42.0), str(book), 26, Color(ink, 0.9 if open else 0.45))
		var lr := label_rect(r)
		if open:
			BookTheme.draw_page(self, lr, theme, 0.22)
			Ink.stroke(self, _box(lr), Color(ink, 0.7), 1.4, s + 1, 0.4)
			# Its 3 stars, one under the other.
			var defs := Sketchbook.star_defs()
			for k in defs.size():
				BookshelfScreen.draw_star(self, Vector2(r.get_center().x, lr.end.y + 18.0 + k * 21.0), 8.5,
					Sketchbook.has_star(book, String(defs[k]["id"])), ink)
			if GameState.book_of(BookshelfScreen.best_line()) > book:
				# Finished: a gold bookmark ribbon hanging out of the top.
				var rx := r.end.x - 13.0
				Ink.fill(self, PackedVector2Array([Vector2(rx, r.position.y - 4), Vector2(rx + 9, r.position.y - 4),
					Vector2(rx + 9, r.position.y + 26), Vector2(rx + 4.5, r.position.y + 20), Vector2(rx, r.position.y + 26)]), Color("e8b923"))
		else:
			# Dusty: specks, a cobweb in the corner, a padlock.
			for k in 14:
				var p := r.position + Vector2(Ink.rand01(s, k) * r.size.x, Ink.rand01(s, k + 30) * r.size.y)
				Ink.disc(self, p, 1.2 + Ink.rand01(s, k + 60) * 1.4, Color(1, 1, 1, 0.35))
			if i % 3 == 1:
				var c := r.position + Vector2(r.size.x, 0)
				for a in 3:
					var d := Vector2.from_angle(PI * 0.5 + a * PI / 6.0) * 26.0
					Ink.stroke(self, PackedVector2Array([c, c + d]), Color(1, 1, 1, 0.45), 1.0, s + a, 0.3)
				Ink.arc(self, c, 14.0, PI * 0.5, PI, 6, Color(1, 1, 1, 0.45), 1.0)
			Pics.padlock(self, Vector2(r.get_center().x, lr.get_center().y + 30.0), minf(r.size.x * 0.75, 34.0), s + 3)
		Ink.stroke(self, _box(r), Color(Ink.DARK_INK, 0.85), 2.0, s, 0.7)
		if volume == 1 and BookshelfScreen.book_for_spine(i) == selected and not current:
			# A little red arrow pointing down at the open Book.
			var tip := Vector2(r.get_center().x, r.position.y - 6.0)
			Ink.fill(self, PackedVector2Array([tip + Vector2(-10, -14), tip + Vector2(10, -14), tip]), Ink.HIT)

	func _dashed(r: Rect2, col: Color, s: int) -> void:
		var pts := _box(r)
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var n := int(a.distance_to(b) / 12.0)
			for j in n:
				if j % 2 == 0:
					Ink.stroke(self, PackedVector2Array([a.lerp(b, float(j) / n), a.lerp(b, float(j + 1) / n)]), col, 1.6, s + k * 40 + j, 0.4)

	static func _box(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
