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
		ci.draw_polyline(pts, color, width, true)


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
		ci.draw_polyline(pts, color, width, true)


## Fills a circle with a messy zig-zag scribble.
static func scribble_fill(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float, seed_value: int) -> void:
	var pts := PackedVector2Array()
	var rows := 6
	for k in rows + 1:
		var y := -radius * 0.8 + radius * 1.6 * k / rows
		var half := sqrt(maxf(0.0, radius * radius - y * y)) * 0.85
		var side := -1.0 if k % 2 == 0 else 1.0
		pts.append(center + Vector2(side * half + rand_signed(seed_value, k) * 1.5, y + rand_signed(seed_value, k + 20) * 1.5))
	ci.draw_polyline(pts, color, width, true)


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
	var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(FONT, pos - Vector2(w * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
