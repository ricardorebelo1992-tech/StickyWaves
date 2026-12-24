class_name MarginPics
extends RefCounted
## Pencil pictures for the Margin's stickers and gems: a die-cut sticker with its icon, a cut
## gem (bigger and sparklier each tier), the drawstring gem pouch, rarity pips, and "3 → 1"
## (three things sliding together into one better one).

const INK := Ink.DARK_INK ## Stickers are drawn in dark ink (they sit on white); gems and the pouch in the page's ink.
const SHEET := Color("fdfbf4") ## A sticker sheet's glossy backing paper.
const CLOTH := Color("b07a4a") ## The gem pouch.


## A round die-cut sticker of `kind` (a Balance "stickers" kind), radius `r`, centred on `c`.
static func sticker(ci: CanvasItem, kind: String, c: Vector2, r: float, seed_v: int, alpha := 1.0) -> void:
	var d := GameState.sticker_def(kind)
	var col := Color(String(d.get("color", "#888888")))
	Ink.disc(ci, c + Vector2(2, 3) * (r / 30.0), r, Color(0, 0, 0, 0.18 * alpha))
	Ink.disc(ci, c, r, Color(1, 1, 1, alpha)) # The white die-cut edge.
	Ink.disc(ci, c, r * 0.8, Color(col, alpha))
	Ink.circle(ci, c, r, Color(INK, 0.8 * alpha), maxf(1.5, r * 0.07), seed_v, 0.5)
	sticker_icon(ci, String(d.get("icon", "")), c, r * 0.55, seed_v + 1, alpha)
	Ink.disc(ci, c + Vector2(-r * 0.45, -r * 0.42), r * 0.1, Color(1, 1, 1, 0.75 * alpha))


