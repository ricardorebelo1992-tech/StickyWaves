class_name KitPics
extends RefCounted
## Pictures for putting stickers and gems on weapons: the slot pips round a weapon (round for
## stickers, diamonds for gems; dashed when empty), the burst when one is slapped on, a tiny looping
## cartoon of what each one does, its stat chips, the "Auto" wand, and the gem box (kept forever).
## An item is {"sticker": kind} or {"gem": key}.

const FIRE := Color("ff7a2a")
const ICE := Color("7cc8ff")
const SPARK := Color("ffe14a")


static func is_gem(item: Dictionary) -> bool:
	return item.has("gem")


static func item_color(item: Dictionary) -> Color:
	if is_gem(item):
		return GameState.gem_color(String(item["gem"]))
	return Color(String(GameState.sticker_def(String(item.get("sticker", ""))).get("color", "#888888")))


## What the item does, as a word for the pictures: a sticker's icon (flame, snow, bolt, star, double,
## fangs, battery, gold) or a gem's effect (explode, freeze, chain, execute, charge).
static func motif(item: Dictionary) -> String:
	if is_gem(item):
		return String(GameState.gem_def(GameState.gem_kind(String(item["gem"]))).get("effect", ""))
	return String(GameState.sticker_def(String(item.get("sticker", ""))).get("icon", ""))


## The item itself, about `r` in radius.
static func item(ci: CanvasItem, it: Dictionary, c: Vector2, r: float, seed_v: int, alpha := 1.0, t := 0.0) -> void:
	if is_gem(it):
		MarginPics.gem(ci, String(it["gem"]), c, r * 0.8, seed_v, alpha, t)
	else:
		MarginPics.sticker(ci, String(it["sticker"]), c, r, seed_v, alpha)


# --- Slot pips -----------------------------------------------------------------------------

## Where weapon `w`'s pips sit round a disc of radius `r` at `c`: an arc under it, stickers first.
## Returns [[kind "s"/"g", index, position], ...].
static func pip_spots(w: Dictionary, c: Vector2, r: float) -> Array:
	var out: Array = []
	var ns := GameState.sticker_slots(w)
	var ng := GameState.gem_sockets(w)
	var n := ns + ng
	var step := 0.5 if n <= 3 else 0.42
	for i in n:
		var a := PI * 0.5 + (i - (n - 1) * 0.5) * step
		out.append(["s" if i < ns else "g", i if i < ns else i - ns, c + Vector2.from_angle(a) * r])
	return out


## The same pips in a straight row centred on `c`, `gap` apart (for flat tiles).
static func pip_row(w: Dictionary, c: Vector2, gap: float) -> Array:
	var out: Array = []
	var ns := GameState.sticker_slots(w)
	var n := ns + GameState.gem_sockets(w)
	for i in n:
		out.append(["s" if i < ns else "g", i if i < ns else i - ns, c + Vector2((i - (n - 1) * 0.5) * gap, 0)])
	return out


## Weapon `w`'s slot pips round its disc: each filled one shows its sticker or gem, each empty one a
## dashed outline. `want` ("s", "g" or "") makes the empty pips of that kind glow big and pulse
## (something that fits is being carried).
static func pips(ci: CanvasItem, w: Dictionary, c: Vector2, r: float, pr: float, t: float, want := "", alpha := 1.0) -> void:
	pips_at(ci, w, pip_spots(w, c, r), pr, t, want, alpha)


