class_name AnnouncePic
extends Control
## A picture announcement under the HUD, instead of a line of text. It pops in on a scrap of
## paper, plays its little scene, then (if it has one) flies off into the tab where the new
## thing lives and shrinks away. The Hud can cut `left` (seconds still to show) short, so a
## queue of announcements hurries it along.
##
##   {"kind": "scribble", "id": type}   the real Scribble walking in place, a "NEW!" stamp,
##                                      then off to the Field Guide
##   {"kind": "erased"}                 a little eraser rubbing a mini Doodle out
##   {"kind": "redrawn", "from": line, "to": line}   the page number counting back
##   {"kind": "outfit", "id": outfit}   a gift drops on a mini Doodle, bursts, it's wearing the
##                                      outfit and cheers; off to the Bookshop
##   {"kind": "drop", "weapons": [...]} the weapons in their rarity glow; off to the Pencil Case
##   {"kind": "shavings", "amount": n}  a tick and "+n" with a shaving
##   {"kind": "ink", "amount": n}       an Ink drop and "+n"
##   {"kind": "chest", "weapon": w, "amount": n}   the daily chest pops open: the weapon (if
##                                      any) jumps out over "+n" shavings; off to the Pencil Case
##   {"kind": "doodle"}                 your (re)drawn Doodle cheering under a little pencil
##   {"kind": "edition", "name": "2nd"} a new notebook with its Edition on the cover, opening
##   {"kind": "stuck", "amount": n}     a notebook with "+n" Ink: a New Edition would pay this;
##                                      off to the Sketchbook
##   {"kind": "friend", "id": id}       the new Doodle Friend acting out its trick; off to the Margin
##   {"kind": "gear", "piece": p}       a piece of gear (Gear) drops into its rarity circle; off to the Margin
## In the fight (pictures in FightPics):
##   {"kind": "last_page", "boss": id}  the Book's last page box, red and pulsing
##   {"kind": "boss", "id": id}         the boss's own drawing slides in, its name big under it
##   {"kind": "rage", "id": id}         the boss shaking red with "!!" (a new phase)
##   {"kind": "smudge"}                 the Smudge itself with a red "!"
##   {"kind": "page", "page": n, "pattern": p}   the page number and how they come
##   {"kind": "event", "id": event}     the page event's icon and one word
##   {"kind": "elite"} / {"kind": "elite_down"}   a crown pops on / tumbles off
##   {"kind": "charge"}, {"kind": "machine", "part": p, "broke": b}, {"kind": "kraken", "up": b},
##   {"kind": "parrot", "amount": n}
##   {"kind": "unlock", "weapons": [...]}   weapons that can drop from now on, popping in, a "NEW!" stamp
##   book, note, path, sticker, gem, merge, star, achievement, thanks: drawn by NewsPics (see there)

const KINDS := ["scribble", "erased", "redrawn", "outfit", "drop", "shavings", "ink", "chest", "doodle", "edition",
	"stuck", "friend", "gear", "last_page", "boss", "rage", "smudge", "page", "event", "elite", "elite_down", "charge",
	"machine", "kraken", "parrot", "unlock"]
## Kinds drawn by FightPics.
const FIGHT := ["last_page", "page", "event", "elite", "elite_down", "charge", "machine", "kraken", "parrot"]
const FLY_TIME := 0.6 ## The last part of its time: flying to its tab (or fading out).
## Where each kind flies off to (a bottom tab's name).
const TABS := {"scribble": "Field Guide", "outfit": "Bookshop", "drop": "Pencil Case", "chest": "Pencil Case",
	"stuck": "Sketchbook", "friend": "Margin", "gear": "Margin",
	"sticker": "Margin", "gem": "Margin", "merge": "Pencil Case", "achievement": "Field Guide"}

var kind := ""
var info: Dictionary = {}
var left := 2.4 ## Seconds still to show (the Hud cuts it short when others are waiting).
var target := Vector2.INF ## Where to fly to, in the parent's coordinates; INF = just fade.
var _home := Vector2.ZERO ## Where the card sits (its centre).
var _age := 0.0
var _seed := 0
var _fig: Node2D ## The Scribble or the Doodle on the card.
var _doodle: DoodlePreview
var _eraser: EraserTool
var _worn := false


