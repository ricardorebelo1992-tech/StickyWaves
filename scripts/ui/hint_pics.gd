class_name HintPics
extends RefCounted
## The tutorial tips as tiny looping cartoons for the yellow hint note: no sentences, just
## the Doodle doing the thing, plus a two- or three-word label. Each tip is drawn into a
## SIZE box at `o` (its top-left) at `t` seconds since the note appeared. Drawn in dark ink,
## so it reads on the yellow note whatever the page theme is.

const SIZE := Vector2(480, 116)
const INK := Ink.DARK_INK
const DANGER := Ink.HIT
const OK := Color("2f9e57")
const SCRIBBLE := Color("6a4f8c")
const SKIN := Color("ffe1c2")
const DROP := Color("3a7bd5")
const GREY := Color("9a9a9a") ## A Common weapon's glow.
const GREEN := Color("4fdc6e") ## An Uncommon one.
const EPIC := Color("b45cff")

## Each tip: its label and how long one loop lasts (seconds).
const PICS := {
	"move": ["Hold & slide", 3.6],
	"windup": ["Step off!", 4.0],
	"sticker": ["Stick it on", 3.4],
	"gem": ["3 make 1", 3.8],
	"pack": ["New weapon!", 3.6],
	"loot": ["Feed 2 spares", 3.8],
	"erased": ["Back 5 pages", 4.2],
	"new_page": ["New Edition", 4.2],
	"books_and_pages": ["10 Pages = Book", 4.2],
}


static func has(id: String) -> bool:
	return PICS.has(id)


static func label(id: String) -> String:
	return String(PICS[id][0]) if PICS.has(id) else ""


## Draws tip `id` in the box at `o`, `t` seconds in (it loops).
static func draw(ci: CanvasItem, id: String, o: Vector2, t: float) -> void:
	if not PICS.has(id):
		return
	var k := fposmod(t, float(PICS[id][1]))
	match id:
		"move": _move(ci, o, k)
		"windup": _windup(ci, o, k)
		"sticker": _sticker(ci, o, k)
		"gem": _gem(ci, o, k)
		"pack": _pack(ci, o, k)
		"loot": _loot(ci, o, k)
		"erased": _erased(ci, o, k)
		"new_page": _new_page(ci, o, k)
		"books_and_pages": _books(ci, o, k)


## A small hand tapping with one finger: "tap to close". `t` makes it tap.
static func tap_finger(ci: CanvasItem, tip: Vector2, s: float, t: float, alpha := 0.55) -> void:
	var press := clampf(sin(t * 5.0) * 2.0, 0.0, 1.0)
	var p := tip + Vector2(0, press * s * 0.12)
	var col := Color(INK, alpha)
	if press > 0.6:
		Ink.circle(ci, tip + Vector2(0, -s * 0.05), s * 0.28, Color(INK, alpha * 0.6), 1.6, Ink.boil_seed(71), 0.6)
	_finger(ci, p, s, col)


# --- The tips ------------------------------------------------------------------------------

## Touch, hold and slide: the Doodle walks along with the finger; its sword spins and hits.
static func _move(ci: CanvasItem, o: Vector2, k: float) -> void:
	var slide := smoothstep(0.5, 2.2, k)
	var held := k > 0.3 and k < 2.6
	# The finger, low on the page, with a dashed trail behind it.
	var f := o + Vector2(lerpf(50, 190, slide), 72)
	if k > 0.5:
		_dashes(ci, o + Vector2(50, 70), f + Vector2(0, -2), Color(INK, 0.35), 2.0, 9.0)
	if held:
		Ink.circle(ci, f, 10.0 + 3.0 * sin(k * 9.0), Color(INK, 0.4), 2.0, Ink.boil_seed(3), 0.5)
	_finger(ci, f + Vector2(0, 0 if held else -8), 34.0, INK)
	# The Doodle walks the same way, its weapon ring spinning.
	var feet := o + Vector2(lerpf(230, 360, slide), 92)
	var walking := k > 0.5 and k < 2.2
	_doodle(ci, feet, 52.0, k * 12.0 if walking else 0.0)
	var mid := feet + Vector2(0, -26)
	_dashed_circle(ci, mid, 36.0, Color(INK, 0.3))
	var a := k * 5.0
	_sword(ci, mid + Vector2.from_angle(a) * 36.0, a, 0.8, GREY)
	# A Scribble waits on the right; once the Doodle is close it gets hit and pops.
	var hit := ComicArt.pop(k, 2.3, 0.3)
	if k < 2.3:
		_scribble(ci, o + Vector2(440, 64), 18.0, 11, sin(k * 7.0) * 2.0)
	else:
		_splat(ci, o + Vector2(440, 64), 20.0 * hit, 12)
		Pics.tick(ci, o + Vector2(440, 26), 26.0, OK, Ink.boil_seed(5), clampf((k - 2.6) / 0.3, 0.0, 1.0))


