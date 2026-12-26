class_name NewsPics
extends RefCounted
## Pictures for the announcements outside the fight, drawn on an `AnnouncePic` card, so no one has
## to read a sentence: a new Book, a Margin Note, a path, a sticker, a gem, a merge, a Book star,
## an achievement, a thank-you. Each is drawn into a card of `card_size(kind)` at `t` seconds since
## it popped in. Kinds:
##   {"kind": "book", "book": n, "world": id, "continued": b}  a cover with the Book's number swings
##                                         open onto a page of its paper (continued: a "carry on" arrow)
##   {"kind": "note", "id": note}           a yellow Margin Note slaps down with its effect drawn on it
##   {"kind": "path", "id": path}           a signpost fork, the picked branch lights up and its picture pops
##   {"kind": "sticker", "id": kind}        the sticker spins in and slaps down, a "NEW!" stamp
##   {"kind": "gem", "key": key}            the gem drops into the pouch with a sparkle
##   {"kind": "gem", "key": key, "merged": true}   three of the tier below slide into this one
##   {"kind": "merge", "weapon": w}         three weapons of the rarity below slide into one
##   {"kind": "star", "id": star, "amount": n}     a gold star spins in over what earned it, Ink "+n"
##   {"kind": "achievement", "amount": n}   a medal swings down on its ribbon, Ink "+n"
##   {"kind": "thanks"}                     a big beating heart, little hearts floating up

const KINDS := ["book", "note", "path", "sticker", "gem", "merge", "star", "achievement", "thanks"]
const NOTE_YELLOW := Color("fff1a1")


static func card_size(kind: String, _info: Dictionary) -> Vector2:
	match kind:
		"book":
			return Vector2(280, 160)
		"merge", "gem":
			return Vector2(280, 130)
		"star", "achievement":
			return Vector2(240, 130)
		"path":
			return Vector2(240, 140)
		"thanks":
			return Vector2(180, 140)
	return Vector2(180, 150)


static func draw(ci: CanvasItem, kind: String, info: Dictionary, size: Vector2, t: float, s: int) -> void:
	match kind:
		"book":
			_book(ci, info, size, t, s)
		"note":
			_note(ci, String(info.get("id", "")), size, t, s)
		"path":
			_path(ci, String(info.get("id", "")), size, t, s)
		"sticker":
			_sticker(ci, String(info.get("id", "fire")), size, t, s)
		"gem":
			_gem(ci, String(info.get("key", "ruby:1")), bool(info.get("merged", false)), size, t, s)
		"merge":
			_merge(ci, info.get("weapon", {}), size, t)
		"star":
			_star(ci, String(info.get("id", "boss")), int(info.get("amount", 0)), size, t, s)
		"achievement":
			_medal(ci, int(info.get("amount", 0)), size, t, s)
		"thanks":
			_thanks(ci, size, t, s)


## A pop-in factor: 0 → 1 with a little overshoot, starting `delay` seconds in.
static func _pop(t: float, delay: float, dur := 0.25) -> float:
	var k := clampf((t - delay) / dur, 0.0, 1.0)
	return k + sin(k * PI) * 0.2


## "+n" next to a blue Ink drop, rising in at `t`.
static func _ink_gain(ci: CanvasItem, at: Vector2, n: int, t: float, s: int) -> void:
	var k := clampf((t - 0.5) / 0.3, 0.0, 1.0)
	if k <= 0.0 or n <= 0:
		return
	var p := at + Vector2(0, (1.0 - k) * 14.0)
	Pics.ink_drop(ci, p, 34, s + 31)
	ci.draw_string(Ink.FONT, p + Vector2(20, 11), "+" + Pics.group(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(Ink.PLAYER, k))


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])


