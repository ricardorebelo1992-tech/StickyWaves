class_name NoteIcon
extends RefCounted
## A little pencil picture for each Margin Note, so a power reads at a glance: a sharp pencil
## tip for damage, a lightning bolt for speed, a heart for HP, a shield for armor, a shaving
## curl for shavings, a widening ring, a star burst for crits, a battery for skills, a sticker,
## a running friend, a plaster for healing. Notes with a downside get a small red minus heart.

const HEART := Color("e0413a")
const GOLD := Color("e8b52e")
const BLUE := Color("3a7bd5")
const GREEN := Color("3fae5a")


## The effect a note is drawn as: its first effect that isn't a downside.
static func main_effect(id: String) -> String:
	var fx: Dictionary = GameState.note_def(id).get("effects", {})
	for k: String in fx:
		if float(fx[k]) > 0.0:
			return k
	return String(fx.keys()[0]) if not fx.is_empty() else ""


## True if the note also costs something (a negative effect).
static func has_cost(id: String) -> bool:
	var fx: Dictionary = GameState.note_def(id).get("effects", {})
	for k: String in fx:
		if float(fx[k]) < 0.0:
			return true
	return false


## Draws note `id`'s picture centred on `c`, about `r` pixels in radius.
static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, seed_v := 5) -> void:
	_effect(ci, main_effect(id), c, r, seed_v)
	if has_cost(id):
		var p := c + Vector2(r * 0.72, r * 0.72)
		_heart(ci, p, r * 0.36, Color(HEART, 0.9), seed_v + 40)
		Ink.stroke(ci, PackedVector2Array([p + Vector2(-r * 0.18, 0), p + Vector2(r * 0.18, 0)]), Color.WHITE, maxf(2.0, r * 0.09), seed_v + 41, 0.2)


## Draws just the picture for effect `fx` ("damage", "max_hp", "ring"...), no downside mark.
static func effect(ci: CanvasItem, fx: String, c: Vector2, r: float, seed_v := 5) -> void:
	_effect(ci, fx, c, r, seed_v)


