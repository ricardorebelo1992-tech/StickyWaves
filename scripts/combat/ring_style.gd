class_name RingStyle
extends RefCounted
## Looks only: how the orbit around the Doodle is drawn (a ring style) and the fading trail
## behind each orbiting weapon (a weapon trail). Both are Bookshop cosmetics (Store slots
## "ring" and "trail"); the fight and the Bookshop cards draw them with these same functions.
##
## Trails are cheap on purpose: the weapons ride a circle, so the trail is the arc just behind
## each one, worked out from the ring's angle. No point history is kept; every trail is a fixed
## TRAIL_POINTS points, so six weapons cost the same whatever the frame rate.

const TRAIL_POINTS := 10
const TRAIL_ARC := 0.75 ## Radians of the orbit a trail covers (at the ring's normal speed).
const GOLD := Color("f2c12e")
const RAINBOW := ["e0413a", "f28c28", "f2c12e", "3fae5a", "3a7bd5", "8a4fd0"]


## The ring of `id` around (0, 0) on `ci`, `radius` big. `ink` is the page's pencil colour
## (light on dark pages); `spin` turns the decorated styles with the weapons; `warn` draws it
## red (Low Battery). Unknown ids draw the plain pencil dashes.
static func draw_ring(ci: CanvasItem, id: String, radius: float, ink: Color, spin := 0.0, warn := false, seed_base := 7) -> void:
	var boil := Ink.boil_seed(seed_base)
	var main := Ink.HIT if warn else ink
	match id:
		"stars":
			_dash_circle(ci, radius, Color(main, main.a * 0.5), 40, boil, 1.0, spin)
			for k in 12:
				var p := Vector2.from_angle(spin + TAU * k / 12.0) * radius
				var s := clampf(radius * 0.085, 6.0, 11.0) * (1.15 if k % 2 == 0 else 0.9)
				var fill := Color(Ink.HIT, 0.9) if warn else GOLD
				_star(ci, p, s, fill, fill.darkened(0.45), spin * 2.0 + k)
		"ruler":
			Ink.line(ci, Ink.circle_points(Vector2.ZERO, radius, boil, 0.6, 48), main, 1.6)
			var sc := clampf(radius / 118.0, 0.45, 1.5)
			for k in 60:
				var a := spin + TAU * k / 60.0
				var long := k % 5 == 0
				var dir := Vector2.from_angle(a)
				Ink.line(ci, PackedVector2Array([dir * radius, dir * (radius - (9.0 if long else 4.5) * sc)]), main, 1.4 if long else 1.0)
				if long:
					var n := str(k / 5 + 1)
					Ink.text(ci, dir * (radius - 18.0 * sc) + Vector2(0, 5.0 * sc), n, int(13 * sc + 2), Color(main, minf(1.0, main.a + 0.2)))
		"clips":
			var clips := 14
			var metal := Color(Ink.HIT, 0.85) if warn else (Color("c9d0dc") if ink.get_luminance() > 0.5 else Color("6f7a8c"))
			var w := clampf(radius * 0.05, 3.0, 6.0)
			for k in clips:
				var a := spin + TAU * (k + 0.5) / clips
				# Every other clip leans out a little, so they read as hooked into each other.
				var c := Vector2.from_angle(a) * (radius + (1.5 if k % 2 == 0 else -1.5))
				_clip(ci, c, a + PI * 0.5 + (0.08 if k % 2 == 0 else -0.08), TAU * radius / clips * 0.98, w, metal, Color(main, 0.9), k)
		"rainbow_ring":
			var segs := 36
			for k in segs:
				var a0 := spin + TAU * k / segs
				var col := Color(Ink.HIT, 0.4) if warn else Color(String(RAINBOW[int(k * RAINBOW.size() / float(segs))]), 0.42)
				Ink.arc(ci, Vector2.ZERO, radius + Ink.rand_signed(boil, k) * 0.8, a0, a0 + TAU / segs * 1.05, 2, col, 11.0)
			_dash_circle(ci, radius, Color(main, main.a * 0.6), 28, boil, 1.0, 0.0)
		"chalk":
			var chalk := Ink.HIT if warn else (Color(0.96, 0.96, 0.9, 0.8) if ink.get_luminance() > 0.5 else Color(0.42, 0.5, 0.62, 0.75))
			for pass_i in 3:
				var off := (pass_i - 1) * 1.6
				for k in 24:
					# Gaps where the chalk skipped on the paper's grain.
					if Ink.rand01(seed_base * 13 + pass_i, k) < 0.22:
						continue
					var a0 := spin * 0.3 + TAU * k / 24.0 + Ink.rand_signed(boil, k + pass_i * 40) * 0.02
					Ink.arc(ci, Vector2.ZERO, radius + off + Ink.rand_signed(boil, k * 3 + pass_i), a0, a0 + TAU / 24.0 * 0.9, 3,
						Color(chalk, chalk.a * (1.0 if pass_i == 1 else 0.45)), 2.4 if pass_i == 1 else 1.4)
			# Chalk dust specks along it.
			for k in 16:
				var a := TAU * Ink.rand01(boil, k + 90)
				Ink.disc(ci, Vector2.from_angle(a) * (radius + Ink.rand_signed(boil, k + 120) * 6.0), 1.2, Color(chalk, 0.5))
		"crown_ring":
			# The Boss Rush's prize: a gold band with little crowns riding it.
			var gold := Color(Ink.HIT, 0.9) if warn else GOLD
			Ink.arc(ci, Vector2.ZERO, radius, 0.0, TAU, 48, Color(gold, 0.55), clampf(radius * 0.06, 3.0, 7.0))
			_dash_circle(ci, radius, Color(main, main.a * 0.5), 32, boil, 1.0, spin)
			for k in 8:
				var a := spin + TAU * k / 8.0
				var s := clampf(radius * 0.16, 9.0, 18.0)
				Pics.crown(ci, Vector2.from_angle(a) * radius, s, boil + k) # upright, so they read as crowns
		_:
			_dash_circle(ci, radius, main, 28, boil, 1.5, 0.0)


