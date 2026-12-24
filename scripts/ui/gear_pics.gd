class_name GearPics
extends RefCounted
## Pencil pictures for the Doodle's gear: a helmet, a chest plate, a pair of boots and a charm on
## a string, coloured by rarity; the same shapes dashed for an empty slot; and a little icon per
## stat (heart = max HP, shield = armour, plaster = heal per page, a swerve past a shot = dodge,
## a running shoe's speed lines = move speed).


## Piece `slot` about `s` px tall, centred on `c`, in `col` (its rarity colour).
static func piece(ci: CanvasItem, slot: String, c: Vector2, s: float, col: Color, seed_v: int, alpha := 1.0) -> void:
	var sd := Ink.boil_seed(seed_v)
	var ink := Color(Ink.DARK_INK, alpha)
	var light := Color(col.lerp(Color.WHITE, 0.45), alpha)
	var mid := Color(col.lerp(Color.WHITE, 0.15), alpha)
	var dark := Color(col.darkened(0.25), alpha)
	var w := maxf(2.0, s * 0.035)
	match slot:
		"helmet":
			var dome := _helmet_dome(c, s)
			ci.draw_colored_polygon(dome, light)
			var shade := PackedVector2Array()
			for i in 9:
				var a := PI + PI * (0.55 + 0.45 * i / 8.0)
				shade.append(c + Vector2(cos(a) * 0.36, 0.08 + sin(a) * 0.36) * s)
			shade.append(c + Vector2(0.36, 0.08) * s)
			shade.append(c + Vector2(0.2, 0.08) * s)
			ci.draw_colored_polygon(shade, mid)
			var brim := _rect(c, s, -0.46, 0.06, 0.46, 0.2)
			ci.draw_colored_polygon(brim, dark)
			# A crest along the top.
			var crest := PackedVector2Array([c + Vector2(-0.06, -0.27) * s, c + Vector2(0.0, -0.4) * s, c + Vector2(0.08, -0.27) * s])
			ci.draw_colored_polygon(crest, Color(Ink.HIT, alpha))
			Ink.stroke(ci, _closed(crest), ink, w * 0.8, sd + 5, 0.3)
			Ink.stroke(ci, _closed(dome), ink, w, sd, 0.6)
			Ink.stroke(ci, _closed(brim), ink, w, sd + 1, 0.5)
			for k in 4:
				Ink.disc(ci, c + Vector2(-0.3 + k * 0.2, 0.13) * s, s * 0.025, ink)
			Ink.disc(ci, c + Vector2(-0.16, -0.12) * s, s * 0.05, Color(1, 1, 1, 0.7 * alpha))
		"armour":
			var plate := _plate(c, s)
			ci.draw_colored_polygon(plate, light)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -0.27) * s, c + Vector2(0.18, -0.36) * s,
				c + Vector2(0.4, -0.29) * s, c + Vector2(0.34, -0.06) * s, c + Vector2(0.26, -0.08) * s,
				c + Vector2(0.25, 0.36) * s, c + Vector2(0.0, 0.36) * s]), mid)
			Ink.stroke(ci, _closed(plate), ink, w, sd, 0.6)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.12, -0.33) * s, c + Vector2(0, -0.16) * s, c + Vector2(0.12, -0.33) * s]), ink, w * 0.8, sd + 1, 0.4)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(0, -0.16) * s, c + Vector2(0, 0.34) * s]), Color(ink, 0.5 * alpha), w * 0.7, sd + 2, 0.4)
			var belt := _rect(c, s, -0.255, 0.14, 0.255, 0.22)
			ci.draw_colored_polygon(belt, dark)
			Ink.stroke(ci, _closed(belt), ink, w * 0.8, sd + 3, 0.3)
			Ink.disc(ci, c + Vector2(0, 0.18) * s, s * 0.04, Color(Pics.GOLD, alpha))
			Ink.disc(ci, c + Vector2(-0.14, -0.05) * s, s * 0.05, Color(1, 1, 1, 0.7 * alpha))
		"boots":
			for k in 2: # The back boot first, a shade darker, then the front one.
				var o := c + Vector2(0.12 - k * 0.16, -0.04 + k * 0.06) * s
				var boot := _boot(o, s * 0.85)
				ci.draw_colored_polygon(boot, mid if k == 0 else light)
				var sole := _rect(o, s * 0.85, -0.22, 0.27, 0.42, 0.36)
				ci.draw_colored_polygon(sole, dark)
				Ink.stroke(ci, _closed(boot), ink, w, sd + k * 3, 0.5)
				Ink.stroke(ci, PackedVector2Array([o + Vector2(-0.22, 0.27) * s * 0.85, o + Vector2(0.42, 0.27) * s * 0.85]), ink, w * 0.8, sd + k * 3 + 1, 0.3)
				var cuff := _rect(o, s * 0.85, -0.23, -0.4, 0.1, -0.3)
				ci.draw_colored_polygon(cuff, dark)
				Ink.stroke(ci, _closed(cuff), ink, w * 0.8, sd + k * 3 + 2, 0.3)
			for k in 3: # Laces on the front boot.
				var y := -0.18 + k * 0.1
				Ink.stroke(ci, PackedVector2Array([c + Vector2(-0.02, y) * s, c + Vector2(0.1, y + 0.03) * s]), ink, w * 0.7, sd + 9 + k, 0.2)
		"charm":
			var top := c + Vector2(0, -0.44) * s
			var hang := c + Vector2(0, -0.02) * s
			Ink.stroke(ci, PackedVector2Array([top + Vector2(-0.3, 0) * s, hang + Vector2(0, -0.06) * s, top + Vector2(0.3, 0) * s]),
				Color(Pics.GOLD.darkened(0.35), alpha), w, sd, 0.6)
			Ink.disc(ci, hang, s * 0.06, Color(Pics.GOLD, alpha))
			Ink.circle(ci, hang, s * 0.06, ink, w * 0.6, sd + 1, 0.2)
			var star := _star(c + Vector2(0, 0.2) * s, s * 0.27, s * 0.12, 5)
			var fan := PackedVector2Array([c + Vector2(0, 0.2) * s])
			fan.append_array(star)
			fan.append(star[0])
			Ink.fill(ci, fan, light)
			Ink.stroke(ci, _closed(star), ink, w, sd + 2, 0.4)
			Ink.disc(ci, c + Vector2(-0.06, 0.13) * s, s * 0.045, Color(1, 1, 1, 0.8 * alpha))
			Ink.disc(ci, c + Vector2(0, 0.2) * s, s * 0.05, Color(dark, alpha))


