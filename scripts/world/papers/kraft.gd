extends RefCounted
## Brown kraft paper, like a flattened paper bag: warm brown with short paper fibres and one
## soft fold crease across it. A cosmetic paper (Bookshop → Paper), not a Book.


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("c9a36f"))
	ci.draw_rect(r, base)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	# Fibres: short, slightly bent strokes, a few darker and a few lighter than the paper.
	var count := clampi(int(r.size.x * r.size.y / (900.0 * maxf(scale, 0.2))), 30, 900)
	for i in count:
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 12.0) * scale
		var dark := rng.randf() < 0.6
		var c := Color(0.35, 0.22, 0.1, rng.randf_range(0.06, 0.16)) if dark else Color(1, 0.95, 0.85, rng.randf_range(0.08, 0.2))
		ci.draw_line(p, p + d, c, maxf(1.0 * scale, 0.6))
	# The fold crease: a light ridge with a darker shadow just under it.
	var y := r.position.y + r.size.y * 0.38
	ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y + 6.0 * scale), Color(1, 0.95, 0.85, 0.35), maxf(2.0 * scale, 1.0))
	ci.draw_line(Vector2(r.position.x, y + 2.0 * scale), Vector2(r.end.x, y + 8.0 * scale), Color(0.3, 0.18, 0.08, 0.18), maxf(2.0 * scale, 1.0))