static func _effect(ci: CanvasItem, fx: String, c: Vector2, r: float, s: int) -> void:
	var ink := Ink.DARK_INK
	var w := maxf(2.0, r * 0.12)
	match fx:
		"damage":
			# A sharpened pencil pointing up-right.
			var a := c + Vector2(-r * 0.7, r * 0.7)
			var b := c + Vector2(r * 0.35, -r * 0.35)
			var n := (b - a).normalized().orthogonal() * r * 0.22
			Ink.fill(ci, PackedVector2Array([a + n, b + n, b - n, a - n]), GOLD)
			Ink.fill(ci, PackedVector2Array([b + n, c + Vector2(r * 0.75, -r * 0.75), b - n]), Color("f2d6a8"))
			Ink.disc(ci, c + Vector2(r * 0.68, -r * 0.68), r * 0.1, ink)
			Ink.stroke(ci, PackedVector2Array([a + n, b + n, c + Vector2(r * 0.75, -r * 0.75), b - n, a - n, a + n]), ink, w, s, 0.4)
		"attack_speed":
			var bolt := PackedVector2Array([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.45, r * 0.1), c + Vector2(0, r * 0.1),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.5, -r * 0.15), c + Vector2(0, -r * 0.15)])
			Ink.fill(ci, bolt, GOLD)
			var line := bolt.duplicate()
			line.append(bolt[0])
			Ink.stroke(ci, line, ink, w, s, 0.4)
		"max_hp":
			_heart(ci, c, r, HEART, s)
		"armor":
			var sh := PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.75), c + Vector2(r * 0.75, -r * 0.75), c + Vector2(r * 0.7, r * 0.05),
				c + Vector2(0, r), c + Vector2(-r * 0.7, r * 0.05)])
			Ink.fill(ci, sh, BLUE)
			var line := sh.duplicate()
			line.append(sh[0])
			Ink.stroke(ci, line, ink, w, s, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.7)]), Color(1, 1, 1, 0.7), w, s + 1, 0.3)
		"shavings":
			# A curly pencil shaving with a coloured edge.
			var pts := PackedVector2Array()
			for i in 24:
				var t := i / 23.0
				var ang := t * TAU * 1.6
				pts.append(c + Vector2.from_angle(ang) * r * (0.15 + 0.8 * t))
			Ink.stroke(ci, pts, Color("d98b3a"), w * 2.2, s, 0.3)
			Ink.stroke(ci, pts, ink, w * 0.6, s + 1, 0.3)
		"ring":
			Ink.circle(ci, c, r * 0.55, ink, w, s, 0.4)
			for k in 4:
				var d := Vector2.from_angle(TAU * k / 4.0 + PI * 0.25)
				var p := c + d * r * 0.75
				Ink.stroke(ci, PackedVector2Array([p, p + d * r * 0.3]), BLUE, w, s + k, 0.2)
				Ink.stroke(ci, PackedVector2Array([p + d * r * 0.3 + d.orthogonal() * r * 0.13, p + d * r * 0.3, p + d * r * 0.3 - d.orthogonal() * r * 0.13]), BLUE, w, s + 10 + k, 0.2)
		"crit":
			var star := PackedVector2Array()
			for k in 16:
				var rr := r if k % 2 == 0 else r * 0.45
				star.append(c + Vector2.from_angle(-PI * 0.5 + TAU * k / 16.0) * rr)
			Ink.fill(ci, star, Color("ffd23a"))
			var line := star.duplicate()
			line.append(star[0])
			Ink.stroke(ci, line, ink, w, s, 0.3)
			Ink.text(ci, c + Vector2(0, r * 0.25), "!", int(r * 0.9), ink)
		"skill_charge":
			var body := Rect2(c + Vector2(-r * 0.45, -r * 0.7), Vector2(r * 0.9, r * 1.5))
			Ink.fill(ci, PackedVector2Array([body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y)]), Color(1, 1, 1, 0.6))
			var fill := Rect2(body.position + Vector2(0, body.size.y * 0.35), Vector2(body.size.x, body.size.y * 0.65))
			Ink.fill(ci, PackedVector2Array([fill.position, Vector2(fill.end.x, fill.position.y), fill.end, Vector2(fill.position.x, fill.end.y)]), GREEN)
			Ink.stroke(ci, PackedVector2Array([body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y), body.position]), ink, w, s, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.15, -r * 0.85), c + Vector2(r * 0.15, -r * 0.85)]), ink, w * 1.4, s + 1, 0.2)
		"sticker_drops":
			var st := PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.75), c + Vector2(r * 0.75, -r * 0.75), c + Vector2(r * 0.75, r * 0.3),
				c + Vector2(r * 0.3, r * 0.75), c + Vector2(-r * 0.75, r * 0.75)])
			Ink.fill(ci, st, Color("ec6fae"))
			var line := st.duplicate()
			line.append(st[0])
			Ink.stroke(ci, line, ink, w, s, 0.3)
			Ink.fill(ci, PackedVector2Array([c + Vector2(r * 0.75, r * 0.3), c + Vector2(r * 0.3, r * 0.3), c + Vector2(r * 0.3, r * 0.75)]), Color(1, 1, 1, 0.8))
			Ink.text(ci, c + Vector2(-r * 0.1, r * 0.2), "★", int(r * 0.8), Color.WHITE)
		"friend_speed":
			# A little running friend with speed lines.
			Ink.circle(ci, c + Vector2(r * 0.15, -r * 0.55), r * 0.25, GREEN.darkened(0.2), w, s, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(r * 0.1, -r * 0.3), c + Vector2(-r * 0.05, r * 0.3)]), GREEN.darkened(0.2), w, s + 1, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.05, r * 0.3), c + Vector2(-r * 0.45, r * 0.8)]), GREEN.darkened(0.2), w, s + 2, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.05, r * 0.3), c + Vector2(r * 0.4, r * 0.75)]), GREEN.darkened(0.2), w, s + 3, 0.3)
			for k in 3:
				var y := -r * 0.3 + k * r * 0.3
				Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.95, y), c + Vector2(-r * 0.5, y)]), ink, w * 0.7, s + 4 + k, 0.2)
		"page_heal":
			# A plaster.
			var t := Transform2D(-0.6, c)
			var pts := PackedVector2Array([Vector2(-r, -r * 0.35), Vector2(r, -r * 0.35), Vector2(r, r * 0.35), Vector2(-r, r * 0.35)])
			pts = t * pts
			Ink.fill(ci, pts, Color("f2c9a0"))
			var line := pts.duplicate()
			line.append(pts[0])
			Ink.stroke(ci, line, ink, w, s, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.2, 0), c + Vector2(r * 0.2, 0)]), HEART, w * 1.3, s + 1, 0.1)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -r * 0.2), c + Vector2(0, r * 0.2)]), HEART, w * 1.3, s + 2, 0.1)
		"rings":
			rings(ci, c, r, Time.get_ticks_msec() / 1000.0, s)
		_:
			Ink.circle(ci, c, r * 0.7, ink, w, s, 0.4)


static func _heart(ci: CanvasItem, c: Vector2, r: float, col: Color, s: int) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(c + Vector2(x, y) * (r / 17.0))
	Ink.fill(ci, pts, col)
	var line := pts.duplicate()
	line.append(pts[0])
	Ink.stroke(ci, line, Ink.DARK_INK, maxf(1.5, r * 0.1), s, 0.3)


