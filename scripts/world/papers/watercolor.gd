extends RefCounted
## Watercolour paper: rough off-white with a fine grain and soft washes of colour bleeding in
## from the corners. A cosmetic paper (Bookshop → Paper), not a Book.

const WASHES := [Color(0.45, 0.65, 0.95), Color(0.98, 0.6, 0.65), Color(0.98, 0.85, 0.4), Color(0.55, 0.85, 0.6)]


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("f8f5ee")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031
	# Washes: many faint overlapping blobs around a point near each corner, so the colour pools
	# and fades out like wet paint.
	var corners := [r.position, Vector2(r.end.x, r.position.y + r.size.y * 0.35), Vector2(r.position.x, r.position.y + r.size.y * 0.7), r.end]
	for k in corners.size():
		var at: Vector2 = corners[k]
		var col: Color = WASHES[k % WASHES.size()]
		var reach := minf(r.size.x, r.size.y) * 0.45
		for i in 14:
			var p := at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * reach * 0.6
			ci.draw_circle(p, rng.randf_range(0.25, 0.6) * reach, Color(col, 0.035))
	# Grain: tiny specks.
	var count := clampi(int(r.size.x * r.size.y / (500.0 * maxf(scale, 0.2))), 30, 1600)
	for i in count:
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		ci.draw_rect(Rect2(p, Vector2.ONE * maxf(scale, 0.6)), Color(0.3, 0.28, 0.2, rng.randf_range(0.03, 0.08)))