## The Book: its cover (the shelf colour of its paper, the number big on it) swings open onto a
## page of that paper. A Book that carries on the last paper gets a curly "keep going" arrow.
static func _book(ci: CanvasItem, info: Dictionary, size: Vector2, t: float, s: int) -> void:
	var world_id := String(info.get("world", "notebook"))
	var theme := {}
	for w: Dictionary in Balance.data.get("worlds", []):
		if String(w.get("id", "")) == world_id:
			theme = BookTheme.get_theme(String(w.get("theme", "notebook")))
	if theme.is_empty():
		theme = BookTheme.get_theme("notebook")
	var page := Rect2(Vector2(size.x * 0.5 - 52, 18), Vector2(104, size.y - 36))
	# The page underneath: the Book's own paper.
	ci.draw_rect(page.grow(2), Color(0, 0, 0, 0.15))
	BookTheme.draw_page(ci, page, theme, 0.35)
	Ink.stroke(ci, _box(page), Ink.DARK_INK, 2.0, s + 1, 0.4)
	# The cover swings open (it narrows towards the spine on the left, then flips past it).
	var open := smoothstep(0.0, 1.0, clampf((t - 0.55) / 0.5, 0.0, 1.0))
	var col := BookTheme.spine(theme)
	var cw := page.size.x * cos(open * PI * 0.5)
	var cover := Rect2(page.position, Vector2(maxf(0.0, cw), page.size.y))
	var num := str(int(info.get("book", 1)))
	if open < 1.0 and cw > 1.0:
		ci.draw_rect(cover, col)
		Ink.stroke(ci, _box(cover), Ink.DARK_INK, 2.5, s + 2, 0.6)
		var ink := BookshelfScreen.ink_for(col)
		if cw > 40.0:
			ci.draw_set_transform(cover.get_center() + Vector2(0, 22), 0.0, Vector2(cw / page.size.x, 1.0))
			ci.draw_string(Ink.FONT, Vector2(-40, 0), num, HORIZONTAL_ALIGNMENT_CENTER, 80, 64, ink)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# Opened: the number now sits as a big tab stuck on the page's corner.
		var tab := Rect2(page.position + Vector2(page.size.x - 26, -12), Vector2(62, 58))
		var k := _pop(t, 1.05)
		ci.draw_set_transform(tab.get_center(), 0.12, Vector2.ONE * k)
		ci.draw_rect(Rect2(-tab.size * 0.5, tab.size), col)
		Ink.stroke(ci, _box(Rect2(-tab.size * 0.5, tab.size)), Ink.DARK_INK, 2.0, s + 3, 0.4)
		ci.draw_string(Ink.FONT, Vector2(-31, 17), num, HORIZONTAL_ALIGNMENT_CENTER, 62, 46, BookshelfScreen.ink_for(col))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The spine's rings down the left edge.
	for i in 7:
		Ink.circle(ci, Vector2(page.position.x, page.position.y + 10 + i * (page.size.y - 20) / 6.0), 3.5, Ink.DARK_INK, 1.6, s + 11 + i, 0.3)
	if bool(info.get("continued", false)):
		# A curly arrow round the right side: the same paper carries on.
		var c := Vector2(page.end.x + 34, size.y * 0.5)
		var pts := PackedVector2Array()
		var reveal := clampf((t - 0.2) / 0.6, 0.0, 1.0)
		for i in 13:
			var a := lerpf(-PI * 0.7, PI * 0.9, i / 12.0)
			pts.append(c + Vector2(cos(a) * 22, sin(a) * 28))
		Ink.stroke(ci, pts, Ink.PLAYER, 4.0, s + 20, 0.6, reveal)
		if reveal >= 1.0:
			var tip := pts[pts.size() - 1]
			var back := (pts[pts.size() - 3] - tip).normalized() * 12.0
			Ink.stroke(ci, PackedVector2Array([tip + back.rotated(0.6), tip, tip + back.rotated(-0.6)]), Ink.PLAYER, 4.0, s + 21, 0.3)