## A red "!" winds up over a Scribble, its dotted danger lane appears, the Doodle steps out
## of it, the big hit whooshes past, and a green tick.
static func _windup(ci: CanvasItem, o: Vector2, k: float) -> void:
	var lane_y := o.y + 46.0
	var sc := o + Vector2(420, 46)
	var shake := sin(k * 40.0) * 2.5 if k > 0.3 and k < 2.2 else 0.0
	# The danger lane: dotted red lines drawn from the Scribble to the left.
	var lane := clampf((k - 0.8) / 0.5, 0.0, 1.0)
	if lane > 0.0 and k < 2.9:
		var x_end := lerpf(sc.x - 24.0, o.x + 20.0, lane)
		Ink.fill(ci, PackedVector2Array([Vector2(x_end, lane_y - 14), Vector2(sc.x - 24, lane_y - 14),
			Vector2(sc.x - 24, lane_y + 14), Vector2(x_end, lane_y + 14)]), Color(DANGER, 0.12))
		for dy: float in [-14.0, 14.0]:
			_dashes(ci, Vector2(sc.x - 24, lane_y + dy), Vector2(x_end, lane_y + dy), DANGER, 2.4, 8.0)
	# The Doodle starts in the lane, then steps down out of it.
	var step := smoothstep(1.4, 1.9, k)
	var feet := o + Vector2(150, lerpf(74, 114, step))
	_doodle(ci, feet, 50.0, k * 14.0 if k > 1.4 and k < 1.9 else 0.0)
	# The hit: a red streak racing down the lane.
	var whoosh := clampf((k - 2.15) / 0.35, 0.0, 1.0)
	if whoosh > 0.0 and k < 2.9:
		var head := lerpf(sc.x - 30.0, o.x + 20.0, whoosh)
		Ink.stroke(ci, PackedVector2Array([Vector2(minf(head + 90.0, sc.x - 30.0), lane_y), Vector2(head, lane_y)]),
			Color(DANGER, 0.8), 7.0, Ink.boil_seed(8), 1.0)
		ComicArt.speed_lines(ci, Vector2(head, lane_y), Vector2(-1, 0), 70.0, 9.0, k, Color(DANGER, 0.5))
	_scribble(ci, sc + Vector2(shake, 0), 22.0, 21, shake)
	# The "!" pops up over the Scribble while it winds up.
	var bang := ComicArt.window(k, 0.3, 2.3)
	if bang > 0.0:
		_bang(ci, sc + Vector2(30, -24), 15.0 * bang)
	if k > 2.6:
		Pics.tick(ci, feet + Vector2(42, -34), 30.0, OK, Ink.boil_seed(9), clampf((k - 2.6) / 0.3, 0.0, 1.0))


## A sticker flies onto a weapon card in the Margin and sticks.
static func _sticker(ci: CanvasItem, o: Vector2, k: float) -> void:
	var card := Rect2(o + Vector2(260, 12), Vector2(120, 92))
	_tab(ci, o + Vector2(44, 58), Color("#ffd1dc"), "sword")
	Pics.paper(ci, card, Color("#ffd1dc"), INK, Ink.boil_seed(31), 2.4)
	_sword(ci, card.get_center() + Vector2(-4, 4), -PI * 0.25, 1.4, GREEN)
	var fly := smoothstep(0.4, 1.4, k)
	var start := o + Vector2(140, 70)
	var goal := card.position + Vector2(card.size.x - 22, 22)
	var p := start.lerp(goal, fly) + Vector2(0, -50.0 * sin(fly * PI))
	var squash := ComicArt.pop(k, 1.4, 0.3) if k >= 1.4 else 1.0
	_star_sticker(ci, p, 17.0 * squash, fly * 1.5)
	if k > 1.4:
		ComicArt.focus_lines(ci, goal, 40.0, 22.0, k, Color(INK, 0.35 * clampf(2.0 - k, 0.0, 1.0)))
		Pics.tick(ci, o + Vector2(430, 60), 34.0, OK, Ink.boil_seed(33), clampf((k - 1.8) / 0.3, 0.0, 1.0))


