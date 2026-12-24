extends RefCounted
## The Blueprint: deep blue paper with a fine white grid (a bolder line every fifth), a few
## dimension lines with arrows and sizes, a sketched cog and bracket, and a title block in the
## corner.

const LINE := Color(1, 1, 1, 0.5)


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("1d4f91")))
	var fine := Color(1, 1, 1, 0.07)
	var bold := Color(1, 1, 1, 0.14)
	var step := 24.0 * scale
	var i := 0
	var x := r.position.x
	while x < r.end.x:
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), bold if i % 5 == 0 else fine, 1.0)
		x += step
		i += 1
	i = 0
	var y := r.position.y
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), bold if i % 5 == 0 else fine, 1.0)
		y += step
		i += 1
	if r.size.y < 600.0:
		return # A Bookshelf thumbnail: just the grid.
	var o := r.position
	var s := scale
	# Dimension lines: arrows at both ends, ticks, and a size written in the middle.
	_dim(ci, o + Vector2(60, 230) * s, o + Vector2(300, 230) * s, "120 mm", s)
	_dim(ci, o + Vector2(r.size.x - 70.0 * s, 300.0 * s), o + Vector2(r.size.x - 70.0 * s, 560.0 * s), "85", s)
	_dim(ci, o + Vector2(80, r.size.y / s - 330) * s, o + Vector2(260, r.size.y / s - 330) * s, "R 40", s)
	# A sketched cog with a centre mark.
	var c := o + Vector2(r.size.x * 0.8, r.size.y * 0.78)
	var pts := PackedVector2Array()
	for k in 41:
		var a := TAU * k / 40.0
		pts.append(c + Vector2.from_angle(a) * (46.0 if (k % 4) < 2 else 38.0) * s)
	ci.draw_polyline(pts, LINE, 1.4 * maxf(s, 0.6))
	ci.draw_arc(c, 14.0 * s, 0, TAU, 20, LINE, 1.2)
	ci.draw_line(c - Vector2(60, 0) * s, c + Vector2(60, 0) * s, Color(1, 1, 1, 0.25), 1.0)
	ci.draw_line(c - Vector2(0, 60) * s, c + Vector2(0, 60) * s, Color(1, 1, 1, 0.25), 1.0)
	# An L bracket with two holes.
	var b := o + Vector2(70, 380) * s
	ci.draw_polyline(PackedVector2Array([b, b + Vector2(0, 120) * s, b + Vector2(110, 120) * s, b + Vector2(110, 100) * s, b + Vector2(20, 100) * s, b + Vector2(20, 0) * s, b]), LINE, 1.4)
	ci.draw_arc(b + Vector2(10, 30) * s, 5.0 * s, 0, TAU, 12, LINE, 1.0)
	ci.draw_arc(b + Vector2(80, 110) * s, 5.0 * s, 0, TAU, 12, LINE, 1.0)
	# The title block, top right.
	var tb := Rect2(o + Vector2(r.size.x - 250.0 * s, 160.0 * s), Vector2(220, 70) * s)
	ci.draw_rect(tb, Color(1, 1, 1, 0.35), false, 1.4)
	ci.draw_line(tb.position + Vector2(0, 30) * s, tb.position + Vector2(tb.size.x, 30.0 * s), Color(1, 1, 1, 0.3), 1.0)
	Ink.text(ci, tb.position + Vector2(tb.size.x * 0.5, 22.0 * s), "THE MACHINE  rev. B", int(17 * s), Color(1, 1, 1, 0.5))
	Ink.text(ci, tb.position + Vector2(tb.size.x * 0.5, 56.0 * s), "SCALE 1:10   SHEET 11", int(14 * s), Color(1, 1, 1, 0.4))


static func _dim(ci: CanvasItem, a: Vector2, b: Vector2, label: String, s: float) -> void:
	var col := Color(1, 1, 1, 0.4)
	var d := (b - a).normalized()
	var n := d.orthogonal()
	ci.draw_line(a, b, col, 1.2)
	for p in [a, b]:
		ci.draw_line(p - n * 10.0 * s, p + n * 10.0 * s, col, 1.0)
	for q in [[a, d], [b, -d]]:
		var p: Vector2 = q[0]
		var dir: Vector2 = q[1]
		ci.draw_colored_polygon(PackedVector2Array([p, p + dir * 12.0 * s + n * 4.0 * s, p + dir * 12.0 * s - n * 4.0 * s]), col)
	Ink.text(ci, (a + b) * 0.5 - n * 10.0 * s, label, int(16 * s), Color(1, 1, 1, 0.55))
