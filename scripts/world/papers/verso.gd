extends RefCounted
## The Other Side (Volume 2, Book 13): the back of a notebook page. The lines and the red margin
## show through from the front, mirrored (the margin is on the right, the holes too), the writing
## on the front shows through back to front, and grey smudges of ink have soaked through.

const SHOW := Color(0.3, 0.3, 0.38)


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("e9e7e2")))
	var s := maxf(scale, 0.2)
	# Rules seen through the paper: faint, a little blurred (two strokes).
	var gap := 44.0 * s
	var y := r.position.y + 70.0 * s
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.45, 0.5, 0.7, 0.12), 2.6 * s)
		ci.draw_line(Vector2(r.position.x, y + 1.0), Vector2(r.end.x, y + 1.0), Color(0.45, 0.5, 0.7, 0.08), 1.0)
		y += gap
	# The margin, mirrored onto the right, and the punch holes beside it.
	var mx := r.end.x - 70.0 * s
	ci.draw_line(Vector2(mx, r.position.y), Vector2(mx, r.end.y), Color(0.8, 0.35, 0.35, 0.22), 2.0 * s)
	var hole := BookTheme.color(theme, "hole", Color("cfccc4"))
	for k in 3:
		var hy := r.position.y + r.size.y * (0.18 + 0.32 * k)
		ci.draw_circle(Vector2(r.end.x - 30.0 * s, hy), 11.0 * s, hole)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	# Smudges where ink soaked through: soft grey blots, some with a fingerprint's rings.
	for i in (16 if r.size.y >= 600.0 else 5):
		var p := r.position + Vector2(rng.randf_range(0.05, 0.85) * r.size.x, rng.randf_range(0.08, 0.95) * r.size.y)
		var rad := rng.randf_range(14.0, 46.0) * s
		ci.draw_circle(p, rad * 1.4, Color(SHOW, 0.03))
		ci.draw_circle(p, rad, Color(SHOW, rng.randf_range(0.05, 0.1)))
		if i % 4 == 0:
			for q in 4:
				ci.draw_arc(p + Vector2(rad * 1.6, 0), (5.0 + q * 4.0) * s, PI * 0.9, PI * 2.1, 10, Color(SHOW, 0.08), 1.2)
	if r.size.y < 600.0:
		return # A Bookshelf thumbnail: lines, margin and smudges are enough.
	# The front's writing, back to front: mirrored words on some of the lines.
	var words := ["the last page", "Book 12", "Ink Kraken", "how far can you go?", "~ the end ~", "volume 1"]
	var fs := int(24 * s)
	for i in 7:
		var wd: String = words[i % words.size()]
		var ly := r.position.y + 70.0 * s + gap * (2 + i * 3) - 8.0 * s
		if ly > r.end.y - 20.0:
			break
		var x := mx - 30.0 * s - rng.randf_range(0.0, 0.4) * r.size.x
		ci.draw_set_transform(Vector2(x, ly), rng.randf_range(-0.03, 0.03), Vector2(-1, 1))
		ci.draw_string(Ink.FONT, Vector2.ZERO, wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SHOW, 0.13))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# A Doodle seen through from the front, faint and mirrored, in the corner.
	var d := r.position + Vector2(r.size.x * 0.18, r.size.y * 0.86)
	var col := Color(SHOW, 0.12)
	ci.draw_arc(d + Vector2(0, -38) * s, 9.0 * s, 0, TAU, 14, col, 2.0)
	ci.draw_line(d + Vector2(0, -29) * s, d + Vector2(0, -6) * s, col, 2.0)
	ci.draw_line(d + Vector2(0, -6) * s, d + Vector2(-8, 8) * s, col, 2.0)
	ci.draw_line(d + Vector2(0, -6) * s, d + Vector2(8, 8) * s, col, 2.0)
	ci.draw_line(d + Vector2(0, -22) * s, d + Vector2(12, -30) * s, col, 2.0)
