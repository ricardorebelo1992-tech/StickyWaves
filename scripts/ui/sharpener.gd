class_name Sharpener
extends Button
## The Pencil Case's Sharpener: shavings buy a random weapon. A drawn crank sharpener with its
## price on a paper card (a shaving and a number, red while you can't afford it) and the odds as
## a row of rarity-coloured bars (taller = likelier, a padlock for a rarity not open yet).
## Tap it: the pencil pushes in, the crank turns and shavings curl out (~1 s); then the weapon
## pops out over a burst in its rarity's colour with its rarity pips, and flies down into the
## collection (`landed` tells the screen, which pops its row). A Legendary (or a first Epic)
## also gets the full-screen RareReveal. The price grows with every buy (GameState.sharpener_price).

signal bought(w: Dictionary) ## A weapon just came out (it's already in the collection).
signal landed(w: Dictionary) ## It reached its row.

const HEIGHT := 270.0
const GRIND := 1.0 ## Seconds of cranking before the weapon pops out.
const HOLD := 1.95 ## When the weapon starts flying to the collection.
const FLY := 0.45
const METAL := Color("c9ccd6")
const METAL_DARK := Color("9ea4b6")
const KNOB := Color("e0413a")

## Where the weapon flies: a Callable(w) -> Vector2 in this control's coordinates, or null.
var fly_target: Callable
var _w: Dictionary = {} ## The weapon being sharpened (or flying), {} when idle.
var _t := 0.0
var _cheered := false
var _kick := 0.0 ## The price card jiggles when the price changes.
var _price := -1
var _idle := 0.0
var _boil := -1


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	flat = true
	tooltip_text = "Sharpener"
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	pressed.connect(_on_pressed)
	GameState.shavings_changed.connect(func(_v: int) -> void: refresh())
	refresh()


## Greys the Sharpener out while shavings are short; jiggles the price when it changes.
func refresh() -> void:
	var p := GameState.sharpener_price()
	if _price >= 0 and p != _price:
		_kick = 1.0
	_price = p
	disabled = not GameState.can_sharpen()
	queue_redraw()


func busy() -> bool:
	return not _w.is_empty()


func _on_pressed() -> void:
	if busy():
		if _t < GRIND:
			return # Still cranking: the weapon isn't out yet.
		_land() # Tapping again during the reveal: the last one drops in at once.
	var w := GameState.sharpen(false)
	if w.is_empty():
		return
	Coach.mark("coach_raise")
	Sketchbook.bump("sharpened_legendary", 1 if Balance.rarity_index(w["rarity"]) >= Balance.rarity_index("legendary") else 0)
	_w = w
	_t = 0.0
	_cheered = false
	Audio.play("crank", 0.05)
	refresh()
	bought.emit(w)


func _land() -> void:
	if _w.is_empty():
		return
	var w := _w
	_w = {}
	if not _cheered:
		_cheered = true
		GameState.celebrate(w)
	landed.emit(w)
	queue_redraw()


## A weapon still in the air when the page goes away is already in the collection; it still
## gets its cheer (the Legendary reveal).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _w.is_empty() and not _cheered:
		_cheered = true
		GameState.celebrate(_w)


func _process(delta: float) -> void:
	_idle += delta
	if _kick > 0.0:
		_kick = maxf(0.0, _kick - delta * 3.0)
	if busy():
		var before := _t
		_t += delta
		if before < GRIND and _t >= GRIND:
			Audio.play("pencil_pop", 0.08)
			if Balance.rarity_index(_w["rarity"]) >= Balance.rarity_index("epic"):
				Audio.play("sparkle", 0.0)
		if not _cheered and _t >= GRIND + 0.1:
			_cheered = true
			GameState.celebrate(_w)
		if _t >= HOLD + FLY:
			_land()
		queue_redraw()
	elif _kick > 0.0 or not disabled:
		queue_redraw() # The crank's little wiggle while you can afford a turn.
	else:
		var b := OnScreen.boil_step()
		if b != _boil and OnScreen.seen(self):
			_boil = b
			queue_redraw()


# --- Drawing ------------------------------------------------------------------------

