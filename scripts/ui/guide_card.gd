class_name GuideCard
extends Control
## One Field Guide entry as a picture card: the real Scribble idling, its HP and hit as a heart and
## a sword with numbers, and what it does as little looping pictures (splits, shoots, flies...).
## Unmet Scribbles are a grey silhouette with a "?". Bosses get a wide card on their Book's paper.
## The long description and tip live in the tooltip, for anyone who hovers.

const SMALL := Vector2(0, 250)
const BIG := Vector2(0, 300)
## Bodies much wider than they are tall: width as a share of height, so they fit their card.
const WIDE := {"sign": 1.6, "snake": 2.0, "tape": 2.0}
const SILHOUETTE := preload("res://scripts/ui/guide_silhouette.gdshader")

var type_id := ""
var known := false
var boss := false
var traits: Array[String] = []
var _def: Dictionary = {}
var _fig: Enemy
var _fx: Control ## Drawn above the Scribble: the stats and name (they only boil).
var _anim: Control ## The looping trait pictures, on top.
var _t := 0.0
var _boil := -1 ## The boil step the paper was last drawn at.
var _step := 1.0 ## Time since the trait pictures last moved (they step at OnScreen.ANIM_FPS).
var _on_book := false ## Drawn on its Book's paper (bosses, and pale Scribbles that vanish on plain paper).
var _seed := 0


func _init(id: String) -> void:
	type_id = id
	_def = Balance.enemy(id)
	known = Sketchbook.met.has(id)
	boss = bool(_def.get("boss", false))
	traits = traits_of(_def)
	_seed = id.hash() % 997
	custom_minimum_size = BIG if boss else SMALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = describe(id)
	_fig = Enemy.new()
	_fig.setup(id, 1)
	_fig.portrait = true
	_fig.move_speed = _fig.speed * 0.6 if known else 0.0
	if not known:
		var m := ShaderMaterial.new()
		m.shader = SILHOUETTE
		m.set_shader_parameter("tint", Ink.PAPER.lerp(Ink.PLAYER, 0.28))
		_fig.material = m
	add_child(_fig)
	_on_book = boss or (known and absf(_fig.ink_color.get_luminance() - Ink.PAPER.get_luminance()) < 0.3)
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_anim = Control.new()
	_anim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_anim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anim.draw.connect(_draw_anim)
	add_child(_anim)
	resized.connect(_place_figure)


## The words behind the pictures (tooltip only): name, what it does, a tip, numbers, where it lives.
static func describe(id: String) -> String:
	var def := Balance.enemy(id)
	var first := int(def.get("guide_line", def.get("first_line", 1)))
	if not Sketchbook.met.has(id):
		return "Not met yet. Shows up around %s." % GameState.page_words(first)
	return "%s\n%s\nTip: %s\n%d HP · hits for %s · from %s · beaten %d" % [String(def.get("name", id)),
		String(def.get("desc", "")), String(def.get("tip", "")), int(def["hp"]), _num(float(def["damage"])),
		GameState.page_words(first), int(Sketchbook.met[id])]


## The track a Scribble's Book is on, so a Volume 2 card gets its own paper (not The Last Page's).
static func track_of(id: String) -> String:
	var def := Balance.enemy(id)
	if def.has("world"):
		return GameState.TRACK_V2 if Sketchbook.world_volume(def["world"]) == 2 else GameState.TRACK_V1
	for w: Dictionary in Balance.data.get("worlds", []): # A boss: the Book it's the boss of.
		if str(w.get("boss", "")) == id and not w.get("endless", false):
			return GameState.TRACK_V2 if int(w.get("volume", 1)) == 2 else GameState.TRACK_V1
	return GameState.TRACK_V1