## True if `pic` is one this class can draw.
static func handles(pic: Dictionary) -> bool:
	var k := String(pic.get("kind", ""))
	return k in KINDS or k in NewsPics.KINDS


## How long a card shows (a boss intro stays a little longer).
static func duration(pic: Dictionary) -> float:
	match String(pic.get("kind", "")):
		"boss":
			return 3.0
		"last_page", "rage":
			return 2.6
	return 2.4


func _init(pic: Dictionary, centre: Vector2) -> void:
	kind = String(pic.get("kind", ""))
	info = pic
	_home = centre
	_seed = randi() % 1000
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = _card_size()
	pivot_offset = size * 0.5
	# Tall cards sit a little lower, so they never cover the top bar.
	_home.y = maxf(centre.y, Hud.HEIGHT + 36.0 + size.y * 0.5)
	position = _home - size * 0.5
	match kind:
		"scribble", "smudge":
			_fig = _figure(String(info.get("id", "smudge" if kind == "smudge" else "basic")), Vector2(120, 80), 0.6)
			_fig.position = Vector2(size.x * 0.42, size.y - 14)
		"boss", "rage":
			clip_contents = true # the boss walks in from the card's edge
			_fig = _figure(String(info.get("id", "eraser")), Vector2(320, 165), 0.0)
			_fig.position = Vector2(size.x * 0.5, size.y - 80)
		"friend":
			var demo := FriendDemo.new(String(info.get("id", "")))
			demo.position = Vector2(20, 22)
			_fig = demo
			add_child(demo)
		"erased", "outfit", "doodle":
			_doodle = DoodlePreview.new(Vector2(120, 130), 96.0, 3.4)
			_doodle.position = Vector2(size.x * 0.5 - 60, size.y - 136)
			_doodle.wear([], String(Store.equipped.get("ink", "black")))
			add_child(_doodle)
			if kind == "erased":
				_eraser = EraserTool.new()
				_eraser.scale = Vector2.ONE * 0.6
				_eraser.rubbing = true
				add_child(_eraser)
			elif kind == "doodle":
				_doodle.figure.cheer = 1.0


## The real Scribble (or boss), in portrait mode (walks in place, never fights), fitted into `box`.
func _figure(id: String, box: Vector2, walk: float) -> Enemy:
	var e := Enemy.new()
	e.setup(id, 1)
	e.portrait = true
	e.move_speed = e.speed * walk
	var wide := float(GuideCard.WIDE.get(String(Balance.enemy(id).get("body", "")), 1.2))
	var h := maxf(e.height, 1.0)
	e.scale = Vector2.ONE * clampf(minf(box.y / h, box.x / (h * wide)), 0.3, 1.6)
	add_child(e)
	return e


func _card_size() -> Vector2:
	if kind in FIGHT:
		return FightPics.card_size(kind, info)
	if kind in NewsPics.KINDS:
		return NewsPics.card_size(kind, info)
	match kind:
		"boss", "rage":
			return FightPics.card_size(kind, info)
		"drop":
			return Vector2(40 + 74 * mini(5, (info.get("weapons", []) as Array).size()), 110)
		"unlock":
			return Vector2(maxf(220.0, 40 + 74 * mini(5, (info.get("weapons", []) as Array).size())), 130)
		"shavings", "ink":
			return Vector2(240, 84)
		"chest", "edition", "stuck", "gear":
			return Vector2(240, 130)
		"redrawn":
			return Vector2(260, 110)
	return Vector2(200, 150)


