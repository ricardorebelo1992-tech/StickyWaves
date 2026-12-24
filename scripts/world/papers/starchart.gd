extends RefCounted
## The Star Chart: deep navy paper with a faint coordinate grid, scattered stars, a few
## constellations joined dot-to-dot, dashed orbit circles round a little sun, and a ringed
## planet sketched in a corner.

const GOLD := Color("ffd86b")
const PALE := Color("dfe6ff")


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("141b3a"))
	ci.draw_rect(r, base)
	# A soft lighter band across the middle, like the Milky Way.
	for k in 6:
		var y := r.position.y + r.size.y * (0.28 + 0.05 * k)
		ci.draw_rect(Rect2(Vector2(r.position.x, y), Vector2(r.size.x, r.size.y * 0.06)), Color(0.55, 0.6, 1.0, 0.012 * (3 - absf(k - 2.5))))
	# The coordinate grid: thin curved lines of a star chart.
	var grid := BookTheme.color(theme, "rule", Color(0.62, 0.7, 1.0, 0.08))
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 1.3)
	for k in range(1, 7):
		var rad := r.size.y * (0.35 + 0.16 * k)
		ci.draw_arc(c, rad, -PI * 0.92, -PI * 0.08, 48, grid, 1.0)
	for k in 7:
		var a := lerpf(-PI * 0.8, -PI * 0.2, k / 6.0)
		ci.draw_line(c + Vector2.from_angle(a) * r.size.y * 0.4, c + Vector2.from_angle(a) * r.size.y * 1.5, grid, 1.0)
	# Stars everywhere, a few bigger and twinkly.
	var n := int(140 * clampf(r.size.x * r.size.y / (720.0 * 1280.0), 0.2, 2.0))
	for i in n:
		var p := r.position + Vector2(Ink.rand01(31, i), Ink.rand01(37, i)) * r.size
		var big := Ink.rand01(41, i)
		var a := 0.25 + 0.5 * Ink.rand01(43, i)
		if big > 0.93:
			Ink.glow_dot(ci, p, 7.0 * scale, PALE, 0.25)
			_spark(ci, p, 4.5 * maxf(scale, 0.6), Color(1, 1, 0.9, 0.8))
		else:
			ci.draw_rect(Rect2(p, Vector2.ONE * maxf(1.0, 2.0 * scale * (0.5 + big))), Color(1, 1, 1, a))
	if r.size.y < 600.0:
		return # A Bookshelf thumbnail: just the stars.
	# Three constellations, dot-to-dot.
	_constellation(ci, r, scale, Vector2(0.14, 0.16), [Vector2(0, 0), Vector2(40, 18), Vector2(78, 8), Vector2(108, 34), Vector2(96, 72), Vector2(60, 64)], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 2]])
	_constellation(ci, r, scale, Vector2(0.7, 0.1), [Vector2(0, 30), Vector2(30, 0), Vector2(62, 24), Vector2(94, 6), Vector2(126, 30)], [[0, 1], [1, 2], [2, 3], [3, 4]])
	_constellation(ci, r, scale, Vector2(0.62, 0.78), [Vector2(0, 0), Vector2(24, 34), Vector2(60, 40), Vector2(90, 20), Vector2(70, -14)], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 0]])
	# A little sun with dashed orbits and two planets on them.
	var sun := r.position + Vector2(r.size.x * 0.84, r.size.y * 0.52)
	Ink.glow_dot(ci, sun, 30.0 * scale, GOLD, 0.35)
	Ink.disc(ci, sun, 9.0 * scale, Color(GOLD, 0.8))
	for k in 3:
		var rad := (46.0 + 34.0 * k) * scale
		var segs := 28 + k * 8
		for i in segs:
			if i % 2 == 0:
				ci.draw_arc(sun, rad, TAU * i / segs, TAU * (i + 1) / segs, 3, Color(PALE, 0.22), 1.2 * maxf(scale, 0.6))
		if k > 0:
			var pp := sun + Vector2.from_angle(2.2 + k * 1.9) * rad
			Ink.disc(ci, pp, (5.0 + 2.0 * k) * scale, Color(["9fd8ff", "ff9a7a", "c9b6ff"][k], 0.6))
	# A ringed planet down in the lower left.
	var pl := r.position + Vector2(r.size.x * 0.16, r.size.y * 0.86)
	var pr := 26.0 * scale
	Ink.disc(ci, pl, pr, Color("e0a86b", 0.35))
	Ink.circle(ci, pl, pr, Color(PALE, 0.4), 1.6, 7, 0.6)
	var ring := PackedVector2Array()
	for i in 25:
		ring.append(pl + Vector2.from_angle(TAU * i / 24.0) * Vector2(pr * 1.8, pr * 0.45))
	ci.draw_polyline(ring, Color(PALE, 0.4), 1.6)


## A four-pointed sparkle.
static func _spark(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_line(p + Vector2(-s, 0), p + Vector2(s, 0), col, 1.2)
	ci.draw_line(p + Vector2(0, -s), p + Vector2(0, s), col, 1.2)


static func _constellation(ci: CanvasItem, r: Rect2, scale: float, at: Vector2, pts: Array, links: Array) -> void:
	var o := r.position + at * r.size
	var placed: Array[Vector2] = []
	for p: Vector2 in pts:
		placed.append(o + p * scale * 1.3)
	for l in links:
		var a := placed[l[0]]
		var b := placed[l[1]]
		var n := int(a.distance_to(b) / (6.0 * maxf(scale, 0.5)))
		for i in n:
			if i % 2 == 0:
				ci.draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), Color(PALE, 0.35), 1.2)
	for p in placed:
		Ink.glow_dot(ci, p, 8.0 * scale, GOLD, 0.3)
		_spark(ci, p, 4.0 * scale, Color(1, 0.95, 0.8, 0.85))
