extends RefCounted
## An old arcade screen: near-black with a chunky purple pixel grid, scanlines, a faint glow in
## the middle and dark corners, like the curved glass of a cabinet.

const CELL := 24.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("14121f"))
	ci.draw_rect(r, base)
	# A soft glow in the middle of the screen.
	var c := r.get_center()
	var rad := maxf(r.size.x, r.size.y) * 0.5
	for k in 5:
		Ink.disc(ci, c, rad * (1.0 - 0.17 * k), Color(0.48, 0.36, 1.0, 0.018))
	var grid := BookTheme.color(theme, "rule", Color(0.48, 0.36, 1.0, 0.11))
	var step := CELL * scale
	var x := r.position.x
	while x < r.end.x:
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), grid, 1.0)
		x += step
	var y := r.position.y
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), grid, 1.0)
		y += step
	# Scanlines.
	var scan := maxf(3.0, 4.0 * scale)
	var sy := r.position.y
	while sy < r.end.y:
		ci.draw_rect(Rect2(Vector2(r.position.x, sy), Vector2(r.size.x, scan * 0.5)), Color(0, 0, 0, 0.12))
		sy += scan
	# Dark corners (the curved glass).
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		for k in 3:
			Ink.disc(ci, corner, rad * (0.5 - 0.12 * k), Color(0, 0, 0, 0.12))