func _process(delta: float) -> void:
	_age += delta
	left -= delta
	# Pop in with a little overshoot, then sit; at the end fly to the tab (or just fade).
	var pop := clampf(_age / 0.25, 0.0, 1.0)
	var s := 1.0 + sin(pop * PI) * 0.15 if pop < 1.0 else 1.0
	s *= pop
	var fly := clampf(1.0 - left / FLY_TIME, 0.0, 1.0)
	var at := _home
	if fly > 0.0:
		var k := smoothstep(0.0, 1.0, fly)
		if target != Vector2.INF:
			# A curved swoop down to the tab, shrinking into it.
			var mid := _home.lerp(target, 0.5) + Vector2(90, -40)
			at = _home.lerp(mid, k).lerp(mid.lerp(target, k), k)
			s *= lerpf(1.0, 0.15, sqrt(fly))
		modulate.a = 1.0 - smoothstep(0.7, 1.0, fly)
	scale = Vector2.ONE * maxf(0.01, s)
	position = at - size * 0.5
	match kind:
		"boss":
			# The boss slides in from the right with a little skid, then stands there.
			var k := clampf((_age - 0.1) / 0.5, 0.0, 1.0)
			var skid := sin(clampf((_age - 0.6) / 0.25, 0.0, 1.0) * PI) * 10.0
			_fig.position.x = lerpf(size.x + 160.0, size.x * 0.5, ease(k, 0.3)) - skid
			_fig.rotation = (1.0 - k) * 0.15 - skid * 0.01
		"rage":
			var shake := maxf(0.0, 1.0 - _age / 1.6)
			_fig.position.x = size.x * 0.5 + sin(_age * 60.0) * 7.0 * shake
			_fig.modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.4), (0.5 + 0.5 * sin(_age * 14.0)) * shake)
		"erased":
			# The eraser rubs the Doodle out from the head down.
			var rub := clampf((_age - 0.3) / 1.0, 0.0, 1.0)
			_doodle.figure.erased = rub
			_eraser.target = _doodle.position + _doodle.figure.erase_tip()
			if rub >= 1.0 and _eraser.rubbing:
				_eraser.leave()
		"outfit":
			if not _worn and _age > 0.75:
				_worn = true
				_doodle.wear(String(info.get("id", "")), String(Store.equipped.get("ink", "black")))
				_doodle.figure.cheer = 1.0
				Audio.play("loot")
	if left <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var s := Ink.boil_seed(_seed)
	var r := Rect2(Vector2.ZERO, size)
	Pics.paper(self, r, Ink.PAPER.lerp(Ink.PLAYER, 0.05), Color(Ink.PLAYER, 0.8), s, 2.5)
	if kind in FIGHT:
		FightPics.draw(self, kind, info, size, _age, s)
		return
	if kind in NewsPics.KINDS:
		NewsPics.draw(self, kind, info, size, _age, s)
		return
	match kind:
		"boss", "rage":
			_draw_boss_name(s)
		"smudge":
			FightPics.dark_halo(self, _fig.position + Vector2(0, -_fig.height * _fig.scale.y * 0.5), 70.0)
			var k := clampf((_age - 0.25) / 0.15, 0.0, 1.0)
			if k > 0.0:
				HintPics._bang(self, Vector2(size.x * 0.78, 40), lerpf(40.0, 22.0, k))
		"scribble":
			# The "NEW!" stamp slams down a beat after the card.
			var k := clampf((_age - 0.3) / 0.15, 0.0, 1.0)
			if k > 0.0:
				Pics.stamp(self, Vector2(size.x * 0.74, 36), "NEW!", int(lerpf(56.0, 28.0, k)), Ink.HIT, -0.22, s + 5)
		"outfit":
			_draw_gift(s)
		"drop":
			_draw_weapons(s)
		"unlock":
			_draw_weapons(s, 10.0)
			var k := clampf((_age - 0.5) / 0.15, 0.0, 1.0)
			if k > 0.0:
				Pics.stamp(self, Vector2(size.x - 52, 26), "NEW!", int(lerpf(52.0, 26.0, k)), Ink.HIT, -0.18, s + 5)
		"gear":
			_draw_gear(s)
		"redrawn":
			_draw_count_back(s)
		"chest":
			_draw_chest(s)
		"doodle":
			_draw_pencil(s)
		"edition":
			_draw_book(Vector2(size.x * 0.5, size.y * 0.5), String(info.get("name", "1st")), s)
		"stuck":
			_draw_book(Vector2(74, size.y * 0.5), GameState.edition_name(Sketchbook.pages + 1).get_slice(" ", 0), s)
			Pics.ink_drop(self, Vector2(150, size.y * 0.5 - 4), 38, s + 3)
			draw_string(Ink.FONT, Vector2(172, size.y * 0.5 + 12), "+" + Pics.group(int(info.get("amount", 0))),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Ink.PLAYER)
		"shavings":
			Pics.tick_stamp(self, Vector2(42, size.y * 0.5), 24, s + 3)
			Pics.amount(self, Vector2(size.x * 0.58, size.y * 0.5), int(info.get("amount", 0)), 38, s + 7, Ink.PLAYER)
		"ink":
			Pics.ink_drop(self, Vector2(48, size.y * 0.5), 50, s + 3)
			var t := "+" + Pics.group(int(info.get("amount", 0)))
			draw_string(Ink.FONT, Vector2(88, size.y * 0.5 + 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Ink.PLAYER)


## The gift box falls onto the Doodle's head, then bursts into a puff of pencil lines.
func _draw_gift(s: int) -> void:
	var head := _doodle.position + _doodle.figure.position + Vector2(0, -96)
	if _age < 0.75:
		var fall := clampf(_age / 0.7, 0.0, 1.0)
		var y := lerpf(-50.0, head.y - 14.0, fall * fall)
		Pics.gift(self, Vector2(head.x, y), 30, s + 9)
	else:
		var k := clampf((_age - 0.75) / 0.35, 0.0, 1.0)
		if k < 1.0:
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0 + 0.3)
				var a := head + Vector2(0, -6) + d * lerpf(14, 44, k)
				draw_line(a, a + d * 10.0 * (1.0 - k), Color(Ink.PLAYER, 1.0 - k), 2.5)


