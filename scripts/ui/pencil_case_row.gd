class_name PencilCaseRow
extends Control
## One weapon in the Pencil Case, told in pictures: its doodle with a pip per rarity reached,
## its stats as tiny icons (sword = damage, bolt = speed, ring = range) with what the next
## rarity makes them, and two buttons. Upgrade shows a shaving and a price; Merge shows three
## cards becoming one in the next rarity's colour, with the two spares it eats drawn in (dashed
## while missing). A locked raise shows a padlock and where it opens; the top rarity a crown.
## After a raise the new row `play()`s it: a pip fills with a sparkle (upgrade) or three cards
## slide into one (merge), and the button that did it gets a pencil scribble.

signal upgrade_pressed(w: Dictionary)
signal merge_pressed(w: Dictionary)

const HEIGHT := 132.0
const ICON := Vector2(124, 78)
const BTN := Vector2(122, 104)
const UP_GREEN := Color("2f9e57")
const FX_TIME := 1.4

var weapon: Dictionary
var upgrade_button: Button
var merge_button: Button
var _icon: WeaponIcon
var _fx: Control ## Drawn over the children: the animations.
var _cost := -1
var _partners := 0
var _anim := ""
var _t := 0.0
var _seed := 0
var _boil := -1 ## The boil step the row was last drawn at.


func _init(w: Dictionary) -> void:
	weapon = w
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_seed = int(w.get("id", 0)) * 37 + 11
	_icon = WeaponIcon.new()
	_icon.custom_minimum_size = ICON
	_icon.weapon = w
	add_child(_icon)
	if state() == "open":
		_cost = GameState.upgrade_cost(w)
		_partners = GameState.merge_partners(w).size()
		if _cost >= 0:
			upgrade_button = _button(_draw_upgrade, func() -> void: upgrade_pressed.emit(weapon))
			upgrade_button.tooltip_text = "Upgrade"
		merge_button = _button(_draw_merge, func() -> void: merge_pressed.emit(weapon))
		merge_button.tooltip_text = "Merge"
		merge_button.disabled = not GameState.can_merge(w)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	refresh_prices()


## "top" (the rarest tier), "locked" (the next tier isn't open on this page) or "open".
func state() -> String:
	if Balance.rarity_index(weapon["rarity"]) >= Balance.rarity_count() - 1:
		return "top"
	return "locked" if GameState.next_rarity_lock(weapon) != "" else "open"


## Greys the Upgrade button out while shavings are short (no rebuild needed).
func refresh_prices() -> void:
	if upgrade_button:
		upgrade_button.disabled = GameState.shavings < _cost
	for b: Button in [upgrade_button, merge_button]:
		if b:
			b.modulate.a = 0.55 if b.disabled else 1.0
			b.queue_redraw()


## Plays the "it just went up" animation: "upgrade" or "merge".
func play(kind: String) -> void:
	_anim = kind
	_t = 0.0
	if kind == "merge":
		_icon.modulate.a = 0.0
	else:
		_pop(_icon, 0.0)


func _process(delta: float) -> void:
	if _anim != "":
		_t += delta
		if _anim == "merge" and _t >= 0.55 and _icon.modulate.a < 1.0:
			_icon.modulate.a = 1.0
			_pop(_icon, 0.0)
		if _t > FX_TIME:
			_anim = ""
		_fx.queue_redraw()
	# The lines only boil: redraw when the boil steps, and only while the row is on screen.
	var b := OnScreen.boil_step()
	if b != _boil and OnScreen.seen(self):
		_boil = b
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	_icon.position = Vector2(0, 6)
	_icon.size = ICON
	var x := size.x
	for b: Button in [merge_button, upgrade_button]:
		if b:
			x -= BTN.x
			b.position = Vector2(x, (HEIGHT - BTN.y) * 0.5)
			b.size = BTN
			b.pivot_offset = BTN * 0.5
			x -= 10.0
	_fx.position = Vector2.ZERO
	_fx.size = size


# --- Buttons ------------------------------------------------------------------