## The trail of `id` behind a weapon at angle `angle` on the orbit (radius `radius`).
## `back` is +1 or -1: the side the weapon came from; `length` scales it (0 = no trail).
static func draw_trail(ci: CanvasItem, id: String, radius: float, angle: float, back: float, length: float,
		ink: Color, t: float, seed_v := 0) -> void:
	if id == "" or length <= 0.0:
		return
	var pts := PackedVector2Array()
	pts.resize(TRAIL_POINTS)
	var span := TRAIL_ARC * clampf(length, 0.0, 1.5) * back
	for i in TRAIL_POINTS:
		pts[i] = Vector2.from_angle(angle + span * i / (TRAIL_POINTS - 1.0)) * radius
	match id:
		"graphite":
			# A smudged pencil streak: grey, thinner and fainter toward the tail.
			# On light paper the pencil is dark already: keep it near full strength so it reads.
			var light_paper := ink.get_luminance() < 0.5
			var grey := Color(ink.r, ink.g, ink.b, 1.0).lerp(Color(0.5, 0.5, 0.55), 0.12 if light_paper else 0.35)
			var strength := 0.85 if light_paper else 0.7
			for i in TRAIL_POINTS - 1:
				var f := 1.0 - float(i) / TRAIL_POINTS
				ci.draw_line(pts[i], pts[i + 1], Color(grey, strength * f), 3.0 + 10.0 * f, true)
			for i in range(1, TRAIL_POINTS - 2, 2):
				var n := pts[i].normalized()
				var f := 1.0 - float(i) / TRAIL_POINTS
				ci.draw_line(pts[i] - n * 5.0 * f, pts[i + 1] + n * 5.0 * f, Color(grey, 0.6 * f), 1.2, true)
		"rainbow_trail":
			# A pencil edge under the colours and a white core on top, so it still stands out
			# over the Rainbow Highlighter ring (and on any paper).
			for i in TRAIL_POINTS - 1:
				var f := 1.0 - float(i) / TRAIL_POINTS
				ci.draw_line(pts[i], pts[i + 1], Color(ink, 0.55 * f), 7.0 + 9.0 * f, true)
			for i in TRAIL_POINTS - 1:
				var f := 1.0 - float(i) / TRAIL_POINTS
				var col := Color(String(RAINBOW[i % RAINBOW.size()]), 0.9 * f)
				ci.draw_line(pts[i], pts[i + 1], col, 3.0 + 9.0 * f, true)
			for i in TRAIL_POINTS - 1:
				var f := 1.0 - float(i) / TRAIL_POINTS
				ci.draw_line(pts[i], pts[i + 1], Color(1, 1, 1, 0.7 * f), 1.0 + 2.0 * f, true)
		"sparkles":
			for i in range(1, TRAIL_POINTS):
				var f := 1.0 - float(i) / TRAIL_POINTS
				var tw := 0.55 + 0.45 * sin(t * 9.0 + i * 1.7 + seed_v)
				var n := pts[i].normalized()
				var p := pts[i] + n * Ink.rand_signed(seed_v, i) * 7.0
				_sparkle(ci, p, (4.0 + 7.0 * f) * tw, Color(GOLD.lerp(Color.WHITE, 0.3 if i % 2 == 0 else 0.0), 0.95 * f))
		"ink_drips":
			var blue := Color("2a3f8f") if ink.get_luminance() < 0.5 else Color("7f9bff")
			for i in TRAIL_POINTS - 1:
				var f := 1.0 - float(i) / TRAIL_POINTS
				ci.draw_line(pts[i], pts[i + 1], Color(blue, 0.8 * f), 1.5 + 4.5 * f, true)
			# Drops run down the page from the line (always "down", whatever the angle).
			for i in [2, 5, 8]:
				var f := 1.0 - float(i) / TRAIL_POINTS
				var drip := 6.0 + 10.0 * (1.0 - f) * (0.7 + 0.3 * Ink.rand01(seed_v, i))
				ci.draw_line(pts[i], pts[i] + Vector2(0, drip), Color(blue, 0.75 * f), 2.5, true)
				Ink.disc(ci, pts[i] + Vector2(0, drip), 2.6, Color(blue, 0.8 * f))
		"comet":
			for i in range(TRAIL_POINTS - 1, -1, -1):
				var f := 1.0 - float(i) / TRAIL_POINTS
				var col := Color("ff7a2a").lerp(Color("fff1a0"), f)
				Ink.disc(ci, pts[i], 2.0 + 10.0 * f * f, Color(col, 0.18 + 0.5 * f))