## The dropped weapons in a row, each in a circle of its rarity colour, popping in one by one.
func _draw_weapons(s: int, drop := 0.0) -> void:
	var list: Array = info.get("weapons", [])
	for i in mini(5, list.size()):
		var w: Dictionary = list[i]
		var k := clampf((_age - 0.1 - i * 0.12) / 0.2, 0.0, 1.0)
		if k <= 0.0:
			continue
		var c := Vector2(57 + 74 * i, size.y * 0.5 + drop)
		var rarity := Balance.rarity(String(w.get("rarity", "common")))
		var col := Color(String(rarity.get("color", "#888888")))
		var pop := k + sin(k * PI) * 0.25
		Ink.glow_dot(self, c, 34 * pop, col, 0.6)
		Ink.disc(self, c, 30 * pop, Color(col, 0.28))
		Ink.circle(self, c, 30 * pop, col, 3.0, s + i * 7, 1.0)
		draw_set_transform(c + Vector2(-2, 2), -PI / 4.0, Vector2.ONE * 1.35 * pop)
		WeaponArt.draw(self, String(w.get("type", "sword")), col, float(rarity.get("glow", 0.0)) + 0.2, 1.0, 0.0, s + i)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if list.size() > 5:
		draw_string(Ink.FONT, Vector2(size.x - 34, size.y - 10), "+%d" % (list.size() - 5), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ink.PLAYER)