func _button(painter: Callable, on_press: Callable) -> Button:
	var b := Button.new()
	Pics.style_button(b, Pics.CREAM)
	b.draw.connect(painter)
	b.pressed.connect(on_press)
	juice(b)
	add_child(b)
	return b


## Makes a button squash when pressed and spring back when let go.
static func juice(b: Button) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void:
		if b.disabled:
			return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.1, 0.86), 0.06))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))


## A little squash-and-stretch pop, e.g. on an icon that just went up.
static func _pop(c: Control, delay: float) -> void:
	c.pivot_offset = (c.size if c.size != Vector2.ZERO else c.custom_minimum_size) * 0.5
	c.scale = Vector2(0.4, 0.4)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Upgrade: an up arrow and the next rarity's pip, over a shaving and the price.
func _draw_upgrade() -> void:
	var b := upgrade_button
	var s := Ink.boil_seed(_seed + 3)
	var next := _next_color()
	var top := Vector2(b.size.x * 0.5, b.size.y * 0.34)
	_arrow_up(b, top + Vector2(-16, 0), 15.0, next, s)
	_pip(b, top + Vector2(16, 0), 11.0, next, true, s + 5)
	var label := Pics.group(_cost)
	var fs := 26
	var w := Ink.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0 := (b.size.x - w - 26.0) * 0.5
	var y := b.size.y * 0.76
	Pics.shaving(b, Vector2(x0 + 9, y - 2), 20.0, -PI * 0.5, s + 9)
	b.draw_string(Ink.FONT, Vector2(x0 + 24, y + 9), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ink.DARK_INK)


## Merge: this weapon's card plus the two spares it eats (dashed when missing), an arrow, and
## the one card they make in the next rarity's colour.
func _draw_merge() -> void:
	var b := merge_button
	var s := Ink.boil_seed(_seed + 17)
	var col := Balance.rarity_color(weapon["rarity"])
	var cy := b.size.y * 0.5
	for k in 3:
		var at := Vector2(12.0 + k * 13.0, cy - 22.0 + k * 4.0)
		_card(b, Rect2(at, Vector2(22, 30)), col, s + k * 3, k == 0 or k <= _partners)
	var ax := 66.0
	Ink.stroke(b, PackedVector2Array([Vector2(ax, cy), Vector2(ax + 16, cy)]), Ink.DARK_INK, 3.0, s + 20, 0.4)
	Ink.stroke(b, PackedVector2Array([Vector2(ax + 9, cy - 6), Vector2(ax + 16, cy), Vector2(ax + 9, cy + 6)]), Ink.DARK_INK, 3.0, s + 21, 0.3)
	_card(b, Rect2(Vector2(b.size.x - 34, cy - 20), Vector2(26, 38)), _next_color(), s + 30, true)
	# How many spares there are, as dots under the little cards.
	for k in 2:
		var d := Vector2(30.0 + k * 14.0, cy + 30.0)
		if k < _partners:
			Ink.disc(b, d, 4.0, Ink.DARK_INK)
		else:
			Ink.circle(b, d, 4.0, Color(Ink.DARK_INK, 0.6), 1.5, s + 40 + k, 0.3)


# --- The row --------------------------------------------------------------------