## Second Circle, as a little film that loops: the Doodle in its ring of six weapons, then a
## second ring grows out of it, three new slots pop on, weapons drop into them, and the whole
## picture shrinks a bit as it goes (the fight zooming out). `t` in seconds.
static func rings(ci: CanvasItem, c: Vector2, r: float, t: float, s := 5, alpha := 1.0) -> void:
	const LOOP := 3.2
	var k := fmod(t, LOOP) / LOOP
	var grow := smoothstep(0.08, 0.42, k)
	var fade := (1.0 - smoothstep(0.9, 1.0, k)) * alpha
	var zoom := lerpf(1.25, 1.0, grow) # zoomed in on one ring, then out to see both
	var ink := Color(Ink.DARK_INK, alpha)
	var w := maxf(1.5, r * 0.07)
	var inner := r * 0.44 * zoom
	var outer := lerpf(inner, r * 0.9, grow)
	var spin := t * 0.9
	# The Doodle: a little stick figure in the middle.
	var hr := r * 0.075 * zoom
	var hip := c + Vector2(0, hr * 1.6)
	Ink.circle(ci, c + Vector2(0, -hr * 1.6), hr, ink, w * 0.7, s, 0.2)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -hr * 0.6), hip]), ink, w * 0.7, s + 1, 0.1)
	Ink.stroke(ci, PackedVector2Array([hip + Vector2(-hr * 0.9, hr * 1.5), hip, hip + Vector2(hr * 0.9, hr * 1.5)]), ink, w * 0.7, s + 5, 0.1)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-hr * 1.1, hr * 0.6), c, c + Vector2(hr * 1.1, hr * 0.6)]), ink, w * 0.7, s + 6, 0.1)
	# Its own ring and six weapon pips riding it.
	_ring(ci, c, inner, Color(Ink.PENCIL, 0.9 * alpha), w, s + 2)
	var cols := [Color("9aa3ad"), Color("3fae5a"), Color("3a7bd5"), Color("9aa3ad"), Color("8a4fd0"), Color("3fae5a")]
	for i in 6:
		_pip(ci, c + Vector2.from_angle(spin + TAU * i / 6.0) * inner, r * 0.085 * zoom, Color(cols[i], alpha), w * 0.6)
	if grow <= 0.0:
		return
	# The new ring, growing out, with arrows pushing it outward while it grows.
	_ring(ci, c, outer, Color(GOLD.darkened(0.25), fade), w * 1.2, s + 3)
	if grow < 1.0:
		for i in 4:
			var d := Vector2.from_angle(TAU * i / 4.0 + PI * 0.25)
			var p := c + d * (outer + r * 0.06)
			Ink.stroke(ci, PackedVector2Array([p + d.orthogonal() * r * 0.1 - d * r * 0.08, p, p - d.orthogonal() * r * 0.1 - d * r * 0.08]), Color(BLUE, (1.0 - grow) * alpha), w, s + 4 + i, 0.2)
	# Three new slots pop on, then weapons drop in, one after another (gold = new).
	for i in 3:
		var at := c + Vector2.from_angle(-spin * 0.7 + TAU * (i + 0.5) / 3.0) * outer
		var pop := smoothstep(0.42 + i * 0.07, 0.5 + i * 0.07, k)
		if pop <= 0.0:
			continue
		var sr := r * 0.12 * (0.6 + 0.4 * pop) * zoom * 0.9
		var filled := smoothstep(0.62 + i * 0.07, 0.68 + i * 0.07, k)
		if filled <= 0.0:
			Ink.disc(ci, at, sr, Color(Ink.PAPER, 0.95 * fade))
			Ink.circle(ci, at, sr, Color(Ink.PENCIL, fade), w * 0.6, s + 10 + i, 0.4)
		else:
			var drop := at + Vector2(0, -r * 0.3 * (1.0 - filled))
			Ink.glow_dot(ci, drop, sr * 1.4, Color(GOLD, 0.6 * fade), 0.6)
			_pip(ci, drop, sr, Color(GOLD, fade), w * 0.6)


## A smooth pencil circle (more points on a bigger one, so it never looks like a polygon).
static func _ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float, s: int) -> void:
	Ink.line(ci, Ink.circle_points(c, r, s, minf(1.0, r * 0.02), maxi(14, int(r / 3.5))), col, w)


static func _pip(ci: CanvasItem, p: Vector2, r: float, col: Color, w: float) -> void:
	Ink.disc(ci, p, r, col)
	Ink.circle(ci, p, r, Color(Ink.DARK_INK, col.a), maxf(1.0, w), 3, 0.2)