## A yellow sticky note drops onto the card with a slap; the note's own picture is drawn on it.
static func _note(ci: CanvasItem, id: String, size: Vector2, t: float, s: int) -> void:
	var fall := clampf(t / 0.35, 0.0, 1.0)
	var c := Vector2(size.x * 0.5, lerpf(-40.0, size.y * 0.5 + 4, fall * fall))
	var rot := lerpf(-0.5, -0.06, fall)
	ci.draw_set_transform(c, rot, Vector2.ONE * (1.0 + (0.12 * sin(clampf((t - 0.35) / 0.15, 0.0, 1.0) * PI))))
	var r := Rect2(Vector2(-56, -56), Vector2(112, 112))
	ci.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.15))
	ci.draw_rect(r, NOTE_YELLOW)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 14)), NOTE_YELLOW.darkened(0.08))
	Ink.stroke(ci, _box(r), Color(Ink.DARK_INK, 0.7), 2.0, s + 2, 0.4)
	NoteIcon.draw(ci, id, Vector2(0, 6), 36.0, s + 3)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fall >= 1.0:
		# Slap lines either side.
		var k := clampf((t - 0.35) / 0.3, 0.0, 1.0)
		if k < 1.0:
			for side in [-1.0, 1.0]:
				for i in 3:
					var a := Vector2(c.x + side * (66 + k * 12), c.y - 20 + i * 20)
					ci.draw_line(a, a + Vector2(side * 12, (i - 1) * 4), Color(Ink.PLAYER, 1.0 - k), 2.5)


## A signpost: the post and one branch per path; the picked one lights up and its picture pops
## at the end.
static func _path(ci: CanvasItem, id: String, size: Vector2, t: float, s: int) -> void:
	var base := Vector2(46, size.y - 16)
	var fork := Vector2(46, size.y * 0.5)
	Ink.stroke(ci, PackedVector2Array([base, fork]), Ink.PLAYER, 4.0, s + 1, 0.4)
	var ids: Array = Balance.section("page_paths").get("paths", {}).keys()
	var n := maxi(1, ids.size())
	for i in n:
		var end := fork + Vector2.from_angle(lerpf(-0.75, 0.75, i / maxf(1.0, n - 1.0))) * 72.0
		var lit := i < ids.size() and String(ids[i]) == id
		var k := clampf((t - 0.3) / 0.4, 0.0, 1.0) if lit else 1.0
		var col := Ink.HIGHLIGHT.darkened(0.2) if lit else Color(Ink.PENCIL, 0.5)
		Ink.stroke(ci, PackedVector2Array([fork, end]), col, 5.0 if lit else 3.0, s + 2 + i, 0.5, k)
		if lit and k >= 1.0:
			var back := (fork - end).normalized() * 12.0
			Ink.stroke(ci, PackedVector2Array([end + back.rotated(0.6), end, end + back.rotated(-0.6)]), col, 5.0, s + 8, 0.3)
	var p := _pop(t, 0.7)
	if p > 0.0:
		var at := Vector2(size.x - 60, size.y * 0.5)
		ci.draw_set_transform(at, 0.0, Vector2.ONE * p)
		PathPicker.path_picture(ci, id, Vector2.ZERO, 40.0, t)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The sticker spins in from the corner, slaps down, then a "NEW!" stamp.
static func _sticker(ci: CanvasItem, kind: String, size: Vector2, t: float, s: int) -> void:
	var k := clampf(t / 0.45, 0.0, 1.0)
	var c := Vector2(size.x * 0.5, size.y * 0.55)
	var at := Vector2(size.x + 30, -30).lerp(c, ease(k, 0.4))
	var squash := 1.0 + 0.18 * sin(clampf((t - 0.45) / 0.18, 0.0, 1.0) * PI)
	ci.draw_set_transform(at, (1.0 - k) * TAU, Vector2(squash, 2.0 - squash))
	MarginPics.sticker(ci, kind, Vector2.ZERO, 46.0, s + 3)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var st := clampf((t - 0.65) / 0.15, 0.0, 1.0)
	if st > 0.0:
		Pics.stamp(ci, Vector2(size.x - 40, 26), "NEW!", int(lerpf(48.0, 24.0, st)), Ink.HIT, -0.2, s + 5)