## A piece of gear falls into its rarity circle with a bounce, its main stat popping up beside it.
func _draw_gear(s: int) -> void:
	var p: Dictionary = info.get("piece", {})
	var col := Balance.rarity_color(String(p.get("rarity", "common")))
	var c := Vector2(78, size.y * 0.5)
	var fall := clampf((_age - 0.05) / 0.35, 0.0, 1.0)
	var bounce := absf(sin(fall * PI * 1.5)) * (1.0 - fall) * 18.0
	Ink.glow_dot(self, c, 40.0 * fall, col, 0.6)
	Ink.disc(self, c, 44.0, Color(col, 0.25 * fall))
	Ink.circle(self, c, 44.0, col, 3.0, s + 3, 1.0, fall)
	GearPics.piece(self, String(p.get("slot", "helmet")), c + Vector2(0, lerpf(-40.0, 0.0, fall * fall) - bounce), 64.0, col, s + 5,
		clampf(fall * 3.0, 0.0, 1.0))
	MarginPics.rarity_pips(self, c + Vector2(0, 52), Balance.rarity_index(String(p.get("rarity", "common"))) + 1, col, 4.0, s + 9)
	var k := clampf((_age - 0.45) / 0.25, 0.0, 1.0)
	var stats: Array = p.get("stats", [])
	if k > 0.0 and not stats.is_empty():
		var st: Dictionary = stats[0]
		var at := Vector2(150, size.y * 0.5 + (1.0 - k) * 16.0)
		GearPics.stat_icon(self, String(st["s"]), at + Vector2(0, -26), 20.0, s + 11)
		Ink.text(self, at + Vector2(14, 30), Gear.format(String(st["s"]), float(st["v"])), 32, Color(Ink.PLAYER, k))
		if stats.size() > 1: # Side stats: one small dot each.
			for i in stats.size() - 1:
				Ink.disc(self, Vector2(196 + i * 12, size.y * 0.5 - 30), 4.0, Color(col.darkened(0.2), k))


## "Page 7" counting back down to the page the Doodle was sent back to, with a curly back arrow.
func _draw_count_back(s: int) -> void:
	var from := int(info.get("from", GameState.line))
	var to := int(info.get("to", GameState.line))
	var k := clampf((_age - 0.25) / 0.9, 0.0, 1.0)
	var at := roundi(lerpf(from, to, k))
	var word := "Page %d" % GameState.page_of(at)
	if GameState.book_of(from) != GameState.book_of(to):
		word = "%d · %d" % [GameState.book_of(at), GameState.page_of(at)]
	# The number jumps a little each time it ticks down.
	var tick := fposmod(lerpf(from, to, k), 1.0) if k < 1.0 else 0.0
	var c := Vector2(size.x * 0.58, size.y * 0.5 + 16 - sin(tick * PI) * 6.0)
	Ink.text(self, c, word, 46, Ink.PLAYER)
	# The back arrow: a hook over the top, pointing back down to the left.
	var pts := PackedVector2Array()
	for i in 11:
		var a := lerpf(0.0, PI * 0.95, i / 10.0)
		pts.append(Vector2(50, size.y * 0.5 + 12) + Vector2(cos(a) * 26, -sin(a) * 24))
	Ink.stroke(self, pts, Ink.HIT, 4.5, s + 2, 0.6)
	var tip := pts[pts.size() - 1]
	var back := (pts[pts.size() - 3] - tip).normalized() * 14.0
	Ink.stroke(self, PackedVector2Array([tip + back.rotated(0.6), tip, tip + back.rotated(-0.6)]), Ink.HIT, 4.5, s + 3, 0.3)


