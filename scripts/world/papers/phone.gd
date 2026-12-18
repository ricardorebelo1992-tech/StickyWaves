extends RefCounted
## A phone's lock screen: a soft lavender wallpaper with a warm glow and a few big blurry
## light spots, like a photo out of focus. No lines at all: it's glass, not paper.


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("eeeefa"))
	ci.draw_rect(r, base)
	var glow := BookTheme.color(theme, "glow", Color(0.96, 0.79, 0.84, 0.33))
	# A warm sunrise glow rising from the bottom, in soft bands.
	var bands := 10
	for i in bands:
		var k := float(i) / bands
		var y := r.position.y + r.size.y * (0.45 + 0.55 * k)
		ci.draw_rect(Rect2(Vector2(r.position.x, y), Vector2(r.size.x, r.size.y * 0.055 + 1.0)), Color(glow, glow.a * k))
	ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - r.size.y * 0.02), Vector2(r.size.x, r.size.y * 0.02)), glow)
	# Out-of-focus light spots (bokeh): each a few stacked discs, faint at the rim.
	var spots := [Vector2(0.22, 0.2), Vector2(0.8, 0.34), Vector2(0.35, 0.7), Vector2(0.86, 0.82), Vector2(0.6, 0.12)]
	var sizes := [90.0, 130.0, 70.0, 110.0, 55.0]
	for i in spots.size():
		var c: Vector2 = r.position + r.size * spots[i]
		var rad: float = sizes[i] * scale
		var tint := Color(1, 1, 1, 0.16) if not Ink.night else Color(0.55, 0.5, 1.0, 0.07)
		for k in 3:
			Ink.disc(ci, c, rad * (1.0 - 0.18 * k), Color(tint, tint.a * (0.5 + 0.25 * k)))