## A gem drops into the pouch (it sparkles, then the pouch puffs); a merge shows "3 → 1".
static func _gem(ci: CanvasItem, key: String, merged: bool, size: Vector2, t: float, s: int) -> void:
	if merged:
		var tier := GameState.gem_tier(key)
		var low := "%s:%d" % [GameState.gem_kind(key), maxi(1, tier - 1)]
		var k := clampf(t / 1.8, 0.0, 1.0)
		MarginPics.merge_anim(ci, Rect2(Vector2(6, 0), size - Vector2(12, 0)), k,
			func(c2: CanvasItem, at: Vector2, sc: float, which: int) -> void:
				MarginPics.gem(c2, key if which == 3 else low, at, (30.0 if which == 3 else 20.0) * sc, s + which, 1.0, t))
		return
	var bag := Vector2(size.x * 0.66, size.y * 0.58)
	MarginPics.pouch(ci, bag, 100.0, s + 1)
	var fall := clampf((t - 0.1) / 0.6, 0.0, 1.0)
	if fall < 1.0:
		var at := Vector2(size.x * 0.28, 40).lerp(bag + Vector2(0, -30), fall)
		at.y -= sin(fall * PI) * 30.0
		MarginPics.gem(ci, key, at, 26.0, s + 2, 1.0, t)
		if fall < 0.3:
			KitPics.sparkle(ci, at + Vector2(-20, -18), 10.0, GameState.gem_color(key))
	else:
		MarginPics.gem(ci, key, bag + Vector2(0, -36), 16.0, s + 2, 1.0, t)
		var k := clampf((t - 0.7) / 0.35, 0.0, 1.0)
		if k < 1.0:
			for i in 5:
				var d := Vector2.from_angle(-PI * 0.5 + (i - 2) * 0.45)
				var a := bag + Vector2(0, -46) + d * lerpf(10, 34, k)
				ci.draw_line(a, a + d * 8.0 * (1.0 - k), Color(GameState.gem_color(key), 1.0 - k), 2.5)


## Three weapons of the rarity below slide together and pop into the merged one.
static func _merge(ci: CanvasItem, w: Dictionary, size: Vector2, t: float) -> void:
	var top := String(w.get("rarity", "uncommon"))
	var low := Balance.rarity_at(maxi(0, Balance.rarity_index(top) - 1))["id"] as String
	var type_id := String(w.get("type", "sword"))
	var k := clampf(t / 1.8, 0.0, 1.0)
	MarginPics.merge_anim(ci, Rect2(Vector2(6, 0), size - Vector2(12, 0)), k,
		func(c2: CanvasItem, at: Vector2, sc: float, which: int) -> void:
			var rid := top if which == 3 else low
			var rarity := Balance.rarity(rid)
			var col := Color(String(rarity.get("color", "#888888")))
			var r := (30.0 if which == 3 else 20.0) * sc
			Ink.glow_dot(c2, at, r * 1.1, col, 0.5 if which == 3 else 0.25)
			Ink.disc(c2, at, r, Color(col, 0.28))
			Ink.circle(c2, at, r, col, 3.0, 40 + which, 1.0)
			c2.draw_set_transform(at + Vector2(-1, 1), -PI / 4.0, Vector2.ONE * r / 22.0)
			WeaponArt.draw(c2, type_id, col, float(rarity.get("glow", 0.0)) + 0.2, 1.0, 0.0, 50 + which)
			c2.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))