## The plain pencil orbit: every other of `n` segments, nudged by `boil`.
static func _dash_circle(ci: CanvasItem, radius: float, col: Color, n: int, boil: int, width: float, spin: float) -> void:
	for k in n:
		if k % 2 == 1:
			continue
		var a0 := spin + TAU * k / n
		var a1 := spin + TAU * (k + 1) / n
		var pts := PackedVector2Array()
		for j in 4:
			pts.append(Vector2.from_angle(lerpf(a0, a1, j / 3.0)) * (radius + Ink.rand_signed(boil, k * 4 + j)))
		Ink.line(ci, pts, col, width)


static func _star(ci: CanvasItem, c: Vector2, r: float, fill: Color, edge: Color, rot: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(rot - PI * 0.5 + PI * i / 5.0) * (r if i % 2 == 0 else r * 0.45))
	# A star isn't convex: fill it as five triangles from the centre.
	for i in 5:
		Ink.fill(ci, PackedVector2Array([c, pts[i * 2], pts[(i * 2 + 1) % 10]]), fill)
		Ink.fill(ci, PackedVector2Array([c, pts[(i * 2 + 1) % 10], pts[(i * 2 + 2) % 10]]), fill)
	pts.append(pts[0])
	Ink.line(ci, pts, edge, 1.1)


## One paper clip lying along the orbit (`rot` along the tangent), `length` long, `w` wide.
static func _clip(ci: CanvasItem, c: Vector2, rot: float, length: float, w: float, metal: Color, edge: Color, _k: int) -> void:
	var along := Vector2.from_angle(rot)
	var side := along.orthogonal()
	var h := length * 0.5
	# The outer loop, then the inner one: a clip's two bends.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 9:
		var a := PI * 0.5 + PI * i / 8.0
		outer.append(c - along * (h - w) + (side * cos(a) + along * sin(a) * -1.0) * w)
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		outer.append(c + along * (h - w) + (side * cos(a) + along * sin(a)) * w)
	for i in 7:
		var a := PI * 0.5 + PI * i / 6.0
		inner.append(c - along * (h - w * 2.0) + (side * cos(a) + along * sin(a) * -1.0) * w * 0.5)
	for i in 4:
		var a := -PI * 0.5 + PI * i / 6.0
		inner.append(c + along * (h * 0.35) + (side * cos(a) + along * sin(a)) * w * 0.5)
	outer.append(outer[0])
	Ink.line(ci, outer, Color(edge, edge.a * 0.7), 3.2)
	Ink.line(ci, outer, metal, 1.8)
	Ink.line(ci, inner, Color(edge, edge.a * 0.7), 2.6)
	Ink.line(ci, inner, metal, 1.4)


## A four-pointed twinkle.
static func _sparkle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r <= 0.5:
		return
	var w := r * 0.28
	Ink.fill(ci, PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, 0), c + Vector2(0, r), c + Vector2(-w, 0)]), col)
	Ink.fill(ci, PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -w), c + Vector2(r, 0), c + Vector2(0, w)]), col)
