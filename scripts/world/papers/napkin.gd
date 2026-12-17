extends RefCounted
## A paper napkin: soft white with an embossed diamond pattern.

const STEP := 36.0


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Ink.PAPER))
	var line := Color(BookTheme.color(theme, "rule", Ink.PENCIL), 0.08)
	var d := STEP * scale
	var h := r.size.y
	var k := -h
	while k < r.size.x:
		ci.draw_line(r.position + Vector2(k, 0), r.position + Vector2(k + h, h), line, 1.0)
		ci.draw_line(r.position + Vector2(k + h, 0), r.position + Vector2(k, h), line, 1.0)
		k += d