## What a Scribble does, as picture ids for `draw_trait`, most telling first.
static func traits_of(def: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var checks := [
		# Volume 2's tricks first: they're what the card is about.
		["copies", def.get("copies_ring", false)],
		["smear", def.has("smear")],
		["echo", def.has("echo_delay")],
		["mirror", def.get("mirror_walk", false)],
		["splits", def.has("splits_into")],
		["shoots", float(def.get("shot_speed", 0.0)) > 0.0],
		["shield", def.get("gear", "") == "shield" or int(def.get("armor_hits", 0)) > 0 or def.has("question_shield")],
		["sword", def.get("gear", "") == "sword"],
		["slam", def.has("slam_radius")],
		["summons", def.has("summon")],
		["heals", def.has("regen_pct") or def.get("eats_beams", false)],
		["blinks", def.has("blink_interval") or def.has("swap_interval")],
		["flicker", def.has("flicker_on") or def.has("dust_radius")],
		["pull", def.has("pull")],
		["orbit", def.get("orbit", false)],
		["bounce", def.get("bounce", false)],
		["comet", def.get("comet", false)],
		["dash", def.has("dash_interval")],
		["dive", def.has("dive") or def.has("tentacles")],
		["rebuilds", def.has("rebuilds") or def.has("builds")],
		["steal", def.has("steal")],
		["drain", def.has("drain_radius")],
		["double", def.has("double_hit")],
		["group", int(def.get("group", 1)) > 1 or def.has("formation")],
		["zigzag", def.has("zigzag") or def.get("grid_walk", false)],
		["flies", def.get("flier", false)],
		["fast", float(def.get("speed", 0.0)) >= 110.0],
	]
	for c: Array in checks:
		if c[1]:
			out.append(String(c[0]))
	return out


## Only cards you can see move: the paper and words redraw when the lines boil, the trait
## pictures step at OnScreen.ANIM_FPS (the Scribble, a portrait, does the same by itself).
func _process(delta: float) -> void:
	if not OnScreen.seen(self):
		_boil = -1 # redraw as soon as it scrolls back in
		return
	_t += delta
	var b := OnScreen.boil_step()
	if b != _boil:
		_boil = b
		queue_redraw()
		_fx.queue_redraw()
	_step += delta
	if known and not traits.is_empty() and _step + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
		_step = 0.0
		_anim.queue_redraw()


func _place_figure() -> void:
	var art := _art_rect()
	var h := maxf(_fig.height, 1.0)
	var wide := float(WIDE.get(String(_def.get("body", "")), 1.2))
	var zoom := clampf(minf(art.size.y * 0.8 / h, art.size.x * 0.95 / (h * wide)), 0.4, 1.8)
	_fig.scale = Vector2.ONE * zoom
	_fig.position = Vector2(art.get_center().x, art.end.y - 6.0)


## Where the Scribble stands.
func _art_rect() -> Rect2:
	if boss:
		return Rect2(Vector2(16, 20), Vector2(size.x * 0.46, size.y - 40))
	return Rect2(Vector2(8, 8), Vector2(size.x - 16, 160))


func _draw() -> void:
	var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var s := Ink.boil_seed(_seed)
	if _on_book:
		var line := int(_def.get("guide_line", _def.get("first_line", 1)))
		BookTheme.draw_page(self, r, BookTheme.of_line(line, track_of(type_id)), 0.5)
		if not known:
			draw_rect(r, Color(Ink.PAPER, 0.55))
		Pics.paper(self, r, Color(0, 0, 0, 0), Ink.PLAYER, s, 3.5 if boss else 2.5)
	else:
		Pics.paper(self, r, Ink.PAPER.lerp(Ink.PLAYER, 0.04), Color(Ink.PLAYER, 0.75), s, 2.5)


func _draw_fx() -> void:
	var s := Ink.boil_seed(_seed + 3)
	var ci := _fx
	if not known:
		var art := _art_rect()
		Ink.text(ci, Vector2(art.get_center().x, art.get_center().y + 30), "?", 90 if boss else 70, Color(Ink.PLAYER, 0.55))
	var name_text := String(_def.get("name", type_id)) if known else "???"
	if boss:
		# A cream tag on the right with the name and numbers, so it reads on any Book's paper.
		var tag := Rect2(Vector2(size.x * 0.5, 22), Vector2(size.x * 0.5 - 22, size.y - 44))
		Pics.paper(ci, tag, Pics.TAG, Ink.DARK_INK, s, 2.5)
		Pics.crown(ci, Vector2(tag.position.x + 30, tag.position.y + 30), 34, s)
		_label(ci, name_text, Vector2(tag.get_center().x + 16, tag.position.y + 42), tag.size.x - 70, 30, Ink.DARK_INK)
		_stats(ci, Vector2(tag.position.x + 22, tag.position.y + 96), Ink.DARK_INK, 28)
	else:
		var col := Ink.PLAYER
		if _on_book:
			# Its Book's paper behind it: a cream strip keeps the name and numbers readable.
			Pics.paper(ci, Rect2(Vector2(10, 176), Vector2(size.x - 20, 66)), Pics.TAG, Ink.DARK_INK, s, 2.0)
			col = Ink.DARK_INK
		_label(ci, name_text, Vector2(size.x * 0.5, 196), size.x - 20, 22, col)
		_stats(ci, Vector2(14, 228), col, 22)
	if known and int(Sketchbook.met[type_id]) > 0:
		# How many you've beaten: a tick and a number in the top-left corner.
		var at := Vector2(22, 26) if not boss else Vector2(size.x * 0.5 + 30, size.y - 108)
		var col := Ink.DARK_INK if _on_book else Ink.PLAYER
		if _on_book and not boss:
			Pics.paper(ci, Rect2(at - Vector2(14, 16), Vector2(76, 32)), Pics.TAG, Ink.DARK_INK, s + 6, 1.5)
		Pics.tick(ci, at, 22, Pics.GREEN, s + 5)
		ci.draw_string(Ink.FONT, at + Vector2(14, 8), Pics.group(int(Sketchbook.met[type_id])),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(col, 0.75))


func _draw_anim() -> void:
	if boss:
		var tag := Rect2(Vector2(size.x * 0.5, 22), Vector2(size.x * 0.5 - 22, size.y - 44))
		_traits(_anim, Vector2(tag.position.x + 36, tag.end.y - 48), 29.0, 4, Ink.DARK_INK)
	else:
		_traits(_anim, Vector2(size.x - 34, 36), 23.0, 3, Ink.PLAYER, true)


## A centered name, shrunk until it fits `width`.
func _label(ci: CanvasItem, text: String, c: Vector2, width: float, font_size: int, col: Color) -> void:
	var fs := font_size
	while fs > 12 and Ink.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	Ink.text(ci, c + Vector2(0, fs * 0.35), text, fs, col)


## A heart with its HP and a sword with its hit ("?" until you've met it).
func _stats(ci: CanvasItem, at: Vector2, col: Color, fs: int) -> void:
	var s := Ink.boil_seed(_seed + 7)
	var hp := str(int(_def["hp"])) if known else "?"
	var dmg := _num(float(_def["damage"])) if known else "?"
	Pics.heart(ci, at + Vector2(10, 0), fs * 0.95, Ink.HIT if known else Color(Ink.PLAYER, 0.3), s)
	var x := at.x + 26.0
	ci.draw_string(Ink.FONT, Vector2(x, at.y + fs * 0.36), hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	x += Ink.FONT.get_string_size(hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fs * 0.9
	sword(ci, Vector2(x, at.y), fs * 0.9, col, s + 1)
	ci.draw_string(Ink.FONT, Vector2(x + fs * 0.7, at.y + fs * 0.36), dmg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Up to `count` trait pictures in little paper circles, in a row (or a column down the side).
func _traits(ci: CanvasItem, at: Vector2, r: float, count: int, col: Color, column := false) -> void:
	if not known:
		return
	for i in mini(count, traits.size()):
		var step := Vector2(0, r * 2.3) if column else Vector2(r * 2.35, 0)
		var c := at + step * i
		Ink.disc(ci, c, r, Color(Pics.CREAM, 0.92))
		Ink.circle(ci, c, r, Color(col, 0.6) if column else Ink.DARK_INK, 2.0, Ink.boil_seed(_seed + i), 0.6)
		draw_trait(ci, traits[i], c, r * 0.8, _t + i * 0.37, _seed + i)


## A tiny sword (what a Scribble hits for).
static func sword(ci: CanvasItem, c: Vector2, s: float, col: Color, seed_v: int) -> void:
	var tip := c + Vector2(0.42, -0.42) * s
	var hilt := c + Vector2(-0.2, 0.2) * s
	Ink.stroke(ci, PackedVector2Array([hilt, tip]), Color("9aa3b5"), maxf(3.0, s * 0.16), seed_v, 0.3)
	Ink.stroke(ci, PackedVector2Array([hilt, tip]), col, maxf(1.5, s * 0.05), seed_v + 1, 0.3)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.38, 0.02) * s, c + Vector2(-0.02, 0.38) * s]), col, maxf(2.0, s * 0.1), seed_v + 2, 0.3)
	Ink.stroke(ci, PackedVector2Array([hilt, c + Vector2(-0.45, 0.45) * s]), Color("8a5a2b"), maxf(2.5, s * 0.12), seed_v + 3, 0.3)


