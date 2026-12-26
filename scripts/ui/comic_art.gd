class_name ComicArt
extends RefCounted
## Comic-book drawing helpers for the story panels (see ComicScene): sound-effect bursts,
## speech bubbles, speed lines, halftone dots, and the big glass inkwell of Volume 1's ending.

const INK_POOL := Color(0.08, 0.06, 0.15, 0.95)
const INK_SHINE := Color(0.45, 0.4, 0.75, 0.7)
const GLASS := Color(0.78, 0.88, 0.96, 0.55)
const GOLD := Color(0.86, 0.66, 0.22)
const LABEL := Color(0.96, 0.9, 0.74)
const YELLOW := Color(1.0, 0.86, 0.25)


## Text with a thick dark outline, its left end at `pos` (baseline).
static func outlined(ci: CanvasItem, pos: Vector2, value: String, font_size: int, col: Color, outline := 6) -> void:
	ci.draw_string_outline(Ink.FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Ink.DARK_INK)
	ci.draw_string(Ink.FONT, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


## A sound effect ("GLUB!", "CLICK!"): a jagged star burst with big outlined letters, popping in
## with `pop` (0 = gone, 1 = full size; a little more = the overshoot of the pop).
static func burst(ci: CanvasItem, c: Vector2, value: String, font_size: int, fill: Color, text_col: Color,
		angle: float, pop: float) -> void:
	if pop <= 0.01:
		return
	ci.draw_set_transform(c, angle, Vector2.ONE * pop)
	var tw := Ink.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var rx := tw * 0.5 + font_size * 0.55
	var ry := font_size * 0.9
	var pts := PackedVector2Array()
	for i in 22:
		var a := TAU * i / 22.0
		var r := 1.0 if i % 2 == 0 else 0.74 + 0.06 * sin(i * 1.7)
		pts.append(Vector2(cos(a) * rx * r, sin(a) * ry * r))
	ci.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	ci.draw_polyline(pts, Ink.DARK_INK, 2.5, true)
	outlined(ci, Vector2(-tw * 0.5, font_size * 0.33), value, font_size, text_col, maxi(4, font_size / 6))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A round speech bubble centred on `c` with its tail pointing at `tail`.
static func bubble(ci: CanvasItem, c: Vector2, value: String, font_size: int, tail: Vector2, pop: float) -> void:
	if pop <= 0.05:
		return
	var tw := Ink.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var half := Vector2(tw * 0.5 + font_size * 0.6, font_size * 0.75) * pop
	var to := c.lerp(tail, pop)
	var side := (to - c).orthogonal().normalized() * half.y * 0.45
	var base := c + (to - c).normalized() * half.y * 0.6
	var tri := PackedVector2Array([base + side, to, base - side])
	ci.draw_colored_polygon(tri, Color.WHITE)
	ci.draw_polyline(PackedVector2Array([base + side, to, base - side]), Ink.DARK_INK, 2.5, true)
	var ring := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		ring.append(c + Vector2(cos(a) * half.x, sin(a) * half.y))
	ci.draw_colored_polygon(ring.slice(0, 32), Color.WHITE)
	ci.draw_polyline(ring, Ink.DARK_INK, 2.5, true)
	if pop > 0.7:
		ci.draw_string(Ink.FONT, c + Vector2(-tw * 0.5, font_size * 0.33), value, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, Color(Ink.DARK_INK, clampf((pop - 0.7) / 0.3, 0.0, 1.0)))


## Ease-out-back pop for a thing appearing at `start`, `dur` seconds long (0 before, ~1.1 at the
## peak, 1 after).
static func pop(t: float, start: float, dur := 0.25) -> float:
	var k := clampf((t - start) / dur, 0.0, 1.0)
	if k <= 0.0:
		return 0.0
	var c1 := 2.2
	return 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


## Shows between `start` and `stop`: pops in, then shrinks away.
static func window(t: float, start: float, stop: float) -> float:
	if t < start or t > stop:
		return 0.0
	return minf(pop(t, start), clampf((stop - t) / 0.15, 0.0, 1.0))


## Speed lines streaming away from `dir` behind something at `c`.
static func speed_lines(ci: CanvasItem, c: Vector2, dir: Vector2, length: float, spread: float, t: float, col: Color) -> void:
	var d := dir.normalized()
	var n := d.orthogonal()
	for i in 6:
		var off := (i - 2.5) / 2.5 * spread
		var shift := fposmod(t * 3.0 + i * 0.37, 1.0)
		var a := c + n * off - d * length * (0.15 + 0.3 * shift)
		var b := a - d * length * (0.35 + 0.25 * Ink.rand01(i, 7))
		ci.draw_line(a, b, col, 2.5, true)


## Lines rushing in toward `c` (something shrinking or being pulled in).
static func focus_lines(ci: CanvasItem, c: Vector2, r_out: float, r_in: float, t: float, col: Color) -> void:
	for i in 14:
		var a := TAU * i / 14.0 + 0.2 * sin(i * 3.1)
		var k := fposmod(t * 2.2 + i * 0.29, 1.0)
		var r1 := lerpf(r_out, r_in, k)
		var r2 := r1 + (r_out - r_in) * 0.3
		ci.draw_line(c + Vector2.from_angle(a) * r1, c + Vector2.from_angle(a) * r2, Color(col, col.a * (1.0 - k * 0.6)), 2.5, true)


## Printed-comic halftone dots in a corner of `r`, fading towards the middle. Over a whole
## screen that is ~1500 dots: they're baked once into a texture (white dots, tinted by `col`)
## and drawn as one quad, instead of 1500 draw_circle calls every frame.
static func halftone(ci: CanvasItem, r: Rect2, corner: Vector2, col: Color) -> void:
	var key := Vector4(r.size.x, r.size.y, corner.x - r.position.x, corner.y - r.position.y)
	var baked: Array = _halftones.get(key, [])
	if baked.is_empty():
		baked = _bake_halftone(r.size, corner - r.position)
		if _halftones.size() > 8:
			_halftones.clear()
		_halftones[key] = baked
	if baked[0] != null:
		ci.draw_texture_rect(baked[0], Rect2(r.position + Vector2(baked[1]), Vector2((baked[0] as Texture2D).get_size())), false, col)


const HALFTONE_STEP := 9.0
const HALFTONE_DOT := 2.4
const HALFTONE_LEVELS := 48 ## Dot sizes the bake tells apart (every 0.05 px).
static var _halftones := {} ## Vector4(size, corner) -> [texture or null, its offset in the rect]
static var _dot_stamps := {} ## Vector3i(size level, x and y quarter-pixel offsets) -> a 7x7 dot


## The dots of halftone() in a picture just big enough for them: [texture, offset in the rect].
## Each dot is filled like draw_circle fills it (pixels whose middle is inside, no soft edge).
static func _bake_halftone(size: Vector2, corner: Vector2) -> Array:
	var reach := minf(size.x, size.y) * 0.55
	var lo := Vector2(maxf(0.0, corner.x - reach), maxf(0.0, corner.y - reach)).floor() - Vector2(4, 4)
	var hi := Vector2(minf(size.x, corner.x + reach), minf(size.y, corner.y + reach)).ceil() + Vector2(4, 4)
	if hi.x <= lo.x or hi.y <= lo.y or reach <= 0.0:
		return [null, Vector2.ZERO]
	var out := Image.create(int(hi.x - lo.x), int(hi.y - lo.y), false, Image.FORMAT_RGBA8)
	var y := 0.0
	var row := 0
	while y < size.y:
		var x := HALFTONE_STEP * 0.5 if row % 2 == 1 else 0.0
		while x < size.x:
			var d := Vector2(x, y).distance_to(corner)
			if d < reach:
				var p := Vector2(x, y) - lo
				var at := p.floor()
				var key := Vector3i(roundi(HALFTONE_LEVELS * (1.0 - d / reach)), roundi((p.x - at.x) * 4.0) % 4, roundi((p.y - at.y) * 4.0) % 4)
				out.blend_rect(_dot_stamp(key), Rect2i(0, 0, 7, 7), Vector2i(at) - Vector2i(3, 3))
			x += HALFTONE_STEP
		y += HALFTONE_STEP
		row += 1
	return [ImageTexture.create_from_image(out), lo]


static func _dot_stamp(key: Vector3i) -> Image:
	var img: Image = _dot_stamps.get(key)
	if img == null:
		var rr := HALFTONE_DOT * key.x / float(HALFTONE_LEVELS)
		var c := Vector2(3.0 + key.y * 0.25, 3.0 + key.z * 0.25)
		img = Image.create(7, 7, false, Image.FORMAT_RGBA8)
		for py in 7:
			for px in 7:
				if Vector2(px + 0.5, py + 0.5).distance_squared_to(c) <= rr * rr:
					img.set_pixel(px, py, Color.WHITE)
		_dot_stamps[key] = img
	return img


## The ink pool a Kraken sinks into: a dark ellipse with a shiny rim.
static func pool(ci: CanvasItem, c: Vector2, rx: float, ry: float, t: float) -> void:
	if rx <= 3.0:
		return
	var pts := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry) * (1.0 + 0.05 * sin(a * 5.0 + t * 3.0)))
	ci.draw_colored_polygon(pts.slice(0, 28), INK_POOL)
	ci.draw_polyline(pts, Color(0.2, 0.15, 0.32), 2.0, true)
	Ink.arc(ci, c + Vector2(-rx * 0.1, -ry * 0.15), rx * 0.6, PI * 1.15, PI * 1.45, 6, INK_SHINE, 2.0)