func _machine_center() -> Vector2:
	return Vector2(222.0, HEIGHT * 0.55)


func _draw() -> void:
	var s := Ink.boil_seed(7300)
	var m := _machine_center()
	var grind := clampf(_t / GRIND, 0.0, 1.0) if busy() else 0.0
	var reveal := busy() and _t >= GRIND
	_draw_machine(m, grind, s, 1.0)
	_draw_price(s, 1.0)
	_draw_odds(s, 1.0)
	if reveal:
		# The sharpener fades back under a veil of paper while the weapon has the stage.
		var veil := 0.65 * clampf((_t - GRIND) / 0.2, 0.0, 1.0) * (1.0 - clampf((_t - HOLD) / FLY, 0.0, 1.0))
		draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.PAPER, veil))
		_draw_reveal(s)


## The sharpener: a pencil in its port on the left, the metal body with a shavings drawer, the
## crank on the right. `grind` 0..1 is the turn in progress.
func _draw_machine(m: Vector2, grind: float, s: int, a: float) -> void:
	var ink := Color(Ink.DARK_INK, a)
	var half := Vector2(80, 62)
	# The pencil: slides in while it's ground, comes back out freshly pointed.
	var push := 0.0
	if grind > 0.0:
		push = smoothstep(0.0, 0.18, grind) * (1.0 - smoothstep(0.85, 1.0, grind))
	var port := m + Vector2(-half.x - 26, -14)
	var shake := Vector2(0, sin(grind * 60.0) * 2.0) if grind > 0.15 and grind < 0.85 else Vector2.ZERO
	var tip := port + Vector2(8 + push * 26, 0) + shake
	var length := 92.0 - push * 12.0
	Pics.pencil(self, tip - Vector2(length, 0), tip, s + 1, Ink.DARK_INK, 22.0)
	# The port the pencil goes into.
	var port_r := Rect2(port + Vector2(0, -20), Vector2(30, 40))
	Ink.fill(self, _rect_pts(port_r), Color(METAL_DARK, a))
	Ink.stroke(self, _closed(_rect_pts(port_r)), ink, 2.6, s + 2, 0.4)
	# The body, with a darker lid, and the clear drawer the shavings fall into.
	var body := Rect2(m - half, half * 2.0)
	Ink.fill(self, _rect_pts(body), Color(METAL, a))
	var lid := Rect2(body.position, Vector2(body.size.x, 26))
	Ink.fill(self, _rect_pts(lid), Color(METAL_DARK, a))
	var drawer := Rect2(body.position + Vector2(12, body.size.y * 0.5), Vector2(body.size.x - 24, body.size.y * 0.5 - 10))
	Ink.fill(self, _rect_pts(drawer), Color(Pics.CREAM.lerp(METAL, 0.35), a))
	var heap := mini(GameState.sharpened + 2, 10)
	Pics.pile(self, Vector2(drawer.get_center().x, drawer.end.y - 4), drawer.size.x * 0.7, heap, s + 3)
	Ink.stroke(self, _closed(_rect_pts(drawer)), Color(ink, 0.6 * a), 2.0, s + 4, 0.4)
	# A shine down the metal, and the blade's screw.
	Ink.stroke(self, PackedVector2Array([body.position + Vector2(18, 34), body.position + Vector2(18, body.size.y * 0.5 - 6)]), Color(1, 1, 1, 0.7 * a), 5.0, s + 12, 0.2)
	Ink.circle(self, body.position + Vector2(body.size.x - 22, 40), 5.0, Color(ink, 0.7 * a), 1.8, s + 13, 0.3)
	Ink.stroke(self, _closed(_rect_pts(body)), ink, 3.2, s + 5, 0.6)
	Ink.stroke(self, PackedVector2Array([lid.position + Vector2(0, lid.size.y), lid.end]), ink, 2.2, s + 6, 0.4)
	# The slot on top the shavings curl out of.
	var slot := m + Vector2(0, -half.y)
	Ink.stroke(self, PackedVector2Array([slot + Vector2(-26, 6), slot + Vector2(26, 6)]), ink, 4.0, s + 7, 0.3)
	# The crank: an arm round an axle on the right, a red knob on the end. It turns twice while
	# grinding; while a turn is affordable it gives a little "come on" wiggle.
	var axle := m + Vector2(half.x + 6, -14)
	var ang := -PI * 0.5 + grind * TAU * 2.0
	if grind <= 0.0 and not disabled:
		ang += sin(_idle * 6.0) * 0.18 * (0.5 + 0.5 * sin(_idle * 1.3))
	var knob := axle + Vector2.from_angle(ang) * 52.0
	Ink.stroke(self, PackedVector2Array([axle, knob]), ink, 6.0, s + 8, 0.3)
	Ink.disc(self, axle, 10.0, Color(METAL_DARK, a))
	Ink.circle(self, axle, 10.0, ink, 2.2, s + 9, 0.3)
	Ink.disc(self, knob, 13.0, Color(KNOB, a))
	Ink.circle(self, knob, 13.0, ink, 2.4, s + 10, 0.4)
	if grind > 0.1 and grind < 0.95:
		# Motion arcs behind the knob.
		var arc := PackedVector2Array()
		for i in 7:
			arc.append(axle + Vector2.from_angle(ang - 0.15 - i * 0.12) * 52.0)
		Ink.stroke(self, arc, Color(ink, 0.45), 2.4, s + 11, 0.3)
	# Shavings curl out of the slot, fly up and tumble down beside the sharpener.
	if grind > 0.1 and grind < 1.0:
		for i in 9:
			var born := 0.12 + i * 0.075
			var age := (grind - born) / 0.32
			if age <= 0.0 or age >= 1.0:
				continue
			var side := -1.0 if i % 2 == 0 else 1.0
			var vx := side * (40.0 + 50.0 * Ink.rand01(31, i))
			var p := slot + Vector2(vx * age * 1.4, -110.0 * age + 150.0 * age * age)
			Pics.shaving(self, p, 26.0, age * 7.0 * side + i, s + 20 + i)


