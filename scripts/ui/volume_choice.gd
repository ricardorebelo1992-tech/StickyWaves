class_name VolumeChoice
extends Control
## The fork at the end of Volume 1, in pictures: two books lie side by side and you tap one.
## Left, a plain white book with an endless loop drawn on it: keep going on The Last Page
## (GameState.TRACK_V1). Right, Volume 2's dark cover with ink soaking through it from inside: a
## new story (GameState.TRACK_V2). The pick isn't for good; the Bookshelf can switch any time.
## The book drawings are static so the Bookshelf's switch button reuses them.

signal picked(track: String)

var _t := 0.0
var _hover := -1
var _chosen := -1
var _chosen_t := 0.0
var _through: VolumeTransition ## The way into Volume 2, once its book is tapped.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


## Book `i` (0 = The Last Page, 1 = Volume 2), where it lies.
func book_rect(i: int) -> Rect2:
	var view := size
	var w := minf(view.x * 0.4, 300.0)
	var h := w * 1.38
	var gap := view.x * 0.06
	var x0 := view.x * 0.5 - w - gap * 0.5
	return Rect2(Vector2(x0 + i * (w + gap), view.y * 0.5 - h * 0.5 + 40.0), Vector2(w, h))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _chosen == 0 and _t - _chosen_t > 0.45:
		_chosen = -1
		picked.emit(GameState.TRACK_V1)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Mouse only: on phones a touch also arrives as a mouse click.
	if event is InputEventMouseMotion:
		_hover = -1
		for i in 2:
			if book_rect(i).has_point(event.position):
				_hover = i
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _chosen < 0 and _t > 0.4:
		for i in 2:
			if book_rect(i).grow(10.0).has_point(event.position):
				_chosen = i
				_chosen_t = _t
				Audio.play("page", 0.0)
				accept_event()
				if i == 1:
					_go_through()
				return


## Volume 2's book was tapped: the transition plays (see VolumeTransition), then the pick.
func _go_through() -> void:
	_through = VolumeTransition.new(VolumeTransition.mode_for(GameState.TRACK_V2))
	_through.name = "VolumeTransition"
	_through.from_rect = book_rect(1)
	_through.other_rect = book_rect(0)
	_through.finished.connect(func() -> void:
		_chosen = -1
		picked.emit(GameState.TRACK_V2))
	_through.done.connect(_through.queue_free)
	add_child(_through)


func _draw() -> void:
	var a := clampf(_t / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(StoryPage.COMIC_PAPER, 0.96 * a))
	ComicArt.halftone(self, Rect2(Vector2.ZERO, size), size, Color(Ink.DARK_INK, 0.05 * a))
	for i in 2:
		var r := book_rect(i)
		# Each book bobs a little, in turn, and lifts when picked.
		var lift := 6.0 * sin(_t * 2.2 + i * PI) + (10.0 if _hover == i else 0.0)
		if _chosen == i:
			lift += 40.0 * clampf((_t - _chosen_t) / 0.3, 0.0, 1.0)
		var pop := ComicArt.pop(_t, 0.15 + 0.2 * i, 0.35)
		if pop <= 0.0:
			continue
		var sz := r.size * minf(pop, 1.04)
		var at := Rect2(r.get_center() - Vector2(0, lift) - sz * 0.5, sz)
		if i == 0:
			draw_last_page_book(self, at, _t)
		else:
			draw_volume_2_book(self, at, _t)
	# A finger hops between the two: pick one.
	if _t > 1.2 and _chosen < 0:
		var which := int(_t / 1.4) % 2
		var r := book_rect(which)
		var tip := Vector2(r.get_center().x, r.end.y + 34.0 + 6.0 * sin(_t * 8.0))
		_finger(tip)


## A plain white book, fanned pages, an endless loop drawn on it in pencil.
static func draw_last_page_book(ci: CanvasItem, r: Rect2, t: float, ink := Ink.DARK_INK) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.22))
	for k in 3: # page edges
		ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 4.0 + k * 3.0, 4.0 + k * 3.0), Vector2(5, r.size.y - 8.0 - k * 6.0)), Color(0.93, 0.92, 0.88))
	BookTheme.draw_page(ci, r, BookTheme.get_theme("last_page"), maxf(0.2, r.size.y / 900.0))
	Ink.stroke(ci, _box(r), ink, 3.0, 901, 0.6)
	# The loop: a figure of eight being drawn round and round.
	var c := r.get_center() + Vector2(0, -r.size.y * 0.05)
	var rx := r.size.x * 0.3
	var pts := PackedVector2Array()
	for q in 49:
		var a := TAU * q / 48.0
		pts.append(c + Vector2(sin(a) * rx, sin(a) * cos(a) * rx * 0.7))
	Ink.stroke(ci, pts, Color(ink, 0.85), maxf(3.0, r.size.x * 0.03), 902, 0.6)
	var head := fmod(t * 0.5, 1.0) * TAU
	var pen := c + Vector2(sin(head) * rx, sin(head) * cos(head) * rx * 0.7)
	Ink.glow_dot(ci, pen, r.size.x * 0.08, Color("ffd84a"), 0.7)
	Ink.disc(ci, pen, maxf(2.5, r.size.x * 0.02), ink)
	# Faint old bosses peeking round the loop: they come back, again and again.
	for q in 3:
		var p := c + Vector2((q - 1) * rx * 0.9, r.size.y * 0.3)
		Ink.circle(ci, p, r.size.x * 0.07, Color(ink, 0.3), 2.0, 903 + q, 0.6)
		for j in 2:
			Ink.disc(ci, p + Vector2((j - 0.5) * r.size.x * 0.05, -r.size.x * 0.01), maxf(1.5, r.size.x * 0.01), Color(ink, 0.45))


