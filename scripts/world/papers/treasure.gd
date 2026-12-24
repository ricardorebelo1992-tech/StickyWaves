extends RefCounted
## The Treasure Map: old parchment with burnt, curling edges, a sea and an island coast, a dotted
## trail to a red X, a compass rose and a sea monster sketch in the corner.

const INK := Color(0.35, 0.22, 0.1, 0.55)


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("e8d3a2"))
	ci.draw_rect(r, base)
	# Stains and age spots.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for i in 26:
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		ci.draw_circle(p, rng.randf_range(18.0, 70.0) * scale, Color(0.55, 0.38, 0.15, rng.randf_range(0.03, 0.07)))
	# Burnt edges: a dark band that fades in, with ragged bites.
	for k in 6:
		var g := (6 - k) * 7.0 * scale
		ci.draw_rect(r.grow(-k * 6.0 * scale), Color(0.3, 0.16, 0.05, 0.06), false, g)
	if r.size.y < 600.0:
		return # A Bookshelf thumbnail: just the parchment.
	var o := r.position
	var s := scale
	# The island's coast: a wobbly closed line, with little sea waves outside.
	var c := o + Vector2(r.size.x * 0.52, r.size.y * 0.5)
	var coast := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		var rad := (1.0 + 0.16 * sin(a * 3.0) + 0.08 * sin(a * 7.0 + 1.0)) * minf(r.size.x * 0.36, 260.0 * s)
		coast.append(c + Vector2(cos(a) * rad, sin(a) * rad * 1.25))
	ci.draw_polyline(coast, INK, 2.0 * maxf(s, 0.6))
	for i in 18:
		var p := o + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		if p.distance_to(c) < 330.0 * s:
			continue
		ci.draw_arc(p, 9.0 * s, PI * 1.15, PI * 1.85, 6, Color(INK, 0.35), 1.2)
		ci.draw_arc(p + Vector2(16, 0) * s, 9.0 * s, PI * 1.15, PI * 1.85, 6, Color(INK, 0.35), 1.2)
	# The dotted trail to the X.
	var trail := [c + Vector2(-180, 160) * s, c + Vector2(-80, 60) * s, c + Vector2(-120, -60) * s, c + Vector2(20, -120) * s, c + Vector2(120, -40) * s]
	for i in trail.size() - 1:
		var a: Vector2 = trail[i]
		var b: Vector2 = trail[i + 1]
		var n := int(a.distance_to(b) / (14.0 * s))
		for q in n:
			if q % 2 == 0:
				ci.draw_line(a.lerp(b, float(q) / n), a.lerp(b, (q + 1.0) / n), Color(INK, 0.6), 2.0)
	var x: Vector2 = trail[-1]
	ci.draw_line(x + Vector2(-14, -14) * s, x + Vector2(14, 14) * s, Color(0.7, 0.15, 0.1, 0.75), 4.0)
	ci.draw_line(x + Vector2(14, -14) * s, x + Vector2(-14, 14) * s, Color(0.7, 0.15, 0.1, 0.75), 4.0)
	# Compass rose, bottom left.
	var cr := o + Vector2(110, r.size.y / s - 260) * s
	ci.draw_arc(cr, 52.0 * s, 0, TAU, 32, INK, 1.4)
	for k in 8:
		var a := -PI * 0.5 + TAU * k / 8.0
		var len := (60.0 if k % 2 == 0 else 34.0) * s
		var tip := cr + Vector2.from_angle(a) * len
		var side := Vector2.from_angle(a + PI * 0.5) * 7.0 * s
		ci.draw_colored_polygon(PackedVector2Array([cr + side, tip, cr - side]), Color(INK, 0.5 if k % 2 == 0 else 0.3))
	Ink.text(ci, cr + Vector2(0, -70) * s, "N", int(20 * s), Color(INK, 0.8))
	# A little sea monster sketch, top right.
	var m := o + Vector2(r.size.x - 150.0 * s, 230.0 * s)
	for k in 3:
		ci.draw_arc(m + Vector2(k * 34, 0) * s, 14.0 * s, PI, TAU, 10, Color(INK, 0.5), 2.0)
	ci.draw_circle(m + Vector2(-20, -8) * s, 8.0 * s, Color(INK, 0.4))
	Ink.text(ci, m + Vector2(30, 40) * s, "here be scribbles", int(15 * s), Color(INK, 0.6))
