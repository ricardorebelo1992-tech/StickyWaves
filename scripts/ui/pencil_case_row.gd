class_name PencilCaseRow
extends Control
## One weapon in the Pencil Case, told in pictures: its doodle with a pip per rarity reached,
## its stats as tiny icons (sword = damage, bolt = speed, ring = range) with what the next
## rarity makes them, and the Merge button: three copies of the weapon (same type and rarity)
## becoming one in the next rarity's colour, the missing copies as faint outlines ("2/3"). Shavings never raise a weapon
## (they buy new ones at the Sharpener, see PencilCaseScreen). A locked raise shows a padlock and where it opens (a little book + page from
## LockPics); the top rarity a crown.
## After a merge the new row `play()`s it: three cards slide into one and the Merge button gets a
## pencil scribble. A weapon fresh from the Sharpener plays "new": the doodle pops in with sparkles.

signal merge_pressed(w: Dictionary)

const HEIGHT := 132.0
const ICON := Vector2(124, 78)
const BTN := Vector2(122, 104)
const UP_GREEN := Color("2f9e57")
const FX_TIME := 1.4

var weapon: Dictionary
var merge_button: Button
var _icon: WeaponIcon
var _fx: Control ## Drawn over the children: the animations.
var _partners := 0
var _anim := ""
var _t := 0.0
var _seed := 0
var _boil := -1 ## The boil step the row was last drawn at.
var _t_idle := 0.0 ## Clock for the little looping bits (arrows bob, the New Edition arrow turns).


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
	if state() == "locked":
		tooltip_text = _lock_words()
	if state() == "open":
		_partners = GameState.merge_partners(w).size()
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


## Fades a disabled Merge button.
func refresh_prices() -> void:
	if merge_button:
		merge_button.modulate.a = 0.7 if merge_button.disabled else 1.0 # Still readable: it shows what's missing.
		merge_button.queue_redraw()


## Plays the "it just went up" animation ("merge") or "it just arrived" ("new", from the Sharpener).
func play(kind: String) -> void:
	_anim = kind
	_t = 0.0
	if kind == "merge":
		_icon.modulate.a = 0.0
	else:
		_icon.modulate.a = 1.0
		_pop(_icon, 0.0)


## Leaves the doodle out while the weapon is still flying in from the Sharpener.
func hide_icon() -> void:
	_icon.modulate.a = 0.0


func _process(delta: float) -> void:
	if _anim != "":
		_t += delta
		if _anim == "merge" and _t >= 0.55 and _icon.modulate.a < 1.0:
			_icon.modulate.a = 1.0
			_pop(_icon, 0.0)
		if _t > FX_TIME:
			_anim = ""
		_fx.queue_redraw()
	_t_idle += delta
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
	if merge_button:
		x -= BTN.x
		merge_button.position = Vector2(x, (HEIGHT - BTN.y) * 0.5)
		merge_button.size = BTN
		merge_button.pivot_offset = BTN * 0.5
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


## Merge: three copies of this weapon (the same type and rarity): the ones you have drawn in
## ink, the missing ones as faint pencil outlines, with a dot each under them ("2/3"); then an
## arrow and the one they make in the next rarity's colour.
func _draw_merge() -> void:
	var b := merge_button
	var s := Ink.boil_seed(_seed + 17)
	var col := Balance.rarity_color(weapon["rarity"])
	var glow := float(Balance.rarity(weapon["rarity"])["glow"]) + 0.2
	var cy := b.size.y * 0.5 - 6.0
	var have := 1 + _partners
	for k in 3:
		var at := Vector2(19.0 + k * 19.0, cy - 17.0 + k * 17.0)
		_mini_weapon(b, at, 0.66, col, glow if k < have else 0.0, s + k * 3, k < have)
	var ax := 68.0
	Ink.stroke(b, PackedVector2Array([Vector2(ax, cy), Vector2(ax + 14, cy)]), Ink.DARK_INK, 3.0, s + 20, 0.4)
	Ink.stroke(b, PackedVector2Array([Vector2(ax + 8, cy - 6), Vector2(ax + 14, cy), Vector2(ax + 8, cy + 6)]), Ink.DARK_INK, 3.0, s + 21, 0.3)
	var nxt := _next_color()
	_mini_weapon(b, Vector2(b.size.x - 26, cy + 2), 0.72, nxt, 1.0, s + 30, true)
	# The count as three dots: filled for each copy you have.
	for k in 3:
		var d := Vector2(b.size.x * 0.5 - 18.0 + k * 18.0, b.size.y - 13.0)
		if k < have:
			Ink.disc(b, d, 5.0, col.darkened(0.2))
			Ink.circle(b, d, 5.0, Ink.DARK_INK, 1.5, s + 40 + k, 0.3)
		else:
			Ink.circle(b, d, 5.0, Color(Ink.DARK_INK, 0.55), 1.5, s + 40 + k, 0.3)