## Three gems slide together into one better gem, which goes into an Epic weapon.
static func _gem(ci: CanvasItem, o: Vector2, k: float) -> void:
	var meet := smoothstep(0.4, 1.3, k)
	var c := o + Vector2(250, 56)
	if k < 1.4:
		for i in 3:
			var from := o + Vector2(70 + i * 60, 56 + (i - 1) * 6)
			_gem_shape(ci, from.lerp(c, meet), 15.0, DROP, 40 + i)
	var big := ComicArt.pop(k, 1.4, 0.3)
	if big > 0.0:
		ComicArt.focus_lines(ci, c, 50.0, 26.0, k, Color(INK, 0.35 * clampf(2.2 - k, 0.0, 1.0)))
		# Then it drops into the Epic weapon's hilt.
		var into := smoothstep(2.2, 2.9, k)
		var hilt := o + Vector2(396, 72)
		_sword(ci, o + Vector2(410, 58), -PI * 0.25, 1.5, EPIC)
		_gem_shape(ci, c.lerp(hilt, into), 22.0 * big * lerpf(1.0, 0.45, into), EPIC, 44)
		if k > 2.9:
			Pics.tick(ci, o + Vector2(455, 22), 26.0, OK, Ink.boil_seed(45), clampf((k - 2.9) / 0.3, 0.0, 1.0))
	if k > 0.2 and k < 1.4:
		Ink.text(ci, o + Vector2(250, 22), "3", 26, Color(INK, 0.7))


## Shavings fly from the pile into the Sharpener, its crank turns, and a weapon pops out.
static func _pack(ci: CanvasItem, o: Vector2, k: float) -> void:
	_tab(ci, o + Vector2(44, 58), Color("#c9f0d2"), "pencil")
	Pics.pile(ci, o + Vector2(140, 100), 80.0, 6, Ink.boil_seed(51))
	var sh := o + Vector2(270, 66)
	for i in 3:
		var f := smoothstep(0.3 + i * 0.2, 0.9 + i * 0.2, k)
		if f > 0.0 and f < 1.0:
			var p := (o + Vector2(140, 80)).lerp(sh + Vector2(0, -20), f) + Vector2(0, -40.0 * sin(f * PI))
			Pics.shaving(ci, p, 22.0, f * 6.0, Ink.boil_seed(52 + i))
	Pics.sharpener(ci, sh, 64.0, Ink.boil_seed(55))
	# The crank turns while it sharpens.
	var turn := smoothstep(1.2, 1.9, k) * TAU * 2.0
	var axle := sh + Vector2(40, -4)
	var knob := axle + Vector2.from_angle(-PI * 0.5 + turn) * 22.0
	Ink.stroke(ci, PackedVector2Array([axle, knob]), INK, 3.0, Ink.boil_seed(56), 0.3)
	Ink.disc(ci, knob, 6.0, DANGER)
	var out := k > 1.9
	if out:
		var pop := ComicArt.pop(k, 1.9, 0.3)
		var sw := o + Vector2(400, 50)
		ComicArt.focus_lines(ci, sw, 56.0, 30.0, k, Color(INK, 0.3 * clampf(2.8 - k, 0.0, 1.0)))
		_sword(ci, sw, -PI * 0.25, 1.6 * pop, GREEN)


