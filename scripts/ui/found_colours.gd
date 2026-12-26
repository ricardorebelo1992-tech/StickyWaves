class_name FoundColours
extends RefCounted
## Volume 2's story thread: the world lost its colours, and each Volume 2 boss holds one. Beat it
## and its colour is "found" (`Sketchbook.colors`): it drips out of the boss into a paint pot and
## lands on the palette (FoundColourFx), the palette on the Bookshelf fills in (Palette), and the
## colour becomes a Doodle ink (Store slot "ink", id "found_<colour>"), earned only, never sold.
##
## Data-driven: a Volume 2 boss declares its colour with `"found_colour": "<id>"` on its enemy entry
## in balance.json (or its world does, with `found_colour` or the older `color`). An optional
## `"found_hex": "#rrggbb"` gives a colour not in HUES. The palette has 12 wells, one per Volume 2
## Book (Books 13-24) in shelf order.

const SLOTS := 12
const INK_PREFIX := "found_"
## Known colour ids and their paint. A colour id not listed here (and without `found_hex`) gets a
## hue made from its name, so a new Book never breaks.
const HUES := {
	"grey": "#8c8f96", "blue": "#3d7fd9", "red": "#e0453c", "yellow": "#f2c230",
	"green": "#46ad5a", "orange": "#f08a2c", "purple": "#8b55cf", "pink": "#ec74b0",
	"brown": "#9a6a3e", "teal": "#2fa7a0", "gold": "#d4a82a", "white": "#f4f1ea",
	"black": "#2a2a33", "cyan": "#38b6e0", "violet": "#a35fd6", "lime": "#9ccc3c",
}


## The colour id a world's boss gives when it falls ("" for none).
static func of_world(w: Dictionary) -> String:
	var boss := String(w.get("boss", ""))
	if boss != "" and Balance.data.get("enemies", {}).has(boss):
		var c := String(Balance.enemy(boss).get("found_colour", ""))
		if c != "":
			return c
	return String(w.get("found_colour", w.get("color", "")))


## The colour id beating `boss_id` finds ("" for none): its own `found_colour`, else its
## Volume 2 world's.
static func of_boss(boss_id: String) -> String:
	if Balance.data.get("enemies", {}).has(boss_id):
		var c := String(Balance.enemy(boss_id).get("found_colour", ""))
		if c != "":
			return c
	for w: Dictionary in Balance.data.get("worlds", []):
		if String(w.get("boss", "")) == boss_id and int(w.get("volume", 1)) == 2:
			return of_world(w)
	return ""


## The paint of colour `id`.
static func color_of(id: String) -> Color:
	for w: Dictionary in Balance.data.get("worlds", []):
		if of_world(w) == id:
			var hex := String(w.get("found_hex", ""))
			var boss := String(w.get("boss", ""))
			if boss != "" and Balance.data.get("enemies", {}).has(boss):
				hex = String(Balance.enemy(boss).get("found_hex", hex))
			if hex != "":
				return Color(hex)
	if HUES.has(id):
		return Color(String(HUES[id]))
	return Color.from_hsv(float(absi(hash(id)) % 360) / 360.0, 0.6, 0.85)


## The 12 wells in order: the colour id each Volume 2 Book's boss holds ("" = no Book yet).
## Found colours from no listed Book take the next free wells.
static func slots() -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in Balance.data.get("worlds", []):
		if int(w.get("volume", 1)) == 2 and out.size() < SLOTS:
			out.append(of_world(w))
	while out.size() < SLOTS:
		out.append("")
	for c: String in Sketchbook.colors:
		if not c in out:
			var free := out.find("")
			if free >= 0:
				out[free] = c
	return out


static func is_found(id: String) -> bool:
	return id != "" and id in Sketchbook.colors


## Marks colour `id` found; true the first time.
static func find(id: String) -> bool:
	return Sketchbook.find_color(id)


# --- Inks --------------------------------------------------------------------------------------

static func ink_id(colour: String) -> String:
	return INK_PREFIX + colour


