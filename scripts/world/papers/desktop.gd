extends RefCounted
## An old computer's desktop: a pale teal wallpaper with a faint pixel grid and soft scanlines.

const CELL := 32.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("cfe7e4"))
	ci.draw_rect(r, base)
	# A gentle gradient: a little lighter toward the top, like an old CRT glow.
	var bands := 8
	for i in bands:
		var y := r.position.y + r.size.y * i / bands
		ci.draw_rect(Rect2(Vector2(r.position.x, y), Vector2(r.size.x, r.size.y / bands + 1.0)),
			Color(1, 1, 1, 0.07 * (1.0 - float(i) / bands)))
	var grid := BookTheme.color(theme, "rule", Color(0.16, 0.44, 0.48, 0.11))
	var step := CELL * scale
	var x := r.position.x
	while x < r.end.x:
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), grid, 1.0)
		x += step
	var y2 := r.position.y
	while y2 < r.end.y:
		ci.draw_line(Vector2(r.position.x, y2), Vector2(r.end.x, y2), grid, 1.0)
		y2 += step
	# Every other pixel row a touch darker: scanlines.
	var scan := maxf(3.0, 6.0 * scale)
	var sy := r.position.y
	var dark := Color(0, 0, 0, 0.018)
	while sy < r.end.y:
		ci.draw_rect(Rect2(Vector2(r.position.x, sy), Vector2(r.size.x, scan * 0.5)), dark)
		sy += scan
