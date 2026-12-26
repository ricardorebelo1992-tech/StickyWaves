extends RefCounted
## The Quiet Song (Volume 2, Book 14): a sheet of music paper. Staves of five lines run across it,
## each with a treble clef and bar lines, but the song has been rubbed out: only a few notes are
## left, the rest are grey ghosts and pink eraser crumbs. The staves are grey until the Doodle
## finds blue again (beating The Metronome), then they're printed in blue.

const GHOST := Color(0.32, 0.32, 0.4)


## The colour of the staff lines: grey while blue is lost, blue once it's found.
static func staff_color() -> Color:
	if "blue" in Sketchbook.colors:
		return Color(0.25, 0.4, 0.78, 0.5)
	return Color(0.4, 0.4, 0.46, 0.38)


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("efe9da")))
	var s := maxf(scale, 0.2)
	var line_col := staff_color()
	var gap := 13.0 * s # between the five lines of a staff
	var every := 150.0 * s # from one staff to the next
	var rng := RandomNumberGenerator.new()
	rng.seed = 1414
	var x0 := r.position.x + 26.0 * s
	var x1 := r.end.x - 20.0 * s
	var y := r.position.y + 70.0 * s
	while y + gap * 4.0 < r.end.y - 10.0 * s:
		for k in 5:
			ci.draw_line(Vector2(x0, y + k * gap), Vector2(x1, y + k * gap), line_col, 1.6 * s)
		# Bar lines, and a double bar at the end.
		var bars := 3
		for b in range(1, bars + 1):
			var bx := lerpf(x0 + 60.0 * s, x1, float(b) / bars)
			ci.draw_line(Vector2(bx, y), Vector2(bx, y + gap * 4.0), line_col, 1.6 * s)
		ci.draw_line(Vector2(x1 - 6.0 * s, y), Vector2(x1 - 6.0 * s, y + gap * 4.0), line_col, 1.4 * s)
		ci.draw_line(Vector2(x1, y), Vector2(x1, y + gap * 4.0), line_col, 3.0 * s)
		_clef(ci, Vector2(x0 + 18.0 * s, y + gap * 3.0), gap, Color(line_col, minf(1.0, line_col.a * 1.6)), s)
		if r.size.y >= 600.0:
			# The song that's left: a few notes, and the rubbed-out ones as grey ghosts.
			for q in 9:
				var nx := lerpf(x0 + 70.0 * s, x1 - 20.0 * s, (q + rng.randf_range(0.1, 0.6)) / 9.0)
				var step := rng.randi_range(-2, 9)
				var ny := y + gap * 4.0 - step * gap * 0.5
				var kept := rng.randf() < 0.28
				if kept:
					_note(ci, Vector2(nx, ny), gap, Color(GHOST, 0.2), s, step < 4)
				else:
					_rubbed(ci, Vector2(nx, ny), gap, rng, s)
		y += every
	if r.size.y < 600.0:
		return # A Bookshelf thumbnail: staves and clefs are enough.
	# Eraser crumbs where the song was rubbed out.
	for i in 26:
		var p := r.position + Vector2(rng.randf_range(0.04, 0.96) * r.size.x, rng.randf_range(0.05, 0.97) * r.size.y)
		var c := Color(0.9, 0.6, 0.66, rng.randf_range(0.25, 0.45))
		var pts := PackedVector2Array()
		var rad := rng.randf_range(2.5, 6.0) * s
		for k in 5:
			pts.append(p + Vector2.from_angle(TAU * k / 5.0 + rng.randf()) * rad * rng.randf_range(0.6, 1.2))
		ci.draw_colored_polygon(pts, c)
	# "pp" in the corner, very quiet, as the song's last direction.
	ci.draw_set_transform(r.position + Vector2(r.size.x * 0.82, r.end.y - r.position.y - 40.0 * s), -0.15, Vector2.ONE)
	ci.draw_string(Ink.FONT, Vector2.ZERO, "pp", HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * s), Color(GHOST, 0.22))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A treble clef drawn as one curly stroke round the second line from the bottom (`at`).
static func _clef(ci: CanvasItem, at: Vector2, gap: float, col: Color, s: float) -> void:
	var pts := PackedVector2Array()
	# The spiral round the G line, then up into the top loop and down the long stem.
	for i in 14:
		var a := PI * 0.5 + i * 0.5
		var rr := gap * (0.25 + i * 0.07)
		pts.append(at + Vector2(cos(a) * rr * 0.9, sin(a) * rr))
	pts.append(at + Vector2(gap * 0.5, -gap * 2.0))
	pts.append(at + Vector2(gap * 0.3, -gap * 3.3))
	pts.append(at + Vector2(-gap * 0.15, -gap * 3.6))
	pts.append(at + Vector2(-gap * 0.1, -gap * 2.6))
	pts.append(at + Vector2(gap * 0.1, gap * 1.6))
	pts.append(at + Vector2(-gap * 0.25, gap * 2.0))
	ci.draw_polyline(pts, col, 2.2 * s, true)
	ci.draw_circle(at + Vector2(-gap * 0.3, gap * 1.9), gap * 0.22, col)


## A note: a tilted filled head with a stem (up or down).
static func _note(ci: CanvasItem, c: Vector2, gap: float, col: Color, s: float, up: bool) -> void:
	ci.draw_set_transform(c, -0.38, Vector2(1.0, 0.7))
	ci.draw_circle(Vector2.ZERO, gap * 0.62, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if up:
		ci.draw_line(c + Vector2(gap * 0.55, 0), c + Vector2(gap * 0.55, -gap * 3.3), col, 1.8 * s)
	else:
		ci.draw_line(c + Vector2(-gap * 0.55, 0), c + Vector2(-gap * 0.55, gap * 3.3), col, 1.8 * s)


## A rubbed-out note: a faint grey ghost of it with eraser smears across.
static func _rubbed(ci: CanvasItem, c: Vector2, gap: float, rng: RandomNumberGenerator, s: float) -> void:
	_note(ci, c, gap, Color(GHOST, 0.1), s, rng.randf() < 0.5)
	for k in 3:
		var o := Vector2(rng.randf_range(-gap, gap), rng.randf_range(-gap * 0.8, gap * 0.8))
		ci.draw_line(c + o + Vector2(-gap * 1.2, gap * 0.4), c + o + Vector2(gap * 1.2, -gap * 0.4), Color(1, 1, 1, 0.22), 5.0 * s)
