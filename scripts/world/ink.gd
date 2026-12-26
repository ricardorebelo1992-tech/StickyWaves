class_name Ink
extends RefCounted
## Drawing helpers that make everything look like hand-drawn, "boiling" ink.
##
## Lines are subdivided and nudged sideways by a seeded random amount. The seed
## changes BOIL_FPS times a second, so lines redraw slightly differently, like a
## hand-animated flipbook doodle.

# Page colors. They are variables so the "night page" theme can swap them;
# everything reads them every time it draws.
static var PAPER := Color("f7f3e8")
static var RULE := Color(0.45, 0.62, 0.85, 0.32)
static var MARGIN := Color(0.86, 0.35, 0.35, 0.5)
static var PLAYER := Color("1d2340") ## The Doodle's ink, and all text and outlines.
static var PENCIL := Color(0.28, 0.28, 0.34, 0.5)
static var HOLE := Color("e4ded0") ## Punched holes in the page.
static var night := false
## Dark ink for things printed on colored paper (sticky notes), the same in both themes.
const DARK_INK := Color("1d2340")
const HIT := Color("e0413a")
const HIGHLIGHT := Color(1.0, 0.9, 0.2, 0.55)
const BOIL_FPS := 8.0
const FONT: FontFile = preload("res://assets/fonts/PatrickHand-Regular.ttf")


## Day page (cream paper, navy ink) or night page (dark-blue paper, chalky ink).
static func set_night(on: bool) -> void:
	night = on
	if on:
		PAPER = Color("1c2233")
		RULE = Color(0.45, 0.62, 0.85, 0.22)
		MARGIN = Color(0.9, 0.4, 0.42, 0.45)
		PLAYER = Color("ebe6d6")
		PENCIL = Color(0.75, 0.76, 0.85, 0.45)
		HOLE = Color("10141f")
	else:
		PAPER = Color("f7f3e8")
		RULE = Color(0.45, 0.62, 0.85, 0.32)
		MARGIN = Color(0.86, 0.35, 0.35, 0.5)
		PLAYER = Color("1d2340")
		PENCIL = Color(0.28, 0.28, 0.34, 0.5)
		HOLE = Color("e4ded0")
	_apply_theme_ink()


## The current Book's theme, for its optional "ink" palette (see `apply_theme`).
static var _theme: Dictionary = {}

## Dark Books (a chalkboard...) need light ink. A theme's "ink" block ({"paper", "player",
## "pencil", "rule", "margin", "hole"}, with an optional "ink_night") overrides the day or night
## palette while you're in that Book. Returns true if the colors changed, so the caller can tell
## the UI to restyle (the same signal Night mode uses).
static func apply_theme(theme: Dictionary) -> bool:
	var before := [PAPER, PLAYER, PENCIL, RULE, MARGIN, HOLE]
	_theme = theme
	set_night(night)
	return before != [PAPER, PLAYER, PENCIL, RULE, MARGIN, HOLE]


static func _apply_theme_ink() -> void:
	var ink: Dictionary = _theme.get("ink_night", _theme.get("ink", {})) if night else _theme.get("ink", {})
	for key: String in ink:
		var c := Color(String(ink[key]))
		match key:
			"paper": PAPER = c
			"player": PLAYER = c
			"pencil": PENCIL = c
			"rule": RULE = c
			"margin": MARGIN = c
			"hole": HOLE = c


static func boil_seed(base: int) -> int:
	return base * 31 + int(Time.get_ticks_msec() * BOIL_FPS / 1000.0)


static func rand01(seed_value: int, i: int) -> float:
	return float(absi(hash(seed_value * 7919 + i * 104729)) % 10007) / 10007.0


static func rand_signed(seed_value: int, i: int) -> float:
	return rand01(seed_value, i) * 2.0 - 1.0