## A Book star spins in over a small picture of what earned it, then the Ink it paid.
static func _star(ci: CanvasItem, id: String, ink: int, size: Vector2, t: float, s: int) -> void:
	var c := Vector2(70, size.y * 0.5)
	_star_reason(ci, id, Vector2(c.x, size.y - 20), s + 4)
	var k := _pop(t, 0.1, 0.4)
	if k > 0.0:
		ci.draw_set_transform(c + Vector2(0, -18), (1.0 - minf(k, 1.0)) * TAU, Vector2.ONE * k)
		BookshelfScreen.draw_star(ci, Vector2.ZERO, 30.0, true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if t > 0.5:
			KitPics.sparkle(ci, c + Vector2(34, -40), 8.0 + 3.0 * sin(t * 8.0), Color("f2c230"))
	_ink_gain(ci, Vector2(146, size.y * 0.5), ink, t, s)


## The star's reason, small: the boss face crossed out (boss), an eraser crossed out (never
## erased), a heart (healthy).
static func _star_reason(ci: CanvasItem, id: String, c: Vector2, s: int) -> void:
	match id:
		"clean":
			HintPics._eraser(ci, c + Vector2(0, 2), 0.5)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-16, -14), c + Vector2(16, 12)]), Ink.HIT, 3.0, s + 1, 0.6)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(16, -14), c + Vector2(-16, 12)]), Ink.HIT, 3.0, s + 2, 0.6)
		"healthy":
			Pics.heart(ci, c, 22.0, Ink.HIT, s)
		_:
			FightPics.angry_face(ci, c, 12.0, Ink.HIT, s)
			Pics.tick(ci, c + Vector2(14, -8), 18.0, Pics.GREEN, s + 1)


## A medal swings down on its ribbon and settles, then the Ink it paid.
static func _medal(ci: CanvasItem, ink: int, size: Vector2, t: float, s: int) -> void:
	var hang := Vector2(70, 8)
	var drop := clampf(t / 0.35, 0.0, 1.0)
	var swing := sin(t * 7.0) * 0.35 * maxf(0.0, 1.0 - t / 1.4)
	ci.draw_set_transform(hang, swing, Vector2.ONE)
	var rib_len := lerpf(20.0, 70.0, ease(drop, 0.4))
	for side in [-1.0, 1.0]:
		var rib := PackedVector2Array([Vector2(side * 18, 0), Vector2(side * 6, 0), Vector2(side * 2, rib_len), Vector2(side * 14, rib_len - 6)])
		Ink.fill(ci, rib, Color("e0565b") if side < 0 else Color("3a7bd5"))
		Ink.stroke(ci, rib + PackedVector2Array([rib[0]]), Ink.DARK_INK, 1.6, s + (1 if side < 0 else 2), 0.3)
	var m := Vector2(0, rib_len + 18)
	Ink.disc(ci, m, 24.0, Pics.GOLD)
	Ink.circle(ci, m, 24.0, Ink.DARK_INK, 2.5, s + 3, 0.5)
	Ink.circle(ci, m, 17.0, Pics.GOLD.darkened(0.25), 1.8, s + 4, 0.4)
	BookshelfScreen.draw_star(ci, m, 11.0, true, Ink.DARK_INK)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if t > 0.4:
		var glint := fposmod(t * 1.3, 1.0)
		if glint < 0.25:
			KitPics.sparkle(ci, hang + Vector2(18, rib_len + 4), 10.0 * sin(glint / 0.25 * PI), Color.WHITE)
	_ink_gain(ci, Vector2(146, size.y * 0.5), ink, t, s)


## A big heart beats; little hearts float up and fade.
static func _thanks(ci: CanvasItem, size: Vector2, t: float, s: int) -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.56)
	var beat := 1.0 + 0.12 * maxf(0.0, sin(t * 9.0)) * maxf(0.0, sin(t * 4.5))
	Pics.heart(ci, c, 62.0 * beat * minf(1.0, _pop(t, 0.0)), Ink.HIT, s + 1)
	for i in 4:
		var k := fposmod(t * 0.8 + i * 0.25, 1.0)
		var at := c + Vector2((i - 1.5) * 30.0 + sin(k * 6.0 + i) * 6.0, -30.0 - k * 60.0)
		var col := Color(Ink.HIT.lightened(0.3), 1.0 - k)
		Pics.heart(ci, at, 14.0, col, s + 5 + i)
