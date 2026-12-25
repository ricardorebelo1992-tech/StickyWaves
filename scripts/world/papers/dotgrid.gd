extends RefCounted
## A dot-grid journal page: cream paper, a soft dot every few millimetres, a strip of washi tape
## across the bottom corner. A cosmetic paper (Bookshop → Paper), not a Book.

const STEP := 30.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Ink.PAPER))
	var dot := BookTheme.color(theme, "rule", Ink.RULE)
	var step := STEP * scale
	var rad := maxf(1.6 * scale, 0.8)
	var y := r.position.y + step * 0.5
	while y < r.end.y:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			ci.draw_circle(Vector2(x, y), rad, dot)
			x += step
		y += step
	# Washi tape: a translucent striped band across the bottom-left corner.
	var tape := BookTheme.color(theme, "margin", Color(0.95, 0.55, 0.6, 0.35))
	var w := 30.0 * scale
	var a := Vector2(r.position.x, r.end.y - 90.0 * scale)
	var b := Vector2(r.position.x + 90.0 * scale, r.end.y)
	var n := (b - a).normalized().orthogonal() * w * 0.5
	ci.draw_colored_polygon(PackedVector2Array([a - n, b - n, b + n, a + n]), tape)
	for k in 7:
		var t := (k + 0.5) / 7.0
		var p := a.lerp(b, t)
		ci.draw_line(p - n * 0.8, p + n * 0.8, Color(1, 1, 1, 0.35), maxf(3.0 * scale, 1.0))
