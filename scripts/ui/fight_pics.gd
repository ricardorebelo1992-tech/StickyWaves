class_name FightPics
extends RefCounted
## The in-fight announcements as little moving pictures (drawn on an AnnouncePic card), so
## nobody has to read "Last page of Book 3! The Big Spill is coming!" mid-fight:
##   last_page   a red page box pulsing with the boss's angry face, the ticked pages leading to it
##   boss        (the boss's own drawing slides in; AnnouncePic draws its name under it)
##   page        the page number on a sheet, and how they come (arrows in from every side, rows)
##   event       the event's icon (ink rain, wind, coffee, lights out, two crowns) + one word
##   elite       a crown drops onto a Scribble and sparkles
##   elite_down  the Scribble poofs, its crown tumbles off, a tick
##   charge      Scribbles rushing in at the Doodle from both sides
##   machine     a Machine part: bolted on (+) or broken off (red X)
##   kraken      the Kraken's head rising from its ink pool in a red target, or sinking back
##   parrot      a shaving with wings flapping off the card, and "-n"
## Every function draws inside `size` (the card), `t` is the card's age in seconds.

## One word at most for each page event (the icon says the rest).
const EVENT_TAGS := {"ink_rain": "Rain!", "windy": "Wind!", "coffee": "Slow!", "lights_out": "Dark!",
	"double_elites": "×2"}
const GOLD := Color("e8b52e")
const POOL := Color("3a2f5c")


static func card_size(kind: String, info: Dictionary) -> Vector2:
	match kind:
		"boss", "rage":
			return Vector2(470, 270)
		"last_page":
			return Vector2(300, 140)
		"page":
			return Vector2(150, 110) if String(info.get("pattern", "trickle")) == "trickle" else Vector2(250, 110)
		"event":
			return Vector2(260, 130)
		"charge":
			return Vector2(280, 120)
		"parrot":
			return Vector2(250, 110)
		"machine", "kraken":
			return Vector2(220, 140)
		"elite", "elite_down":
			return Vector2(180, 150)
	return Vector2(200, 150)


static func draw(ci: CanvasItem, kind: String, info: Dictionary, size: Vector2, t: float, s: int) -> void:
	match kind:
		"last_page":
			last_page(ci, size, t, s)
		"page":
			page(ci, int(info.get("page", 1)), String(info.get("pattern", "trickle")), size, t, s)
		"event":
			event(ci, String(info.get("id", "")), size, t, s)
		"elite":
			elite(ci, size, t, s)
		"elite_down":
			elite_down(ci, size, t, s)
		"charge":
			charge(ci, size, t, s)
		"machine":
			machine(ci, String(info.get("part", "legs")), bool(info.get("broke", false)), size, t, s)
		"kraken":
			kraken(ci, bool(info.get("up", true)), size, t, s)
		"parrot":
			parrot(ci, int(info.get("amount", 0)), size, t, s)


## On a dark page (the chalkboard) a soft pale glow behind something dark, so it doesn't vanish.
static func dark_halo(ci: CanvasItem, c: Vector2, r: float) -> void:
	if r > 1.0 and Ink.PAPER.get_luminance() < 0.4:
		Ink.glow_dot(ci, c, r, Color("f4f1e6"), 0.55)


static func _box(ci: CanvasItem, r: Rect2, col: Color, w: float, s: int) -> void:
	Ink.stroke(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y), r.position]), col, w, s, 0.8)


## An angry little face (the boss page's mark in the HUD), `r` in radius.
static func angry_face(ci: CanvasItem, c: Vector2, r: float, col: Color, s: int) -> void:
	Ink.circle(ci, c, r, col, maxf(2.0, r * 0.12), s, 0.8)
	var w := maxf(2.0, r * 0.11)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.4), c + Vector2(-r * 0.12, -r * 0.15)]), col, w, s + 1, 0.2)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(r * 0.55, -r * 0.4), c + Vector2(r * 0.12, -r * 0.15)]), col, w, s + 2, 0.2)
	Ink.disc(ci, c + Vector2(-r * 0.3, r * 0.02), r * 0.1, col)
	Ink.disc(ci, c + Vector2(r * 0.3, r * 0.02), r * 0.1, col)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.4, r * 0.5), c + Vector2(0, r * 0.32), c + Vector2(r * 0.4, r * 0.5)]), col, w, s + 3, 0.3)