## Subdivides a polyline and nudges the in-between points sideways.
## The original points stay put, so joints of a figure stay connected.
static func wobble_path(points: PackedVector2Array, seed_value: int, wobble: float, step := 10.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var idx := 0
	for k in points.size() - 1:
		var a := points[k]
		var b := points[k + 1]
		var n := clampi(int(a.distance_to(b) / step), 1, 8)
		var normal := (b - a).orthogonal().normalized()
		for i in n:
			var p := a.lerp(b, float(i) / n)
			if i > 0:
				p += normal * rand_signed(seed_value, idx) * wobble
			out.append(p)
			idx += 1
	out.append(points[points.size() - 1])
	return out


## Keeps only the first `t` (0..1) of a polyline's length. Used to draw strokes in.
static func trim(points: PackedVector2Array, t: float) -> PackedVector2Array:
	if t >= 1.0:
		return points
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	var target := total * clampf(t, 0.0, 1.0)
	var out := PackedVector2Array([points[0]])
	var acc := 0.0
	for i in range(1, points.size()):
		var d := points[i - 1].distance_to(points[i])
		if acc + d >= target:
			out.append(points[i - 1].lerp(points[i], (target - acc) / maxf(d, 0.001)))
			return out
		acc += d
		out.append(points[i])
	return out


## Draws a wobbly ink stroke through `points`. `reveal` < 1 draws it partially.
static func stroke(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float,
		seed_value: int, wobble := 1.3, reveal := 1.0) -> void:
	if points.size() < 2 or reveal <= 0.0:
		return
	var pts := trim(wobble_path(points, seed_value, wobble), reveal)
	if pts.size() >= 2:
		line(ci, pts, color, width)


static func circle_points(center: Vector2, radius: float, seed_value: int, wobble: float, segments := 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var start := rand01(seed_value, 99) * TAU
	for i in segments + 1:
		var a := start + TAU * i / segments
		var r := radius + rand_signed(seed_value, i % segments) * wobble
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	# A hand-drawn loop overshoots its start a little.
	var a_end := start + TAU * 1.07
	pts.append(center + Vector2(cos(a_end), sin(a_end)) * (radius + wobble * 0.8))
	return pts


static func circle(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float,
		seed_value: int, wobble := 1.0, reveal := 1.0) -> void:
	if reveal <= 0.0:
		return
	var pts := trim(circle_points(center, radius, seed_value, wobble), reveal)
	if pts.size() >= 2:
		line(ci, pts, color, width)


## A smooth hand-drawn loop round `center` with radii `radii` (an ellipse when they differ):
## enough points to look round at any size, its wobble a few slow bulges rather than per-point
## jitter, and it goes round a bit more than once, ending just off its start, like a pencil
## circling something. `turns` > 1 adds a second, looser pass. Boils if `seed_value` does.
static func loop_points(center: Vector2, radii: Vector2, seed_value: int, wobble: float, turns := 1.1) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var big := maxf(radii.x, radii.y)
	wobble = minf(wobble, minf(radii.x, radii.y) * 0.1) # a small loop wobbles less
	var per_turn := clampi(int(big * 0.6), 28, 120)
	var n := int(per_turn * turns)
	var start := rand01(seed_value, 99) * TAU
	var p1 := rand01(seed_value, 1) * TAU
	var p2 := rand01(seed_value, 2) * TAU
	var p3 := rand01(seed_value, 3) * TAU
	var drift := rand_signed(seed_value, 4) * wobble * 1.5 # The pass ends a little in or out.
	for i in n + 1:
		var k := float(i) / per_turn
		var a := start + TAU * k
		var bulge := wobble * (0.6 * sin(2.0 * a + p1) + 0.3 * sin(3.0 * a + p2) + 0.25 * sin(5.0 * a + p3))
		var off := bulge + drift * k
		pts.append(center + Vector2(cos(a) * (radii.x + off), sin(a) * (radii.y + off)))
	return pts


## Fills a circle with a messy zig-zag scribble.
static func scribble_fill(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float, seed_value: int) -> void:
	var pts := PackedVector2Array()
	var rows := 6
	for k in rows + 1:
		var y := -radius * 0.8 + radius * 1.6 * k / rows
		var half := sqrt(maxf(0.0, radius * radius - y * y)) * 0.85
		var side := -1.0 if k % 2 == 0 else 1.0
		pts.append(center + Vector2(side * half + rand_signed(seed_value, k) * 1.5, y + rand_signed(seed_value, k + 20) * 1.5))
	line(ci, pts, color, width)


## Highlighter-style glow: wide translucent strokes behind a shape.
static func glow(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float, strength: float) -> void:
	# A highlighter-style halo: a soft round brush dabbed along the stroke at even steps,
	# so it has no corners or spikes, and bends smoothly with the line.
	if points.size() < 2 or strength <= 0.0:
		return
	var r := width * 0.5 + 4.0 + 9.0 * strength
	var spacing := r * 0.55
	var c := color
	c.a = clampf(0.2 * strength, 0.0, 0.55)
	var tex := soft_brush()
	var carry := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var seg := points[i + 1] - a
		var length := seg.length()
		var t := carry
		while t <= length:
			var p := a + seg * (t / maxf(length, 0.001))
			ci.draw_texture_rect(tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, c)
			t += spacing
		carry = t - length
	ci.draw_texture_rect(tex, Rect2(points[points.size() - 1] - Vector2(r, r), Vector2(r, r) * 2.0), false, c)


static func glow_dot(ci: CanvasItem, center: Vector2, radius: float, color: Color, strength: float) -> void:
	if strength <= 0.0:
		return
	var r := radius + 12.0 * strength + 3.0
	var c := color
	c.a = clampf(0.65 * strength, 0.0, 0.9)
	ci.draw_texture_rect(soft_brush(), Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), false, c)


static var _brush: Texture2D

## A white dot fading smoothly to clear at its edge (shared by every glow).
static func soft_brush() -> Texture2D:
	if _brush == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_brush = t
	return _brush


## Draws text centered on `pos` in the handwriting font.
static func text(ci: CanvasItem, pos: Vector2, value: String, size: int, color: Color) -> void:
	if size <= 0:
		return # a popping-in label starts at size 0 (the text server logs an error for it)
	var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(FONT, pos - Vector2(w * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The drawing primitives every doodle is made of. Godot sends each draw_polyline or draw_circle
## to the GPU on its own (an antialiased polyline is even 3 calls), and a busy page has hundreds
## of them: that is what made phones and browsers stutter. Lines drawn segment by segment and
## circles built from 4-point pieces are merged into one call, however many there are.
static func line(ci: CanvasItem, points: PackedVector2Array, color: Color, width := 1.0) -> void:
	var n := points.size()
	if n < 2:
		return
	for i in n - 1:
		ci.draw_line(points[i], points[i + 1], color, width, true)
	# Thick opaque lines get round joints so the corners don't show notches. A gentle bend (a
	# wobble, a circle's segments) leaves a notch of under ~0.4 px, inside the line's soft edge:
	# those need none (notch = width * sin(bend / 2), so cos(bend) >= 1 - 0.32 / width²).
	if width >= 3.0 and color.a >= 0.99:
		var joint_cos := 1.0 - 0.32 / (width * width)
		for i in range(1, n - 1):
			var a := points[i] - points[i - 1]
			var b := points[i + 1] - points[i]
			if a.dot(b) < joint_cos * sqrt(a.length_squared() * b.length_squared()):
				disc(ci, points[i], width * 0.5, color)


## A filled circle that batches with lines (unlike draw_circle): an n-gon as a fan of quads
## from its first corner (n/2 - 1 of them), its corners' directions worked out once per n.
static func disc(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0 or color.a <= 0.0:
		return
	var n := clampi(int(radius * 0.35) * 2, 8, 72)
	var u: PackedVector2Array = _disc_units.get(n, PackedVector2Array())
	if u.is_empty():
		u.resize(n)
		for i in n:
			u[i] = Vector2.from_angle(TAU * i / n)
		_disc_units[n] = u
	var cols := PackedColorArray([color])
	var none := PackedVector2Array()
	var quad := PackedVector2Array([center + u[0] * radius, Vector2.ZERO, Vector2.ZERO, center + u[1] * radius])
	var k := 1
	while k < n - 1:
		quad[1] = quad[3]
		quad[2] = center + u[k + 1] * radius
		quad[3] = center + u[k + 2] * radius if k + 2 < n else quad[2]
		ci.draw_primitive(quad, cols, none)
		k += 2


static var _disc_units := {} ## n -> the n corner directions of disc()'s n-gon.


## An arc (like draw_arc) that batches with lines.
static func arc(ci: CanvasItem, center: Vector2, radius: float, from: float, to: float, segments: int,
		color: Color, width := 1.0, _antialiased := true) -> void:
	var pts := PackedVector2Array()
	for i in segments + 1:
		pts.append(center + Vector2.from_angle(lerpf(from, to, float(i) / segments)) * radius)
	line(ci, pts, color, width)


static var _dot_tex: Texture2D

## A filled circle drawn from a texture: one quad, and dots next to each other batch together.
## Best for things made only of dots (ink stains); next to lines, `disc` batches better.
static func dot(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if _dot_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(n * 0.5 - d, 0.0, 1.0)))
		_dot_tex = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_dot_tex, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


## `points` without repeated neighbours, or empty if fewer than 2 distinct points are left (a
## shrunken or degenerate shape: nothing to draw). For direct draw_polyline calls.
static func safe_points(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		if not p.is_finite():
			return PackedVector2Array()
		if out.is_empty() or out[out.size() - 1].distance_squared_to(p) > 0.000001:
			out.append(p)
	return out if out.size() >= 2 else PackedVector2Array()


## True if `points` is a polygon worth filling: at least 3 finite points enclosing some area.
## draw_colored_polygon on less fails to triangulate (or worse on some renderers).
static func safe_polygon(points: PackedVector2Array) -> bool:
	if points.size() < 3:
		return false
	var area := 0.0
	for i in points.size():
		if not points[i].is_finite():
			return false
		area += points[i].cross(points[(i + 1) % points.size()])
	return absf(area) > 0.02


## A filled convex shape (like draw_colored_polygon) that batches with lines: a fan from the
## first point. Only for convex shapes, or fans from a center point like a sword's sweep.
static func fill(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var n := points.size()
	if n < 3 or color.a <= 0.0:
		return
	var cols := PackedColorArray([color])
	var i := 1
	while i < n - 1:
		var last := points[i + 2] if i + 2 < n else points[i + 1]
		ci.draw_primitive(PackedVector2Array([points[0], points[i], points[i + 1], last]), cols, PackedVector2Array())
		i += 2