## Draws pips at `spots` (from pip_spots or pip_row).
static func pips_at(ci: CanvasItem, w: Dictionary, spots: Array, pr: float, t: float, want := "", alpha := 1.0) -> void:
	var on: Array = w.get("stickers", [])
	var gems: Array = w.get("gems", [])
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	for spot: Array in spots:
		var p: Vector2 = spot[2]
		var k: int = spot[1]
		if spot[0] == "s":
			if k < on.size():
				MarginPics.sticker(ci, String(on[k]), p, pr, 400 + k, alpha)
			else:
				var glow := want == "s"
				var rr := pr * (1.45 + 0.15 * pulse) if glow else pr
				Ink.disc(ci, p, rr, Color(Ink.PAPER, 0.92 * alpha))
				if glow:
					Ink.glow_dot(ci, p, rr * 1.6, Ink.HIGHLIGHT, (0.8 + 0.6 * pulse) * alpha)
				dashed_circle(ci, p, rr * 0.85, Color(Ink.HIGHLIGHT.darkened(0.1), alpha) if glow else Color(Ink.PENCIL, 0.9 * alpha), maxf(1.6, pr * 0.2))
		else:
			if k < gems.size():
				diamond(ci, p, pr * 1.1, Color(Ink.PAPER, 0.92 * alpha), Color(Ink.PLAYER, 0.7 * alpha), false)
				MarginPics.gem(ci, String(gems[k]), p, pr * 0.8, 410 + k, alpha, t)
			else:
				var glow := want == "g"
				var rr := pr * (1.5 + 0.15 * pulse) if glow else pr * 1.1
				if glow:
					Ink.glow_dot(ci, p, rr * 1.5, Ink.HIGHLIGHT, (0.8 + 0.6 * pulse) * alpha)
				diamond(ci, p, rr, Color(Ink.PAPER, 0.92 * alpha), Color(Ink.HIGHLIGHT.darkened(0.1), alpha) if glow else Color(Ink.PENCIL, 0.9 * alpha), true)


## A dashed circle: an empty sticker slot.
static func dashed_circle(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float) -> void:
	var n := clampi(int(r / 2.5), 6, 12)
	for k in n:
		var a := TAU * k / n
		Ink.arc(ci, c, r, a, a + TAU / (n * 2.0), 3, col, w)


## A diamond setting (`dashed` = empty).
static func diamond(ci: CanvasItem, c: Vector2, r: float, fill_col: Color, line_col: Color, dashed: bool) -> void:
	var pts := [c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)]
	Ink.fill(ci, PackedVector2Array(pts), fill_col)
	var w := maxf(1.6, r * 0.16)
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		if dashed:
			for d in 3:
				ci.draw_line(a.lerp(b, d / 3.0), a.lerp(b, (d + 0.55) / 3.0), line_col, w)
		else:
			ci.draw_line(a, b, line_col, w)


# --- The slap ----------------------------------------------------------------------------