## The outline of slot `slot`, dashed in pencil: nothing worn there yet.
static func ghost(ci: CanvasItem, slot: String, c: Vector2, s: float, alpha := 1.0) -> void:
	var col := Color(Ink.PENCIL, Ink.PENCIL.a * alpha)
	var shapes: Array[PackedVector2Array] = []
	match slot:
		"helmet":
			shapes = [_helmet_dome(c, s), _rect(c, s, -0.46, 0.06, 0.46, 0.2)]
		"armour":
			shapes = [_plate(c, s)]
		"boots":
			shapes = [_boot(c + Vector2(-0.04, 0.02) * s, s * 0.85)]
		"charm":
			shapes = [_star(c + Vector2(0, 0.2) * s, s * 0.27, s * 0.12, 5)]
			_dashes(ci, PackedVector2Array([c + Vector2(-0.3, -0.44) * s, c + Vector2(0, -0.08) * s, c + Vector2(0.3, -0.44) * s]), col, 3.0)
	for p in shapes:
		_dashes(ci, _closed(p), col, 3.0)


## A small picture for `stat`, about `r` in radius.
static func stat_icon(ci: CanvasItem, stat: String, c: Vector2, r: float, seed_v := 5) -> void:
	var ink := Ink.DARK_INK
	var w := maxf(2.0, r * 0.13)
	var s := Ink.boil_seed(seed_v)
	match stat:
		"max_hp":
			NoteIcon.effect(ci, "max_hp", c, r, seed_v)
		"armor":
			NoteIcon.effect(ci, "armor", c, r, seed_v)
		"regen":
			NoteIcon.effect(ci, "page_heal", c, r, seed_v)
		"dodge":
			# A red shot flies straight on; the curved arrow swerves up and over it.
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r, r * 0.45), c + Vector2(r * 0.1, r * 0.45)]), Color(Ink.HIT, 0.5), w * 0.8, s, 0.2)
			Ink.disc(ci, c + Vector2(r * 0.25, r * 0.45), r * 0.26, Ink.HIT)
			var arc := PackedVector2Array()
			for i in 9:
				var a := PI - PI * i / 8.0
				arc.append(c + Vector2(cos(a) * r * 0.8, r * 0.25 - sin(a) * r * 0.9))
			Ink.stroke(ci, arc, NoteIcon.GREEN.darkened(0.2), w, s + 1, 0.3)
			var tip := arc[arc.size() - 1]
			Ink.stroke(ci, PackedVector2Array([tip + Vector2(-r * 0.32, -r * 0.18), tip, tip + Vector2(r * 0.12, -r * 0.34)]),
				NoteIcon.GREEN.darkened(0.2), w, s + 2, 0.2)
		"move":
			# A running shoe with speed lines behind it.
			var shoe := PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.5), c + Vector2(r * 0.05, -r * 0.5), c + Vector2(r * 0.15, -r * 0.05),
				c + Vector2(r * 0.9, r * 0.15), c + Vector2(r * 0.95, r * 0.5), c + Vector2(-r * 0.5, r * 0.5)])
			ci.draw_colored_polygon(shoe, NoteIcon.BLUE.lightened(0.25))
			Ink.stroke(ci, _closed(shoe), ink, w, s, 0.3)
			Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 0.5, r * 0.38), c + Vector2(r * 0.95, r * 0.38)]), Color.WHITE, w * 0.8, s + 1, 0.1)
			for k in 3:
				var y := -r * 0.3 + k * r * 0.3
				Ink.stroke(ci, PackedVector2Array([c + Vector2(-r * 1.15, y), c + Vector2(-r * 0.65, y)]), ink, w * 0.7, s + 2 + k, 0.2)
		_:
			Ink.circle(ci, c, r * 0.7, ink, w, s, 0.4)


