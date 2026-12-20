extends RefCounted
## Decorations any theme can list in "decor": the red margin, punched holes, a coffee ring,
## a sticky note's glue strip, a chalk ledge, desktop icons, phone apps, an arcade's credit counter, neon signs.


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, id: String, scale := 1.0) -> void:
	match id:
		"margin":
			var margin := BookTheme.color(theme, "margin", Ink.MARGIN)
			var x := r.position.x + 64.0 * scale
			ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), margin, maxf(1.0, 2.0 * scale))
			ci.draw_line(Vector2(x + 5.0 * scale, r.position.y), Vector2(x + 5.0 * scale, r.end.y), Color(margin, 0.25), maxf(1.0, 1.5 * scale))
		"holes":
			var hole := BookTheme.color(theme, "hole", Ink.HOLE)
			for f in [0.2, 0.5, 0.8]:
				var c := r.position + Vector2(26.0 * scale, r.size.y * f)
				Ink.disc(ci, c + Vector2(1.5, 2) * scale, 11.0 * scale, Color(0, 0, 0, 0.08))
				Ink.disc(ci, c, 11.0 * scale, hole)
		"coffee_ring":
			var c := r.position + Vector2(r.size.x * 0.78, r.size.y * 0.3)
			var brown := BookTheme.color(theme, "stain", Color("8a5a2b"))
			Ink.arc(ci, c, 70.0 * scale, 0.3, TAU - 0.4, 48, Color(brown, 0.16), maxf(1.5, 7.0 * scale))
			Ink.arc(ci, c + Vector2(4, 3) * scale, 66.0 * scale, 1.0, TAU - 0.2, 48, Color(brown, 0.08), maxf(1.0, 3.0 * scale))
		"glue_strip":
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 18.0 * scale)), Color(0, 0, 0, 0.05))
		"chalk_ledge":
			var h := 22.0 * scale
			ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - h), Vector2(r.size.x, h)), Color("8a6a48"))
			ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - h), Vector2(r.size.x, 3.0 * scale)), Color(1, 1, 1, 0.15))
			# A few stubs of chalk lying on the ledge.
			for i in 3:
				var x := r.position.x + r.size.x * (0.2 + 0.3 * i)
				ci.draw_rect(Rect2(Vector2(x, r.end.y - h - 6.0 * scale), Vector2(28.0 * scale, 7.0 * scale)),
					[Color("f4f1e6"), Color("f2a7b8"), Color("a7d0f2")][i])
		"desktop_icons":
			_desktop_icons(ci, r, scale)
		"phone_apps":
			_phone_apps(ci, r, scale)
		"arcade_credit":
			_arcade_credit(ci, r, scale)
		"neon_signs":
			_neon_signs(ci, r, scale)


## A column of old desktop icons down the left side: a folder, the Recycle Bin, a notepad.
static func _desktop_icons(ci: CanvasItem, r: Rect2, scale: float) -> void:
	if r.size.y < 600.0:
		return # Too small (a Bookshelf thumbnail): just the wallpaper.
	var ink := Color(Ink.PLAYER, 0.5)
	var names := ["My Doodles", "Recycle Bin", "notes.txt"]
	for i in 3:
		var c := r.position + Vector2(52.0, 250.0 + 120.0 * i) * scale
		var s := 22.0 * scale
		match i:
			0: # A yellow folder.
				ci.draw_rect(Rect2(c + Vector2(-s, -s * 0.55), Vector2(s * 0.8, s * 0.3)), Color("e9c65a", 0.7))
				ci.draw_rect(Rect2(c + Vector2(-s, -s * 0.35), Vector2(s * 2.0, s * 1.2)), Color("f2d46e", 0.7))
				ci.draw_rect(Rect2(c + Vector2(-s, -s * 0.35), Vector2(s * 2.0, s * 1.2)), ink, false, maxf(1.0, 1.5 * scale))
			1: # A wire bin with a crumpled page in it.
				var bin := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.6), c + Vector2(s * 0.8, -s * 0.6), c + Vector2(s * 0.6, s * 0.85), c + Vector2(-s * 0.6, s * 0.85)])
				ci.draw_colored_polygon(bin, Color("dfe6ea", 0.7))
				ci.draw_polyline(bin + PackedVector2Array([bin[0]]), ink, maxf(1.0, 1.5 * scale))
				for k in 3:
					var x := c.x + (k - 1) * s * 0.4
					ci.draw_line(Vector2(x, c.y - s * 0.45), Vector2(x * 0.9 + c.x * 0.1, c.y + s * 0.75), Color(ink, 0.3), 1.0)
				Ink.disc(ci, c + Vector2(s * 0.1, -s * 0.7), s * 0.35, Color(1, 1, 1, 0.75))
			2: # A notepad page with lines.
				ci.draw_rect(Rect2(c + Vector2(-s * 0.75, -s * 0.8), Vector2(s * 1.5, s * 1.7)), Color(1, 1, 1, 0.75))
				ci.draw_rect(Rect2(c + Vector2(-s * 0.75, -s * 0.8), Vector2(s * 1.5, s * 1.7)), ink, false, maxf(1.0, 1.5 * scale))
				for k in 4:
					var ly := c.y - s * 0.4 + k * s * 0.32
					ci.draw_line(Vector2(c.x - s * 0.5, ly), Vector2(c.x + s * 0.5, ly), Color(ink, 0.4), 1.0)
		if scale >= 0.6:
			Ink.text(ci, c + Vector2(0, s * 1.75), names[i], int(17 * scale), Color(Ink.PLAYER, 0.55))