## Two spare weapons of the same rarity feed into a third, which goes up a rarity.
static func _loot(ci: CanvasItem, o: Vector2, k: float) -> void:
	var c := o + Vector2(300, 58)
	var feed := smoothstep(0.5, 1.4, k)
	if k < 1.5:
		for i in 2:
			var from := o + Vector2(80 + i * 70, 40 + i * 36)
			var p := from.lerp(c, feed)
			_sword(ci, p, -PI * 0.25, 1.2 * (1.0 - feed * 0.5), GREY)
			if k < 0.5:
				Ink.circle(ci, from, 26.0, Color(INK, 0.3), 1.6, Ink.boil_seed(60 + i), 1.0)
	var up := k > 1.5
	var pop := ComicArt.pop(k, 1.5, 0.3) if up else 1.0
	_sword(ci, c, -PI * 0.25, 1.6 * (0.6 + 0.4 * pop), GREEN if up else GREY)
	if up:
		ComicArt.focus_lines(ci, c, 58.0, 30.0, k, Color(INK, 0.3 * clampf(2.2 - k, 0.0, 1.0)))
		_up_arrow(ci, c + Vector2(60, 0), 26.0, OK, clampf((k - 1.7) / 0.3, 0.0, 1.0))
	if k > 2.3:
		Pics.tick(ci, o + Vector2(440, 40), 30.0, OK, Ink.boil_seed(63), clampf((k - 2.3) / 0.3, 0.0, 1.0))


## An eraser rubs the Doodle out, the page number flips back by 5, then: upgrade or spend Ink.
static func _erased(ci: CanvasItem, o: Vector2, k: float) -> void:
	var fade := clampf(k / 1.2, 0.0, 1.0)
	_doodle(ci, o + Vector2(80, 100), 56.0, 0.0, Color(INK, lerpf(1.0, 0.15, fade)))
	if k < 1.4:
		var e := o + Vector2(80 + sin(k * 14.0) * 22.0, 50)
		_eraser(ci, e, 1.0)
		for i in 3:
			Ink.disc(ci, e + Vector2(-20 + i * 16, 34 + fmod(k * 40.0 + i * 11.0, 20.0)), 2.0, Color("e7a0b4"))
	# The page number counts back 12 -> 7.
	var back := int(floor(clampf((k - 1.2) / 1.2, 0.0, 1.0) * 5.0))
	var page := Rect2(o + Vector2(190, 18), Vector2(64, 80))
	Pics.paper(ci, page, Pics.CREAM, INK, Ink.boil_seed(70), 2.4)
	Ink.text(ci, page.get_center() + Vector2(0, 12), str(12 - back), 34, INK)
	if k > 1.2:
		var arc := PackedVector2Array()
		for i in 9:
			arc.append(page.get_center() + Vector2(0, 44) + Vector2.from_angle(lerpf(0.3, PI - 0.3, i / 8.0)) * Vector2(52, 12))
		Ink.stroke(ci, arc, DANGER, 3.0, Ink.boil_seed(71), 0.6, clampf((k - 1.2) / 0.5, 0.0, 1.0))
		Ink.text(ci, page.position + Vector2(-26, 48), "-5", 28, DANGER)
	# Then the way out: a better weapon, or Ink.
	var a := ComicArt.pop(k, 2.6, 0.3)
	if a > 0.0:
		_sword(ci, o + Vector2(330, 58), -PI * 0.25, 1.3 * a, GREEN)
		_up_arrow(ci, o + Vector2(372, 58), 22.0 * a, OK, 1.0)
	var b := ComicArt.pop(k, 3.0, 0.3)
	if b > 0.0:
		_drop(ci, o + Vector2(436, 62), 20.0 * b, 74)


## Page 10 and beyond pays: a fresh Edition of the book pours out Ink, more the further you got.
static func _new_page(ci: CanvasItem, o: Vector2, k: float) -> void:
	var count := int(floor(clampf(k / 1.6, 0.0, 1.0) * 6.0)) + 9
	var page := Rect2(o + Vector2(30, 18), Vector2(64, 80))
	var past := count >= 10
	Pics.paper(ci, page, Color("#e6f6e9") if past else Pics.CREAM, OK if past else INK, Ink.boil_seed(80), 2.4)
	Ink.text(ci, page.get_center() + Vector2(0, 12), str(count), 34, OK if past else INK)
	# A new Edition pops out.
	var book := ComicArt.pop(k, 1.7, 0.3)
	var bc := o + Vector2(190, 58)
	if book > 0.0:
		_book(ci, bc, 44.0 * book, Color("#cfe3ff"), 81)
		if k < 2.4:
			ComicArt.focus_lines(ci, bc, 64.0, 40.0, k, Color(INK, 0.3))
	# Ink drops pour out of it, one per page past 9.
	for i in count - 9:
		var f := smoothstep(2.0 + i * 0.22, 2.5 + i * 0.22, k)
		if f <= 0.0:
			continue
		var goal := o + Vector2(290 + (i % 3) * 52, 84 - floorf(i / 3.0) * 42)
		_drop(ci, bc.lerp(goal, f) + Vector2(0, -22.0 * sin(f * PI)), 15.0, 82 + i)