## The Book's pages as boxes: three ticked ones, dots, then the last page, big, red and pulsing,
## with rings of red going out from it like a warning light.
static func last_page(ci: CanvasItem, size: Vector2, t: float, s: int) -> void:
	var ink := Ink.PLAYER
	var y := size.y * 0.5
	for i in 3:
		var k := clampf((t - 0.05 - i * 0.07) / 0.15, 0.0, 1.0)
		if k <= 0.0:
			continue
		var r := Rect2(Vector2(24 + i * 34, y - 12), Vector2(24, 24))
		_box(ci, r, Color(ink, 0.7 * k), 2.2, s + i)
		Pics.tick(ci, r.get_center(), 9.0, Color(ink, 0.8), s + 10 + i, k)
	for i in 3:
		Ink.disc(ci, Vector2(130 + i * 12, y), 2.6, Color(ink, 0.5 * clampf((t - 0.3) / 0.1, 0.0, 1.0)))
	var c := Vector2(size.x - 82, y)
	var appear := clampf((t - 0.3) / 0.25, 0.0, 1.0)
	if appear <= 0.0:
		return
	var beat := 0.5 + 0.5 * sin(t * 9.0)
	var half := 38.0 * (appear + sin(appear * PI) * 0.3) * (1.0 + 0.08 * beat)
	for j in 2: # warning rings
		var k := fposmod(t * 1.4 + j * 0.5, 1.0)
		Ink.circle(ci, c, half * (1.2 + k * 0.9), Color(Ink.HIT, 0.45 * (1.0 - k) * appear), 3.0, s + 30 + j, 1.5)
	var r := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
	Ink.glow_dot(ci, c, half * 1.2, Ink.HIT, 0.25 + 0.35 * beat)
	ci.draw_rect(r, Color(Ink.HIT, 0.15 + 0.2 * beat))
	_box(ci, r, Ink.HIT, 4.5, s + 40)
	angry_face(ci, c, half * 0.62, Ink.HIT, s + 50)


## The page number on a little sheet; for swarms, rows and rings, how they come next to it.
static func page(ci: CanvasItem, n: int, pattern: String, size: Vector2, t: float, s: int) -> void:
	var ink := Ink.PLAYER
	var sheet := Rect2(Vector2(28, 16), Vector2(86, size.y - 32))
	if pattern == "trickle":
		sheet.position.x = (size.x - sheet.size.x) * 0.5
	ci.draw_rect(sheet, Color(Ink.PAPER.lerp(Color.WHITE, 0.25), 1.0))
	for i in 4:
		var ly := sheet.position.y + 18 + i * 16
		ci.draw_line(Vector2(sheet.position.x + 4, ly), Vector2(sheet.end.x - 4, ly), Ink.RULE, 1.5)
	_box(ci, sheet, ink, 2.5, s)
	var k := clampf((t - 0.1) / 0.25, 0.0, 1.0)
	var big := int(lerpf(70.0, 52.0, k))
	Ink.text(ci, sheet.get_center() + Vector2(0, big * 0.36), str(n), big, Color(ink, k))
	var c := Vector2(size.x - 66, size.y * 0.5)
	match pattern:
		"swarm", "ring":
			# Arrows in from every side, at a little Doodle dot in the middle.
			Ink.disc(ci, c, 6.0, ink)
			for i in (8 if pattern == "ring" else 4):
				var a := TAU * i / (8.0 if pattern == "ring" else 4.0) + PI * 0.25
				var d := Vector2.from_angle(a)
				var run := fposmod(t * 1.3 + i * 0.13, 1.0)
				var tip := c + d * lerpf(46.0, 16.0, run)
				var col := Color(Ink.HIT, 0.9 * sin(run * PI) + 0.1)
				Ink.stroke(ci, PackedVector2Array([tip + d * 18.0, tip]), col, 3.0, s + i, 0.3)
				Ink.stroke(ci, PackedVector2Array([tip + d.rotated(0.6) * 8.0, tip, tip + d.rotated(-0.6) * 8.0]), col, 3.0, s + 9 + i, 0.2)
		"rows":
			# Lines of little Scribble dots marching down.
			for row in 3:
				var yy := fposmod(t * 30.0 + row * 26.0, 78.0) + c.y - 39.0
				var a := sin(clampf((yy - c.y + 39.0) / 78.0, 0.0, 1.0) * PI)
				for i in 4:
					Ink.disc(ci, Vector2(c.x - 33 + i * 22, yy), 6.0, Color(HintPics.SCRIBBLE, a))