## The burst when `it` is slapped onto a weapon (disc radius `r` at `c`), `k` 0..1 over it:
## fire flares up, ice sparkles, bolts crackle, stars pop, hearts float, the battery fills...
static func burst(ci: CanvasItem, it: Dictionary, c: Vector2, r: float, k: float) -> void:
	if k < 0.0 or k >= 1.0:
		return
	var col := item_color(it)
	var fade := 1.0 - smoothstep(0.55, 1.0, k)
	var grow := smoothstep(0.0, 0.35, k)
	# The slap: a ring shooting out.
	Ink.circle(ci, c, r * (1.0 + 0.6 * grow), Color(col.lightened(0.3), 0.8 * fade), maxf(3.0, r * 0.12 * (1.0 - k)), 501, 1.0)
	Ink.glow_dot(ci, c, r * 1.4, col, 0.9 * fade)
	match motif(it):
		"flame", "explode":
			for i in 6:
				var a := -PI * 0.5 + (i - 2.5) * 0.45
				var p := c + Vector2.from_angle(a) * r * (0.85 + 0.4 * grow) + Vector2(0, -r * 0.5 * k)
				flame(ci, p, r * 0.42 * (1.0 - k * 0.5), Color(FIRE if motif(it) == "flame" else col, fade), k * 9.0 + i)
		"snow", "freeze":
			for i in 6:
				var p := c + Vector2.from_angle(TAU * i / 6.0 + k) * r * (0.8 + 0.6 * grow)
				sparkle(ci, p, r * 0.22 * fade, Color(ICE if motif(it) == "snow" else col.lightened(0.4), fade))
		"bolt", "chain":
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				zigzag(ci, c + Vector2.from_angle(a) * r * 0.7, c + Vector2.from_angle(a) * r * (1.2 + 0.7 * grow), Color(SPARK if motif(it) == "bolt" else col, fade), maxf(2.5, r * 0.08), int(k * 8.0) + i)
		"fangs":
			for i in 3:
				var p := c + Vector2((i - 1) * r * 0.6, -r * (0.6 + 1.0 * k) - absf(i - 1) * r * 0.2)
				Pics.heart(ci, p, r * 0.32, Color(NoteIcon.HEART, fade), 520 + i)
		"battery", "charge":
			Ink.arc(ci, c, r * 1.15, -PI * 0.5, -PI * 0.5 + TAU * grow, 24, Color(NoteIcon.GREEN if motif(it) == "battery" else col, fade), maxf(4.0, r * 0.14))
		"execute":
			var d := r * 0.5 * grow
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-d, -d), c + Vector2(d, d)]), Color(Ink.HIT, fade), maxf(4.0, r * 0.14), 530, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(d, -d), c + Vector2(-d, d)]), Color(Ink.HIT, fade), maxf(4.0, r * 0.14), 531, 0.4)
		"double":
			for i in 2:
				var off := Vector2(r * (0.5 + 0.7 * grow), 0) * (1.0 if i == 0 else -1.0)
				Ink.arc(ci, c + off * 0.3, r * (0.9 + 0.4 * grow), -PI * 0.8 + i * PI, -PI * 0.2 + i * PI, 10, Color(Color.WHITE, fade), maxf(3.0, r * 0.1))
		_: # Stars: lucky and gold.
			for i in 5:
				var p := c + Vector2.from_angle(-PI * 0.5 + TAU * i / 5.0) * r * (0.8 + 0.7 * grow)
				star(ci, p, r * 0.22 * fade, Color(Pics.GOLD, fade))


static func flame(ci: CanvasItem, p: Vector2, s: float, col: Color, t: float) -> void:
	if s <= 0.5:
		return
	var sway := sin(t * 3.0) * s * 0.25
	var pts := PackedVector2Array([p + Vector2(0, s), p + Vector2(-s * 0.6, s * 0.2), p + Vector2(-s * 0.2, -s * 0.3),
		p + Vector2(sway, -s * 1.1), p + Vector2(s * 0.35, -s * 0.2), p + Vector2(s * 0.6, s * 0.3)])
	Ink.fill(ci, pts, col)
	Ink.fill(ci, PackedVector2Array([p + Vector2(0, s * 0.85), p + Vector2(-s * 0.3, s * 0.3), p + Vector2(sway * 0.6, -s * 0.4), p + Vector2(s * 0.3, s * 0.35)]), Color(SPARK, col.a))