## The daily chest: its lid flips open, then the weapon (if any) jumps out and "+n" rises.
func _draw_chest(s: int) -> void:
	var lid := clampf((_age - 0.15) / 0.3, 0.0, 1.0)
	var c := Vector2(62, size.y * 0.5 + 12)
	Pics.chest(self, c, 44.0, lid, s + 4)
	var k := clampf((_age - 0.45) / 0.35, 0.0, 1.0)
	if k <= 0.0:
		return
	var w: Dictionary = info.get("weapon", {})
	if not w.is_empty():
		var rarity := Balance.rarity(String(w.get("rarity", "common")))
		var col := Color(String(rarity.get("color", "#888888")))
		var at := c.lerp(Vector2(150, 44), ease(k, 0.4)) + Vector2(0, -sin(k * PI) * 26.0)
		Ink.glow_dot(self, at, 30 * k, col, 0.6)
		Ink.circle(self, at, 26 * k, col, 3.0, s + 6, 1.0)
		draw_set_transform(at + Vector2(-2, 2), -PI / 4.0, Vector2.ONE * 1.1 * k)
		WeaponArt.draw(self, String(w.get("type", "sword")), col, float(rarity.get("glow", 0.0)) + 0.2, 1.0, 0.0, s + 7)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var y := size.y - 22.0 - 10.0 * ease(k, 0.4)
	Pics.shaving(self, Vector2(124, y - 10), 22, -PI * 0.5, s + 8, Ink.PLAYER)
	draw_string(Ink.FONT, Vector2(140, y), "+" + Hud.compact(int(info.get("amount", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Ink.PLAYER)


## A little pencil swooping round the cheering Doodle: "freshly drawn".
func _draw_pencil(s: int) -> void:
	var a := _age * 5.0
	var c := Vector2(size.x * 0.5, size.y * 0.45)
	var tip := c + Vector2(cos(a) * 62.0, sin(a) * 40.0)
	Pics.pencil(self, tip + Vector2(26, -26), tip, s + 3, Ink.PLAYER, 9.0)
	for i in 3:
		var d := Vector2.from_angle(-PI * 0.5 + (i - 1) * 0.6)
		var p := c + Vector2(0, -70) + d * (8.0 + 6.0 * sin(_age * 8.0 + i))
		draw_line(p, p + d * 9.0, Color(Ink.PLAYER, 0.7), 2.5)


## A spiral notebook seen from the front, its Edition ("2nd") on the cover, the cover
## swinging open a little as the card pops in.
func _draw_book(c: Vector2, ed: String, s: int) -> void:
	var r := Rect2(c - Vector2(46, 52), Vector2(92, 104))
	var open := clampf((_age - 0.2) / 0.4, 0.0, 1.0)
	draw_rect(r, Ink.PAPER.lerp(Color.WHITE, 0.4))
	var cover := r
	cover.size.x *= lerpf(1.0, 0.82, sin(open * PI))
	draw_rect(cover, Color("cfe3ff"))
	Ink.stroke(self, PackedVector2Array([cover.position, Vector2(cover.end.x, cover.position.y), cover.end,
		Vector2(cover.position.x, cover.end.y), cover.position]), Ink.DARK_INK, 2.5, s + 10, 0.8)
	for i in 7:
		Ink.circle(self, Vector2(r.position.x, r.position.y + 10 + i * 14), 3.5, Ink.DARK_INK, 1.6, s + 11 + i, 0.3)
	Ink.text(self, cover.get_center() + Vector2(0, 12), ed, 34, Ink.DARK_INK)


## The boss's name, big, written under it as it arrives, underlined in red; a rage adds "!!".
func _draw_boss_name(s: int) -> void:
	var id := String(info.get("id", "eraser"))
	var name_text := String(Balance.enemy(id).get("name", id))
	var k := clampf((_age - (0.45 if kind == "boss" else 0.1)) / 0.25, 0.0, 1.0)
	if k <= 0.0:
		return
	var fs := 54
	while fs > 30 and Ink.FONT.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 40:
		fs -= 2
	var y := size.y - 24.0 + (1.0 - k) * 14.0
	Ink.text(self, Vector2(size.x * 0.5, y), name_text, fs, Color(Ink.PLAYER, k))
	var w := Ink.FONT.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var u := clampf((_age - 0.6) / 0.3, 0.0, 1.0) if kind == "boss" else 1.0
	Ink.stroke(self, PackedVector2Array([Vector2((size.x - w) * 0.5 - 6, y + 10), Vector2((size.x + w) * 0.5 + 6, y + 7)]),
		Ink.HIT, 4.0, s + 3, 1.5, u)
	if kind == "rage":
		Pics.stamp(self, Vector2(size.x - 60, 52), "!!", int(lerpf(80.0, 54.0, k)), Ink.HIT, 0.18, s + 5)
	else:
		# A red danger mark up in the corner, pulsing.
		FightPics.angry_face(self, Vector2(42, 42), 22.0 + 2.0 * sin(_age * 9.0), Ink.HIT, s + 7)