## A page event: its picture on the left, one word on the right.
static func event(ci: CanvasItem, id: String, size: Vector2, t: float, s: int) -> void:
	var c := Vector2(76, size.y * 0.5)
	event_icon(ci, id, c, 50.0, t, s)
	var k := clampf((t - 0.25) / 0.2, 0.0, 1.0)
	if k > 0.0:
		var tag := String(EVENT_TAGS.get(id, "!"))
		var fs := int(lerpf(64.0, 46.0, k))
		Ink.text(ci, Vector2(190, size.y * 0.5 + fs * 0.34), tag, fs, Color(Ink.HIT if id == "double_elites" else Ink.PLAYER, k))


## A page event's moving picture, about `r` in radius around `c`.
static func event_icon(ci: CanvasItem, id: String, c: Vector2, r: float, t: float, s: int) -> void:
	match id:
		"ink_rain":
			# An ink cloud dripping blots; each drop's shadow grows on the ground before it lands.
			var cloud := c + Vector2(0, -r * 0.55)
			for p: Vector2 in [Vector2(-0.45, 0.05), Vector2(0, -0.12), Vector2(0.45, 0.05)]:
				Ink.disc(ci, cloud + p * r, r * 0.36, Pics.ink_blue().darkened(0.2))
			var ground := c.y + r * 0.85
			for i in 3:
				var k := fposmod(t * 1.1 + i * 0.33, 1.0)
				var x := c.x + (i - 1) * r * 0.5
				Ink.disc(ci, Vector2(x, ground), r * 0.06 + r * 0.16 * k, Color(0, 0, 0, 0.15 + 0.25 * k))
				Pics.ink_drop(ci, Vector2(x, lerpf(cloud.y + r * 0.3, ground - r * 0.1, k * k)), r * 0.28, s + i)
		"windy":
			# Wind curls blowing across, and a shot being bent off course.
			for i in 3:
				var y := c.y + (i - 1) * r * 0.45
				var x0 := c.x - r + fposmod(t * 60.0 + i * 23.0, 30.0) - 15.0
				var pts := PackedVector2Array()
				for j in 9:
					pts.append(Vector2(x0 + j * r * 0.2, y + sin(j * 0.9 + t * 6.0 + i) * r * 0.08))
				var end := pts[pts.size() - 1]
				for j in 6: # the curl at the end
					pts.append(end + Vector2(cos(-PI * 0.5 + j * 0.9) * r * 0.14, sin(-PI * 0.5 + j * 0.9) * r * 0.14 - r * 0.14) + Vector2(0, r * 0.14))
				Ink.stroke(ci, pts, Color(Ink.PLAYER, 0.75), 3.0, s + i, 0.4)
		"coffee":
			var k := 0.85 + 0.15 * sin(t * 3.0)
			var puddle := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				puddle.append(c + Vector2(0, r * 0.62) + Vector2(cos(a) * r * 0.95 * k, sin(a) * r * 0.28))
			Ink.fill(ci, puddle, Color("8a5a2b", 0.55))
			Pics.coffee(ci, c + Vector2(0, -r * 0.1), r * 1.1, s, t)
		"lights_out":
			# A dark page; only a small circle around the Doodle is lit, eyes blink in the dark.
			Ink.disc(ci, c, r * 1.05, Color("0b0e18"))
			Ink.glow_dot(ci, c + Vector2(0, r * 0.15), r * 0.55, Color("f3d36b"), 0.6)
			HintPics._doodle(ci, c + Vector2(0, r * 0.5), r * 0.62, t * 2.0, Color("f4f1e6"))
			for i in 3:
				var blink := 0.0 if fposmod(t * 0.9 + i * 0.37, 1.0) < 0.12 else 1.0
				var e := c + Vector2.from_angle(-PI * 0.85 + i * 0.85) * r * 0.75
				for side: float in [-1.0, 1.0]:
					Ink.disc(ci, e + Vector2(side * r * 0.08, 0), r * 0.05 * blink, Color("ffef7a"))
		"double_elites":
			for i in 2:
				var hop := absf(sin(t * 5.0 + i * PI * 0.5)) * r * 0.2
				var at := c + Vector2((i - 0.5) * r * 0.95, -hop)
				Ink.glow_dot(ci, at, r * 0.45, GOLD, 0.4)
				Pics.crown(ci, at, r * 0.8, s + i * 5)
		_:
			HintPics._bang(ci, c, r * 0.6)