## A sticker's white picture (flame, snow, bolt, star, double, fangs, battery, gold), about `r` in radius.
static func sticker_icon(ci: CanvasItem, icon: String, c: Vector2, r: float, s: int, alpha := 1.0) -> void:
	var white := Color(1, 1, 1, alpha)
	var line := Color(INK, 0.75 * alpha)
	var w := maxf(1.5, r * 0.12)
	match icon:
		"flame":
			var p := PackedVector2Array([c + Vector2(0, r), c + Vector2(-r * 0.7, r * 0.35), c + Vector2(-r * 0.5, -r * 0.25),
				c + Vector2(-r * 0.15, 0), c + Vector2(0, -r), c + Vector2(r * 0.35, -r * 0.3), c + Vector2(r * 0.7, r * 0.3)])
			Ink.fill(ci, p, white)
			Ink.stroke(ci, _closed(p), line, w, s, 0.3)
		"snow":
			for k in 3:
				var d := Vector2.from_angle(PI * k / 3.0 + PI * 0.5) * r
				Ink.stroke(ci, PackedVector2Array([c - d, c + d]), white, w * 1.6, s + k, 0.2)
				for e: Vector2 in [d * 0.6, -d * 0.6]:
					var o := e.orthogonal().normalized() * r * 0.25
					Ink.stroke(ci, PackedVector2Array([c + e + o, c + e * 1.35, c + e - o]), white, w, s + 5 + k, 0.2)
		"bolt":
			var p := PackedVector2Array([c + Vector2(r * 0.25, -r), c + Vector2(-r * 0.5, r * 0.12), c + Vector2(0, r * 0.12),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.55, -r * 0.18), c + Vector2(0, -r * 0.18)])
			Ink.fill(ci, p, white)
			Ink.stroke(ci, _closed(p), line, w, s, 0.3)
		"star", "gold":
			if icon == "gold": # A medal: the star hangs on a ribbon.
				for side in [-1.0, 1.0]:
					Ink.fill(ci, PackedVector2Array([c + Vector2(side * r * 0.1, r * 0.3), c + Vector2(side * r * 0.55, r * 0.3),
						c + Vector2(side * r * 0.7, r * 1.1), c + Vector2(side * r * 0.35, r * 0.9)]), Color(Ink.HIT, alpha))
			var p := _star(c, r, r * 0.45, 5)
			var fan := PackedVector2Array([c])
			fan.append_array(p)
			Ink.fill(ci, fan, white)
			Ink.stroke(ci, _closed(p), line, w, s, 0.2)
			if icon == "star": # Lucky: little crit sparkles round it.
				for k in 3:
					Ink.disc(ci, c + Vector2.from_angle(-PI * 0.2 + k * 1.1) * r * 1.2, r * 0.1, white)
		"double":
			for k in 2:
				var x := c.x + (k - 0.5) * r * 0.75
				Ink.stroke(ci, PackedVector2Array([Vector2(x - r * 0.3, c.y - r * 0.6), Vector2(x + r * 0.3, c.y), Vector2(x - r * 0.3, c.y + r * 0.6)]), white, w * 1.8, s + k, 0.2)
		"fangs":
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r, -r * 0.4), c + Vector2(0, -r * 0.15), c + Vector2(r, -r * 0.4)]), white, w * 1.4, s, 0.2)
			for side in [-1.0, 1.0]:
				var b := c + Vector2(side * r * 0.45, -r * 0.28)
				var p := PackedVector2Array([b + Vector2(-r * 0.25, 0), b + Vector2(r * 0.25, 0), b + Vector2(0, r * 0.9)])
				Ink.fill(ci, p, white)
				Ink.stroke(ci, _closed(p), line, w * 0.8, s + 2, 0.1)
		"battery":
			var body := PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(r * 0.7, -r * 0.45), c + Vector2(r * 0.7, r * 0.45), c + Vector2(-r * 0.8, r * 0.45)])
			Ink.stroke(ci, _closed(body), white, w * 1.4, s, 0.2)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(r * 0.95, -r * 0.2), c + Vector2(r * 0.95, r * 0.2)]), white, w * 2.0, s + 1, 0.1)
			for k in 3:
				var x := c.x - r * 0.55 + k * r * 0.42
				Ink.fill(ci, PackedVector2Array([Vector2(x, c.y - r * 0.25), Vector2(x + r * 0.28, c.y - r * 0.25), Vector2(x + r * 0.28, c.y + r * 0.25), Vector2(x, c.y + r * 0.25)]), white)
		_:
			Ink.circle(ci, c, r * 0.6, white, w, s, 0.3)


## A cut gem `key` ("ruby:2"), about `r` wide. Higher tiers are a little bigger and sparkle more.
## `t` (seconds) makes the twinkles take turns.
static func gem(ci: CanvasItem, key: String, c: Vector2, r: float, seed_v: int, alpha := 1.0, t := 0.0) -> void:
	var tier := GameState.gem_tier(key)
	r *= 0.85 + 0.07 * tier
	var col := GameState.gem_color(key)
	if tier >= 3:
		Ink.glow_dot(ci, c, r * 0.8, Color(col, alpha), 0.25 + 0.1 * tier)
	var p := PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.6), c + Vector2(r * 0.55, -r * 0.6), c + Vector2(r, -r * 0.1),
		c + Vector2(0, r), c + Vector2(-r, -r * 0.1)])
	Ink.fill(ci, p, Color(col.lightened(0.15), alpha))
	Ink.fill(ci, PackedVector2Array([p[4], p[2], p[3]]), Color(col.darkened(0.15), alpha))
	var s := Ink.boil_seed(seed_v)
	Ink.stroke(ci, _closed(p), Color(Ink.PLAYER, alpha), maxf(1.6, r * 0.1), s, 0.4)
	Ink.stroke(ci, PackedVector2Array([p[4], p[2]]), Color(Ink.PLAYER, 0.55 * alpha), maxf(1.2, r * 0.06), s + 1, 0.3)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.2, -r * 0.6), c + Vector2(-r * 0.35, -r * 0.1), c + Vector2(0, r)]), Color(Ink.PLAYER, 0.35 * alpha), maxf(1.0, r * 0.05), s + 2, 0.3)
	Ink.disc(ci, c + Vector2(-r * 0.32, -r * 0.35), r * 0.12, Color(1, 1, 1, 0.85 * alpha))
	# One twinkle per tier above Chipped, taking turns.
	for k in tier - 1:
		var a := fmod(t * 1.3 + k * 0.37, 1.0)
		var tw := sin(a * PI)
		var at := c + Vector2.from_angle(-PI * 0.75 + k * 1.3) * r * 1.05
		var l := r * 0.28 * tw
		Ink.line(ci, PackedVector2Array([at + Vector2(-l, 0), at + Vector2(l, 0)]), Color(1, 1, 1, alpha * tw), 2.0)
		Ink.line(ci, PackedVector2Array([at + Vector2(0, -l), at + Vector2(0, l)]), Color(1, 1, 1, alpha * tw), 2.0)


