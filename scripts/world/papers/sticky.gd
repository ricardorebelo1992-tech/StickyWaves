extends RefCounted
## A sticky-note pad: yellow, with faint wide lines.

const SPACING := 44.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Ink.PAPER))
	var rule := BookTheme.color(theme, "rule", Ink.RULE)
	var step := SPACING * scale
	var y := r.position.y + step * 2.5
	while y < r.end.y:
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(rule, rule.a * 0.5), maxf(1.0, 1.5 * scale))
		y += step