## The Store's ink entry for a found-colour ink id ({} if it isn't one).
static func ink_entry(id: String) -> Dictionary:
	if not id.begins_with(INK_PREFIX):
		return {}
	var c := id.substr(INK_PREFIX.length())
	if c == "" or not (c in slots() or HUES.has(c)):
		return {}
	return {"id": id, "name": c.capitalize() + " (found)", "color": "#" + color_of(c).to_html(false),
		"source": "found", "found": c}


## Found-colour inks are owned once their colour is found. Never sold.
static func owns_ink(id: String) -> bool:
	return id.begins_with(INK_PREFIX) and is_found(id.substr(INK_PREFIX.length()))


## Every found-colour ink of the palette, in well order (owned or not).
static func inks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: String in slots():
		if c != "":
			out.append(ink_entry(ink_id(c)))
	return out


# --- Pictures ----------------------------------------------------------------------------------

## Where well `i` sits on a palette centred at `c`, `s` = its half-width.
static func well_pos(c: Vector2, s: float, i: int) -> Vector2:
	# Round the rim from the bottom left, past the top to the right, leaving the bottom for
	# the thumb hole and the brush notch.
	var a := lerpf(PI * 0.7, PI * 2.1, float(i) / (SLOTS - 1))
	return c + Vector2(cos(a) * s * 0.74, sin(a) * s * 0.44)


static func well_radius(s: float) -> float:
	return s * 0.095


## A painter's palette (a wooden kidney with a thumb hole) and its 12 wells: found colours as
## shiny dabs of paint, the rest as dashed empty rings. `hide` = a well drawn empty even if found
## (the one a FoundColourFx is about to fill); `glow` = a well that pulses (just found); `t` = time.
static func draw_palette(ci: CanvasItem, c: Vector2, s: float, seed_v: int, hide := -1, glow := -1, t := 0.0) -> void:
	var outline := PackedVector2Array()
	var n := 30
	for k in n + 1:
		var a := TAU * k / n
		var p := Vector2(cos(a) * s, sin(a) * s * 0.66)
		# The notch at the bottom right where the brushes rest.
		var notch := maxf(0.0, cos(a - PI * 0.3)) ** 8
		p *= 1.0 - notch * 0.28
		outline.append(c + p)
	var wood := Color("dcb47c")
	Ink.fill(ci, PackedVector2Array([c] + Array(outline)), wood)
	Ink.fill(ci, PackedVector2Array([c + Vector2(0, s * 0.08)] + Array(outline).map(func(p: Vector2) -> Vector2:
		return c + (p - c) * 0.9 + Vector2(0, s * 0.08))), Color(wood.darkened(0.06), 0.6))
	Ink.stroke(ci, outline, Ink.DARK_INK, maxf(2.0, s * 0.02), seed_v, 1.0)
	# Wood grain.
	for g in 3:
		var y := c.y + s * (-0.3 + g * 0.22)
		Ink.stroke(ci, PackedVector2Array([Vector2(c.x - s * 0.55, y), Vector2(c.x - s * 0.1, y + 4.0), Vector2(c.x + s * 0.4, y - 3.0)]),
			Color(0.45, 0.28, 0.12, 0.25), 1.4, seed_v + 10 + g, 1.5)
	# The thumb hole.
	var hole := c + Vector2(s * 0.12, s * 0.26)
	Ink.disc(ci, hole, s * 0.1, Color("f4efe2"))
	Ink.circle(ci, hole, s * 0.1, Ink.DARK_INK, maxf(1.6, s * 0.016), seed_v + 3, 0.6)
	var list := slots()
	var r := well_radius(s)
	for i in SLOTS:
		var p := well_pos(c, s, i)
		var id := list[i]
		if is_found(id) and i != hide:
			var col := color_of(id)
			if i == glow:
				var pulse := 0.5 + 0.5 * sin(t * 6.0)
				Ink.disc(ci, p, r * (1.5 + 0.2 * pulse), Color(1.0, 0.95, 0.6, 0.35 + 0.25 * pulse))
			Pics.blob(ci, p, r * 1.1, col, seed_v + 40 + i)
		else:
			Ink.disc(ci, p, r, Color(1, 1, 1, 0.35))
			KitPics.dashed_circle(ci, p, r, Color(Ink.DARK_INK, 0.45), maxf(1.4, s * 0.012))


