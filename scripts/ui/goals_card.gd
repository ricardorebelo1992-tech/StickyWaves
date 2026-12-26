class_name GoalsCard
extends Control
## Today's three Daily Doodles on a paper card: each goal is a picture, a progress bar and a
## number ("120/300"), no sentences. A finished goal gets the teacher's red tick and a yellow
## collect button with its reward drawn on it; tapping it throws a little shower of shavings.
## Collecting all three adds a gem. Tap outside the card to close. The fight pauses
## while it's open.

const CARD := Vector2(620, 664)
const ROW_H := 172.0
const ROW_COLORS := [Color("#ffd1dc"), Color("#c9f0d2"), Color("#cfe3ff")]
const BAR_GREEN := Color("#2f9e57")

var _t := 0.0
var _bits: Array[Dictionary] = [] ## The shower: {"p", "v", "t", "kind", "rot"}.
## The gem drawn top right as the all-three prize (any Chipped gem; the real one is random).
const BONUS_GEM := "ruby:1"

var _pops: Array[Dictionary] = [] ## Rising "+123" amounts and the sticker: {"p", "t", "value", "kind"}.
var _stamp_t := {} ## Goal index -> seconds since its tick was stamped on this card.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	Goals.refresh_day()
	_t = 0.0
	_bits.clear()
	_pops.clear()
	_stamp_t.clear()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("panel_open")


func close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_paused(false)


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func card_rect() -> Rect2:
	return Rect2((size - CARD) * 0.5 + Vector2(0, 20), CARD)


func row_rect(i: int) -> Rect2:
	var r := card_rect()
	return Rect2(r.position + Vector2(22, 104 + i * (ROW_H + 10)), Vector2(r.size.x - 44, ROW_H))


## The collect button of row `i` (also where the shower starts).
func button_rect(i: int) -> Rect2:
	var r := row_rect(i)
	return Rect2(Vector2(r.end.x - 150, r.position.y + 34), Vector2(130, 104))


func _gui_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if not tap or _t < 0.25:
		return
	accept_event()
	var pos: Vector2 = event.position
	for i in Goals.goals.size():
		if Goals.done(i) and not bool(Goals.goals[i]["collected"]) and button_rect(i).grow(8).has_point(pos):
			collect(i)
			return
	if not card_rect().has_point(pos):
		Audio.play("page")
		close()


## Collects goal `i` and throws the shower from its button.
func collect(i: int) -> void:
	var got := Goals.collect(i)
	if got.is_empty():
		return
	var from := button_rect(i).get_center()
	for k in 16:
		var a := -PI * 0.5 + Ink.rand_signed(80, k) * 1.2
		_bits.append({"p": from, "v": Vector2.from_angle(a) * (320.0 + 220.0 * Ink.rand01(81, k)), "t": 0.0,
			"kind": "drop" if k == 0 else "shaving", "rot": Ink.rand01(82, k) * TAU})
	_pops.append({"p": from + Vector2(-10, 20), "t": 0.0, "value": int(got["shavings"]), "kind": "amount"})
	if String(got.get("gem", "")) != "":
		_pops.append({"p": card_rect().get_center(), "t": -0.3, "value": 0, "kind": "gem", "key": String(got["gem"])})


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for b in _bits:
		b["t"] = float(b["t"]) + delta
		b["v"] = Vector2(b["v"]) + Vector2(0, 900.0 * delta)
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["t"]) < 1.6)
	for p in _pops:
		p["t"] = float(p["t"]) + delta
	_pops = _pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.8)
	for i in Goals.goals.size():
		if Goals.done(i):
			_stamp_t[i] = float(_stamp_t.get(i, 0.0)) + delta
	queue_redraw()