func _draw() -> void:
	var s := Ink.boil_seed(_seed)
	var tier := Balance.rarity_index(weapon["rarity"])
	# Rarity pips under the doodle: filled up to this weapon's tier.
	var n := Balance.rarity_count()
	var gap := ICON.x / n
	for k in n:
		var c := Vector2(gap * (k + 0.5), ICON.y + 24)
		var col := Color(String(Balance.rarity_at(k)["color"]))
		var r := 7.5
		if k == tier and _anim == "upgrade":
			r *= _ease_pop(clampf((_t - 0.1) / 0.45, 0.0, 1.0))
		if k == tier + 1 and state() == "locked":
			Pics.padlock(self, c + Vector2(0, -3), 17.0, s + k)
		else:
			_pip(self, c, r, col, k <= tier, s + k)
	# Name and stats.
	var x := ICON.x + 14.0
	var name_col := Balance.rarity_color(weapon["rarity"])
	name_col = name_col.lightened(0.45) if _dark_page() else name_col.darkened(0.4)
	draw_string(Ink.FONT, Vector2(x, 28), GameState.weapon_type_name(String(weapon["type"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, name_col)
	var after := _after()
	var y := 58.0
	for stat: Array in _stats(after):
		_stat_icon(String(stat[0]), Vector2(x + 11, y - 7), 10.0, s + int(y))
		var a := String(stat[1])
		draw_string(Ink.FONT, Vector2(x + 28, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Ink.PLAYER)
		if stat.size() > 2:
			var ax := x + 32 + Ink.FONT.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			Ink.stroke(self, PackedVector2Array([Vector2(ax, y - 7), Vector2(ax + 14, y - 7)]), Color(Ink.PLAYER, 0.7), 2.0, s + 50 + int(y), 0.3)
			Ink.stroke(self, PackedVector2Array([Vector2(ax + 9, y - 11), Vector2(ax + 14, y - 7), Vector2(ax + 9, y - 3)]), Color(Ink.PLAYER, 0.7), 2.0, s + 51 + int(y), 0.2)
			var green := UP_GREEN.lightened(0.35) if _dark_page() else UP_GREEN
			draw_string(Ink.FONT, Vector2(ax + 19, y), String(stat[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, green)
		y += 27.0
	match state():
		"top":
			Pics.crown(self, Vector2(size.x - 64, HEIGHT * 0.45), 64.0, s + 70)
		"locked":
			var c := Vector2(size.x - 70, HEIGHT * 0.38)
			Pics.padlock(self, c, 46.0, s + 70)
			_pip(self, c + Vector2(30, 16), 8.0, _next_color(), true, s + 71)
			Ink.text(self, Vector2(size.x - 70, HEIGHT * 0.38 + 52), _lock_words(), 18, Color(Ink.PLAYER, 0.75))
	# A faint pencil line between rows.
	Ink.stroke(self, PackedVector2Array([Vector2(0, HEIGHT - 2), Vector2(size.x, HEIGHT - 2)]), Ink.PENCIL, 1.5, s + 90, 0.8)


## The stats to show: [icon, now] or [icon, now, after] when a raise is possible.
func _stats(after: Dictionary) -> Array:
	var out: Array = []
	var drops := int(GameState.perk(weapon).get("drops", Balance.weapon(weapon["type"]).get("drops", 1)))
	var dmg := func(w: Dictionary) -> String: return ("%d×" % drops if drops > 1 else "") + str(roundi(GameState.weapon_damage(w)))
	var spd := func(w: Dictionary) -> String: return "%.1f" % (1.0 / GameState.weapon_cooldown(w))
	var rng := func(w: Dictionary) -> String: return str(roundi(GameState.weapon_range(w)))
	var list := [["damage", dmg], ["speed", spd]]
	if GameState.weapon_family(weapon) != "blade":
		list.append(["range", rng])
	for pair: Array in list:
		var f: Callable = pair[1]
		var row := [pair[0], f.call(weapon)]
		if not after.is_empty() and f.call(after) != row[1]:
			row.append(f.call(after))
		out.append(row)
	return out


## This weapon one rarity up (traits it would roll aside), or {} if it can't go up now.
func _after() -> Dictionary:
	if state() != "open":
		return {}
	var w := weapon.duplicate(true)
	w["rarity"] = Balance.rarity_at(Balance.rarity_index(weapon["rarity"]) + 1)["id"]
	return w


## Where the next rarity opens, in a few words ("Book 3, Page 10", "New Edition").
func _lock_words() -> String:
	var why := GameState.next_rarity_lock(weapon)
	if why.contains("New Edition"):
		return "New Edition"
	return why.get_slice(" from ", 1) if why.contains(" from ") else why


## True on a dark page (night, or a chalkboard Book): coloured words are lightened, not darkened.
static func _dark_page() -> bool:
	return Ink.PLAYER.get_luminance() > 0.5


func _next_color() -> Color:
	var next := mini(Balance.rarity_index(weapon["rarity"]) + 1, Balance.rarity_count() - 1)
	return Color(String(Balance.rarity_at(next)["color"]))


# --- Animations -------------------------------------------------------------------

func _draw_fx() -> void:
	if _anim == "":
		return
	var s := Ink.boil_seed(_seed + 60)
	var mid := Vector2(ICON.x * 0.5, 6 + ICON.y * 0.5)
	var col := Balance.rarity_color(weapon["rarity"])
	var tier := Balance.rarity_index(weapon["rarity"])
	if _anim == "merge" and _t < 0.7:
		# Three cards of the old rarity slide together, flash, and become one of the new.
		var old := Color(String(Balance.rarity_at(maxi(tier - 1, 0))["color"]))
		var slide := clampf(_t / 0.42, 0.0, 1.0)
		slide = 1.0 - pow(1.0 - slide, 3.0)
		for k in [-1, 1, 0]:
			var off := Vector2(k * 46.0 * (1.0 - slide), absf(k) * 6.0 * (1.0 - slide))
			var card := Rect2(mid + off - Vector2(19, 26), Vector2(38, 52))
			_card(_fx, card, col if _t > 0.45 else old, s + k * 7, true)
		if _t > 0.38:
			var f := clampf((_t - 0.38) / 0.3, 0.0, 1.0)
			Ink.disc(_fx, mid, 20.0 + 50.0 * f, Color(col, 0.55 * (1.0 - f)))
	# Sparkles burst from the doodle in the new rarity's colour.
	var spark := clampf((_t - (0.5 if _anim == "merge" else 0.05)) / 0.55, 0.0, 1.0)
	if spark > 0.0 and spark < 1.0:
		for k in 7:
			var d := Vector2.from_angle(TAU * k / 7.0 + 0.3)
			var p := mid + d * (24.0 + 44.0 * spark)
			var r := 12.0 * (1.0 - spark) + 3.0
			_sparkle(_fx, p, r, Color(col, 1.0 - spark * 0.7), s + k)
	# The new pip rings out, and a "+1" floats up off it.
	var gap := ICON.x / Balance.rarity_count()
	var pip := Vector2(gap * (tier + 0.5), ICON.y + 24)
	var start := 0.55 if _anim == "merge" else 0.1
	var ring := clampf((_t - start) / 0.5, 0.0, 1.0)
	if ring > 0.0 and ring < 1.0:
		Ink.circle(_fx, pip, 8.0 + 22.0 * ring, Color(col, 1.0 - ring), 3.0, s + 3, 0.6)
	var rise := clampf((_t - start) / 0.9, 0.0, 1.0)
	if rise > 0.0 and rise < 1.0:
		var ink := Color(col.darkened(0.35) if not _dark_page() else col.lightened(0.3), 1.0 - rise * rise)
		Ink.text(_fx, pip + Vector2(14, -14 - 40 * rise), "+1", 34, ink)
	# The button that did it gets scribbled round in pencil, like ticking a box.
	var slot := 0 if _anim == "merge" else 1 # Buttons count from the right: Merge, then Upgrade.
	var where := Rect2(Vector2(size.x - BTN.x * (slot + 1) - 10.0 * slot, (HEIGHT - BTN.y) * 0.5), BTN)
	var draw_in := clampf(_t / 0.35, 0.0, 1.0)
	var fade := 1.0 - clampf((_t - 0.7) / 0.4, 0.0, 1.0)
	_scribble(_fx, where.grow(6), Color(Ink.PLAYER, 0.85 * fade), s + 80, draw_in)


## 0 -> 1 with an overshoot ("back out" easing), for a pip that pops in.
static func _ease_pop(t: float) -> float:
	const C1 := 2.6
	return 1.0 + (C1 + 1.0) * pow(t - 1.0, 3.0) + C1 * pow(t - 1.0, 2.0) if t > 0.0 else 0.0


# --- Little pictures ----------------------------------------------------------------

## A rarity pip: a filled dot in its colour, or an empty pencil ring.
static func _pip(ci: CanvasItem, c: Vector2, r: float, col: Color, filled: bool, s: int) -> void:
	if r <= 0.5:
		return
	if filled:
		Ink.disc(ci, c, r, col)
		Ink.circle(ci, c, r, Ink.DARK_INK, 1.8, s, 0.4)
	else:
		Ink.circle(ci, c, r * 0.8, Ink.PENCIL, 1.8, s, 0.4)


## A little weapon card: paper with a rarity-coloured band, or a dashed outline if `solid` is false.
static func _card(ci: CanvasItem, r: Rect2, col: Color, s: int, solid: bool) -> void:
	if not solid:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		for i in 4:
			var a := pts[i]
			var b := pts[i + 1]
			for k in 3:
				Ink.stroke(ci, PackedVector2Array([a.lerp(b, k / 3.0 + 0.04), a.lerp(b, k / 3.0 + 0.22)]), Color(Ink.DARK_INK, 0.5), 1.5, s + i * 3 + k, 0.2)
		return
	Pics.paper(ci, r, Pics.CREAM, Ink.DARK_INK, s, 2.0)
	var band := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, r.size.y * 0.55))
	Ink.fill(ci, PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)]), col)


static func _arrow_up(ci: CanvasItem, c: Vector2, h: float, col: Color, s: int) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.8, 0), c + Vector2(h * 0.35, 0), c + Vector2(h * 0.35, h),
		c + Vector2(-h * 0.35, h), c + Vector2(-h * 0.35, 0), c + Vector2(-h * 0.8, 0)])
	Ink.fill(ci, pts, col)
	var line := pts.duplicate()
	line.append(pts[0])
	Ink.stroke(ci, line, Ink.DARK_INK, 2.2, s, 0.4)