static func _helmet_dome(c: Vector2, s: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		p.append(c + Vector2(cos(a) * 0.36, 0.08 + sin(a) * 0.36) * s)
	return p


static func _plate(c: Vector2, s: float) -> PackedVector2Array:
	var pts := [[-0.4, -0.29], [-0.18, -0.36], [0.0, -0.27], [0.18, -0.36], [0.4, -0.29], [0.34, -0.06], [0.26, -0.08],
		[0.25, 0.36], [-0.25, 0.36], [-0.26, -0.08], [-0.34, -0.06]]
	var p := PackedVector2Array()
	for xy: Array in pts:
		p.append(c + Vector2(xy[0], xy[1]) * s)
	return p


static func _boot(c: Vector2, s: float) -> PackedVector2Array:
	var pts := [[-0.2, -0.38], [0.08, -0.38], [0.1, 0.06], [0.34, 0.12], [0.42, 0.22], [0.42, 0.34], [-0.22, 0.34]]
	var p := PackedVector2Array()
	for xy: Array in pts:
		p.append(c + Vector2(xy[0], xy[1]) * s)
	return p


static func _rect(c: Vector2, s: float, x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(x0, y0) * s, c + Vector2(x1, y0) * s, c + Vector2(x1, y1) * s, c + Vector2(x0, y1) * s])


static func _star(c: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in points * 2:
		p.append(c + Vector2.from_angle(-PI * 0.5 + PI * i / points) * (outer if i % 2 == 0 else inner))
	return p


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


## Short dashes along `p`.
static func _dashes(ci: CanvasItem, p: PackedVector2Array, col: Color, width: float) -> void:
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 12.0))
		for d in n:
			Ink.line(ci, PackedVector2Array([a.lerp(b, float(d) / n), a.lerp(b, (d + 0.55) / n)]), col, width)
