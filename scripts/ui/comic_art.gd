class_name ComicArt
extends RefCounted
## Little pencil drawings for comic-book story panels. Each one draws inside `r` (a square
## in the panel's own coordinates) and animates with `t`, the seconds since the panel arrived.

const INK_BLUE := Color(0.15, 0.2, 0.45)
const PARCHMENT := Color(0.93, 0.84, 0.62)
const GOLD := Color(0.78, 0.62, 0.25)


static func draw(ci: CanvasItem, art: String, r: Rect2, t: float, seed_v: int) -> void:
	match art:
		"inkwell_found":
			_inkwell_found(ci, r, t, seed_v)
		"unfinished":
			_unfinished(ci, r, t, seed_v)
		"lid":
			_lid(ci, r, t, seed_v)
		"soak":
			_soak(ci, r, t, seed_v)


static func _line(ci: CanvasItem, pts: Array, col: Color, w: float, seed_v: int) -> void:
	Ink.stroke(ci, PackedVector2Array(pts), col, w, seed_v, 0.6)


## A tiny stick Doodle standing at `p` (feet), `h` tall. `arm` raises the right arm (0..1).
static func doodle(ci: CanvasItem, p: Vector2, h: float, seed_v: int, arm := 0.0) -> void:
	var ink := Ink.DARK_INK
	var head := p + Vector2(0, -h * 0.82)
	Ink.circle(ci, head, h * 0.15, ink, 3.0, seed_v, 0.4)
	var neck := head + Vector2(0, h * 0.15)
	var hip := p + Vector2(0, -h * 0.38)
	_line(ci, [neck, hip], ink, 3.0, seed_v + 1)
	_line(ci, [hip, p + Vector2(-h * 0.16, 0)], ink, 3.0, seed_v + 2)
	_line(ci, [hip, p + Vector2(h * 0.16, 0)], ink, 3.0, seed_v + 3)
	var sh := neck + Vector2(0, h * 0.08)
	_line(ci, [sh, sh + Vector2(-h * 0.2, h * 0.18)], ink, 3.0, seed_v + 4)
	_line(ci, [sh, sh + Vector2(h * 0.22, lerpf(h * 0.18, -h * 0.12, arm))], ink, 3.0, seed_v + 5)
	Ink.dot(ci, head + Vector2(-h * 0.05, -h * 0.02), 2.2, ink)
	Ink.dot(ci, head + Vector2(h * 0.05, -h * 0.02), 2.2, ink)


static func _inkwell_shape(c: Vector2, s: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-0.7, 0.9) * s, c + Vector2(-0.8, 0.2) * s, c + Vector2(-0.4, -0.1) * s,
		c + Vector2(0.4, -0.1) * s, c + Vector2(0.8, 0.2) * s, c + Vector2(0.7, 0.9) * s])


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


