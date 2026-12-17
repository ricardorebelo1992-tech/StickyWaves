extends RefCounted
## Decorations any theme can list in "decor": the red margin, punched holes, a coffee ring,
## a sticky note's glue strip, a chalk ledge.


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, id: String, scale := 1.0) -> void:
	match id:
		"margin":
			var margin := BookTheme.color(theme, "margin", Ink.MARGIN)
			var x := r.position.x + 64.0 * scale
			ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), margin, maxf(1.0, 2.0 * scale))
			ci.draw_line(Vector2(x + 5.0 * scale, r.position.y), Vector2(x + 5.0 * scale, r.end.y), Color(margin, 0.25), maxf(1.0, 1.5 * scale))
		"holes":
			var hole := BookTheme.color(theme, "hole", Ink.HOLE)
			for f in [0.2, 0.5, 0.8]:
				var c := r.position + Vector2(26.0 * scale, r.size.y * f)
				Ink.disc(ci, c + Vector2(1.5, 2) * scale, 11.0 * scale, Color(0, 0, 0, 0.08))
				Ink.disc(ci, c, 11.0 * scale, hole)
		"coffee_ring":
			var c := r.position + Vector2(r.size.x * 0.78, r.size.y * 0.3)
			var brown := BookTheme.color(theme, "stain", Color("8a5a2b"))
			Ink.arc(ci, c, 70.0 * scale, 0.3, TAU - 0.4, 48, Color(brown, 0.16), maxf(1.5, 7.0 * scale))
			Ink.arc(ci, c + Vector2(4, 3) * scale, 66.0 * scale, 1.0, TAU - 0.2, 48, Color(brown, 0.08), maxf(1.0, 3.0 * scale))
		"glue_strip":
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 18.0 * scale)), Color(0, 0, 0, 0.05))
		"chalk_ledge":
			var h := 22.0 * scale
			ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - h), Vector2(r.size.x, h)), Color("8a6a48"))
			ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - h), Vector2(r.size.x, 3.0 * scale)), Color(1, 1, 1, 0.15))
			# A few stubs of chalk lying on the ledge.
			for i in 3:
				var x := r.position.x + r.size.x * (0.2 + 0.3 * i)
				ci.draw_rect(Rect2(Vector2(x, r.end.y - h - 6.0 * scale), Vector2(28.0 * scale, 7.0 * scale)),
					[Color("f4f1e6"), Color("f2a7b8"), Color("a7d0f2")][i])