## One trait as a little looping picture in a circle of radius `r` round `c` (`t` = seconds).
static func draw_trait(ci: CanvasItem, id: String, c: Vector2, r: float, t: float, seed_v: int) -> void:
	var ink := Ink.DARK_INK
	var w := maxf(2.5, r * 0.15)
	var s := Ink.boil_seed(seed_v)
	var k := fmod(t, 1.6) / 1.6 # 0..1 loop
	match id:
		"splits":
			# One blob that pops into two drifting apart.
			if k < 0.4:
				Ink.disc(ci, c, r * 0.5, ink)
			else:
				var d := (k - 0.4) / 0.6 * r * 0.5
				Ink.disc(ci, c + Vector2(-d, 0), r * 0.34, ink)
				Ink.disc(ci, c + Vector2(d, 0), r * 0.34, ink)
		"shoots":
			Ink.disc(ci, c + Vector2(-r * 0.65, 0), r * 0.28, ink)
			var x := lerpf(-r * 0.3, r * 0.9, k)
			Ink.disc(ci, c + Vector2(x, 0), r * 0.16, Ink.HIT)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(x - r * 0.45, 0), c + Vector2(x - r * 0.2, 0)]), Color(ink, 0.5), w * 0.7, s, 0.2)
		"shield":
			var sh := PackedVector2Array([c + Vector2(-0.5, -0.55) * r, c + Vector2(0.5, -0.55) * r,
				c + Vector2(0.45, 0.1) * r, c + Vector2(0, 0.65) * r, c + Vector2(-0.45, 0.1) * r])
			Ink.fill(ci, sh, Color("9fb4d9"))
			sh.append(sh[0])
			Ink.stroke(ci, sh, ink, w, s, 0.4)
			# A shot bouncing off it.
			var b := absf(k - 0.5) * 2.0
			Ink.disc(ci, c + Vector2(-r * (0.6 + b * 0.3), -r * 0.7 + b * r * 0.3), r * 0.12, Ink.HIT)
		"sword", "double":
			var a := sin(t * 6.0) * 0.6
			ci.draw_set_transform(c, a, Vector2.ONE)
			sword(ci, Vector2.ZERO, r * 1.5, ink, s)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if id == "double":
				ci.draw_string(Ink.FONT, c + Vector2(r * 0.1, r * 0.95), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.9), Ink.HIT)
		"slam":
			Ink.circle(ci, c, r * (0.2 + k * 0.8), Color(Ink.HIT, 1.0 - k), w, s, 0.5)
			Ink.disc(ci, c, r * 0.15, ink)
		"summons":
			Ink.disc(ci, c + Vector2(0, r * 0.3), r * 0.36, ink)
			for i in 2:
				var kk := fmod(k + i * 0.5, 1.0)
				var dir := Vector2(-0.6 if i == 0 else 0.6, -1.0)
				Ink.disc(ci, c + Vector2(0, r * 0.1) + dir * r * 0.6 * kk, r * 0.16 * (0.5 + kk), Color(ink, 1.0 - kk * 0.6))
		"heals":
			var p := 1.0 + sin(t * 5.0) * 0.12
			Pics.heart(ci, c + Vector2(-r * 0.12, r * 0.08), r * 1.1 * p, Ink.HIT, s)
			ci.draw_string(Ink.FONT, c + Vector2(r * 0.25, -r * 0.2), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.2), Pics.GREEN)
		"blinks":
			# Fades out on the left, pops back in on the right.
			var left := k < 0.5
			var f := fmod(k, 0.5) * 2.0
			var at := c + Vector2(-r * 0.45 if left else r * 0.45, 0)
			Ink.disc(ci, at, r * 0.32, Color(ink, 1.0 - f if left else f))
			Ink.circle(ci, c + Vector2(r * 0.45 if left else -r * 0.45, 0), r * 0.32, Color(ink, 0.4), 1.5, s, 0.8)
		"flicker":
			var on := fmod(t, 1.0) < 0.55
			Ink.disc(ci, c, r * 0.4, Color(ink, 1.0 if on else 0.12))
			if on:
				for i in 4:
					var d := Vector2.from_angle(i * PI * 0.5 + 0.4)
					Ink.stroke(ci, PackedVector2Array([c + d * r * 0.6, c + d * r * 0.85]), Pics.GOLD, w, s + i, 0.2)
		"pull":
			var pts := PackedVector2Array()
			for i in 20:
				var a := -t * 4.0 + i * 0.5
				pts.append(c + Vector2.from_angle(a) * r * (0.85 - i * 0.04))
			Ink.line(ci, pts, ink, w)
			Ink.disc(ci, c, r * 0.18, ink)
		"orbit":
			Ink.disc(ci, c, r * 0.2, ink)
			Ink.circle(ci, c, r * 0.7, Color(ink, 0.3), 1.5, s, 0.4)
			Ink.disc(ci, c + Vector2.from_angle(t * 3.0) * r * 0.7, r * 0.17, Ink.HIT)
		"bounce":
			var x := pingpong(t * 1.3, 1.0) * 2.0 - 1.0
			var y := pingpong(t * 1.9, 1.0) * 2.0 - 1.0
			Ink.disc(ci, c + Vector2(x, y) * r * 0.6, r * 0.2, ink)
		"comet":
			var x := lerpf(-r, r, k)
			var p := c + Vector2(x, x * 0.4)
			Ink.stroke(ci, PackedVector2Array([p - Vector2(r * 0.7, r * 0.28), p]), Pics.GOLD, w * 1.5, s, 0.3)
			Ink.disc(ci, p, r * 0.18, ink)
		"dash":
			var x := -r * 0.6 + (sin(t * 4.0) * 0.5 + 0.5) * r * 1.2
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(x, 0)]), Pics.GOLD, w * 1.4, s, 0.2)
			Ink.fill(ci, PackedVector2Array([c + Vector2(x + r * 0.25, 0), c + Vector2(x - r * 0.05, -r * 0.2), c + Vector2(x - r * 0.05, r * 0.2)]), ink)
		"dive":
			var wave := PackedVector2Array()
			for i in 9:
				wave.append(c + Vector2(-r + i * r * 0.25, r * 0.25 + sin(i * 1.4 + t * 4.0) * r * 0.08))
			var up := sin(t * 3.0)
			Ink.disc(ci, c + Vector2(0, r * 0.25 - up * r * 0.5), r * 0.22, Color(ink, 1.0 if up > -0.2 else 0.25))
			Ink.line(ci, wave, Color("3a7bd5"), w)
		"rebuilds":
			var pts := PackedVector2Array()
			for i in 12:
				pts.append(c + Vector2.from_angle(t * 3.0 + i * 0.45) * r * 0.6)
			Ink.line(ci, pts, ink, w)
			var e := pts[pts.size() - 1]
			Ink.disc(ci, e, w * 1.2, ink)
		"steal":
			var y := -k * r * 0.8
			Pics.shaving(ci, c + Vector2(0, r * 0.3 + y), r * 0.9, -PI * 0.5, s, ink)
		"drain":
			var box := Rect2(c - Vector2(r * 0.6, r * 0.32), Vector2(r * 1.1, r * 0.64))
			var lvl := 1.0 - k
			ci.draw_rect(Rect2(box.position, Vector2(box.size.x * lvl, box.size.y)), Ink.HIT if lvl < 0.35 else Pics.GREEN)
			ci.draw_rect(box, ink, false, w)
			ci.draw_rect(Rect2(Vector2(box.end.x, c.y - r * 0.14), Vector2(r * 0.12, r * 0.28)), ink)
		"group":
			for i in 3:
				var hop := absf(sin(t * 6.0 + i * 1.2)) * r * 0.2
				Ink.disc(ci, c + Vector2((i - 1) * r * 0.55, r * 0.2 - hop), r * 0.22, ink)
		"zigzag":
			var path := PackedVector2Array([c + Vector2(-r * 0.8, r * 0.3), c + Vector2(-r * 0.4, -r * 0.3),
				c + Vector2(0, r * 0.3), c + Vector2(r * 0.4, -r * 0.3), c + Vector2(r * 0.8, r * 0.3)])
			Ink.line(ci, path, Color(ink, 0.35), w * 0.7)
			var seg := minf(k * 4.0, 3.999)
			Ink.disc(ci, path[int(seg)].lerp(path[int(seg) + 1], seg - int(seg)), r * 0.18, ink)
		"flies":
			# A little bird flapping, bobbing up and down.
			var flap := sin(t * 10.0)
			var body := c + Vector2(0, r * 0.15 + sin(t * 3.0) * r * 0.1)
			for side: float in [-1.0, 1.0]:
				var wing := PackedVector2Array([body, body + Vector2(side * r * 0.45, -r * (0.15 + 0.45 * flap)),
					body + Vector2(side * r * 0.9, -r * (0.05 + 0.3 * flap))])
				Ink.stroke(ci, wing, ink, w * 1.2, s + int(side), 0.3)
			Ink.disc(ci, body, r * 0.2, ink)
		"smear":
			# A grey blot sliding along, leaving a wet smear behind it.
			var x := lerpf(-r * 0.75, r * 0.6, k)
			var grey := Color("#6e6e72")
			Ink.line(ci, PackedVector2Array([c + Vector2(-r * 0.85, r * 0.3), c + Vector2(x, r * 0.3)]), Color(grey, 0.45), r * 0.42)
			Ink.disc(ci, c + Vector2(x, r * 0.05), r * 0.32, grey)
			Ink.disc(ci, c + Vector2(x + r * 0.2, -r * 0.12), r * 0.14, grey)
		"echo":
			# You walk a curve; a faded copy walks it a moment later.
			var path := func(u: float) -> Vector2:
				return c + Vector2(lerpf(-r * 0.75, r * 0.75, u), sin(u * TAU) * r * 0.35)
			for i in 6:
				Ink.disc(ci, path.call(i / 5.0), r * 0.05, Color(ink, 0.3))
			Ink.disc(ci, path.call(k), r * 0.2, ink)
			Ink.disc(ci, path.call(maxf(0.0, k - 0.35)), r * 0.2, Color("#8a8a90", 0.55))
		"mirror":
			# A dashed middle line; the letter always stands where your mirror image would be.
			HintPics._dashes(ci, c + Vector2(0, -r * 0.85), c + Vector2(0, r * 0.85), Color(ink, 0.4), 1.5, 4.0)
			var y := sin(t * 2.5) * r * 0.45
			var dx := r * (0.35 + 0.2 * sin(t * 1.7))
			Ink.disc(ci, c + Vector2(-dx, y), r * 0.18, ink)
			ci.draw_set_transform(c + Vector2(dx, y), 0.0, Vector2(-1, 1))
			ci.draw_string(Ink.FONT, Vector2(-r * 0.25, r * 0.28), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.85), Color("#4f4f58"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"copies":
			# A mirror on the right; your own sword comes flying back out of it, grey.
			var frame := Rect2(c + Vector2(r * 0.3, -r * 0.7), Vector2(r * 0.5, r * 1.4))
			ci.draw_rect(frame, Color("#cfd6de"))
			ci.draw_rect(frame, ink, false, w * 0.7)
			sword(ci, c + Vector2(-r * 0.55, r * 0.35), r * 0.8, ink, s)
			var fly := c + Vector2(lerpf(r * 0.45, -r * 0.7, k), lerpf(-r * 0.25, -r * 0.45, k))
			ci.draw_set_transform(fly, k * TAU, Vector2.ONE)
			sword(ci, Vector2.ZERO, r * 0.8, Color("#7d7f88"), s + 1)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"fast":
			for i in 3:
				var x := fmod(t * 2.5 + i * 0.33, 1.0)
				var y := (i - 1) * r * 0.4
				Ink.stroke(ci, PackedVector2Array([c + Vector2(r * (0.6 - x * 1.4), y), c + Vector2(r * (0.95 - x * 1.4), y)]), Color(ink, 1.0 - x * 0.7), w, s + i, 0.2)


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v
