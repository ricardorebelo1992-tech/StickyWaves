extends RefCounted
## The Last Page: a plain white page at the back of the notebook, slowly filling up with faint
## doodles from every Book (a star, a cog, a chalk ×, a pixel square, a sticky note...). The
## further you get, the more of them there are.

const KINDS := 8


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	ci.draw_rect(r, BookTheme.color(theme, "base", Color("fbfaf6")))
	var deep := 0
	if r.size.y >= 600.0:
		deep = clampi((GameState.best_line - 120) / 2 + 10, 10, 60)
	else:
		deep = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 121
	for i in deep:
		var p := r.position + Vector2(rng.randf_range(0.06, 0.94) * r.size.x, rng.randf_range(0.12, 0.9) * r.size.y)
		var sz := rng.randf_range(16.0, 34.0) * scale
		var col := Color(0.2, 0.2, 0.2, rng.randf_range(0.07, 0.14))
		match i % KINDS:
			0: # A star from the Star Chart.
				var pts := PackedVector2Array()
				for k in 11:
					pts.append(p + Vector2.from_angle(-PI * 0.5 + TAU * k / 10.0) * (sz if k % 2 == 0 else sz * 0.45))
				ci.draw_polyline(pts, col, 1.5)
			1: # A cog from the Blueprint.
				var pts := PackedVector2Array()
				for k in 33:
					pts.append(p + Vector2.from_angle(TAU * k / 32.0) * (sz if (k % 4) < 2 else sz * 0.8))
				ci.draw_polyline(pts, col, 1.5)
			2: # A chalk × from the Chalkboard.
				ci.draw_line(p - Vector2(sz, sz) * 0.6, p + Vector2(sz, sz) * 0.6, col, 2.5)
				ci.draw_line(p + Vector2(sz, -sz) * 0.6, p + Vector2(-sz, sz) * 0.6, col, 2.5)
			3: # A pixel square from the Arcade.
				ci.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col, false, 2.0)
				ci.draw_rect(Rect2(p - Vector2(sz, sz) * 0.2, Vector2(sz, sz) * 0.4), col)
			4: # A sticky note.
				ci.draw_rect(Rect2(p - Vector2(sz, sz) * 0.6, Vector2(sz, sz) * 1.2), Color(0.95, 0.85, 0.3, col.a * 0.9))
			5: # A wavy sea line from the Treasure Map.
				for k in 3:
					ci.draw_arc(p + Vector2(k * sz * 0.7, 0), sz * 0.35, PI, TAU, 8, col, 1.5)
			6: # A little stick doodle, one of the ones that were rubbed out.
				ci.draw_arc(p + Vector2(0, -sz * 0.7), sz * 0.25, 0, TAU, 12, col, 1.5)
				ci.draw_line(p + Vector2(0, -sz * 0.45), p + Vector2(0, sz * 0.2), col, 1.5)
				ci.draw_line(p + Vector2(0, sz * 0.2), p + Vector2(-sz * 0.25, sz * 0.7), col, 1.5)
				ci.draw_line(p + Vector2(0, sz * 0.2), p + Vector2(sz * 0.25, sz * 0.7), col, 1.5)
			7: # A cursor arrow from the Retro Desktop.
				ci.draw_polyline(PackedVector2Array([p, p + Vector2(0, sz), p + Vector2(sz * 0.3, sz * 0.75), p + Vector2(sz * 0.65, sz * 0.7), p]), col, 1.5)
	if r.size.y >= 600.0:
		Ink.text(ci, r.position + Vector2(r.size.x * 0.5, r.size.y - 210.0 * scale), "~ the last page ~", int(22 * scale), Color(0.2, 0.2, 0.2, 0.18))