## A paint pot, `fill` 0..1 of colour `col`, centred at `c` (`s` = half its width).
static func draw_pot(ci: CanvasItem, c: Vector2, s: float, col: Color, fill: float, seed_v: int) -> void:
	var top := c.y - s * 0.7
	var bottom := c.y + s * 0.8
	var body := PackedVector2Array([Vector2(c.x - s, top), Vector2(c.x + s, top), Vector2(c.x + s * 0.86, bottom), Vector2(c.x - s * 0.86, bottom)])
	Ink.fill(ci, body, Color("eef0f2"))
	var f := clampf(fill, 0.0, 1.0)
	if f > 0.0:
		var y := lerpf(bottom, top + s * 0.12, f)
		var k := (y - top) / (bottom - top)
		var hw := lerpf(s, s * 0.86, k)
		Ink.fill(ci, PackedVector2Array([Vector2(c.x - hw, y), Vector2(c.x + hw, y), Vector2(c.x + s * 0.86, bottom), Vector2(c.x - s * 0.86, bottom)]), col)
		Ink.line(ci, PackedVector2Array([Vector2(c.x - hw, y), Vector2(c.x + hw, y)]), col.lightened(0.3), 3.0)
	# The label band and the rim.
	Ink.line(ci, PackedVector2Array([Vector2(c.x - s * 0.93, c.y + s * 0.05), Vector2(c.x + s * 0.93, c.y + s * 0.05)]), Color(Ink.DARK_INK, 0.3), 2.0)
	var closed := PackedVector2Array(body)
	closed.append(body[0])
	Ink.stroke(ci, closed, Ink.DARK_INK, maxf(2.0, s * 0.06), seed_v, 0.8)
	Ink.stroke(ci, PackedVector2Array([Vector2(c.x - s * 1.08, top), Vector2(c.x + s * 1.08, top)]), Ink.DARK_INK, maxf(3.0, s * 0.1), seed_v + 1, 0.5)
	# A wire handle.
	Ink.arc(ci, Vector2(c.x, top), s * 0.95, PI * 1.05, PI * 1.95, 10, Color(Ink.DARK_INK, 0.7), maxf(1.6, s * 0.04))


## The Bookshelf's palette: Volume 2's found colours and the empty wells still to come. No words.
class Palette extends Control:
	const H := 290.0
	var _t := 0.0

	func _init() -> void:
		name = "FoundPalette"
		custom_minimum_size = Vector2(0, H)
		mouse_filter = Control.MOUSE_FILTER_PASS
		var found := Sketchbook.colors.size()
		tooltip_text = "Found colours: %d / %d" % [found, FoundColours.SLOTS]

	func _process(delta: float) -> void:
		var step := int(_t * Ink.BOIL_FPS)
		_t += delta
		if int(_t * Ink.BOIL_FPS) != step and is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x * 0.42, H * 0.7)
		var c := Vector2(size.x * 0.5, H * 0.5)
		FoundColours.draw_palette(self, c, s, Ink.boil_seed(900))
		# A brush resting in the notch, dipped in the latest colour found.
		var tip := Color(Ink.PENCIL, 0.8)
		if not Sketchbook.colors.is_empty():
			tip = FoundColours.color_of(String(Sketchbook.colors[-1]))
		var a := c + Vector2(s * 0.62, s * 0.5)
		var b := a + Vector2(s * 0.5, s * 0.22)
		Ink.line(self, PackedVector2Array([a, b]), Color("b5763a"), 7.0)
		Ink.fill(self, PackedVector2Array([a, a + Vector2(-s * 0.1, -s * 0.09), a + Vector2(-s * 0.16, -s * 0.03), a + Vector2(-s * 0.04, s * 0.05)]), tip)
		Ink.stroke(self, PackedVector2Array([a, b]), Ink.DARK_INK, 1.6, Ink.boil_seed(930), 0.4)