## Ten pages fill in one by one, the last has the boss, then they make one Book.
static func _books(ci: CanvasItem, o: Vector2, k: float) -> void:
	var filled := int(floor(clampf(k / 2.2, 0.0, 1.0) * 10.0))
	var stack := smoothstep(2.5, 3.1, k)
	var bc := o + Vector2(430, 52)
	for i in 10:
		var home := o + Vector2(32 + i * 38, 52)
		var p := home.lerp(bc, stack)
		if stack >= 1.0:
			break
		var r := Rect2(p - Vector2(17, 25), Vector2(34, 50))
		Pics.paper(ci, r, Pics.CREAM, Color(INK, 0.8), Ink.boil_seed(90 + i), 1.8)
		if i < filled:
			if i == 9:
				_scribble(ci, p + Vector2(0, 6), 12.0, 91, 0.0)
				Pics.crown(ci, p + Vector2(0, -12), 11.0, Ink.boil_seed(92))
			else:
				Pics.tick(ci, p, 22.0, OK, Ink.boil_seed(93 + i))
	if stack > 0.0:
		var b := ComicArt.pop(k, 3.0, 0.3)
		if b > 0.0:
			_book(ci, bc, 80.0 * b, Color("#cfe3ff"), 95)
			Ink.text(ci, bc + Vector2(6, 10), "10", int(30 * b), INK)


# --- Little doodles --------------------------------------------------------------------------

## The Doodle: a stick figure `h` tall standing at `feet`; `walk` swings its legs.
static func _doodle(ci: CanvasItem, feet: Vector2, h: float, walk: float, col := INK) -> void:
	var s := Ink.boil_seed(int(feet.x) % 7 + 1)
	var hr := h * 0.17
	var head := feet + Vector2(0, -h + hr)
	var neck := head + Vector2(0, hr)
	var hip := feet + Vector2(0, -h * 0.4)
	var sw := sin(walk) * h * 0.18
	var w := maxf(2.5, h * 0.06)
	Ink.circle(ci, head, hr, col, w, s, 0.6)
	Ink.stroke(ci, PackedVector2Array([neck, hip]), col, w, s + 1, 0.5)
	Ink.stroke(ci, PackedVector2Array([feet + Vector2(-h * 0.16 + sw, 0), hip, feet + Vector2(h * 0.16 - sw, 0)]), col, w, s + 2, 0.5)
	var sh := neck + Vector2(0, h * 0.1)
	Ink.stroke(ci, PackedVector2Array([sh + Vector2(-h * 0.22, h * 0.18 - sw * 0.4), sh, sh + Vector2(h * 0.22, h * 0.18 + sw * 0.4)]), col, w, s + 3, 0.5)
	Ink.disc(ci, head + Vector2(-hr * 0.35, -hr * 0.1), maxf(1.5, hr * 0.14), col)
	Ink.disc(ci, head + Vector2(hr * 0.35, -hr * 0.1), maxf(1.5, hr * 0.14), col)


## A Scribble: a tangled ball with cross red eyes.
static func _scribble(ci: CanvasItem, c: Vector2, r: float, seed_v: int, wiggle: float) -> void:
	var s := Ink.boil_seed(seed_v)
	Ink.disc(ci, c, r, Color(SCRIBBLE, 0.18))
	Ink.scribble_fill(ci, c, r, Color(SCRIBBLE, 0.8), 2.0, s)
	Ink.circle(ci, c, r, SCRIBBLE, 2.6, s + 1, 1.6)
	for side: float in [-1.0, 1.0]:
		var e := c + Vector2(side * r * 0.38 + wiggle * 0.3, -r * 0.15)
		Ink.disc(ci, e, r * 0.2, Color.WHITE)
		Ink.disc(ci, e, r * 0.11, DANGER)
		Ink.stroke(ci, PackedVector2Array([e + Vector2(-side * r * 0.28, -r * 0.34), e + Vector2(side * r * 0.12, -r * 0.2)]), INK, 2.0, s + 2, 0.2)


