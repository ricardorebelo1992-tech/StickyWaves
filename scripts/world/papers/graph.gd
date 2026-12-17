extends RefCounted
## Graph paper: a fine square grid, every 5th line stronger.

const STEP := 28.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Ink.PAPER))
	var rule := BookTheme.color(theme, "rule", Ink.RULE)
	var step := STEP * scale
	var i := 0
	var x := r.position.x
	while x < r.end.x:
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(rule, rule.a * (1.0 if i % 5 == 0 else 0.45)), 1.0)
		x += step
		i += 1
	i = 0
	var y := r.position.y
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(rule, rule.a * (1.0 if i % 5 == 0 else 0.45)), 1.0)
		y += step
		i += 1