static func sparkle(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	if s <= 0.5:
		return
	for a: float in [0.0, PI / 3.0, -PI / 3.0]:
		var d := Vector2.from_angle(a + PI * 0.5) * s
		ci.draw_line(p - d, p + d, col, maxf(1.5, s * 0.25))


static func star(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	if s <= 0.5:
		return
	var pts := PackedVector2Array([p])
	for i in 11:
		pts.append(p + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * (s if i % 2 == 0 else s * 0.45))
	Ink.fill(ci, pts, col)


static func zigzag(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, s: int) -> void:
	var n := (b - a).orthogonal().normalized() * a.distance_to(b) * 0.18
	var pts := PackedVector2Array([a])
	for i in range(1, 4):
		pts.append(a.lerp(b, i / 4.0) + n * (1.0 if (i + s) % 2 == 0 else -1.0))
	pts.append(b)
	ci.draw_polyline(pts, col, w)


# --- What it does: a tiny looping cartoon ------------------------------------------------

## A tiny cartoon of `it` at work in `r`, looping every 1.6 s: a pencil-sword swings at a Scribble
## and the effect happens (it catches fire, freezes, the bolt jumps to the next one...).
static func demo(ci: CanvasItem, it: Dictionary, r: Rect2, t: float, alpha := 1.0) -> void:
	var k := fmod(t / 1.6, 1.0)
	var h := r.size.y
	var fr := minf(h * 0.3, r.size.x * 0.12)
	var foe := r.position + Vector2(r.size.x * 0.5, h * 0.58)
	var foe2 := foe + Vector2(fr * 2.8, -fr * 0.3)
	var me := foe + Vector2(-fr * 2.6, fr * 0.2)
	var hit := k > 0.3 # The swing lands at 0.3.
	var after := clampf((k - 0.3) / 0.5, 0.0, 1.0)
	var m := motif(it)
	var col := item_color(it)
	var double := m == "double"
	# The swing (twice for Double Tap).
	var swing := smoothstep(0.1, 0.3, k) - smoothstep(0.32, 0.45, k)
	if double:
		swing = maxf(swing, smoothstep(0.42, 0.52, k) - smoothstep(0.54, 0.64, k))
	HintPics._sword(ci, me, -1.1 + 1.5 * swing, fr / 22.0, Color(col, 0.6 * alpha))
	var wiggle := sin(t * 9.0) * fr * 0.15
	# Second Scribble for the jumping ones.
	if m in ["bolt", "chain", "explode"]:
		HintPics._scribble(ci, foe2, fr * 0.85, 611, wiggle)
	match m:
		"flame":
			HintPics._scribble(ci, foe, fr, 612, wiggle)
			if hit:
				for i in 3:
					flame(ci, foe + Vector2((i - 1) * fr * 0.6, -fr * 0.6), fr * (0.45 + 0.1 * sin(t * 12.0 + i)), Color(FIRE, alpha), t * 4.0 + i)
		"snow", "freeze":
			if hit and m == "freeze":
				star(ci, foe + Vector2(-fr, -fr), fr * 0.5 * (1.0 - after), Color(Pics.GOLD, alpha))
			HintPics._scribble(ci, foe, fr, 613, 0.0 if hit else wiggle)
			if hit:
				var ice := Color(ICE if m == "snow" else col.lightened(0.3), 0.45 * alpha * smoothstep(0.0, 0.3, after))
				Ink.fill(ci, PackedVector2Array([foe + Vector2(-fr * 1.2, -fr * 1.2), foe + Vector2(fr * 1.2, -fr * 1.3), foe + Vector2(fr * 1.3, fr * 1.1), foe + Vector2(-fr * 1.1, fr * 1.2)]), ice)
				for i in 3:
					sparkle(ci, foe + Vector2.from_angle(i * 2.1 + t) * fr * 1.3, fr * 0.3, Color(Color.WHITE, alpha))
		"bolt", "chain":
			if hit and m == "chain":
				star(ci, foe + Vector2(-fr, -fr), fr * 0.5 * (1.0 - after), Color(Pics.GOLD, alpha))
			HintPics._scribble(ci, foe, fr, 614, wiggle)
			if hit and after < 0.8:
				zigzag(ci, foe + Vector2(fr, -fr * 0.2), foe2 + Vector2(-fr * 0.8, 0), Color(SPARK if m == "bolt" else col, alpha), maxf(2.0, h * 0.04), int(t * 10.0))
		"star":
			HintPics._scribble(ci, foe, fr, 615, wiggle)
			if hit:
				star(ci, foe + Vector2(-fr * 0.5, -fr * 0.5), fr * (1.0 + 0.4 * (1.0 - after)), Color(Pics.GOLD, alpha))
				star(ci, foe + Vector2(-fr * 0.5, -fr * 0.5), fr * 0.5, Color(Color.WHITE, alpha * (1.0 - after)))
		"gold":
			HintPics._scribble(ci, foe, fr * (1.0 - 0.15 * after if hit else 1.0), 616, wiggle)
			if hit:
				HintPics._bang(ci, foe + Vector2(-fr * 0.8, -fr * 0.8), fr * (0.8 - after * 0.2))
		"double":
			HintPics._scribble(ci, foe, fr, 617, wiggle)
			for i in 2:
				if k > 0.3 + i * 0.22:
					var a := clampf((k - 0.3 - i * 0.22) / 0.2, 0.0, 1.0)
					var o := foe + Vector2(-fr * (0.2 + 0.4 * i), fr * 0.1 * i)
					Ink.arc(ci, o, fr * 1.3, -PI * 0.95, -PI * 0.35, 8, Color(Ink.DARK_INK, alpha * (1.0 - a)), 4.0)
					Ink.arc(ci, o, fr * 1.1, -PI * 0.9, -PI * 0.45, 8, Color(col, alpha * (1.0 - a)), 3.0)
		"fangs":
			if not hit:
				HintPics._scribble(ci, foe, fr, 618, wiggle)
			else:
				HintPics._splat(ci, foe, fr * (1.0 - after * 0.5), 619)
				Pics.heart(ci, foe.lerp(me + Vector2(0, -fr * 1.2), after), fr * (0.8 + 0.2 * sin(after * PI)), Color(NoteIcon.HEART, alpha), 620)
		"battery", "charge":
			HintPics._scribble(ci, foe, fr, 621, wiggle)
			var bat := Rect2(foe + Vector2(fr * 1.8, -fr * 0.9), Vector2(fr * 0.8, fr * 1.8))
			var fill := fmod(t * 1.4, 1.0)
			Ink.fill(ci, _rect(bat), Color(1, 1, 1, 0.3 * alpha))
			var lvl := Rect2(bat.position + Vector2(0, bat.size.y * (1.0 - fill)), Vector2(bat.size.x, bat.size.y * fill))
			Ink.fill(ci, _rect(lvl), Color(NoteIcon.GREEN if m == "battery" else col, 0.9 * alpha))
			var o := _rect(bat)
			o.append(bat.position)
			ci.draw_polyline(o, Color(Ink.PLAYER, alpha), 2.0)
		"explode":
			if not hit:
				HintPics._scribble(ci, foe, fr, 622, wiggle)
			else:
				Ink.circle(ci, foe, fr * (0.5 + 2.5 * after), Color(col, alpha * (1.0 - after)), 4.0, 623, 1.2)
				Ink.glow_dot(ci, foe, fr * 1.5, col, alpha * (1.0 - after))
				HintPics._splat(ci, foe, fr * 0.8, 624)
		"execute":
			# A Scribble with a sliver of health left is crossed out in one go.
			var bar := Rect2(foe + Vector2(-fr, -fr * 1.7), Vector2(fr * 2.0, fr * 0.3))
			if not hit:
				HintPics._scribble(ci, foe, fr, 625, wiggle)
				Ink.fill(ci, _rect(bar), Color(1, 1, 1, 0.4 * alpha))
				Ink.fill(ci, _rect(Rect2(bar.position, Vector2(bar.size.x * 0.12, bar.size.y))), Color(Ink.HIT, alpha))
			else:
				HintPics._scribble(ci, foe, fr, 625, 0.0)
				var d := fr * smoothstep(0.0, 0.3, after)
				Ink.stroke(ci, PackedVector2Array([foe + Vector2(-d, -d), foe + Vector2(d, d)]), Color(Ink.HIT, alpha), 4.0, 626, 0.3)
				Ink.stroke(ci, PackedVector2Array([foe + Vector2(d, -d), foe + Vector2(-d, d)]), Color(Ink.HIT, alpha), 4.0, 627, 0.3)
		_:
			HintPics._scribble(ci, foe, fr, 628, wiggle)


static func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## `it`'s numbers as stat chips (no sentences). Elements have none: the cartoon says it.
static func chips(it: Dictionary) -> Array:
	if is_gem(it):
		var key := String(it["gem"])
		var v := GameState.gem_effect_value(key)
		var pct := "%d%%" % roundi(v * 100.0)
		match motif(it):
			"explode": return [StatChips.chip("event", pct, 0)]
			"freeze": return [StatChips.chip("crit", "%ss" % StatChips._short(v), 0)]
			"chain": return [StatChips.chip("crit", "+%d" % int(v), 1)]
			"execute": return [StatChips.chip("scribbles", pct, 0)]
			"charge": return [StatChips.chip("skill_charge", "+" + pct, 1)]
		return []
	var d := GameState.sticker_def(String(it.get("sticker", "")))
	var out: Array = []
	for pair: Array in [["damage", "damage"], ["crit", "crit"], ["double", "attack_speed"], ["charge", "skill_charge"], ["heal_on_kill", "max_hp"]]:
		if d.has(pair[0]):
			out.append(StatChips.chip(String(pair[1]), "+%d%%" % roundi(float(d[pair[0]]) * 100.0), 1))
	return out


## A card with the cartoon and the chips: what `it` does, shown while it's held or picked.
static func info_card(ci: CanvasItem, it: Dictionary, r: Rect2, t: float, alpha := 1.0) -> void:
	Pics.paper(ci, r, Color(Pics.CREAM, 0.97 * alpha), Color(Ink.DARK_INK, 0.6 * alpha), 640, 2.5)
	var list := chips(it)
	var art := Rect2(r.position + Vector2(8, 4), Vector2(r.size.x - 16, r.size.y - (44.0 if not list.is_empty() else 8.0)))
	# Drawn in dark ink on the cream card, whatever the page's palette.
	demo(ci, it, art, t, alpha)
	if not list.is_empty():
		StatChips.draw_row(ci, list, Vector2(r.get_center().x, r.end.y - 24), 30.0, t, alpha)


# --- Buttons and boxes ---------------------------------------------------------------------

## "Auto": a weapon with stickers on it and a magic wand sparkling over it.
static func auto_icon(ci: CanvasItem, c: Vector2, ink: Color, t: float) -> void:
	var s := Ink.boil_seed(331)
	ci.draw_set_transform(c + Vector2(-14, 10), -PI / 4.0, Vector2.ONE * 0.5)
	WeaponArt.draw(ci, "sword", ink, 0.0, 0.0, 0.0, s, ink)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	MarginPics.sticker(ci, "gold_star", c + Vector2(-22, 22), 9.0, s + 1, ink.a)
	MarginPics.sticker(ci, "fire", c + Vector2(-4, 26), 9.0, s + 2, ink.a)
	MarginPics.gem(ci, "ruby:2", c + Vector2(14, 24), 8.0, s + 3, ink.a)
	# The wand: a stick with a star, waving.
	var wave := sin(t * 3.0) * 0.15
	var base := c + Vector2(34, 2)
	var tip := base + Vector2.from_angle(-PI * 0.75 + wave) * 34.0
	Ink.stroke(ci, PackedVector2Array([base, tip]), ink, 4.0, s + 4, 0.2)
	star(ci, tip, 11.0, Color(Pics.GOLD, ink.a))
	for i in 3:
		var a := fmod(t * 1.2 + i * 0.33, 1.0)
		sparkle(ci, tip + Vector2.from_angle(PI * 0.6 + i * 1.6) * (10.0 + 18.0 * a), 5.0 * sin(a * PI), Color(Pics.GOLD, ink.a * sin(a * PI)))


## The gem box: a sturdy little chest of drawn planks with iron corners and, on its front, a
## padlock with "∞": gems are locked in for good (they survive every New Edition). `open` 0..1.
static func gem_box(ci: CanvasItem, c: Vector2, s: float, seed_v: int, peek := "", t := 0.0) -> void:
	var wood := Color("9a6a3c")
	var iron := Color("5a5f6e")
	var body := Rect2(c + Vector2(-s * 0.45, -s * 0.1), Vector2(s * 0.9, s * 0.5))
	# The open lid behind.
	var lid := PackedVector2Array([body.position + Vector2(s * 0.03, 0), body.position + Vector2(s * 0.1, -s * 0.32),
		Vector2(body.end.x - s * 0.1, body.position.y - s * 0.32), Vector2(body.end.x - s * 0.03, body.position.y)])
	Ink.fill(ci, lid, wood.darkened(0.25))
	Ink.stroke(ci, MarginPics._closed(lid), Ink.PLAYER, maxf(2.0, s * 0.025), seed_v, 0.6)
	if peek != "":
		MarginPics.gem(ci, peek, c + Vector2(-s * 0.12, -s * 0.12), s * 0.15, seed_v + 1, 1.0, t)
		MarginPics.gem(ci, peek, c + Vector2(s * 0.14, -s * 0.1), s * 0.12, seed_v + 2, 1.0, t + 0.5)
	Ink.fill(ci, _rect(body), wood)
	for i in 2: # Planks.
		var y := body.position.y + body.size.y * (i + 1) / 3.0
		Ink.stroke(ci, PackedVector2Array([Vector2(body.position.x, y), Vector2(body.end.x, y)]), Color(Ink.PLAYER, 0.4), 1.5, seed_v + 3 + i, 0.3)
	var o := _rect(body)
	o.append(body.position)
	Ink.stroke(ci, o, Ink.PLAYER, maxf(2.0, s * 0.03), seed_v + 5, 0.6)
	for corner: Vector2 in [body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y)]:
		Ink.disc(ci, corner, s * 0.05, iron)
	# The forever lock.
	lock_forever(ci, c + Vector2(0, s * 0.16), s * 0.34, seed_v + 6)


## A padlock with "∞" on it: kept forever.
static func lock_forever(ci: CanvasItem, c: Vector2, s: float, seed_v: int) -> void:
	var gold := Pics.GOLD.darkened(0.1)
	Ink.arc(ci, c + Vector2(0, -s * 0.2), s * 0.3, PI, TAU, 10, Ink.PLAYER, maxf(2.0, s * 0.1))
	var body := Rect2(c + Vector2(-s * 0.45, -s * 0.2), Vector2(s * 0.9, s * 0.65))
	Ink.fill(ci, _rect(body), gold)
	var o := _rect(body)
	o.append(body.position)
	Ink.stroke(ci, o, Ink.PLAYER, maxf(1.6, s * 0.06), seed_v, 0.3)
	# ∞: two little loops.
	var m := body.get_center()
	for side: float in [-1.0, 1.0]:
		Ink.circle(ci, m + Vector2(side * s * 0.13, 0), s * 0.12, Ink.PLAYER, maxf(1.5, s * 0.06), seed_v + 1, 0.2)


## The sticker sheet's peeling corner (bottom right of `r`): stickers come off and go on, and are
## gone with the page at a New Edition.
static func peel_corner(ci: CanvasItem, r: Rect2, s: float) -> void:
	var c := r.end
	var flap := PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s), c + Vector2(-s * 0.85, -s * 0.85)])
	Ink.fill(ci, PackedVector2Array([c + Vector2(-s, 0), c, c + Vector2(0, -s)]), Color(Ink.PAPER, 1.0))
	Ink.fill(ci, flap, Color("e9e4d6"))
	ci.draw_polyline(PackedVector2Array([flap[0], flap[2], flap[1]]), Color(MarginPics.INK, 0.6), 2.0)
	ci.draw_line(flap[0], flap[1], Color(MarginPics.INK, 0.35), 1.5)