## A crown drops onto a Scribble, sparkles fly when it lands.
static func elite(ci: CanvasItem, size: Vector2, t: float, s: int) -> void:
	var body := Vector2(size.x * 0.5, size.y - 46)
	HintPics._scribble(ci, body, 30.0, s, sin(t * 6.0) * 3.0)
	var top := body + Vector2(0, -38)
	var fall := clampf((t - 0.15) / 0.3, 0.0, 1.0)
	var land := clampf((t - 0.45) / 0.3, 0.0, 1.0)
	var at := Vector2(top.x, lerpf(-30.0, top.y, fall * fall))
	var sq := 1.0 + sin(land * PI) * 0.35
	Ink.glow_dot(ci, top, 40.0 * land, GOLD, 0.5 * (1.0 - land * 0.4))
	ci.draw_set_transform(at, 0.0, Vector2(sq, 1.0 / sq))
	Pics.crown(ci, Vector2.ZERO, 54.0, s + 3)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if land > 0.0 and land < 1.0:
		for i in 8:
			var d := Vector2.from_angle(-PI + i * PI / 7.0)
			var a := top + d * lerpf(28.0, 60.0, land)
			ci.draw_line(a, a + d * 12.0 * (1.0 - land), Color(GOLD.darkened(0.1), 1.0 - land), 3.0, true)


## The Elite poofs, its crown tumbling off; a tick lands.
static func elite_down(ci: CanvasItem, size: Vector2, t: float, s: int) -> void:
	var body := Vector2(size.x * 0.5, size.y - 46)
	var poof := clampf(t / 0.35, 0.0, 1.0)
	if poof < 1.0:
		HintPics._scribble(ci, body, 30.0 * (1.0 - poof * 0.8), s, 0.0)
	for i in 7:
		var d := Vector2.from_angle(TAU * i / 7.0)
		Ink.disc(ci, body + d * (10.0 + 40.0 * poof), 5.0 * (1.0 - poof * 0.6), Color(HintPics.SCRIBBLE, 0.5 * (1.0 - poof * 0.7)))
	var k := clampf(t / 0.9, 0.0, 1.0)
	var at := body + Vector2(-60.0 * k, -40.0 - 70.0 * sin(k * PI * 0.8) + 60.0 * k * k)
	ci.draw_set_transform(at, -k * 2.6, Vector2.ONE)
	Pics.crown(ci, Vector2.ZERO, 46.0, s + 3)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tk := clampf((t - 0.4) / 0.2, 0.0, 1.0)
	if tk > 0.0:
		Pics.tick_stamp(ci, Vector2(size.x - 44, 44), 26.0 * (tk + sin(tk * PI) * 0.3), s + 9)