## The gem pouch: a drawstring cloth bag about `s` px tall, a gem peeking out of its mouth.
static func pouch(ci: CanvasItem, c: Vector2, s: float, seed_v: int, peek := "") -> void:
	var neck := c + Vector2(0, -s * 0.22)
	if peek != "":
		gem(ci, peek, neck + Vector2(s * 0.04, -s * 0.08), s * 0.16, seed_v + 9)
	var bag := PackedVector2Array([neck])
	for i in 15:
		var a := -0.25 + (PI + 0.5) * i / 14.0
		bag.append(c + Vector2(cos(a) * 0.42, 0.12 + sin(a) * 0.33) * s)
	bag.append(neck + Vector2(-s * 0.12, 0))
	var fan := PackedVector2Array([c + Vector2(0, s * 0.12)])
	fan.append_array(bag)
	Ink.fill(ci, fan, CLOTH)
	Ink.stroke(ci, _closed(bag), Ink.PLAYER, maxf(2.0, s * 0.03), seed_v, 0.8)
	# The frilly top above the drawstring, and the string's bow.
	var top := PackedVector2Array([neck + Vector2(-s * 0.2, -s * 0.12), neck + Vector2(-s * 0.1, -s * 0.04), neck + Vector2(0, -s * 0.13),
		neck + Vector2(s * 0.1, -s * 0.04), neck + Vector2(s * 0.2, -s * 0.12), neck + Vector2(s * 0.13, s * 0.02), neck + Vector2(-s * 0.13, s * 0.02)])
	Ink.fill(ci, top, CLOTH.lightened(0.15))
	Ink.stroke(ci, _closed(top), Ink.PLAYER, maxf(2.0, s * 0.025), seed_v + 1, 0.6)
	Ink.stroke(ci, PackedVector2Array([neck + Vector2(-s * 0.15, s * 0.03), neck + Vector2(s * 0.15, s * 0.03)]), Pics.GOLD.darkened(0.3), maxf(3.0, s * 0.04), seed_v + 2, 0.4)
	for side in [-1.0, 1.0]:
		Ink.circle(ci, neck + Vector2(side * s * 0.07 + s * 0.18, s * 0.05), s * 0.05, Pics.GOLD.darkened(0.3), maxf(2.0, s * 0.025), seed_v + 3, 0.3)
	Ink.stroke(ci, PackedVector2Array([neck + Vector2(s * 0.18, s * 0.06), neck + Vector2(s * 0.24, s * 0.22)]), Pics.GOLD.darkened(0.3), maxf(2.0, s * 0.025), seed_v + 4, 0.5)
	# A patch stitched on the cloth.
	for k in 4:
		var x := c.x - s * 0.18 + k * s * 0.1
		Ink.stroke(ci, PackedVector2Array([Vector2(x, c.y + s * 0.3), Vector2(x + s * 0.05, c.y + s * 0.34)]), Color(Ink.PLAYER, 0.5), 1.5, seed_v + 5 + k, 0.2)


