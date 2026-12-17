extends RefCounted
## A school chalkboard: dark green slate with faint, uneven wipe marks.


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("2f4a3a")))
	var wipe := BookTheme.color(theme, "rule", Color(1, 1, 1, 0.05))
	# Big soft arcs where a duster wiped the board, always in the same places.
	for i in 7:
		var c := r.position + Vector2(Ink.rand01(91, i) * r.size.x, Ink.rand01(92, i) * r.size.y)
		var rad := (90.0 + Ink.rand01(93, i) * 140.0) * scale
		Ink.arc(ci, c, rad, Ink.rand01(94, i) * TAU, Ink.rand01(94, i) * TAU + 2.2, 24, wipe, maxf(2.0, 26.0 * scale))