## Scribbles rushing in from both sides at the Doodle, with speed lines.
static func charge(ci: CanvasItem, size: Vector2, t: float, s: int) -> void:
	var mid := Vector2(size.x * 0.5, size.y - 22)
	HintPics._doodle(ci, mid, 62.0, 0.0, Ink.PLAYER)
	var run := fposmod(t * 0.9, 1.0)
	for side: float in [-1.0, 1.0]:
		for i in 2:
			var k := clampf(run * 1.3 - i * 0.25, 0.0, 1.0)
			var x := mid.x + side * lerpf(size.x * 0.48, 44.0 + i * 34.0, ease(k, 0.6))
			var c := Vector2(x, mid.y - 28 - i * 6)
			HintPics._scribble(ci, c, 17.0, s + i * 3 + int(side), sin(t * 14.0 + i) * 3.0)
			for j in 3:
				var y := c.y - 10 + j * 10
				var x0 := c.x + side * 24.0
				ci.draw_line(Vector2(x0, y), Vector2(x0 + side * 18.0, y), Color(Ink.PLAYER, 0.5), 2.0, true)


## The Machine: its box body and a part (legs, arms, cannon) bolting on, or breaking off.
static func machine(ci: CanvasItem, part: String, broke: bool, size: Vector2, t: float, s: int) -> void:
	var ink := Ink.PLAYER
	var body := Rect2(Vector2(size.x * 0.5 - 34, 18), Vector2(68, 50))
	ci.draw_rect(body, Color("cfe0f7", 0.5))
	_box(ci, body, ink, 3.0, s)
	Ink.disc(ci, body.position + Vector2(22, 20), 4.5, ink)
	Ink.disc(ci, body.position + Vector2(46, 20), 4.5, ink)
	var k := clampf((t - 0.1) / 0.35, 0.0, 1.0)
	var off := Vector2.ZERO
	var rot := 0.0
	var alpha := 1.0
	if broke:
		var fall := clampf((t - 0.35) / 0.7, 0.0, 1.0)
		off = Vector2(fall * 24.0, fall * fall * 22.0) + Vector2(sin(t * 50.0) * 3.0 * (1.0 - fall), 0)
		rot = fall * 0.9
		alpha = 1.0 - fall * 0.5
	else:
		off = Vector2(0, (1.0 - ease(k, 0.4)) * 60.0)
	ci.draw_set_transform(off, rot, Vector2.ONE)
	_part(ci, part, body, Color(ink, alpha), s + 5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var mark := clampf((t - (0.3 if broke else 0.5)) / 0.2, 0.0, 1.0)
	var c := Vector2(size.x - 38, 40)
	if broke:
		Ink.stroke(ci, PackedVector2Array([c + Vector2(-18, -18), c + Vector2(18, 18)]), Ink.HIT, 6.0, s + 20, 0.5, mark)
		Ink.stroke(ci, PackedVector2Array([c + Vector2(18, -18), c + Vector2(-18, 18)]), Ink.HIT, 6.0, s + 21, 0.5, clampf(mark * 2.0 - 1.0, 0.0, 1.0))
	elif mark > 0.0:
		var g := Pics.GREEN
		var r := 18.0 * (mark + sin(mark * PI) * 0.3)
		Ink.stroke(ci, PackedVector2Array([c + Vector2(-r, 0), c + Vector2(r, 0)]), g, 6.0, s + 20, 0.3)
		Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -r), c + Vector2(0, r)]), g, 6.0, s + 21, 0.3)


static func _part(ci: CanvasItem, part: String, body: Rect2, col: Color, s: int) -> void:
	var b := Vector2(body.get_center().x, body.end.y)
	match part:
		"legs":
			for side: float in [-1.0, 1.0]:
				var hip := b + Vector2(side * 18, 0)
				Ink.stroke(ci, PackedVector2Array([hip, hip + Vector2(side * 10, 22), hip + Vector2(0, 44), hip + Vector2(side * 12, 46)]), col, 4.0, s + int(side), 0.3)
		"arms":
			for side: float in [-1.0, 1.0]:
				var sh := Vector2(body.get_center().x + side * 34, body.position.y + 18)
				Ink.stroke(ci, PackedVector2Array([sh, sh + Vector2(side * 22, 16), sh + Vector2(side * 18, 42)]), col, 4.0, s + int(side), 0.3)
				Ink.circle(ci, sh + Vector2(side * 18, 48), 6.0, col, 3.0, s + 3 + int(side), 0.4)
		_:
			# A cannon on top of the box, pointing up and out.
			var base := Vector2(body.get_center().x + 6, body.position.y + 4)
			ci.draw_set_transform(base, -0.6, Vector2.ONE)
			var r := Rect2(Vector2(-8, -42), Vector2(16, 42))
			ci.draw_rect(r, Color(col, col.a * 0.35))
			_box(ci, r, col, 3.5, s)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Ink.circle(ci, base, 9.0, col, 3.0, s + 4, 0.4)