## `count` rarity pips in a row centred on `c` (one per rarity step, so Mythic has six), in `col`.
static func rarity_pips(ci: CanvasItem, c: Vector2, count: int, col: Color, r: float, seed_v: int, alpha := 1.0) -> void:
	var step := r * 2.5
	for i in count:
		var p := c + Vector2((i - (count - 1) * 0.5) * step, 0)
		Ink.disc(ci, p, r, Color(col, alpha))
		Ink.circle(ci, p, r, Color(Ink.PLAYER, 0.7 * alpha), maxf(1.2, r * 0.25), seed_v + i, 0.3)


## "3 → 1": three things (drawn by `paint.call(ci, centre, scale, which)`, which 0..2) slide
## together and pop into one better thing (which = 3) on the right. `k` loops 0..1.
static func merge_anim(ci: CanvasItem, rect: Rect2, k: float, paint: Callable, alpha := 1.0) -> void:
	var meet := rect.position + Vector2(rect.size.x * 0.42, rect.size.y * 0.5)
	var into := smoothstep(0.15, 0.55, k)
	var span := rect.size.x * 0.17
	if k < 0.6:
		for i in 3:
			var from := rect.position + Vector2(rect.size.x * 0.12 + i * span, rect.size.y * (0.5 + (i - 1) * 0.06))
			paint.call(ci, from.lerp(meet, into), lerpf(1.0, 0.7, into), i)
	var pop := clampf((k - 0.55) / 0.15, 0.0, 1.0)
	var out := rect.position + Vector2(rect.size.x * 0.8, rect.size.y * 0.5)
	# The arrow, then the result swells out of the meeting point.
	Ink.stroke(ci, PackedVector2Array([meet + Vector2(rect.size.x * 0.06, 0), out - Vector2(rect.size.x * 0.13, 0)]), Color(Ink.PLAYER, 0.6 * alpha), 3.0, 3, 0.5)
	var tip := out - Vector2(rect.size.x * 0.13, 0)
	Ink.stroke(ci, PackedVector2Array([tip + Vector2(-9, -8), tip, tip + Vector2(-9, 8)]), Color(Ink.PLAYER, 0.6 * alpha), 3.0, 4, 0.3)
	if pop <= 0.0:
		paint.call(ci, out, 1.0, 3) # Before the pop the result waits, so it always reads "→ this".
		return
	var swell := 1.0 + 0.35 * sin(pop * PI)
	paint.call(ci, out, swell, 3)
	if pop < 1.0:
		for i in 6:
			var d := Vector2.from_angle(TAU * i / 6.0)
			Ink.stroke(ci, PackedVector2Array([out + d * 22.0 * swell, out + d * 34.0 * swell]), Color(Ink.PLAYER, 0.5 * alpha * (1.0 - pop)), 2.0, 5 + i, 0.2)


static func _star(c: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in points * 2:
		p.append(c + Vector2.from_angle(-PI * 0.5 + PI * i / points) * (outer if i % 2 == 0 else inner))
	return p


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


## A fingertip that shows a tap: put it in a Control, set `press` (0..1) and `alpha`, and
## optionally `carry` a sticker kind it's holding.
class Finger extends Node2D:
	var press := 0.0
	var alpha := 0.0
	var carry := ""

	func _draw() -> void:
		if alpha <= 0.0:
			return
		if carry != "":
			MarginPics.sticker(self, carry, Vector2(-14, -18), 30.0, 3, alpha)
		if press > 0.0:
			Ink.circle(self, Vector2.ZERO, 22.0 + 16.0 * (1.0 - press), Color(Ink.HIGHLIGHT, 0.8 * press * alpha), 5.0, 7, 0.8)
		RingView.FINGER.draw(self, Vector2.ZERO, [], alpha, Ink.HIGHLIGHT)