## The price: a paper card with a shaving and the number; red and faded while short.
func _draw_price(s: int, a: float) -> void:
	var x0 := _machine_center().x + 172.0
	var card := Rect2(Vector2(x0, 26), Vector2(minf(220.0, size.x - x0 - 16), 82))
	var wob := sin(_kick * 18.0) * _kick * 0.08
	var short := disabled and not busy()
	var pulse := 1.0 + (0.03 * sin(_idle * 4.0) if not short and not busy() else 0.0)
	draw_set_transform(card.get_center(), wob, Vector2.ONE * (pulse + _kick * 0.12))
	var local := Rect2(-card.size * 0.5, card.size)
	Pics.paper(self, local, Color(Pics.TAG.lerp(Color("d9d4c8"), 0.5) if short else Pics.TAG, a), Color(Ink.DARK_INK, a), s + 40, 3.0)
	var label := Pics.group(_price)
	var fs := 44
	var tw := Ink.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := -(tw + 46.0) * 0.5
	Pics.shaving(self, Vector2(x + 18, -2), 38.0, -PI * 0.5, s + 41)
	draw_string(Ink.FONT, Vector2(x + 46, 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Ink.HIT if short else Ink.DARK_INK, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The odds: a bar per rarity, as tall as its chance (square-rooted, so a 1% chance still shows),
## standing on a pip of its colour. A rarity not open yet shows a padlock instead.
func _draw_odds(s: int, a: float) -> void:
	var odds := GameState.sharpener_odds()
	var cap := GameState.rarity_cap()
	var x0 := _machine_center().x + 172.0
	var w := minf(220.0, size.x - x0 - 16)
	var n := odds.size()
	var step := w / n
	var base_y := HEIGHT - 40.0
	var tall := 104.0
	for i in n:
		var cx := x0 + step * (i + 0.5)
		var col := Color(String(Balance.rarity_at(i)["color"]))
		var pip := Vector2(cx, base_y + 16)
		if i > cap:
			Pics.padlock(self, pip + Vector2(0, -8), 22.0, s + 60 + i, Color(Ink.DARK_INK, 0.7 * a))
			continue
		var share := float(odds[i])
		Ink.disc(self, pip, 7.5, Color(col, a))
		Ink.circle(self, pip, 7.5, Color(Ink.DARK_INK, a), 1.8, s + 50 + i, 0.4)
		if share <= 0.0:
			continue
		var h := maxf(6.0, tall * sqrt(share))
		var bar := Rect2(Vector2(cx - step * 0.3, base_y - h), Vector2(step * 0.6, h))
		Ink.fill(self, _rect_pts(bar), Color(col, a))
		Ink.stroke(self, _closed(_rect_pts(bar)), Color(Ink.DARK_INK, a), 2.0, s + 70 + i, 0.4)


## The weapon popping out over a burst in its rarity colour, its pips under it, then flying off.
func _draw_reveal(s: int) -> void:
	var k := _t - GRIND
	var col := Balance.rarity_color(_w["rarity"])
	var tier := Balance.rarity_index(_w["rarity"])
	var home := Vector2(size.x * 0.5, HEIGHT * 0.44)
	var fly := clampf((_t - HOLD) / FLY, 0.0, 1.0)
	fly = fly * fly
	var to := home
	if fly_target.is_valid():
		var got: Variant = fly_target.call(_w)
		if got is Vector2:
			to = got
		else:
			to = Vector2(size.x * 0.5, HEIGHT + 200.0)
	var at := home.lerp(to, fly) + Vector2(0, -60.0 * sin(fly * PI))
	var burst := 1.0 - pow(1.0 - clampf(k / 0.35, 0.0, 1.0), 3.0)
	var fade := 1.0 - fly
	# Rays, slowly turning, and a halo.
	if fade > 0.0:
		for r in 16:
			var ang := _t * 0.5 + TAU * r / 16.0
			var reach := (150.0 + 30.0 * (1 + tier)) * burst * (0.75 + 0.25 * sin(r * 1.7))
			var w := 0.08 if r % 2 == 0 else 0.045
			draw_colored_polygon(PackedVector2Array([home, home + Vector2.from_angle(ang - w) * reach,
				home + Vector2.from_angle(ang + w) * reach]), Color(col, 0.3 * fade))
		Ink.glow_dot(self, home, 60.0 + 8.0 * tier, col, 0.55 * fade)
		for r in 8:
			var ang := TAU * r / 8.0 + 0.4
			var dot := home + Vector2.from_angle(ang) * (50.0 + 90.0 * burst)
			var rad := 8.0 * (1.0 - clampf(k / 0.8, 0.0, 1.0))
			if rad > 0.5:
				Ink.disc(self, dot, rad, col)
	# The weapon, popping in with an overshoot, shrinking as it flies.
	var pop := ComicArt.pop(k, 0.0, 0.3)
	var zoom := 3.0 * pop * lerpf(1.0, 0.45, fly)
	if zoom > 0.05:
		draw_set_transform(at, -PI * 0.25 + 0.06 * sin(_t * 3.0), Vector2.ONE * zoom)
		WeaponArt.draw(self, String(_w["type"]), col, float(Balance.rarity(_w["rarity"]).get("glow", 0.5)) + 0.4, 1.0, 0.0, s + 80)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Its rarity as pips, filled up to its tier, popping in one by one.
	if fade > 0.0:
		var n := Balance.rarity_count()
		for i in n:
			var p := home + Vector2((i - (n - 1) * 0.5) * 30.0, 88.0)
			var pi_pop := ComicArt.pop(k, 0.15 + 0.06 * i, 0.2)
			if pi_pop <= 0.0:
				continue
			var pc := Color(String(Balance.rarity_at(i)["color"]))
			if i <= tier:
				Ink.disc(self, p, 10.0 * pi_pop, Color(pc, fade))
				Ink.circle(self, p, 10.0 * pi_pop, Color(Ink.DARK_INK, fade), 2.0, s + 90 + i, 0.4)
			else:
				Ink.circle(self, p, 7.0 * pi_pop, Color(Ink.PENCIL, fade), 1.8, s + 90 + i, 0.4)


static func _rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out