## The Ink Kraken's head coming up from its pool inside a pulsing red target, or sinking back.
static func kraken(ci: CanvasItem, up: bool, size: Vector2, t: float, s: int) -> void:
	var pool := Vector2(size.x * 0.5, size.y - 30)
	var k := clampf((t - 0.1) / 0.6, 0.0, 1.0)
	var rise := ease(k, 0.5) if up else 1.0 - ease(k, 2.0)
	var head := pool + Vector2(0, lerpf(0.0, -46.0, rise))
	var ha := clampf(rise * 1.6, 0.0, 1.0) # fades as it goes under, so it never shows below the pool
	dark_halo(ci, head, 50.0 * ha)
	Ink.disc(ci, head, 34.0, Color(POOL, ha))
	for side: float in [-1.0, 1.0]:
		Ink.disc(ci, head + Vector2(side * 12, -6), 7.0, Color(Color.WHITE, ha))
		Ink.disc(ci, head + Vector2(side * 12, -5), 3.5, Color("111111", ha))
	# The pool covers the bottom of the head.
	var p := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		p.append(pool + Vector2(cos(a) * 80.0, sin(a) * 20.0 + (6.0 if sin(a) > 0.0 else 0.0)))
	Ink.fill(ci, p, POOL)
	if up:
		var beat := 0.5 + 0.5 * sin(t * 9.0)
		var tk := clampf((t - 0.5) / 0.2, 0.0, 1.0)
		if tk > 0.0:
			var r := 48.0 + 5.0 * beat
			Ink.circle(ci, head, r, Color(Ink.HIT, tk), 4.0, s + 4, 1.0)
			for i in 4:
				var d := Vector2.from_angle(TAU * i / 4.0)
				ci.draw_line(head + d * (r - 10.0), head + d * (r + 12.0), Color(Ink.HIT, tk), 4.0, true)
	else:
		for i in 3:
			var b := fposmod(t * 1.2 + i * 0.33, 1.0)
			Ink.circle(ci, pool + Vector2((i - 1) * 30.0, -b * 40.0), 4.0 + b * 3.0, Color(Ink.PLAYER, 0.7 * (1.0 - b)), 2.0, s + 7 + i, 0.4)


## A shaving with wings flapping off the side of the card, and "-n" in red.
static func parrot(ci: CanvasItem, amount: int, size: Vector2, t: float, s: int) -> void:
	var k := fposmod(t * 0.7, 1.0)
	var c := Vector2(lerpf(40.0, size.x - 110.0, k), size.y * 0.5 - sin(k * PI) * 16.0)
	var flap := sin(t * 22.0) * 0.8
	for side: float in [-1.0, 1.0]:
		var root := c + Vector2(-4, -4)
		var tip := root + Vector2(-8, -24 * side).rotated(flap * side)
		Ink.stroke(ci, PackedVector2Array([root, tip, root + Vector2(-16, -8 * side)]), Color("2e9e4f"), 3.0, s + int(side), 0.3)
	Pics.shaving(ci, c, 30.0, -PI * 0.5, s + 3, Ink.PLAYER)
	for j in 3:
		var y := c.y - 8 + j * 8
		ci.draw_line(Vector2(c.x - 30, y), Vector2(c.x - 48, y), Color(Ink.PLAYER, 0.4), 2.0, true)
	Ink.text(ci, Vector2(size.x - 56, size.y * 0.5 + 14), "-" + Hud.compact(amount), 40, Ink.HIT)
