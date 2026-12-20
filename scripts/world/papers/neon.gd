extends RefCounted
## Neon City at night: a dark sky fading to purple near the bottom, and a skyline of buildings
## drawn as glowing tube outlines (pink and cyan) with a few lit windows.

const PINK := Color("ff5ad1")
const CYAN := Color("7cf7ff")


static func draw(ci: CanvasItem, r: Rect2, theme: Dictionary, scale := 1.0) -> void:
	var base := BookTheme.color(theme, "base", Color("0d0b1a"))
	ci.draw_rect(r, base)
	var bands := 10
	for i in bands:
		var k := float(i) / bands
		var y := r.position.y + r.size.y * (0.5 + 0.5 * k)
		ci.draw_rect(Rect2(Vector2(r.position.x, y), Vector2(r.size.x, r.size.y * 0.05 + 1.0)), Color(0.45, 0.15, 0.55, 0.07 * k))
	# The skyline along the bottom: a row of buildings of different heights.
	var x := r.position.x - 10.0 * scale
	var i := 0
	var ground := r.end.y
	while x < r.end.x:
		var w := (70.0 + Ink.rand01(91, i) * 90.0) * scale
		var h := (140.0 + Ink.rand01(97, i) * 260.0) * scale
		var b := Rect2(Vector2(x, ground - h), Vector2(w - 8.0 * scale, h))
		ci.draw_rect(b, Color(0.05, 0.04, 0.1, 0.9))
		var col := PINK if i % 2 == 0 else CYAN
		var outline := PackedVector2Array([Vector2(b.position.x, ground), b.position, Vector2(b.end.x, b.position.y), Vector2(b.end.x, ground)])
		Ink.glow(ci, outline, col, maxf(4.0, 10.0 * scale), 0.35)
		Ink.line(ci, outline, Color(col, 0.75), maxf(1.0, 2.0 * scale))
		# A few lit windows.
		var wx := b.position.x + 10.0 * scale
		while wx < b.end.x - 14.0 * scale:
			var wy := b.position.y + 16.0 * scale
			while wy < ground - 20.0 * scale:
				if Ink.rand01(int(wx * 3.0 + wy), i) < 0.22:
					ci.draw_rect(Rect2(Vector2(wx, wy), Vector2(8, 10) * scale), Color(1.0, 0.85, 0.45, 0.35))
				wy += 26.0 * scale
			wx += 20.0 * scale
		x += w
		i += 1
	# A few stars.
	for k in 14:
		var p := r.position + Vector2(Ink.rand01(13, k), Ink.rand01(17, k) * 0.5) * r.size
		ci.draw_rect(Rect2(p, Vector2(2, 2) * maxf(1.0, scale * 1.5)), Color(1, 1, 1, 0.3))