## Panel 1: a map with a dotted trail to the X, and the pool of ink shrinking into a tipped-over inkwell.
static func _inkwell_found(ci: CanvasItem, r: Rect2, t: float, seed_v: int) -> void:
	ci.draw_rect(r, PARCHMENT)
	var c := r.get_center()
	var s := r.size.x
	# The dotted trail, drawn in as the panel arrives.
	var trail := [r.position + Vector2(0.1, 0.85) * s, r.position + Vector2(0.3, 0.6) * s, r.position + Vector2(0.2, 0.35) * s, r.position + Vector2(0.45, 0.2) * s]
	var shown := clampf(t / 1.0, 0.0, 1.0)
	for i in 3:
		var a: Vector2 = trail[i]
		var b: Vector2 = trail[i + 1]
		for k in 6:
			var f := (i * 6 + k) / 18.0
			if f <= shown:
				var p := a.lerp(b, k / 6.0)
				ci.draw_line(p, p + (b - a).normalized() * 6.0, Color(0.55, 0.3, 0.15), 3.0)
	# The X.
	var x := r.position + Vector2(0.66, 0.62) * s
	_line(ci, [x + Vector2(-16, -16), x + Vector2(16, 16)], Ink.HIT, 5.0, seed_v)
	_line(ci, [x + Vector2(16, -16), x + Vector2(-16, 16)], Ink.HIT, 5.0, seed_v + 1)
	# The pool shrinks...
	var pool := lerpf(0.42, 0.16, clampf((t - 0.3) / 1.4, 0.0, 1.0)) * s
	ci.draw_set_transform(x + Vector2(0, 10), 0.0, Vector2(1.0, 0.45))
	Ink.disc(ci, Vector2.ZERO, pool, INK_BLUE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ...into a tipped-over inkwell.
	var appear := clampf((t - 1.2) / 0.5, 0.0, 1.0)
	if appear > 0.0:
		ci.draw_set_transform(x + Vector2(-6, -10), -1.25, Vector2.ONE * appear)
		var body := _inkwell_shape(Vector2.ZERO, s * 0.12)
		Ink.fill(ci, body, Color(INK_BLUE, 0.9))
		Ink.stroke(ci, _closed(body), Ink.DARK_INK, 3.0, seed_v + 3, 0.5)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The Kraken's last tentacle sinking out of sight.
	var sink := clampf(t / 1.2, 0.0, 1.0)
	if sink < 1.0:
		var base := x + Vector2(22, 4)
		var tip := base + Vector2(14, -60 * (1.0 - sink))
		_line(ci, [base, base.lerp(tip, 0.5) + Vector2(-10, 0), tip], INK_BLUE.darkened(0.2), 7.0 * (1.0 - sink) + 1.0, seed_v + 4)


## Panel 2: half-finished doodles, and drips of ink finishing them into Scribbles.
static func _unfinished(ci: CanvasItem, r: Rect2, t: float, seed_v: int) -> void:
	ci.draw_rect(r, Ink.PAPER)
	var s := r.size.x
	var dashed := Color(Ink.DARK_INK, 0.35)
	# A face with only half its outline, and a stick figure with no legs.
	var face := r.position + Vector2(0.3, 0.32) * s
	Ink.arc(ci, face, s * 0.16, PI * 0.5, PI * 1.5, 12, Ink.DARK_INK, 3.0)
	Ink.dot(ci, face + Vector2(-8, -4), 3.0, Ink.DARK_INK)
	var fig := r.position + Vector2(0.7, 0.6) * s
	_line(ci, [fig + Vector2(0, -60), fig + Vector2(0, -10)], Ink.DARK_INK, 3.0, seed_v)
	Ink.circle(ci, fig + Vector2(0, -74), 13.0, Ink.DARK_INK, 3.0, seed_v + 1, 0.4)
	_line(ci, [fig + Vector2(0, -10), fig + Vector2(-14, 18)], dashed, 2.0, seed_v + 2)
	_line(ci, [fig + Vector2(0, -10), fig + Vector2(14, 18)], dashed, 2.0, seed_v + 3)
	# Ink drips down and finishes them: the face gets its other half (with angry teeth)...
	var drip := clampf((t - 0.5) / 1.2, 0.0, 1.0)
	if drip > 0.0:
		Ink.arc(ci, face, s * 0.16, PI * 1.5, PI * 1.5 + PI * drip, 12, INK_BLUE, 3.5)
	if drip >= 1.0:
		Ink.dot(ci, face + Vector2(8, -4), 3.0, INK_BLUE)
		_line(ci, [face + Vector2(-12, 12), face + Vector2(-6, 6), face + Vector2(0, 12), face + Vector2(6, 6), face + Vector2(12, 12)], INK_BLUE, 2.5, seed_v + 5)
	# ...and the figure gets wobbly ink legs.
	if drip > 0.0:
		_line(ci, [fig + Vector2(0, -10), fig + Vector2(-16 * drip, 20 * drip)], INK_BLUE, 3.5, seed_v + 6)
		_line(ci, [fig + Vector2(0, -10), fig + Vector2(18 * drip, 20 * drip)], INK_BLUE, 3.5, seed_v + 7)
	# Falling drops from the top edge.
	for k in 3:
		var y := fposmod(t * 140.0 + k * 60.0, s * 0.9)
		Ink.disc(ci, r.position + Vector2(s * (0.2 + 0.3 * k), y), 4.0, INK_BLUE)


## Panel 3: the Doodle stands the inkwell up and screws the lid on.
static func _lid(ci: CanvasItem, r: Rect2, t: float, seed_v: int) -> void:
	ci.draw_rect(r, Ink.PAPER)
	var s := r.size.x
	var c := r.position + Vector2(0.38, 0.6) * s
	var body := _inkwell_shape(c, s * 0.2)
	Ink.fill(ci, body, Color(INK_BLUE, 0.9))
	Ink.stroke(ci, _closed(body), Ink.DARK_INK, 3.5, seed_v, 0.6)
	var lid := clampf((t - 0.4) / 1.0, 0.0, 1.0)
	var lift := (1.0 - lid) * 40.0
	var twist := sin(t * 9.0) * 0.12 * (1.0 - lid)
	ci.draw_set_transform(c + Vector2(0, -s * 0.06 - lift), twist, Vector2.ONE)
	var cap := PackedVector2Array([Vector2(-24, 0), Vector2(-24, -22), Vector2(24, -22), Vector2(24, 0)])
	Ink.fill(ci, cap, GOLD)
	Ink.stroke(ci, _closed(cap), Ink.DARK_INK, 3.0, seed_v + 1, 0.4)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The Doodle reaching up to turn it, and the little "turn" marks.
	doodle(ci, r.position + Vector2(0.8, 0.92) * s, s * 0.55, seed_v + 3, 1.0)
	if lid < 1.0:
		Ink.arc(ci, c + Vector2(0, -s * 0.06 - lift - 30), 30.0, PI * 1.1, PI * 1.9, 8, Ink.DARK_INK, 2.0)
	else:
		# Done: a little shine and "click".
		var p := c + Vector2(36, -s * 0.2)
		for k in 3:
			var ang := -0.6 + k * 0.6
			_line(ci, [p + Vector2.from_angle(ang) * 8, p + Vector2.from_angle(ang) * 20], Ink.DARK_INK, 2.5, seed_v + 10 + k)


## Panel 4: the ink soaks through the notebook's cover, and other notebooks wake up.
static func _soak(ci: CanvasItem, r: Rect2, t: float, seed_v: int) -> void:
	ci.draw_rect(r, Color(0.22, 0.24, 0.32))
	var s := r.size.x
	# The notebook's cover, a stain spreading on it.
	var cover := Rect2(r.position + Vector2(0.08, 0.12) * s, Vector2(0.48, 0.66) * s)
	ci.draw_rect(cover, Color(0.55, 0.25, 0.22))
	ci.draw_rect(Rect2(cover.position + Vector2(cover.size.x * 0.15, cover.size.y * 0.12), Vector2(cover.size.x * 0.7, 22)), Color(0.95, 0.92, 0.85))
	var stain := clampf(t / 2.0, 0.0, 1.0)
	Ink.disc(ci, cover.position + cover.size * Vector2(0.6, 0.7), s * 0.2 * stain, Color(INK_BLUE, 0.85))
	# Other notebooks in the dark, their eyes opening one by one.
	for k in 3:
		var nb := Rect2(r.position + Vector2(0.62 + 0.0 * k, 0.1 + 0.28 * k) * s, Vector2(0.3, 0.22) * s)
		ci.draw_rect(nb, [Color(0.3, 0.45, 0.6), Color(0.45, 0.55, 0.3), Color(0.6, 0.45, 0.25)][k])
		var open := clampf((t - 0.8 - k * 0.5) / 0.3, 0.0, 1.0)
		if open > 0.0:
			var e := nb.get_center()
			ci.draw_set_transform(e, 0.0, Vector2(1.0, open))
			Ink.disc(ci, Vector2(-10, 0), 5.0, Color(1.0, 0.9, 0.3))
			Ink.disc(ci, Vector2(10, 0), 5.0, Color(1.0, 0.9, 0.3))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