## A column of rounded phone app icons down the left side: a camera, a chat app, a clock.
static func _phone_apps(ci: CanvasItem, r: Rect2, scale: float) -> void:
	if r.size.y < 600.0:
		return # Too small (a Bookshelf thumbnail): just the wallpaper.
	var names := ["Camera", "Chats", "Clock"]
	var fills := [Color("8f95a8"), Color("49b86f"), Color("2c2f3a")]
	var a := 0.55
	for i in 3:
		var c := r.position + Vector2(52.0, 250.0 + 120.0 * i) * scale
		var s := 24.0 * scale
		var box := Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0)
		_rounded(ci, box, s * 0.45, Color(fills[i], a))
		var white := Color(1, 1, 1, 0.85 * a)
		match i:
			0: # A camera: a body with a big lens.
				ci.draw_rect(Rect2(c + Vector2(-s * 0.6, -s * 0.35), Vector2(s * 1.2, s * 0.8)), white)
				Ink.disc(ci, c + Vector2(0, s * 0.05), s * 0.3, Color(fills[0], a))
				Ink.disc(ci, c + Vector2(0, s * 0.05), s * 0.17, white)
			1: # A speech bubble.
				_rounded(ci, Rect2(c + Vector2(-s * 0.6, -s * 0.5), Vector2(s * 1.2, s * 0.8)), s * 0.3, white)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, s * 0.25), c + Vector2(-s * 0.5, s * 0.6), c + Vector2(0, s * 0.28)]), white)
			2: # A clock face.
				Ink.disc(ci, c, s * 0.62, white)
				ci.draw_line(c, c + Vector2(0, -s * 0.45), Color(fills[2], a), maxf(1.0, 2.0 * scale))
				ci.draw_line(c, c + Vector2(s * 0.3, s * 0.1), Color(fills[2], a), maxf(1.0, 2.0 * scale))
		Ink.text(ci, c + Vector2(0, s * 1.75), names[i], int(13 * scale), Color(Ink.PLAYER, 0.5))


## A rectangle with rounded corners, filled.
static func _rounded(ci: CanvasItem, box: Rect2, radius: float, color: Color) -> void:
	radius = minf(radius, minf(box.size.x, box.size.y) * 0.5)
	ci.draw_rect(Rect2(box.position + Vector2(radius, 0), Vector2(box.size.x - radius * 2.0, box.size.y)), color)
	ci.draw_rect(Rect2(box.position + Vector2(0, radius), Vector2(radius, box.size.y - radius * 2.0)), color)
	ci.draw_rect(Rect2(Vector2(box.end.x - radius, box.position.y + radius), Vector2(radius, box.size.y - radius * 2.0)), color)
	for corner in [box.position + Vector2(radius, radius), Vector2(box.end.x - radius, box.position.y + radius),
			box.end - Vector2(radius, radius), Vector2(box.position.x + radius, box.end.y - radius)]:
		Ink.disc(ci, corner, radius, color)


## Arcade screen extras: a few pixel stars, and "CREDIT 00" / "PRESS START" in blocky letters
## near the bottom.
static func _arcade_credit(ci: CanvasItem, r: Rect2, scale: float) -> void:
	var px := 4.0 * scale
	var stars := [Vector2(0.12, 0.22), Vector2(0.86, 0.18), Vector2(0.7, 0.42), Vector2(0.08, 0.62), Vector2(0.92, 0.7), Vector2(0.3, 0.9)]
	for i in stars.size():
		var c: Vector2 = r.position + r.size * stars[i]
		var col := Color(1, 1, 1, 0.35) if i % 2 == 0 else Color(1.0, 0.35, 0.82, 0.35)
		ci.draw_rect(Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px)), col)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			ci.draw_rect(Rect2(c + d * px - Vector2(px, px) * 0.5, Vector2(px, px)), Color(col, col.a * 0.5))
	if r.size.y < 600.0:
		return # Too small (a Bookshelf thumbnail).
	var y := r.end.y - 240.0 * scale
	Ink.text(ci, Vector2(r.position.x + 90.0 * scale, y), "CREDIT 00", int(22 * scale), Color(0.36, 0.95, 0.42, 0.45))
	Ink.text(ci, Vector2(r.end.x - 110.0 * scale, y), "PRESS START", int(22 * scale), Color(1.0, 0.82, 0.25, 0.45))


## Neon City: two glowing signs on the left side ("HOTEL" going down, "OPEN" in a box).
static func _neon_signs(ci: CanvasItem, r: Rect2, scale: float) -> void:
	if r.size.y < 600.0:
		return # Too small (a Bookshelf thumbnail): just the skyline.
	var cyan := Color("7cf7ff")
	var pink := Color("ff5ad1")
	var x := r.position.x + 44.0 * scale
	var word := "HOTEL"
	for i in word.length():
		var p := Vector2(x, r.position.y + (250.0 + 46.0 * i) * scale)
		Ink.glow_dot(ci, p + Vector2(0, -10) * scale, 26.0 * scale, cyan, 0.35)
		Ink.text(ci, p, word[i], int(38 * scale), Color(cyan, 0.85))
	var box := Rect2(r.position + Vector2(18.0, 540.0) * scale, Vector2(92.0, 44.0) * scale)
	var pts := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position])
	Ink.glow(ci, pts, pink, 10.0 * scale, 0.4)
	Ink.line(ci, pts, Color(pink, 0.85), 2.0 * scale)
	Ink.glow_dot(ci, box.get_center(), 40.0 * scale, pink, 0.3)
	Ink.text(ci, box.get_center() + Vector2(0, 11) * scale, "OPEN", int(30 * scale), Color(pink, 0.9))
