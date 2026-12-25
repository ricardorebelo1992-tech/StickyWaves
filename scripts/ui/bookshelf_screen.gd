class_name BookshelfScreen
extends NotebookScreen
## The Bookshelf: the map of the game, drawn, not listed. A wooden shelf holds Volume 1: one
## spine per Book in its own colours, with its number, its boss standing on a patch of its paper
## and its 3 stars. Locked Books are dusty grey with a padlock; the Book you're on is pulled out
## and glows. Tap a spine to open that Book (a BookSpread). Below, the Volume 2 shelf: Books 13-24,
## padlocked until the Ink Kraken falls, then its built Books open like Volume 1's and the rest
## wait as blank spines. Once both are open, a picture button between them switches track
## (The Last Page <-> Volume 2); each track keeps its own place.

var _selected := -1 ## The Book being looked at (-1 = the one you're on).
var _selected_track := "" ## The shelf it's on (GameState.TRACK_V1 / TRACK_V2; "" = the one you're on).


func _init() -> void:
	super("The Bookshelf")
	GameState.line_changed.connect(func(_l: int) -> void: mark_dirty())
	GameState.page_started.connect(mark_dirty)
	Sketchbook.stars_changed.connect(mark_dirty)
	GameState.track_changed.connect(func(_t: String) -> void: mark_dirty())
	visibility_changed.connect(func() -> void:
		if visible:
			_selected = -1
			_selected_track = "")


## The furthest Line on a track (Volume 1's by default).
static func best_line(on_track := "") -> int:
	var t := GameState.TRACK_V1 if on_track == "" else on_track
	var here := GameState.best_line if GameState.track == t else 0
	if t == GameState.TRACK_V1:
		return maxi(maxi(Sketchbook.track_best(t), here), 1)
	return maxi(Sketchbook.track_best(t), here)


## Spines on the Volume 1 shelf: one per built Volume 1 world (the 12 Books and The Last Page).
static func shelf_size() -> int:
	var n := 0
	for w: Dictionary in Balance.data.get("worlds", []):
		if int(w.get("volume", 1)) == 1:
			n += 1
	return maxi(n, 1)


## Volume 2's built Books, in order (Book 13 first).
static func volume_2_worlds() -> Array:
	return Balance.data.get("worlds", []).filter(func(w: Dictionary) -> bool: return int(w.get("volume", 1)) == 2)


static func unlocked(book: int, on_track := "") -> bool:
	if on_track == GameState.TRACK_V2:
		return GameState.volume_2_open() and book >= 13 and book <= maxi(13, GameState.book_of(best_line(on_track))) \
			and book - 13 < volume_2_worlds().size()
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
	var track := _selected_track if _selected_track != "" else GameState.track
	var book := _selected if _selected > 0 else GameState.book_of(GameState.line)
	if _selected <= 0 and track != GameState.track:
		book = 13
	var shelf := Shelf.new()
	shelf.selected = book if track == GameState.TRACK_V1 else -1
	shelf.picked.connect(_pick.bind(GameState.TRACK_V1))
	body.add_child(shelf)
	# The open Book sits under the shelf it came from.
	var spread := BookSpread.new(book, track)
	if track == GameState.TRACK_V1:
		body.add_child(spread)
	if GameState.volume_2_open() and not Daily.active:
		var sw := PicButton.new(Vector2(0, 150), _paint_switch, "Switch")
		sw.name = "SwitchTrack"
		sw.pressed.connect(_switch)
		body.add_child(sw)
	var next := Shelf.new()
	next.volume = 2
	next.selected = book if track == GameState.TRACK_V2 else -1
	next.picked.connect(_pick.bind(GameState.TRACK_V2))
	body.add_child(next)
	# Volume 2's palette: the colours found so far, empty wells for the rest.
	if GameState.volume_2_open() and not Daily.active:
		body.add_child(FoundColours.Palette.new())
	if track == GameState.TRACK_V2:
		body.add_child(spread)


func _pick(b: int, track: String) -> void:
	Audio.play("page")
	_selected = b
	_selected_track = track
	mark_dirty()


## Over to the other track: this one keeps its place for when you come back. The page flips
## to its back (or front) first (VolumeTransition) and the switch happens at its end.
func _switch() -> void:
	var to := GameState.other_track(GameState.track)
	if to == GameState.track or not GameState.volume_2_open() or Daily.active or get_tree().root.has_node("VolumeTransitionLayer"):
		return
	Audio.play("page", 0.0)
	_selected = -1
	_selected_track = ""
	close_requested.emit()
	VolumeTransition.play_switch(self, to)