## The big glass inkwell, its base centred on `pos`, `w` wide, turned by `rot` (0 = upright).
## `level` is how full of ink it is (0..1), `slosh` tilts the ink's surface. With `lid` the screw
## lid sits on its neck, raised by `lid_lift` and tipped by `lid_tilt`; `ridge` (0..1, repeating)
## turns its grip ridges round, so it looks like it is being twisted.
static func inkwell(ci: CanvasItem, pos: Vector2, rot: float, w: float, level: float, slosh: float,
		lid: bool, lid_lift: float, lid_tilt: float, ridge: float, seed_v: int) -> void:
	var xf := Transform2D(rot, pos)
	ci.draw_set_transform_matrix(xf)
	# A soft shadow under it.
	if absf(rot) < 0.3:
		ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(1.0, 0.25), 0.0, Vector2.ZERO))
		Ink.disc(ci, Vector2.ZERO, w * 0.62, Color(0.1, 0.08, 0.05, 0.22))
		ci.draw_set_transform_matrix(xf)
	var shape := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.42, 0.0), Vector2(-0.5, -0.08), Vector2(-0.5, -0.7), Vector2(-0.44, -0.82), Vector2(-0.27, -0.9),
			Vector2(-0.22, -0.94), Vector2(-0.22, -1.06), Vector2(0.22, -1.06), Vector2(0.22, -0.94), Vector2(0.27, -0.9),
			Vector2(0.44, -0.82), Vector2(0.5, -0.7), Vector2(0.5, -0.08), Vector2(0.42, 0.0)]:
		shape.append(p * w)
	ci.draw_colored_polygon(shape, GLASS)
	# The ink inside, its surface tilting as it sloshes.
	if level > 0.0:
		var top := -0.78 * w * level
		var ink := PackedVector2Array([Vector2(-0.4 * w, -0.04 * w), Vector2(-0.44 * w, -0.1 * w)])
		for i in 9:
			var f := i / 8.0
			var x := lerpf(-0.44, 0.44, f) * w
			ink.append(Vector2(x, top + (f - 0.5) * slosh * w * 0.3 + sin(f * 9.0 + slosh * 6.0) * w * 0.012))
		ink.append(Vector2(0.44 * w, -0.1 * w))
		ink.append(Vector2(0.4 * w, -0.04 * w))
		ci.draw_colored_polygon(ink, Color(0.13, 0.1, 0.32))
		ci.draw_line(ink[2], ink[10], Color(0.4, 0.36, 0.75), 2.0, true)
	# A paper label with INK on it.
	var lab := PackedVector2Array([Vector2(-0.34, -0.56) * w, Vector2(0.34, -0.56) * w, Vector2(0.34, -0.3) * w, Vector2(-0.34, -0.3) * w])
	ci.draw_colored_polygon(lab, LABEL)
	ci.draw_polyline(lab + PackedVector2Array([lab[0]]), Color(0.45, 0.32, 0.18), 2.0, true)
	var fs := int(w * 0.17)
	var tw := Ink.FONT.get_string_size("INK", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(Ink.FONT, Vector2(-tw * 0.5, -0.36 * w), "INK", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.35, 0.2, 0.12))
	# Glass shine and the pencil outline.
	ci.draw_line(Vector2(-0.4, -0.66) * w, Vector2(-0.4, -0.16) * w, Color(1, 1, 1, 0.75), w * 0.04, true)
	ci.draw_line(Vector2(-0.33, -0.8) * w, Vector2(-0.22, -0.86) * w, Color(1, 1, 1, 0.6), w * 0.025, true)
	Ink.stroke(ci, shape + PackedVector2Array([shape[0]]), Ink.DARK_INK, maxf(2.5, w * 0.025), seed_v, 0.7)
	if lid:
		ci.draw_set_transform_matrix(xf * Transform2D(lid_tilt, Vector2(0.0, -1.04 * w - lid_lift)))
		var cap := Rect2(Vector2(-0.29, -0.2) * w, Vector2(0.58, 0.2) * w)
		ci.draw_rect(cap, GOLD)
		ci.draw_rect(Rect2(cap.position, Vector2(cap.size.x, cap.size.y * 0.22)), GOLD.lightened(0.3))
		for i in 8:
			# Grip ridges, rolling round as it turns.
			var f := fposmod(i / 8.0 + ridge, 1.0)
			var x := -cos(f * PI) * cap.size.x * 0.46
			ci.draw_line(Vector2(x, cap.position.y + cap.size.y * 0.3), Vector2(x, cap.end.y - 2.0), Color(0.5, 0.35, 0.1, sin(f * PI)), maxf(2.0, w * 0.018), true)
		var box := PackedVector2Array([cap.position, Vector2(cap.end.x, cap.position.y), cap.end, Vector2(cap.position.x, cap.end.y), cap.position])
		Ink.stroke(ci, box, Ink.DARK_INK, maxf(2.5, w * 0.025), seed_v + 3, 0.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A pair of glowing eyes in the dark, `open` 0..1 (squashed shut to wide open), angry brows.
static func eyes(ci: CanvasItem, c: Vector2, gap: float, r: float, open: float, col: Color) -> void:
	if open <= 0.0:
		return
	for j in 2:
		var e := c + Vector2((j - 0.5) * gap, 0)
		Ink.glow_dot(ci, e, r * 1.6, col, open)
		ci.draw_set_transform(e, 0.0, Vector2(1.0, maxf(0.08, open)))
		Ink.disc(ci, Vector2.ZERO, r, col)
		Ink.disc(ci, Vector2(0, r * 0.15), r * 0.42, Color(0.1, 0.05, 0.05))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var s := -1.0 if j == 0 else 1.0
		ci.draw_line(e + Vector2(-s * r * 1.2, -r * 1.6), e + Vector2(s * r * 0.9, -r * 1.05), col, maxf(2.0, r * 0.35), true)