func _draw() -> void:
	var a := clampf(_t / 0.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(200.0), Color(0, 0, 0, 0.55 * a)) # also over a phone notch
	var drop := 1.0 - ease(clampf(_t / 0.25, 0.0, 1.0), 0.4)
	draw_set_transform(Vector2(0, -60.0 * drop), 0.0, Vector2.ONE)
	var card := card_rect()
	var seed_v := Ink.boil_seed(61)
	draw_rect(Rect2(card.position + Vector2(6, 8), card.size), Color(0, 0, 0, 0.18))
	Pics.paper(self, card, Pics.CREAM, Ink.DARK_INK, seed_v, 3.0)
	# A strip of tape holding it on, and the title.
	draw_rect(Rect2(Vector2(card.get_center().x - 60, card.position.y - 14), Vector2(120, 28)), Color(1, 1, 1, 0.6))
	Ink.text(self, Vector2(card.get_center().x - 50, card.position.y + 72), "Daily Doodles", 46, Ink.DARK_INK)
	_draw_bonus(Vector2(card.end.x - 110, card.position.y + 56), seed_v + 40)
	var finger := -1
	for i in Goals.goals.size():
		_draw_row(i, Goals.goals[i], seed_v + 10 * (i + 1))
		if finger < 0 and Goals.done(i) and not bool(Goals.goals[i]["collected"]):
			finger = i
	if finger >= 0 and _bits.is_empty():
		# A finger tapping the first collect button.
		HintPics.tap_finger(self, button_rect(finger).get_center() + Vector2(30, 26), 70.0, _t, 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for b in _bits:
		var p: Vector2 = b["p"]
		if b["kind"] == "drop":
			Pics.ink_drop(self, p, 40.0, seed_v + 5)
		else:
			Pics.shaving(self, p, 24.0, float(b["rot"]) + float(b["t"]) * 6.0, seed_v + 6)
	for p in _pops:
		var t := float(p["t"])
		if t < 0.0:
			continue
		if p["kind"] == "amount":
			var fade := 1.0 - clampf((t - 1.1) / 0.7, 0.0, 1.0)
			Pics.amount(self, Vector2(p["p"]) + Vector2(0, -36.0 * ease(minf(t, 1.0), 0.4)), int(p["value"]), 40, seed_v + 7, Color(Ink.DARK_INK, fade))
		else:
			# The gem for all three: it pops in big, twinkles and settles.
			var k := ease(clampf(t / 0.35, 0.0, 1.0), 0.3)
			var fade := 1.0 - clampf((t - 1.3) / 0.5, 0.0, 1.0)
			Ink.glow_dot(self, p["p"], 140.0 * k, Color(Pics.GOLD, 0.8 * fade), 0.9 * fade)
			if fade > 0.05:
				MarginPics.gem(self, String(p["key"]), p["p"], 60.0 * k * (0.6 + 0.4 * fade), seed_v + 31, 1.0, t)


func _draw_row(i: int, g: Dictionary, seed_v: int) -> void:
	var r := row_rect(i)
	var done := Goals.done(i)
	var collected := bool(g["collected"])
	var col: Color = ROW_COLORS[i % ROW_COLORS.size()]
	draw_set_transform(Vector2(0, 0), 0.0, Vector2.ONE)
	Pics.paper(self, r, col if not collected else col.lerp(Pics.CREAM, 0.6), Color(Ink.DARK_INK, 0.6), seed_v, 2.2)
	# The picture of what to do.
	var ic := Vector2(r.position.x + 82, r.get_center().y)
	Ink.disc(self, ic, 62, Color.WHITE)
	Ink.circle(self, ic, 62, Ink.DARK_INK, 2.6, seed_v + 1, 1.0)
	draw_icon(self, String(g["kind"]), ic, 56.0, _t)
	# The bar and the number.
	var target := int(g["target"])
	var prog := mini(int(g["progress"]), target)
	var bar := Rect2(Vector2(r.position.x + 166, r.get_center().y + 4), Vector2(r.size.x - 166 - 172, 30))
	var k := prog / float(maxi(1, target))
	Ink.text(self, Vector2(bar.get_center().x, bar.position.y - 14), "%s/%s" % [Pics.group(prog), Pics.group(target)], 34, Ink.DARK_INK)
	draw_rect(bar, Color(1, 1, 1, 0.75))
	if k > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), BAR_GREEN if done else Color(BAR_GREEN, 0.75))
	Ink.stroke(self, PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end, Vector2(bar.position.x, bar.end.y), bar.position]),
		Ink.DARK_INK, 2.4, seed_v + 2, 0.6)
	# What it pays, on the right: faint until it's done, a yellow button when it's ready, gone once collected.
	var br := button_rect(i)
	if done and not collected:
		var pulse := 1.0 + 0.05 * sin(_t * 6.0 + i)
		draw_set_transform(br.get_center(), -0.04, Vector2.ONE * pulse)
		var local := Rect2(-br.size * 0.5, br.size)
		draw_rect(Rect2(local.position + Vector2(3, 5), local.size), Color(0, 0, 0, 0.18))
		Pics.paper(self, local, Color("#ffe066"), Ink.DARK_INK, seed_v + 3, 3.0)
		_draw_reward(Vector2.ZERO, 1.0, seed_v + 4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif not collected:
		_draw_reward(br.get_center(), 0.35, seed_v + 4)
	if done:
		# The teacher's red tick, stamped over the picture.
		var st := clampf(float(_stamp_t.get(i, 1.0)) / 0.2, 0.0, 1.0)
		var big := 1.0 + 0.6 * (1.0 - ease(st, 0.4))
		var sc := ic + Vector2(40, 34)
		draw_set_transform(sc, -0.2, Vector2.ONE * big)
		Ink.disc(self, Vector2.ZERO, 34, Color(Ink.HIT, 0.12))
		Ink.circle(self, Vector2.ZERO, 34, Ink.HIT, 3.5, seed_v + 5, 1.2)
		Pics.tick(self, Vector2(2, 0), 46.0, Ink.HIT, seed_v + 6, 1.0, 6.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Top right: three little ticks and a gem, "collect all three for a gem".
## Each tick fills in red as a goal is collected; the gem lights up when all are.
func _draw_bonus(c: Vector2, seed_v: int) -> void:
	var n := 0
	for g: Dictionary in Goals.goals:
		n += 1 if bool(g["collected"]) else 0
	for k in Goals.COUNT:
		var p := c + Vector2(-40 + k * 26, 0)
		Ink.circle(self, p, 11, Color(Ink.DARK_INK, 0.5), 1.8, seed_v + k, 0.5)
		if k < n:
			Pics.tick(self, p + Vector2(2, -2), 22.0, Ink.HIT, seed_v + 5 + k)
	var sc := c + Vector2(66, 0)
	if n >= Goals.COUNT:
		Ink.glow_dot(self, sc, 46, Pics.GOLD, 0.6 + 0.2 * sin(_t * 4.0))
	MarginPics.gem(self, BONUS_GEM, sc, 22.0, seed_v + 9, 1.0, _t)
	if n < Goals.COUNT:
		Ink.disc(self, sc, 27, Color(Pics.CREAM, 0.55)) # Greyed out until it's earned.


## A shaving and a drop of Ink, side by side at `c` (the reward of one goal).
func _draw_reward(c: Vector2, alpha: float, seed_v: int) -> void:
	var ink := Color(Ink.DARK_INK, alpha)
	if alpha < 1.0:
		# Faded: drawn small and see-through, a hint of what's coming.
		Ink.circle(self, c, 44, Color(Ink.DARK_INK, 0.25), 2.0, seed_v, 1.0)
	Pics.shaving(self, c + Vector2(-26, 4), 38.0, -PI * 0.5, seed_v + 1, ink)
	Pics.ink_drop(self, c + Vector2(26, 0), 44.0, seed_v + 2, Color(Pics.ink_blue(), alpha) if alpha < 1.0 else Color.TRANSPARENT)


## The picture of a goal kind, about `s` px across around `c`; `t` animates it.
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, t: float) -> void:
	var ink := Ink.DARK_INK
	var seed_v := Ink.boil_seed(kind.length() * 7)
	match kind:
		"erase":
			# A Scribble with the pink eraser rubbing it out.
			HintPics._scribble(ci, c + Vector2(-s * 0.12, s * 0.12), s * 0.42, 3, sin(t * 3.0) * 3.0)
			var rub := sin(t * 8.0) * s * 0.1
			ci.draw_set_transform(c + Vector2(s * 0.28 + rub, -s * 0.3), -0.6, Vector2.ONE)
			HintPics._eraser(ci, Vector2.ZERO, s / 80.0)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"lines":
			# A page with ticked boxes, like the Line marks on the HUD.
			StickyTab.draw_icon(ci, "page", c + Vector2(-s * 0.15, 0), s * 0.6, ink)
			for k in 3:
				var bc := c + Vector2(s * 0.42, -s * 0.36 + k * s * 0.36)
				Ink.stroke(ci, Pics._closed(PackedVector2Array([bc + Vector2(-8, -8), bc + Vector2(8, -8), bc + Vector2(8, 8), bc + Vector2(-8, 8)])), ink, 2.0, seed_v + k, 0.3)
				Pics.tick(ci, bc + Vector2(2, -2), 20.0, BAR_GREEN, seed_v + 4 + k)
		"rarity_up":
			# A glowing sword and a green arrow up.
			HintPics._sword(ci, c + Vector2(-s * 0.12, s * 0.1), -0.8, s / 46.0, Color("b45cff"))
			HintPics._up_arrow(ci, c + Vector2(s * 0.42, -s * 0.05 - absf(sin(t * 3.0)) * 4.0), s * 0.32, BAR_GREEN, 1.0)
		"dodge":
			# The red "!" and the Doodle hopping out of the way.
			HintPics._bang(ci, c + Vector2(-s * 0.32, -s * 0.3), s * 0.24)
			var hop := absf(sin(t * 4.0)) * s * 0.08
			HintPics._doodle(ci, c + Vector2(s * 0.25, s * 0.5 - hop), s * 0.8, t * 6.0, ink)
			for k in 3:
				var y := c.y + s * (-0.05 + k * 0.18)
				Ink.stroke(ci, PackedVector2Array([Vector2(c.x - s * 0.2, y), Vector2(c.x - s * 0.02, y)]), Color(ink, 0.5), 2.0, seed_v + k, 0.3)
		"notes":
			# Margin Notes: three little sticky notes fanned out.
			var cols := [Color("#ffd1dc"), Color("#c9f0d2"), Color("#fff3a6")]
			for k in 3:
				var nc := c + Vector2((k - 1) * s * 0.3, (1 - absi(k - 1)) * -s * 0.08)
				ci.draw_set_transform(nc, (k - 1) * 0.3, Vector2.ONE)
				var r := Rect2(Vector2(-s * 0.26, -s * 0.3), Vector2(s * 0.52, s * 0.6))
				ci.draw_rect(r, cols[k])
				Ink.stroke(ci, Pics._closed(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])), ink, 2.0, seed_v + k, 0.4)
				Ink.stroke(ci, PackedVector2Array([Vector2(-s * 0.14, -s * 0.05), Vector2(s * 0.14, -s * 0.05)]), Color(ink, 0.5), 2.0, seed_v + 5 + k, 0.4)
				Ink.stroke(ci, PackedVector2Array([Vector2(-s * 0.14, s * 0.08), Vector2(s * 0.08, s * 0.08)]), Color(ink, 0.5), 2.0, seed_v + 8 + k, 0.4)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"boss":
			# A big Scribble with a crown.
			HintPics._scribble(ci, c + Vector2(0, s * 0.15), s * 0.48, 9, sin(t * 2.0) * 4.0)
			Pics.crown(ci, c + Vector2(0, -s * 0.42 + sin(t * 3.0) * 2.0), s * 0.42, seed_v)
		"outfit":
			# A hat dropping onto a little Doodle.
			HintPics._doodle(ci, c + Vector2(0, s * 0.62), s * 0.95, 0.0, ink)
			var fall := (1.0 - ease(clampf(fmod(t, 2.0) / 0.6, 0.0, 1.0), 0.5)) * s * 0.25
			StickyTab.draw_icon(ci, "hat", c + Vector2(0, -s * 0.38 - fall), s * 0.3, ink)
