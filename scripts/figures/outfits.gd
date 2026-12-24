class_name Outfits
extends RefCounted
## The Bookshop's outfits, drawn as Doodle Studio pen strokes ("parts" mode, see DoodleSkin) so
## they wobble and boil like the rest of the ink and sit on top of whatever the Doodle looks like.
##
## Head points are in DoodleSkin's head square: 1 = SPAN (3) head radii, so the classic head is a
## circle of radius 1/3 around (0, 0), its eyes sit at about (0.07, -0.05) and (0.2, -0.05),
## +x is the way the Doodle faces and -y is up. Torso points ride on the torso bone (y -1 neck,
## +1 hip). Widths are in head radii. Fills are zigzag pencil scribbles inside an outline.
##
##   skin(id)  -> {"mode": "parts", "keep": all true, "head": [...], "torso": [...]} ({} if unknown)

const R := 1.0 / 3.0 ## The classic head's radius in head-square units.
const OUTLINE := 0.3
const DARK := "#2b2b2b"

static var _cache: Dictionary = {}


static func skin(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var head: Array = []
	var torso: Array = []
	match id:
		"party_hat": head = _party_hat()
		"graph_glasses": head = _graph_glasses()
		"napkin_bib": torso = _napkin_bib()
		"sticky_note_hat": head = _sticky_note_hat()
		"pixel_shades": head = _pixel_shades()
		"headphones": head = _headphones()
		"arcade_crown": head = _arcade_crown()
		"neon_halo": head = _neon_halo()
		"astronaut_helmet": head = _astronaut_helmet()
		"grad_cap": head = _grad_cap()
		"hard_hat": head = _hard_hat()
		"pirate_hat": head = _pirate_hat()
		"wizard_hat": head = _wizard_hat()
		"chef_hat": head = _chef_hat()
		"viking_helmet": head = _viking_helmet()
		"top_hat": head = _top_hat()
		"cat_ears": head = _cat_ears()
		"flower_crown": head = _flower_crown()
		"golden_crown": head = _golden_crown()
		_: return {}
	var out := {"on": true, "body": "", "mode": "parts",
		"keep": {"torso": true, "arm": true, "leg": true},
		"head": head.filter(func(st: Dictionary) -> bool: return not st.is_empty()),
		"torso": torso.filter(func(st: Dictionary) -> bool: return not st.is_empty()),
		"arm": [], "leg": [], "free": []}
	_cache[id] = out
	return out


# --- Drawing helpers -------------------------------------------------------------------------

static func _s(c: String, w: float, p: Array) -> Dictionary:
	var flat: Array = []
	for v: float in p:
		flat.append(clampf(v, -1.0, 1.0))
	return {"c": c, "w": w, "p": flat}


## A closed outline of `p` (flat x, y list).
static func _loop(c: String, w: float, p: Array) -> Dictionary:
	return _s(c, w, p + [p[0], p[1]])


static func _dot(c: String, w: float, x: float, y: float) -> Dictionary:
	return _s(c, w, [x, y])


## Points along an ellipse from angle a0 to a1 (0 = +x, -PI/2 = up).
static func _arc(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, seg := 14) -> Array:
	var p: Array = []
	for i in seg + 1:
		var a := lerpf(a0, a1, float(i) / seg)
		p.append(cx + cos(a) * rx)
		p.append(cy + sin(a) * ry)
	return p


## A zigzag pencil fill inside polygon `poly`, rows `step` apart.
static func _fill(c: String, poly: Array, step := 0.045, w := 0.42) -> Dictionary:
	var lo := INF
	var hi := -INF
	for i in range(1, poly.size(), 2):
		lo = minf(lo, poly[i])
		hi = maxf(hi, poly[i])
	var inset := w / 6.0 * 0.5
	var pts: Array = []
	var flip := false
	var y := lo + step * 0.5
	while y < hi:
		var xs: Array[float] = []
		var n := poly.size() / 2
		for i in n:
			var ax: float = poly[i * 2]
			var ay: float = poly[i * 2 + 1]
			var bx: float = poly[(i * 2 + 2) % poly.size()]
			var by: float = poly[(i * 2 + 3) % poly.size()]
			if (ay <= y and by > y) or (by <= y and ay > y):
				xs.append(ax + (y - ay) / (by - ay) * (bx - ax))
		if xs.size() >= 2:
			var x0: float = xs.min() + inset
			var x1: float = xs.max() - inset
			if x1 > x0:
				if flip:
					pts.append_array([x1, y, x0, y])
				else:
					pts.append_array([x0, y, x1, y])
				flip = not flip
		y += step
	if pts.size() < 4:
		return {}
	return _s(c, w, pts)


## A five-pointed star outline around (x, y).
static func _star(c: String, w: float, x: float, y: float, r: float) -> Dictionary:
	var p: Array = []
	for i in 11:
		var a := -PI * 0.5 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		p.append(x + cos(a) * rr)
		p.append(y + sin(a) * rr)
	return _s(c, w, p)


## Where the head's outline is at angle `a` (degrees from straight up, + towards the face).
static func _on_head(a: float, out := 0.0) -> Vector2:
	var rad := deg_to_rad(a - 90.0)
	return Vector2(cos(rad), sin(rad)) * (R + out)


# --- The outfits -----------------------------------------------------------------------------

static func _party_hat() -> Array:
	var l := _on_head(-48, 0.01)
	var r := _on_head(40, 0.01)
	var tip := Vector2(0.1, -0.93)
	var cone := [l.x, l.y, tip.x, tip.y, r.x, r.y]
	var st: Array = [_fill("#ec6fae", cone, 0.04)]
	# Yellow stripes across the cone.
	for t: float in [0.3, 0.6]:
		var a := l.lerp(tip, t)
		var b := r.lerp(tip, t)
		st.append(_s("#f2c12e", 0.34, [a.x, a.y, b.x, b.y]))
	st.append(_loop("ink", OUTLINE, cone))
	st.append(_dot("#f2c12e", 0.9, tip.x, tip.y))
	st.append(_s("#f08c2a", 0.2, [tip.x - 0.06, tip.y - 0.02, tip.x + 0.07, tip.y + 0.03]))
	return st


static func _graph_glasses() -> Array:
	var st: Array = []
	var blue := "#3a7bd5"
	for cx: float in [0.06, 0.31]:
		var h := 0.105
		var box := [cx - h, -0.17, cx + h, -0.17, cx + h, 0.05, cx - h, 0.05]
		st.append(_fill("#ffffff", box, 0.035, 0.36))
		# Graph-paper squares in the lenses.
		for k: float in [-0.5, 0.5]:
			st.append(_s("#9cc0ee", 0.1, [cx + h * k, -0.17, cx + h * k, 0.05]))
		st.append(_s("#9cc0ee", 0.1, [cx - h, -0.06, cx + h, -0.06]))
		st.append(_loop(blue, 0.26, box))
	st.append(_s(blue, 0.3, [0.165, -0.1, 0.205, -0.1]))
	st.append(_s(blue, 0.3, [-0.045, -0.12, -0.33, -0.08]))
	st.append(_dot("ink", 0.42, 0.06, -0.06))
	st.append(_dot("ink", 0.42, 0.31, -0.06))
	return st


static func _napkin_bib() -> Array:
	var bib := [-0.95, -0.92, 0.95, -0.92, 0.85, -0.1, 0.45, 0.4, 0.0, 0.55, -0.45, 0.4, -0.85, -0.1]
	var st: Array = [_fill("#ffffff", bib, 0.08, 0.6)]
	# Red checks, like a diner napkin.
	for y: float in [-0.55, -0.15]:
		st.append(_s("#e0413a", 0.22, [-0.86, y, 0.86, y]))
	for x: float in [-0.45, 0.0, 0.45]:
		st.append(_s("#e0413a", 0.22, [x, -0.9, x, 0.52 - absf(x) * 0.4]))
	st.append(_loop("ink", 0.2, bib))
	# The corners tied behind the neck.
	st.append(_s("ink", 0.2, [-0.95, -0.92, -1.0, -1.0, -0.7, -1.0]))
	st.append(_s("ink", 0.2, [0.95, -0.92, 1.0, -1.0, 0.7, -1.0]))
	return st


static func _sticky_note_hat() -> Array:
	var a := Vector2(-0.3, -0.32)
	var b := Vector2(0.27, -0.27)
	var c := Vector2(0.33, -0.8)
	var d := Vector2(-0.24, -0.86)
	var fold := c.lerp(b, 0.25)
	var fold2 := c.lerp(d, 0.25)
	var note := [a.x, a.y, b.x, b.y, fold.x, fold.y, fold2.x, fold2.y, d.x, d.y]
	return [
		_fill("#f7dc5a", note, 0.045, 0.45),
		_loop("#c9a227", 0.26, note),
		_s("#e0b93a", 0.24, [fold.x, fold.y, fold.x - 0.08, fold.y - 0.06, fold2.x, fold2.y]),
		# A scribbled reminder.
		_s("#3a7bd5", 0.11, [-0.16, -0.68, -0.06, -0.71, 0.04, -0.67, 0.14, -0.7]),
		_s("#3a7bd5", 0.11, [-0.18, -0.52, -0.08, -0.55, 0.02, -0.51]),
	]


static func _pixel_shades() -> Array:
	# A blocky, stepped frame: two pixel lenses and a bar to the ear.
	var lens := [-0.05, -0.14, 0.32, -0.14, 0.32, -0.04, 0.27, -0.04, 0.27, 0.02, 0.17, 0.02,
		0.17, -0.04, 0.12, -0.04, 0.1, -0.06, 0.07, -0.04, 0.03, -0.04, 0.03, 0.02, -0.05, 0.02]
	return [
		_fill("#111111", lens, 0.03, 0.34),
		_loop("#111111", 0.26, lens),
		_s("#111111", 0.3, [-0.05, -0.12, -0.31, -0.1]),
		_dot("#ffffff", 0.32, 0.0, -0.09),
		_dot("#ffffff", 0.32, 0.21, -0.09),
	]


static func _headphones() -> Array:
	var st: Array = []
	st.append(_s(DARK, 0.36, _arc(0.0, -0.02, R + 0.1, R + 0.13, PI * 1.08, PI * 1.92, 16)))
	# The ear cup on the near side, and a peek of the far one.
	var cup := _arc(-0.1, 0.04, 0.14, 0.19, 0.0, TAU, 14)
	st.append(_fill("#e0413a", cup, 0.035, 0.42))
	st.append(_loop(DARK, 0.24, cup))
	st.append(_s("#ffb3ae", 0.22, _arc(-0.1, 0.04, 0.08, 0.11, PI * 1.1, PI * 1.6, 5)))
	var far := _arc(0.37, 0.04, 0.05, 0.14, -PI * 0.5, PI * 0.5, 8)
	st.append(_fill("#e0413a", far + [0.34, 0.18, 0.34, -0.1], 0.035, 0.34))
	st.append(_s(DARK, 0.28, far))
	return st


static func _arcade_crown() -> Array:
	# A pixel crown: three stepped points, like a high-score screen.
	var y0 := -0.27
	var crown := [-0.27, y0, 0.27, y0, 0.27, -0.6, 0.18, -0.6, 0.18, -0.5, 0.09, -0.5, 0.09, -0.68,
		-0.09, -0.68, -0.09, -0.5, -0.18, -0.5, -0.18, -0.6, -0.27, -0.6]
	return [
		_fill("#ff4fd8", crown, 0.035, 0.38),
		_loop("#7a1fa0", 0.26, crown),
		_s("#7a1fa0", 0.2, [-0.27, -0.37, 0.27, -0.37]),
		_dot("#4ff0ff", 0.5, -0.13, -0.45),
		_dot("#f2e25c", 0.5, 0.0, -0.45),
		_dot("#4ff0ff", 0.5, 0.13, -0.45),
		_dot("#ffffff", 0.36, 0.0, -0.75),
	]


static func _neon_halo() -> Array:
	var ring := _arc(0.0, -0.56, 0.3, 0.08, 0.0, TAU, 18)
	return [
		_s("#bff9ff", 1.0, ring),
		_s("#4ff0ff", 0.42, ring),
		_s("#ffffff", 0.14, _arc(0.0, -0.56, 0.3, 0.08, PI * 1.15, PI * 1.6, 6)),
		_star("#4ff0ff", 0.14, 0.38, -0.7, 0.06),
		_star("#ff4fd8", 0.14, -0.4, -0.48, 0.05),
	]


static func _astronaut_helmet() -> Array:
	var st: Array = []
	# Glass first, so the face still shows through.
	st.append(_s("#cfe6ff", 0.5, _arc(0.03, -0.03, 0.39, 0.4, -PI * 0.42, PI * 0.42, 12)))
	st.append(_s("#ffffff", 0.3, _arc(0.03, -0.03, 0.33, 0.34, -PI * 0.38, -PI * 0.12, 6)))
	st.append(_s("#d9dde4", 0.9, _arc(0.0, 0.0, 0.48, 0.48, PI * 0.42, PI * 1.58, 18)))
	st.append(_s("ink", 0.28, _arc(0.0, 0.0, 0.53, 0.53, 0.0, TAU, 26)))
	st.append(_s("ink", 0.22, _arc(0.0, 0.0, 0.43, 0.43, PI * 0.42, PI * 1.58, 16)))
	# Collar ring and antenna.
	var collar := [-0.34, 0.37, 0.34, 0.37, 0.3, 0.5, -0.3, 0.5]
	st.append(_fill("#d9dde4", collar, 0.04, 0.4))
	st.append(_loop("ink", 0.26, collar))
	st.append(_s("ink", 0.22, [-0.25, -0.46, -0.32, -0.72]))
	st.append(_dot("#e0413a", 0.6, -0.32, -0.74))
	return st


static func _grad_cap() -> Array:
	var cap := [-0.27, -0.24, 0.27, -0.24, 0.24, -0.43, -0.24, -0.43]
	var board := [-0.5, -0.48, 0.02, -0.38, 0.5, -0.5, -0.02, -0.6]
	return [
		_fill(DARK, cap, 0.035, 0.4),
		_fill(DARK, board, 0.03, 0.34),
		_loop("#111111", 0.24, board),
		_dot("#f2c12e", 0.45, 0.0, -0.49),
		_s("#f2c12e", 0.22, [0.0, -0.49, 0.3, -0.47, 0.42, -0.4, 0.44, -0.24]),
		_s("#f2c12e", 0.42, [0.44, -0.26, 0.44, -0.14]),
	]


static func _hard_hat() -> Array:
	var dome := _arc(0.0, -0.16, 0.35, 0.33, PI, TAU, 14)
	var brim := [-0.42, -0.14, 0.5, -0.14, 0.5, -0.08, -0.42, -0.08]
	return [
		_fill("#f2c12e", dome, 0.04, 0.42),
		_fill("#f2c12e", brim, 0.03, 0.36),
		_loop("#9a6b12", 0.26, dome),
		_loop("#9a6b12", 0.24, brim),
		_s("#9a6b12", 0.22, [0.0, -0.49, 0.0, -0.16]),
		_s("#fff4c2", 0.2, _arc(0.0, -0.16, 0.25, 0.24, PI * 1.15, PI * 1.4, 5)),
	]


static func _pirate_hat() -> Array:
	# A tricorn: wide brim curling up at both ends.
	var hat := [-0.52, -0.42, -0.42, -0.24, -0.15, -0.2, 0.15, -0.2, 0.42, -0.24, 0.52, -0.42,
		0.35, -0.38, 0.26, -0.58, 0.0, -0.68, -0.26, -0.58, -0.35, -0.38]
	return [
		_fill("#1b1b1b", hat, 0.03, 0.4),
		_loop("#111111", 0.28, hat),
		_s("#c9a227", 0.2, [-0.48, -0.37, -0.4, -0.27, -0.15, -0.24, 0.15, -0.24, 0.4, -0.27, 0.48, -0.37]),
		# Skull and crossbones.
		_s("#ffffff", 0.22, [-0.11, -0.28, 0.11, -0.4]),
		_s("#ffffff", 0.22, [-0.11, -0.4, 0.11, -0.28]),
		_dot("#ffffff", 0.95, 0.0, -0.45),
		_s("#ffffff", 0.5, [-0.03, -0.4, 0.03, -0.4]),
		_dot("#1b1b1b", 0.26, -0.03, -0.46),
		_dot("#1b1b1b", 0.26, 0.04, -0.46),
		# An eye patch over the front eye.
		_s("#1b1b1b", 0.18, [-0.32, -0.12, 0.2, -0.06, 0.32, -0.03]),
		_dot("#1b1b1b", 0.6, 0.2, -0.05),
	]


static func _wizard_hat() -> Array:
	var cone := [-0.27, -0.3, 0.27, -0.3, 0.12, -0.6, 0.02, -0.82, -0.12, -0.95, -0.3, -0.98,
		-0.16, -0.84, -0.12, -0.6]
	var brim := _arc(0.0, -0.29, 0.5, 0.08, 0.0, TAU, 16)
	return [
		_fill("#8a4fd0", cone, 0.035, 0.4),
		_fill("#8a4fd0", brim, 0.03, 0.34),
		_loop("#4b2580", 0.26, cone),
		_loop("#4b2580", 0.26, brim),
		_star("#f2c12e", 0.16, 0.0, -0.48, 0.08),
		_star("#f2c12e", 0.14, -0.11, -0.7, 0.05),
		_dot("#f2c12e", 0.35, 0.12, -0.38),
		_dot("#f2c12e", 0.35, -0.16, -0.38),
		_dot("#f2c12e", 0.6, -0.3, -0.98),
	]


static func _chef_hat() -> Array:
	var band := [-0.26, -0.24, 0.26, -0.24, 0.27, -0.42, -0.27, -0.42]
	var puff: Array = [-0.27, -0.42]
	puff.append_array(_arc(-0.25, -0.58, 0.16, 0.17, PI * 0.5, PI * 1.6, 7))
	puff.append_array(_arc(0.0, -0.72, 0.19, 0.18, PI * 1.1, PI * 1.9, 7))
	puff.append_array(_arc(0.25, -0.58, 0.16, 0.17, PI * 1.4, PI * 2.5, 7))
	puff.append_array([0.27, -0.42])
	var grey := "#9aa0ab"
	return [
		_fill("#ffffff", puff, 0.04, 0.5),
		_fill("#ffffff", band, 0.04, 0.44),
		_s(grey, 0.24, puff),
		_loop(grey, 0.24, band),
		_s(grey, 0.16, [-0.12, -0.42, -0.1, -0.55]),
		_s(grey, 0.16, [0.12, -0.42, 0.1, -0.55]),
	]


static func _viking_helmet() -> Array:
	var dome := _arc(0.0, -0.12, 0.36, 0.34, PI, TAU, 14)
	var band := [-0.37, -0.16, 0.37, -0.16, 0.37, -0.06, -0.37, -0.06]
	var horn_l := [-0.3, -0.28, -0.5, -0.42, -0.58, -0.62, -0.52, -0.8, -0.48, -0.6, -0.4, -0.46, -0.24, -0.38]
	var horn_r := [0.3, -0.28, 0.5, -0.42, 0.58, -0.62, 0.52, -0.8, 0.48, -0.6, 0.4, -0.46, 0.24, -0.38]
	var horn := "#f3ead2"
	var line := "#7d6b4a"
	return [
		_fill(horn, horn_l, 0.03, 0.34),
		_fill(horn, horn_r, 0.03, 0.34),
		_loop(line, 0.22, horn_l),
		_loop(line, 0.22, horn_r),
		_fill("#a7adb7", dome, 0.04, 0.42),
		_loop("#4e5560", 0.26, dome),
		_fill("#8b5a2b", band, 0.03, 0.34),
		_loop("#5a3a1c", 0.22, band),
		_dot("#f2c12e", 0.3, -0.2, -0.11),
		_dot("#f2c12e", 0.3, 0.0, -0.11),
		_dot("#f2c12e", 0.3, 0.2, -0.11),
		_s("#4e5560", 0.3, [0.2, -0.06, 0.22, 0.08]),
	]


static func _top_hat() -> Array:
	var crown := [-0.21, -0.28, 0.21, -0.28, 0.24, -0.86, -0.24, -0.86]
	var brim := [-0.44, -0.3, -0.3, -0.24, 0.3, -0.24, 0.44, -0.3, 0.3, -0.33, -0.3, -0.33]
	return [
		_fill("#1b1b1b", crown, 0.035, 0.42),
		_fill("#1b1b1b", brim, 0.03, 0.34),
		_s("#e0413a", 0.6, [-0.215, -0.39, 0.215, -0.39]),
		_loop("#111111", 0.26, crown),
		_loop("#111111", 0.26, brim),
		_s("#6d6d6d", 0.16, [-0.14, -0.5, -0.15, -0.8]),
	]


static func _cat_ears() -> Array:
	var st: Array = []
	for ends: Vector2 in [Vector2(-42.0, -10.0), Vector2(38.0, 8.0)]:
		var base := _on_head(ends.x, -0.01)
		var base2 := _on_head(ends.y, -0.01)
		var tip := Vector2((base.x + base2.x) * 0.5 + 0.05 * signf(ends.x), -0.66)
		var ear := [base.x, base.y, tip.x, tip.y, base2.x, base2.y]
		var inner_a := base.lerp(tip, 0.25).lerp(base2, 0.2)
		var inner_b := base2.lerp(tip, 0.25).lerp(base, 0.2)
		var inner_t := tip.lerp((base + base2) * 0.5, 0.3)
		st.append(_fill("ink", ear, 0.03, 0.34))
		st.append(_loop("ink", 0.28, ear))
		st.append(_fill("#ec6fae", [inner_a.x, inner_a.y, inner_t.x, inner_t.y, inner_b.x, inner_b.y], 0.025, 0.24))
	# Whiskers on the face side.
	st.append(_s("ink", 0.14, [0.33, 0.02, 0.54, -0.04]))
	st.append(_s("ink", 0.14, [0.33, 0.07, 0.54, 0.1]))
	return st


static func _flower_crown() -> Array:
	var st: Array = []
	st.append(_s("#3fae5a", 0.3, _arc(0.0, -0.02, R + 0.02, R + 0.02, PI * 1.1, PI * 1.9, 12)))
	var petals := ["#ec6fae", "#f2c12e", "#ffffff", "#e0413a", "#8a4fd0"]
	var angles := [-62.0, -32.0, 0.0, 32.0, 62.0]
	for i in angles.size():
		var p := _on_head(angles[i], 0.03)
		var leaf := _on_head(angles[i] + 15.0, 0.05)
		if i < angles.size() - 1:
			st.append(_s("#3fae5a", 0.34, [p.x, p.y, leaf.x, leaf.y]))
		st.append(_dot(petals[i], 1.2, p.x, p.y))
		st.append(_dot("#f2c12e" if petals[i] != "#f2c12e" else "#f08c2a", 0.5, p.x, p.y))
	return st


static func _golden_crown() -> Array:
	var crown := [-0.28, -0.26, 0.28, -0.26, 0.32, -0.66, 0.16, -0.48, 0.0, -0.74, -0.16, -0.48,
		-0.32, -0.66]
	return [
		_fill("#e8b923", crown, 0.035, 0.4),
		_loop("#9a6b12", 0.28, crown),
		_s("#9a6b12", 0.2, [-0.29, -0.35, 0.29, -0.35]),
		_dot("#e0413a", 0.5, 0.0, -0.44),
		_dot("#3a7bd5", 0.4, -0.18, -0.4),
		_dot("#3fae5a", 0.4, 0.18, -0.4),
		_dot("#fff4c2", 0.45, 0.32, -0.68),
		_dot("#fff4c2", 0.45, 0.0, -0.76),
		_dot("#fff4c2", 0.45, -0.32, -0.68),
		_s("#fff4c2", 0.16, [-0.2, -0.3, 0.1, -0.3]),
	]