## Volume 2: a dark cover with a big "2", ink soaking through it from inside and dripping off.
static func draw_volume_2_book(ci: CanvasItem, r: Rect2, t: float, ink := Ink.DARK_INK) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.25))
	for k in 3:
		ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 4.0 + k * 3.0, 4.0 + k * 3.0), Vector2(5, r.size.y - 8.0 - k * 6.0)), Color(0.9, 0.89, 0.85))
	var cover := Color("4a4b55")
	ci.draw_rect(r, cover)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * 0.12, r.size.y)), cover.darkened(0.3))
	# The number on a pale label.
	var label := Rect2(r.position + Vector2(r.size.x * 0.25, r.size.y * 0.08), Vector2(r.size.x * 0.6, r.size.y * 0.22))
	ci.draw_rect(label, Color(0.95, 0.94, 0.9))
	Ink.stroke(ci, _box(label), Ink.DARK_INK, 2.0, 911, 0.4)
	Ink.text(ci, label.get_center() + Vector2(0, label.size.y * 0.32), "2", int(label.size.y * 0.9), Ink.DARK_INK)
	# The stain spreading out of the middle of the cover, breathing.
	var c := r.position + Vector2(r.size.x * 0.55, r.size.y * 0.62)
	var grow := 0.85 + 0.15 * sin(t * 1.3)
	var stain := Color(0.07, 0.06, 0.14, 0.95)
	var blot := PackedVector2Array()
	var wet := PackedVector2Array()
	for q in 36:
		var a := TAU * q / 36.0
		var wob := 1.0 + 0.24 * sin(a * 3.0 + 1.0) + 0.12 * sin(a * 7.0 + t * 0.7) + 0.1 * Ink.rand_signed(913, q)
		var v := Vector2(cos(a), sin(a) * 0.8) * r.size.x * 0.3 * wob * grow
		blot.append(c + v)
		wet.append(c + v * 1.18)
	ci.draw_colored_polygon(wet, Color(stain, 0.35))
	ci.draw_colored_polygon(blot, stain)
	for q in 3: # drips running off the bottom edge
		var x := c.x + (q - 1) * r.size.x * 0.16
		var drip := r.size.y * (0.18 + 0.1 * fmod(t * 0.4 + q * 0.37, 1.0))
		ci.draw_line(Vector2(x, c.y + r.size.x * 0.15), Vector2(x, minf(c.y + drip + r.size.x * 0.15, r.end.y + 10.0)), stain, maxf(3.0, r.size.x * 0.035), true)
		Ink.disc(ci, Vector2(x, minf(c.y + drip + r.size.x * 0.15, r.end.y + 10.0)), maxf(3.0, r.size.x * 0.03), stain)
	# Two eyes open in the ink now and then: something is waiting on the other side.
	var blink := fmod(t + 0.4, 3.3)
	var open := 0.15 if blink < 0.15 else 1.0
	for j in 2:
		var e := c + Vector2((j - 0.5) * r.size.x * 0.2, -r.size.x * 0.03)
		Ink.glow_dot(ci, e, r.size.x * 0.07, Color(1.0, 0.45, 0.55), 0.6)
		Ink.disc(ci, e, r.size.x * 0.035 * open, Color(1.0, 0.5, 0.6))
		var sd := -1.0 if j == 0 else 1.0
		ci.draw_line(e + Vector2(-sd * r.size.x * 0.05, -r.size.x * 0.06), e + Vector2(sd * r.size.x * 0.03, -r.size.x * 0.035), Color(1.0, 0.5, 0.6), maxf(1.5, r.size.x * 0.012), true)
	Ink.stroke(ci, _box(r), ink, 3.0, 914, 0.6)


func _finger(tip: Vector2) -> void:
	# A pointing hand from below: a round fist and one finger up.
	var col := Color(1.0, 0.86, 0.72)
	Ink.disc(self, tip + Vector2(0, 46), 22.0, col)
	Ink.circle(self, tip + Vector2(0, 46), 22.0, Ink.DARK_INK, 2.5, 920, 0.6)
	var f := PackedVector2Array([tip + Vector2(-7, 30), tip + Vector2(-7, 4), tip + Vector2(0, -2), tip + Vector2(7, 4), tip + Vector2(7, 30)])
	Ink.fill(self, f, col)
	Ink.stroke(self, f, Ink.DARK_INK, 2.5, 921, 0.4)


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