## An ink splat where a Scribble popped.
static func _splat(ci: CanvasItem, c: Vector2, r: float, seed_v: int) -> void:
	if r <= 0.0:
		return
	Ink.disc(ci, c, r * 0.6, Color(SCRIBBLE, 0.6))
	for i in 7:
		var a := TAU * i / 7.0 + Ink.rand01(seed_v, i)
		Ink.disc(ci, c + Vector2.from_angle(a) * r * (0.8 + 0.4 * Ink.rand01(seed_v, i + 9)), r * 0.16, Color(SCRIBBLE, 0.6))


## The red "!" in a circle: a big hit is coming.
static func _bang(ci: CanvasItem, c: Vector2, r: float) -> void:
	if r <= 1.0:
		return
	Ink.disc(ci, c, r, DANGER)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.2)]), Color.WHITE, maxf(2.0, r * 0.22), 1, 0.2)
	Ink.disc(ci, c + Vector2(0, r * 0.52), maxf(1.2, r * 0.12), Color.WHITE)


## A weapon (a sword) with its rarity glow, at `c`, turned by `rot`.
static func _sword(ci: CanvasItem, c: Vector2, rot: float, scale_f: float, glow: Color) -> void:
	if scale_f <= 0.0:
		return
	ci.draw_set_transform(c - Vector2.from_angle(rot) * 6.0 * scale_f, rot, Vector2.ONE * scale_f)
	WeaponArt.draw(ci, "sword", glow, 1.0, 1.0, 0.0, Ink.boil_seed(int(c.x) % 5), INK)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A cut gem, `r` wide, in `col`.
static func _gem_shape(ci: CanvasItem, c: Vector2, r: float, col: Color, seed_v: int) -> void:
	if r <= 0.0:
		return
	var p := PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.6), c + Vector2(r * 0.55, -r * 0.6), c + Vector2(r, -r * 0.1),
		c + Vector2(0, r), c + Vector2(-r, -r * 0.1)])
	Ink.fill(ci, p, col.lightened(0.25))
	var s := Ink.boil_seed(seed_v)
	Ink.stroke(ci, PackedVector2Array([p[0], p[1], p[2], p[3], p[4], p[0]]), INK, 2.4, s, 0.4)
	Ink.stroke(ci, PackedVector2Array([p[4], p[2]]), Color(INK, 0.6), 1.6, s + 1, 0.3)
	Ink.disc(ci, c + Vector2(-r * 0.3, -r * 0.35), r * 0.12, Color(1, 1, 1, 0.8))


## A round gold sticker with a star on it.
static func _star_sticker(ci: CanvasItem, c: Vector2, r: float, rot: float) -> void:
	Ink.disc(ci, c, r, Color("#fff8e0"))
	Ink.circle(ci, c, r, INK, 2.2, Ink.boil_seed(34), 0.6)
	var star := PackedVector2Array([c])
	for i in 11:
		star.append(c + Vector2.from_angle(rot - PI * 0.5 + TAU * i / 10.0) * (r * 0.72 if i % 2 == 0 else r * 0.32))
	Ink.fill(ci, star, Pics.GOLD)
	Ink.stroke(ci, star.slice(1), INK, 1.6, Ink.boil_seed(35), 0.2)


## A mini bottom tab (which screen this happens in): its sticky-note colour and icon.
static func _tab(ci: CanvasItem, c: Vector2, col: Color, icon: String) -> void:
	var r := Rect2(c - Vector2(30, 32), Vector2(60, 64))
	ci.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.12))
	ci.draw_rect(r, col)
	Ink.stroke(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
		Color(INK, 0.6), 1.8, Ink.boil_seed(36), 0.4)
	StickyTab.draw_icon(ci, icon, c, 20.0, INK)


## A green "up" arrow, drawn on with `reveal`.
static func _up_arrow(ci: CanvasItem, c: Vector2, s: float, col: Color, reveal: float) -> void:
	if reveal <= 0.0 or s <= 0.0:
		return
	var s0 := Ink.boil_seed(37)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(0, s * 0.7), c + Vector2(0, -s * 0.7)]), col, 4.0, s0, 0.4, reveal)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-s * 0.45, -s * 0.25), c + Vector2(0, -s * 0.75), c + Vector2(s * 0.45, -s * 0.25)]),
		col, 4.0, s0 + 1, 0.4, reveal)