## A small doodle of this row's weapon at `c`: in ink with its glow, or (missing) a faint pencil outline.
func _mini_weapon(ci: CanvasItem, c: Vector2, sc: float, col: Color, glow: float, s: int, solid: bool) -> void:
	ci.draw_set_transform(c, -PI / 4.0, Vector2.ONE * sc)
	if solid:
		WeaponArt.draw(ci, String(weapon["type"]), col, glow, 1.0, 0.0, s)
	else:
		WeaponArt.draw(ci, String(weapon["type"]), Color(Ink.PENCIL, 0.2), 0.0, 1.0, 0.0, s, Color(Ink.PENCIL, 0.6))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
		if k == tier and _anim == "new":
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
		StatChips.draw_change(self, String(stat[1]), String(stat[2]) if stat.size() > 2 else "", Vector2(x + 28, y - 7),
			30.0, _t_idle, 1.0, Ink.PLAYER, s + 50 + int(y))
		y += 27.0
	match state():
		"top":
			Pics.crown(self, Vector2(size.x - 64, HEIGHT * 0.45), 64.0, s + 70)
		"locked":
			var c := Vector2(size.x - 98, HEIGHT * 0.42)
			Pics.padlock(self, c, 46.0, s + 70)
			_pip(self, c + Vector2(30, 16), 8.0, _next_color(), true, s + 71)
			# Where it opens, as a little book + page (or the next edition's book), not words.
			LockPics.target(self, LockPics.weapon_target(weapon), c + Vector2(70, 0), 48.0, s + 72, _t_idle)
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


## Where the next rarity opens, in a few words ("Book 3, Page 10", "New Edition"): the padlock's
## tooltip. The row draws it as a LockPics picture.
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
		# Three copies of the weapon in the old rarity slide together, flash, and become one of the new.
		var old := Color(String(Balance.rarity_at(maxi(tier - 1, 0))["color"]))
		var slide := clampf(_t / 0.42, 0.0, 1.0)
		slide = 1.0 - pow(1.0 - slide, 3.0)
		for k in [-1, 1, 0]:
			var off := Vector2(k * 46.0 * (1.0 - slide), absf(k) * 6.0 * (1.0 - slide))
			_mini_weapon(_fx, mid + off, 1.3, col if _t > 0.45 else old, 1.0, s + k * 7, true)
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
	if _anim != "merge":
		return # A new arrival: just the pop and the sparkles.
	# The new pip rings out, and a "+1" floats up off it.
	var gap := ICON.x / Balance.rarity_count()
	var pip := Vector2(gap * (tier + 0.5), ICON.y + 24)
	var start := 0.55
	var ring := clampf((_t - start) / 0.5, 0.0, 1.0)
	if ring > 0.0 and ring < 1.0:
		Ink.circle(_fx, pip, 8.0 + 22.0 * ring, Color(col, 1.0 - ring), 3.0, s + 3, 0.6)
	var rise := clampf((_t - start) / 0.9, 0.0, 1.0)
	if rise > 0.0 and rise < 1.0:
		var ink := Color(col.darkened(0.35) if not _dark_page() else col.lightened(0.3), 1.0 - rise * rise)
		Ink.text(_fx, pip + Vector2(14, -14 - 40 * rise), "+1", 34, ink)
	# The Merge button gets scribbled round in pencil, like ticking a box.
	var where := Rect2(Vector2(size.x - BTN.x, (HEIGHT - BTN.y) * 0.5), BTN)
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
