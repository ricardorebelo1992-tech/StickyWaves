class_name Pics
extends RefCounted
## Little pencil pictures that say things without words: pencil shavings, a sharpener, a TV
## with a play button (an optional ad), a tick, a chest, a moon, a paper price tag, a padlock,
## paint blobs, a gift box, a coffee cup... Shared by the welcome-back note, the daily chest
## and the Bookshop. Everything is drawn in dark ink on cream paper, so it reads on any page.

const CREAM := Color("f7f1e3")
const WOOD := Color("e9c48f")
const PAINT := Color("e8b33a") ## The yellow paint on a pencil (a shaving's frilly edge).
const GOLD := Color("f2c12e")
const TAG := Color("fbf3d6")
const GREEN := Color("2f9e57")


static func _pts(c: Vector2, s: float, list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in list:
		out.append(c + p * s)
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


## A rough paper rectangle: filled, outlined in pencil.
static func paper(ci: CanvasItem, r: Rect2, fill_col: Color, ink: Color, seed_v: int, width := 3.0) -> void:
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	Ink.fill(ci, p, fill_col)
	Ink.stroke(ci, _closed(p), ink, width, seed_v, 0.9)


## One curly pencil shaving (a frilly fan of wood with a painted edge), about `s` px across.
static func shaving(ci: CanvasItem, c: Vector2, s: float, rot: float, seed_v: int, ink := Ink.DARK_INK) -> void:
	var fan := PackedVector2Array([c])
	var edge := PackedVector2Array()
	var n := 9
	for i in n + 1:
		var a := rot - 1.5 + 3.0 * i / n
		var r := s * (0.5 + (0.06 if i % 2 == 0 else 0.0))
		var p := c + Vector2.from_angle(a) * r
		fan.append(p)
		edge.append(p)
	Ink.fill(ci, fan, WOOD)
	Ink.stroke(ci, edge, PAINT, maxf(2.0, s * 0.14), seed_v, 0.4)
	Ink.stroke(ci, edge, ink, maxf(1.5, s * 0.05), seed_v + 1, 0.4)
	Ink.stroke(ci, PackedVector2Array([edge[0], c, edge[edge.size() - 1]]), ink, maxf(1.5, s * 0.05), seed_v + 2, 0.4)
	# The grain: two little lines from the point.
	for k in 2:
		var a := rot - 0.5 + k * 1.0
		Ink.stroke(ci, PackedVector2Array([c, c + Vector2.from_angle(a) * s * 0.35]), Color(ink, 0.4), 1.4, seed_v + 3 + k, 0.2)


## A heap of shavings: `count` of them piled into a mound `w` px wide on the ground at `base`.
static func pile(ci: CanvasItem, base: Vector2, w: float, count: int, seed_v: int) -> void:
	var h := w * 0.42
	for i in count:
		var u := Ink.rand_signed(91, i)
		var v := Ink.rand01(92, i)
		# Fill the mound from the bottom up, so the heap rises as it grows.
		var row := float(i) / maxf(1.0, float(count))
		var x := u * w * 0.5 * (1.0 - row * 0.65)
		var y := -h * row * (0.85 + 0.15 * v) + 4.0
		shaving(ci, base + Vector2(x, y), w * 0.2, Ink.rand01(93, i) * TAU, seed_v + i)


## A little desk sharpener (a metal block with a hole and a blade screw).
static func sharpener(ci: CanvasItem, c: Vector2, s: float, seed_v: int, ink := Ink.DARK_INK) -> void:
	var body := _pts(c, s, [Vector2(-0.6, -0.45), Vector2(0.6, -0.45), Vector2(0.55, 0.45), Vector2(-0.55, 0.45)])
	Ink.fill(ci, body, Color("c9ccd6"))
	Ink.stroke(ci, _closed(body), ink, 3.0, seed_v, 0.6)
	Ink.stroke(ci, _pts(c, s, [Vector2(-0.6, -0.15), Vector2(0.6, -0.15)]), Color(ink, 0.35), 2.0, seed_v + 1, 0.4)
	Ink.disc(ci, c + Vector2(-0.25, 0.12) * s, s * 0.16, Color("3a3f52"))
	Ink.circle(ci, c + Vector2(-0.25, 0.12) * s, s * 0.17, ink, 2.0, seed_v + 2, 0.5)
	Ink.circle(ci, c + Vector2(0.3, 0.12) * s, s * 0.08, ink, 2.0, seed_v + 3, 0.4)


## A pencil from `a` (its end) to `b` (its point).
static func pencil(ci: CanvasItem, a: Vector2, b: Vector2, seed_v: int, ink := Ink.DARK_INK, w := 14.0) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var cone := b - d * w * 1.5
	var body := PackedVector2Array([a + n * w * 0.5, cone + n * w * 0.5, cone - n * w * 0.5, a - n * w * 0.5])
	Ink.fill(ci, body, PAINT)
	Ink.fill(ci, PackedVector2Array([cone + n * w * 0.5, b, cone - n * w * 0.5]), WOOD)
	Ink.fill(ci, PackedVector2Array([b - d * w * 0.5 + n * w * 0.17, b, b - d * w * 0.5 - n * w * 0.17]), ink)
	Ink.fill(ci, PackedVector2Array([a + n * w * 0.5, a + n * w * 0.5 - d * w * 0.6, a - n * w * 0.5 - d * w * 0.6, a - n * w * 0.5]), Color("ef8f9a"))
	Ink.stroke(ci, _closed(PackedVector2Array([a + n * w * 0.5 - d * w * 0.6, cone + n * w * 0.5, b, cone - n * w * 0.5, a - n * w * 0.5 - d * w * 0.6])), ink, 2.4, seed_v, 0.5)


## A little TV with a play triangle (an optional ad). `crossed`: struck through in red.
static func tv(ci: CanvasItem, c: Vector2, s: float, seed_v: int, crossed := false, ink := Ink.DARK_INK) -> void:
	var body := _pts(c, s, [Vector2(-0.75, -0.5), Vector2(0.75, -0.5), Vector2(0.75, 0.5), Vector2(-0.75, 0.5)])
	Ink.fill(ci, body, Color("d8cdb2"))
	var screen := _pts(c, s, [Vector2(-0.6, -0.36), Vector2(0.45, -0.36), Vector2(0.45, 0.36), Vector2(-0.6, 0.36)])
	Ink.fill(ci, screen, Color("bfe0f0"))
	Ink.stroke(ci, _closed(body), ink, maxf(2.0, s * 0.08), seed_v, 0.5)
	Ink.stroke(ci, _closed(screen), ink, maxf(1.5, s * 0.05), seed_v + 1, 0.4)
	Ink.disc(ci, c + Vector2(0.6, -0.15) * s, s * 0.07, ink)
	Ink.disc(ci, c + Vector2(0.6, 0.15) * s, s * 0.07, ink)
	# Antennas.
	Ink.stroke(ci, _pts(c, s, [Vector2(-0.3, -0.95), Vector2(0, -0.5), Vector2(0.3, -0.95)]), ink, maxf(1.5, s * 0.06), seed_v + 2, 0.4)
	# Play.
	var play := _pts(c, s, [Vector2(-0.28, -0.22), Vector2(0.22, 0.0), Vector2(-0.28, 0.22)])
	Ink.fill(ci, play, Ink.HIT if not crossed else Color(ink, 0.35))
	if crossed:
		Ink.stroke(ci, _pts(c, s, [Vector2(-0.95, -0.8), Vector2(0.95, 0.75)]), Ink.HIT, maxf(3.0, s * 0.12), seed_v + 3, 0.6)


## A tick, drawn on with `reveal`.
static func tick(ci: CanvasItem, c: Vector2, s: float, col: Color, seed_v: int, reveal := 1.0, w := 0.0) -> void:
	Ink.stroke(ci, _pts(c, s, [Vector2(-0.5, 0.0), Vector2(-0.15, 0.4), Vector2(0.55, -0.45)]), col,
		w if w > 0.0 else maxf(3.0, s * 0.16), seed_v, 0.5, reveal)


## A round green ink stamp with a tick in it ("owned", "done").
static func tick_stamp(ci: CanvasItem, c: Vector2, r: float, seed_v: int) -> void:
	Ink.disc(ci, c, r, Color(GREEN, 0.16))
	Ink.circle(ci, c, r, GREEN, maxf(2.5, r * 0.12), seed_v, r * 0.04)
	tick(ci, c, r * 1.15, GREEN, seed_v + 1)


## A rubber stamp: `text` in a box, tilted, in `col`.
static func stamp(ci: CanvasItem, c: Vector2, text: String, size: int, col: Color, rot: float, seed_v: int) -> void:
	var w := Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.7
	var h := size * 1.25
	ci.draw_set_transform(c, rot, Vector2.ONE)
	var r := Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	Ink.fill(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Color(col, 0.1))
	Ink.stroke(ci, _closed(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])), col, 3.0, seed_v, 0.8)
	Ink.text(ci, Vector2(0, size * 0.36), text, size, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A paper price tag on a string, with `text` on it, hanging from `top`.
static func price_tag(ci: CanvasItem, top: Vector2, text: String, size: int, seed_v: int, rot := -0.12) -> void:
	var w := Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 1.3
	var h := size * 1.35
	ci.draw_set_transform(top, rot, Vector2.ONE)
	var tip := h * 0.5
	var shape := PackedVector2Array([Vector2(-w * 0.5 + tip, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h),
		Vector2(-w * 0.5 + tip, h), Vector2(-w * 0.5, h * 0.5)])
	Ink.fill(ci, shape, TAG)
	Ink.stroke(ci, _closed(shape), Ink.DARK_INK, 2.6, seed_v, 0.6)
	var hole := Vector2(-w * 0.5 + tip * 0.85, h * 0.5)
	Ink.circle(ci, hole, size * 0.13, Ink.DARK_INK, 2.0, seed_v + 1, 0.3)
	# The string, curling off to the left.
	Ink.stroke(ci, PackedVector2Array([hole, hole + Vector2(-size * 0.5, -size * 0.45), hole + Vector2(-size * 0.7, -size * 0.95)]),
		Color(Ink.DARK_INK, 0.7), 1.8, seed_v + 2, 0.8)
	Ink.text(ci, Vector2(tip * 0.4, h * 0.5 + size * 0.36), text, size, Ink.DARK_INK)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A padlock.
static func padlock(ci: CanvasItem, c: Vector2, s: float, seed_v: int, ink := Ink.DARK_INK) -> void:
	var shackle := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		shackle.append(c + Vector2(cos(a) * 0.3, -0.1 + sin(a) * 0.42) * s)
	Ink.stroke(ci, shackle, ink, maxf(3.0, s * 0.12), seed_v, 0.4)
	var body := _pts(c, s, [Vector2(-0.45, -0.1), Vector2(0.45, -0.1), Vector2(0.45, 0.55), Vector2(-0.45, 0.55)])
	Ink.fill(ci, body, GOLD)
	Ink.stroke(ci, _closed(body), ink, maxf(2.5, s * 0.08), seed_v + 1, 0.5)
	Ink.disc(ci, c + Vector2(0, 0.17) * s, s * 0.08, ink)
	Ink.stroke(ci, _pts(c, s, [Vector2(0, 0.2), Vector2(0, 0.38)]), ink, maxf(2.0, s * 0.07), seed_v + 2, 0.2)


## A splat of paint (an ink colour), radius `r`.
static func blob(ci: CanvasItem, c: Vector2, r: float, col: Color, seed_v: int, ink := Ink.DARK_INK) -> void:
	var pts := PackedVector2Array([c])
	var outline := PackedVector2Array()
	var n := 16
	for i in n + 1:
		var a := TAU * i / n
		var rr := r * (0.86 + 0.2 * Ink.rand01(seed_v, i % n))
		var p := c + Vector2.from_angle(a) * rr
		pts.append(p)
		outline.append(p)
	Ink.fill(ci, pts, col)
	Ink.line(ci, outline, Color(ink, 0.55), 2.0)
	# Two drops flicked off it, and a shine.
	Ink.disc(ci, c + Vector2(r * 1.05, -r * 0.6), r * 0.14, col)
	Ink.disc(ci, c + Vector2(-r * 0.9, r * 0.85), r * 0.1, col)
	Ink.disc(ci, c + Vector2(-r * 0.32, -r * 0.35), r * 0.16, Color(1, 1, 1, 0.55))


## A treasure chest. `lid` 0 = shut, 1 = flung open. `grey`: faded out.
static func chest(ci: CanvasItem, c: Vector2, s: float, lid: float, seed_v: int, grey := false) -> void:
	var ink := Color(Ink.DARK_INK, 0.45) if grey else Ink.DARK_INK
	var wood := Color("b9a58d") if grey else Color("c47a3a")
	var band := Color("c8c4bb") if grey else GOLD
	var w := maxf(3.0, s * 0.05)
	var k := clampf(lid, 0.0, 1.0)
	var open := k >= 0.5
	if open:
		# The lid flung back: it stands up behind the box, its inside showing.
		var back := _pts(c, s, [Vector2(-0.96, -0.15), Vector2(-0.88, -0.78), Vector2(0.88, -0.78), Vector2(0.96, -0.15)])
		var round_top := PackedVector2Array([back[0], back[1]])
		for i in 9:
			var t := PI + PI * i / 8.0
			round_top.append(c + Vector2(cos(t) * 0.88, -0.78 + sin(t) * 0.16) * s)
		round_top.append(back[2])
		round_top.append(back[3])
		Ink.fill(ci, round_top, wood.darkened(0.25))
		for x: float in [-0.65, 0.65]:
			Ink.fill(ci, _pts(c, s, [Vector2(x - 0.09, -0.15), Vector2(x - 0.08, -0.85), Vector2(x + 0.08, -0.85), Vector2(x + 0.09, -0.15)]), band.darkened(0.15))
		Ink.stroke(ci, _closed(round_top), ink, w, seed_v + 1, 0.8)
		# The dark inside, with a glint of what's in there.
		Ink.fill(ci, _pts(c, s, [Vector2(-0.96, -0.15), Vector2(0.96, -0.15), Vector2(0.9, 0.05), Vector2(-0.9, 0.05)]), Color("3a2412"))
	var box := _pts(c, s, [Vector2(-1, -0.15), Vector2(1, -0.15), Vector2(0.95, 0.7), Vector2(-0.95, 0.7)])
	if open:
		box = _pts(c, s, [Vector2(-1, 0.02), Vector2(1, 0.02), Vector2(0.95, 0.7), Vector2(-0.95, 0.7)])
	Ink.fill(ci, box, wood)
	var top_y := 0.02 if open else -0.15
	for x: float in [-0.7, 0.7]:
		Ink.fill(ci, _pts(c, s, [Vector2(x - 0.1, top_y), Vector2(x + 0.1, top_y), Vector2(x + 0.1, 0.7), Vector2(x - 0.1, 0.7)]), band)
	if open:
		var rim := _pts(c, s, [Vector2(-0.96, -0.15), Vector2(0.96, -0.15), Vector2(1, 0.02), Vector2(0.95, 0.7), Vector2(-0.95, 0.7), Vector2(-1, 0.02)])
		Ink.stroke(ci, _closed(rim), ink, w, seed_v, 0.8)
		Ink.stroke(ci, _pts(c, s, [Vector2(-1, 0.02), Vector2(1, 0.02)]), ink, w * 0.8, seed_v + 5, 0.6)
		return
	Ink.stroke(ci, _closed(box), ink, w, seed_v, 0.8)
	# The lid, shut: a dome, lifting a little as it starts to pop.
	var lift := k * 2.0 * s * 0.25
	var lp := PackedVector2Array()
	for i in 13:
		var t := PI + PI * i / 12.0
		lp.append(c + Vector2(cos(t), -0.15 + sin(t) * 0.5) * s + Vector2(0, -lift))
	Ink.fill(ci, lp, wood)
	for x: float in [-0.7, 0.7]:
		var top := -0.15 - 0.5 * sqrt(maxf(0.0, 1.0 - x * x)) * 0.98
		Ink.fill(ci, _pts(c + Vector2(0, -lift), s, [Vector2(x - 0.1, top - 0.02), Vector2(x + 0.1, top + 0.03), Vector2(x + 0.1, -0.15), Vector2(x - 0.1, -0.15)]), band)
	Ink.stroke(ci, _closed(lp), ink, w, seed_v + 1, 0.8)
	# The lock plate on the front.
	var lock := c + Vector2(0, -0.08) * s
	var plate := _pts(lock, s, [Vector2(-0.14, -0.12), Vector2(0.14, -0.12), Vector2(0.14, 0.16), Vector2(-0.14, 0.16)])
	Ink.fill(ci, plate, band)
	Ink.stroke(ci, _closed(plate), ink, 2.5, seed_v + 2, 0.4)
	Ink.disc(ci, lock + Vector2(0, 0.03) * s, s * 0.04, ink)


## A crescent moon (come back tomorrow).
static func moon(ci: CanvasItem, c: Vector2, r: float, seed_v: int, col := Color("f3d36b")) -> void:
	var outer := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var a := PI * 0.5 + PI * i / n
		outer.append(c + Vector2.from_angle(a) * r)
	for i in n + 1:
		var a := PI * 1.5 - PI * i / n
		outer.append(c + Vector2(r * 0.35, 0) + Vector2(cos(a) * r * 0.62, sin(a) * r * 0.95))
	for i in n:
		# Fill as thin quads between the two arcs (the crescent isn't convex).
		Ink.fill(ci, PackedVector2Array([outer[i], outer[i + 1], outer[2 * n + 1 - i - 1], outer[2 * n + 1 - i]]), col)
	Ink.stroke(ci, _closed(outer), Ink.DARK_INK, maxf(2.0, r * 0.1), seed_v, 0.5)
	Ink.text(ci, c + Vector2(r * 1.0, -r * 0.55), "z", int(r * 0.9), Ink.DARK_INK)


## A gift box with a bow. `open` lifts the lid off.
static func gift(ci: CanvasItem, c: Vector2, s: float, seed_v: int, open := 0.0) -> void:
	var ink := Ink.DARK_INK
	var paper_col := Color("e46a7a")
	var ribbon := GOLD
	var box := _pts(c, s, [Vector2(-0.8, -0.1), Vector2(0.8, -0.1), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
	Ink.fill(ci, box, paper_col)
	Ink.fill(ci, _pts(c, s, [Vector2(-0.12, -0.1), Vector2(0.12, -0.1), Vector2(0.12, 0.8), Vector2(-0.12, 0.8)]), ribbon)
	Ink.stroke(ci, _closed(box), ink, maxf(3.0, s * 0.04), seed_v, 0.7)
	var up := Vector2(open * s * 0.15, -open * s * 0.45)
	var tilt := open * 0.3
	ci.draw_set_transform(c + Vector2(0, -0.1 * s) + up, tilt, Vector2.ONE)
	var lid := PackedVector2Array([Vector2(-0.9, -0.28) * s, Vector2(0.9, -0.28) * s, Vector2(0.9 * s, 0.0), Vector2(-0.9 * s, 0.0)])
	Ink.fill(ci, lid, paper_col.darkened(0.08))
	Ink.fill(ci, PackedVector2Array([Vector2(-0.12, -0.28) * s, Vector2(0.12, -0.28) * s, Vector2(0.12 * s, 0), Vector2(-0.12 * s, 0)]), ribbon)
	Ink.stroke(ci, _closed(lid), ink, maxf(3.0, s * 0.04), seed_v + 1, 0.7)
	# The bow: two loops.
	for side: float in [-1.0, 1.0]:
		var loop := PackedVector2Array([Vector2(0, -0.28 * s), Vector2(side * 0.42 * s, -0.6 * s), Vector2(side * 0.5 * s, -0.32 * s), Vector2(0, -0.28 * s)])
		Ink.fill(ci, loop, ribbon)
		Ink.stroke(ci, loop, ink, 2.5, seed_v + 2 + int(side), 0.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A little gold crown.
static func crown(ci: CanvasItem, c: Vector2, s: float, seed_v: int) -> void:
	var p := _pts(c, s, [Vector2(-0.5, 0.3), Vector2(-0.55, -0.3), Vector2(-0.25, 0.0), Vector2(0, -0.42),
		Vector2(0.25, 0.0), Vector2(0.55, -0.3), Vector2(0.5, 0.3)])
	Ink.fill(ci, PackedVector2Array([p[0], p[1], p[2], p[3], p[4], p[5], p[6]]), GOLD)
	Ink.fill(ci, PackedVector2Array([p[0], p[2], p[4], p[6]]), GOLD)
	Ink.stroke(ci, _closed(p), Ink.DARK_INK, maxf(2.0, s * 0.07), seed_v, 0.4)
	Ink.disc(ci, c + Vector2(0, 0.12) * s, s * 0.07, Ink.HIT)


## A heart.
static func heart(ci: CanvasItem, c: Vector2, s: float, col: Color, seed_v: int) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var t := TAU * i / 24.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * s / 32.0)
	var fan := PackedVector2Array([c + Vector2(0, s * 0.05)])
	fan.append_array(pts)
	Ink.fill(ci, fan, col)
	Ink.line(ci, Ink.wobble_path(pts, seed_v, 0.6), Ink.DARK_INK, maxf(2.0, s * 0.06))


## A coffee cup with steam curling up (`t` moves the steam).
static func coffee(ci: CanvasItem, c: Vector2, s: float, seed_v: int, t: float) -> void:
	var ink := Ink.DARK_INK
	var cup := _pts(c, s, [Vector2(-0.55, -0.3), Vector2(0.55, -0.3), Vector2(0.42, 0.55), Vector2(-0.42, 0.55)])
	Ink.fill(ci, cup, Color.WHITE)
	Ink.fill(ci, _pts(c, s, [Vector2(-0.52, -0.3), Vector2(0.52, -0.3), Vector2(0.5, -0.18), Vector2(-0.5, -0.18)]), Color("6b4226"))
	Ink.stroke(ci, _closed(cup), ink, maxf(3.0, s * 0.06), seed_v, 0.6)
	var handle := PackedVector2Array()
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		handle.append(c + Vector2(0.5 + cos(a) * 0.25, 0.05 + sin(a) * 0.22) * s)
	Ink.stroke(ci, handle, ink, maxf(3.0, s * 0.06), seed_v + 1, 0.4)
	Ink.stroke(ci, _pts(c, s, [Vector2(-0.8, 0.6), Vector2(0.8, 0.6)]), ink, maxf(3.0, s * 0.05), seed_v + 2, 0.5)
	heart(ci, c + Vector2(0, 0.15) * s, s * 0.32, Ink.HIT, seed_v + 3)
	for k in 3:
		var steam := PackedVector2Array()
		var x0 := (-0.25 + k * 0.25) * s
		for i in 7:
			var y := -0.4 * s - i * s * 0.1
			steam.append(c + Vector2(x0 + sin(t * 3.0 + i * 0.9 + k) * s * 0.07, y))
		Ink.line(ci, steam, Color(ink, 0.35), 2.0)


## The blue of an Ink drop: deep on a light page, brighter on a dark one so it still shows.
static func ink_blue() -> Color:
	return Color("6f8df5") if Ink.PLAYER.get_luminance() > 0.5 else Color("2b3a8c")


## A drop of Ink (the Sketchbook currency), about `s` px tall, tip up.
static func ink_drop(ci: CanvasItem, c: Vector2, s: float, seed_v: int, col := Color.TRANSPARENT) -> void:
	if col.a <= 0.0:
		col = ink_blue()
	var pts := PackedVector2Array()
	for i in 21:
		var t := TAU * i / 20.0
		# A circle pulled up into a point at the top.
		var p := Vector2(sin(t), -cos(t))
		var pull := pow(maxf(0.0, -p.y), 2.5)
		pts.append(c + Vector2(p.x * (1.0 - 0.75 * pull) * 0.34, 0.14 + p.y * (0.36 + 0.26 * pull)) * s)
	var fan := PackedVector2Array([c + Vector2(0, s * 0.16)])
	fan.append_array(pts)
	Ink.fill(ci, fan, col)
	Ink.line(ci, Ink.wobble_path(pts, seed_v, 0.5), Ink.DARK_INK, maxf(1.6, s * 0.06))
	Ink.disc(ci, c + Vector2(-s * 0.12, s * 0.12), s * 0.07, Color(1, 1, 1, 0.6))


## A big "+1,234" with a shaving beside it.
static func amount(ci: CanvasItem, c: Vector2, value: int, size: int, seed_v: int, col := Ink.DARK_INK) -> void:
	var text := "+" + group(value)
	var w := Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var icon := size * 0.75
	var x0 := c.x - (w + icon + 10.0) * 0.5
	ci.draw_string(Ink.FONT, Vector2(x0, c.y + size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	shaving(ci, Vector2(x0 + w + 10.0 + icon * 0.4, c.y + size * 0.05), icon, -PI * 0.5, seed_v)


## 12345 -> "12,345".
static func group(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


## Styles `b` as a chunky paper button in `fill` with a dark ink border (any page theme).
static func style_button(b: Button, fill: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		if state == "hover":
			sb.bg_color = fill.lightened(0.12)
		elif state == "pressed":
			sb.bg_color = fill.darkened(0.12)
		elif state == "disabled":
			sb.bg_color = fill.lerp(Color("d9d4c8"), 0.6)
		elif state == "focus":
			sb = StyleBoxFlat.new()
			sb.draw_center = false
		sb.border_color = Color(Ink.DARK_INK, 0.45 if state == "disabled" else 1.0)
		sb.set_border_width_all(3 if state != "focus" else 0)
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Ink.DARK_INK)
	b.add_theme_color_override("font_disabled_color", Color(Ink.DARK_INK, 0.45))
	b.focus_mode = Control.FOCUS_NONE