## A drop of Ink.
static func _drop(ci: CanvasItem, c: Vector2, r: float, seed_v: int) -> void:
	if r <= 0.0:
		return
	var p := PackedVector2Array([c + Vector2(0, -r * 1.3)])
	for i in 9:
		p.append(c + Vector2.from_angle(lerpf(-0.35, PI + 0.35, i / 8.0)) * r * 0.75 + Vector2(0, r * 0.2))
	Ink.fill(ci, p, DROP)
	p.append(p[0])
	Ink.stroke(ci, p, INK, 2.0, Ink.boil_seed(seed_v), 0.3)
	Ink.disc(ci, c + Vector2(-r * 0.25, 0), r * 0.13, Color(1, 1, 1, 0.8))


## A closed book, `s` tall, with a spine.
static func _book(ci: CanvasItem, c: Vector2, s: float, col: Color, seed_v: int) -> void:
	var r := Rect2(c - Vector2(s * 0.42, s * 0.55), Vector2(s * 0.84, s * 1.1))
	Pics.paper(ci, r, col, INK, Ink.boil_seed(seed_v), 2.6)
	Ink.stroke(ci, PackedVector2Array([r.position + Vector2(s * 0.14, 0), Vector2(r.position.x + s * 0.14, r.end.y)]), INK, 2.2, Ink.boil_seed(seed_v + 1), 0.3)


## A pink eraser in its paper sleeve.
static func _eraser(ci: CanvasItem, c: Vector2, s: float) -> void:
	var pink := Rect2(c + Vector2(-26, 4) * s, Vector2(52, 22) * s)
	var sleeve := Rect2(c + Vector2(-26, -20) * s, Vector2(52, 26) * s)
	Pics.paper(ci, pink, Color("#f4a7bb"), INK, Ink.boil_seed(38), 2.2)
	Pics.paper(ci, sleeve, Color("#5b8fd6"), INK, Ink.boil_seed(39), 2.2)


## A pointing hand: the finger's tip at `tip`, the hand below it, `s` tall.
static func _finger(ci: CanvasItem, tip: Vector2, s: float, col: Color) -> void:
	var w := s * 0.16
	var seed_v := Ink.boil_seed(41)
	var knuckle := tip + Vector2(0, s * 0.45)
	# The finger: a rounded tip and two sides.
	var finger := PackedVector2Array([knuckle + Vector2(-w, 0)])
	for i in 7:
		finger.append(tip + Vector2(0, w) + Vector2.from_angle(PI + PI * i / 6.0) * w)
	finger.append(knuckle + Vector2(w, 0))
	# The fist below it.
	var fist := Rect2(knuckle + Vector2(-w * 1.2, -w * 0.4), Vector2(w * 3.6, s * 0.5))
	ci.draw_rect(fist, Color(SKIN, col.a))
	Ink.fill(ci, finger, Color(SKIN, col.a))
	Ink.stroke(ci, PackedVector2Array([fist.position + Vector2(w * 2.2, 0), Vector2(fist.end.x, fist.position.y),
		fist.end, Vector2(fist.position.x, fist.end.y), fist.position + Vector2(0, w * 0.4)]), col, 2.0, seed_v, 0.4)
	Ink.stroke(ci, finger, col, 2.0, seed_v + 1, 0.3)
	for i in 2:
		var x := fist.position.x + w * (2.2 + i * 0.7)
		Ink.stroke(ci, PackedVector2Array([Vector2(x, fist.position.y), Vector2(x, fist.position.y + w * 0.8)]), Color(col, col.a * 0.6), 1.4, seed_v + 2 + i, 0.2)


## A dashed line from `a` to `b`.
static func _dashes(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, dash: float) -> void:
	var length := a.distance_to(b)
	if length < 1.0:
		return
	var d := (b - a) / length
	var x := 0.0
	while x < length:
		ci.draw_line(a + d * x, a + d * minf(x + dash, length), col, w, true)
		x += dash * 2.0


## A dashed circle (the weapon ring).
static func _dashed_circle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 12:
		Ink.arc(ci, c, r, TAU * i / 12.0, TAU * (i + 0.5) / 12.0, 3, col, 2.0)