## A four-pointed sparkle.
static func _sparkle(ci: CanvasItem, c: Vector2, r: float, col: Color, s: int) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		pts.append(c + Vector2.from_angle(TAU * k / 8.0) * (r if k % 2 == 0 else r * 0.3))
	Ink.fill(ci, pts, col)


## A quick pencil loop around `r`, drawn in up to `reveal`.
static func _scribble(ci: CanvasItem, r: Rect2, col: Color, s: int, reveal: float) -> void:
	if col.a <= 0.01:
		return
	var pts := PackedVector2Array()
	var c := r.get_center()
	for i in 30:
		var a := -PI * 0.75 + TAU * 1.12 * i / 29.0
		var wob := 1.0 + Ink.rand_signed(s, i) * 0.04
		pts.append(c + Vector2(cos(a) * r.size.x * 0.55, sin(a) * r.size.y * 0.6) * wob)
	Ink.stroke(ci, pts, col, 3.0, s, 1.0, reveal)


## Stat icons: a sword for damage, a lightning bolt for speed, a ring for range.
func _stat_icon(kind: String, c: Vector2, r: float, s: int) -> void:
	var ink := Ink.PLAYER
	match kind:
		"damage":
			var tip := c + Vector2(r, -r)
			var hilt := c + Vector2(-r * 0.45, r * 0.45)
			Ink.stroke(self, PackedVector2Array([hilt, tip]), ink, 2.6, s, 0.3)
			Ink.stroke(self, PackedVector2Array([hilt + Vector2(-r * 0.4, -r * 0.4), hilt + Vector2(r * 0.4, r * 0.4)]), ink, 2.6, s + 1, 0.2)
			Ink.stroke(self, PackedVector2Array([hilt, c + Vector2(-r, r)]), Color("b0703a"), 3.0, s + 2, 0.2)
		"speed":
			var bolt := PackedVector2Array([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.5, r * 0.1), c + Vector2(0, r * 0.1),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(0, -r * 0.15)])
			Ink.fill(self, bolt, NoteIcon.GOLD)
			var line := bolt.duplicate()
			line.append(bolt[0])
			Ink.stroke(self, line, ink, 1.8, s, 0.3)
		"range":
			Ink.circle(self, c, r * 0.9, ink, 2.2, s, 0.4)
			Ink.disc(self, c, r * 0.25, ink)