## The switch button: the two books (The Last Page and Volume 2), the one you're on lifted and
## glowing with a bookmark, a curved arrow from it to the other.
func _paint_switch(b: Button, t: float) -> void:
	var on_v2 := GameState.track == GameState.TRACK_V2
	var bw := 74.0
	var bh := 102.0
	var mid := b.size.x * 0.5
	for i in 2:
		var here := (i == 1) == on_v2
		var c := Vector2(mid + (i - 0.5) * 200.0, b.size.y * 0.5 + (0.0 if here else 8.0))
		if here:
			Ink.glow_dot(b, c, 70.0, Color("ffd84a"), 0.5 + 0.15 * sin(t * 3.0))
		var r := Rect2(c - Vector2(bw, bh) * 0.5, Vector2(bw, bh))
		if i == 0:
			VolumeChoice.draw_last_page_book(b, r, t)
		else:
			VolumeChoice.draw_volume_2_book(b, r, t)
		if here:
			# A red bookmark: you are here.
			var bx := r.end.x - 20.0
			Ink.fill(b, PackedVector2Array([Vector2(bx, r.position.y - 10), Vector2(bx + 12, r.position.y - 10),
				Vector2(bx + 12, r.position.y + 24), Vector2(bx + 6, r.position.y + 18), Vector2(bx, r.position.y + 24)]), Ink.HIT)
	# The arrow, from the book you're on over to the other one, drawing itself again and again.
	var from := Vector2(mid + (0.5 if on_v2 else -0.5) * 200.0 * 0.55, b.size.y * 0.5 - 40.0)
	var to := Vector2(mid - (0.5 if on_v2 else -0.5) * 200.0 * 0.55, b.size.y * 0.5 - 40.0)
	var f := clampf(fmod(t * 0.7, 1.3), 0.0, 1.0)
	var arc := PackedVector2Array()
	for q in 13:
		var k := q / 12.0 * f
		arc.append(from.lerp(to, k) + Vector2(0, -sin(k * PI) * 34.0))
	Ink.stroke(b, arc, Ink.PLAYER, 4.0, 960, 0.5)
	if f >= 1.0:
		var d := (to - arc[arc.size() - 2]).normalized()
		Ink.fill(b, PackedVector2Array([to + d * 10.0, to + d.orthogonal() * 9.0 - d * 6.0, to - d.orthogonal() * 9.0 - d * 6.0]), Ink.PLAYER)


## Whether the player has reached this world's first page (only then is its story readable).
## Volume 2's Books count only Lines reached on Volume 2.
static func story_reached(w: Dictionary) -> bool:
	if int(w.get("volume", 1)) == 2:
		return best_line(GameState.TRACK_V2) >= int(w.get("from_line", 1))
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

	## This shelf's track (Volume 1 and The Last Page, or Volume 2).
	func track() -> String:
		return GameState.TRACK_V2 if volume == 2 else GameState.TRACK_V1

	## The Book spine `i` stands for (Volume 2's shelf starts at Book 13).
	func book_at(i: int) -> int:
		return i + 13 if volume == 2 else i + 1

	## The world spine `i` shows ({} for Volume 2's spines not built yet).
	func world_at(i: int) -> Dictionary:
		var list: Array = BookshelfScreen.volume_2_worlds() if volume == 2 else \
			Balance.data.get("worlds", []).filter(func(w: Dictionary) -> bool: return int(w.get("volume", 1)) == 1)
		return list[i] if i < list.size() else {}

	func is_open(i: int) -> bool:
		return not world_at(i).is_empty() and BookshelfScreen.unlocked(book_at(i), track())

	## The spine of the Book you're on, if you're on this shelf's track (else -1).
	func current() -> int:
		if GameState.track != track():
			return -1
		if volume == 2:
			return clampi(GameState.book_of(GameState.line) - 13, 0, count() - 1)
		return BookshelfScreen.spine_of(GameState.book_of(GameState.line))

	func _ready() -> void:
		# Each Book's boss, tiny, on its spine (a grey shape until met; none on locked Books).
		for i in count():
			var boss_id := String(world_at(i).get("boss", ""))
			if boss_id == "" or not is_open(i):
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
		if current() < 0 or not is_visible_in_tree():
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
		var h := 200.0 + float((i * 37 + 11 + volume * 2) % 4) * 9.0
		var r := Rect2(x, BOARD - h, w, h)
		if i == current():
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
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			for i in count():
				if spine_rect(i).grow(GAP * 0.5).has_point(event.position):
					if volume == 2 and world_at(i).is_empty():
						return # a blank spine: nothing written there yet
					picked.emit(BookshelfScreen.book_for_spine(i) if volume == 1 else book_at(i))
					accept_event()
					return

	func _draw() -> void:
		_draw_case()
		var now := current()
		if now >= 0:
			# The Book you're on glows softly behind the others.
			Ink.glow(self, _box(spine_rect(now).grow(4.0)), Color("ffd84a"), 16.0, 2.0 + 0.8 * (0.5 + 0.5 * sin(_t * 3.0)))
		for i in count():
			if i == now:
				continue
			_draw_spine(i)
		if now >= 0:
			_draw_spine(now) # pulled out, in front of its neighbours
		_draw_board()
		if volume == 2 and not GameState.volume_2_open():
			# Shut until the Ink Kraken falls.
			Pics.padlock(self, Vector2(size.x * 0.5, BOARD - 110.0), 90.0, 77)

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
		if world_at(i).is_empty() or (volume == 2 and not GameState.volume_2_open()):
			# A blank spine still to be written.
			draw_rect(r, Color(Ink.PAPER, 0.55))
			_dashed(r, Color(Ink.PLAYER, 0.45), s)
			Ink.text(self, Vector2(r.get_center().x, r.position.y + 42.0), "?", 26, Color(Ink.PLAYER, 0.3))
			return
		var book := book_at(i)
		var open := is_open(i)
		var theme := BookTheme.get_theme(String(world_at(i).get("theme", "notebook")))
		var col := BookTheme.spine(theme) if open else DUSTY
		var current := i == current()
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
					Sketchbook.has_star(book, String(defs[k]["id"]), track()), ink)
			if GameState.book_of(BookshelfScreen.best_line(track())) > book:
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
		if (BookshelfScreen.book_for_spine(i) if volume == 1 else book_at(i)) == selected and not current:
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
