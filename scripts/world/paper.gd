class_name Paper
extends Node2D
## The page the fight happens on. Its style changes with the notebook world:
##   lined:  ruled lines, a red margin and punched holes (Lines 1–10)
##   graph:  a fine square grid (Lines 11–20)
##   napkin: soft white with an embossed diamond pattern and a coffee ring (21–30)
##   sticky: a yellow sticky-note pad with faint lines (31+)

var style := "lined"

const RULE_SPACING := 44.0
const MARGIN_X := 64.0


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	Settings.changed.connect(queue_redraw)


func set_style(value: String) -> void:
	style = value
	queue_redraw()


func _draw() -> void:
	var r := get_viewport_rect()
	match style:
		"graph":
			draw_rect(r, Ink.PAPER)
			var step := 28.0
			var x := 0.0
			while x < r.size.x:
				draw_line(Vector2(x, 0), Vector2(x, r.size.y), Color(Ink.RULE, Ink.RULE.a * (1.0 if int(x / step) % 5 == 0 else 0.45)), 1.0)
				x += step
			var gy := 0.0
			while gy < r.size.y:
				draw_line(Vector2(0, gy), Vector2(r.size.x, gy), Color(Ink.RULE, Ink.RULE.a * (1.0 if int(gy / step) % 5 == 0 else 0.45)), 1.0)
				gy += step
			return
		"napkin":
			draw_rect(r, Ink.PAPER.lerp(Color.WHITE, 0.0 if Ink.night else 0.5))
			var d := 36.0
			var k := -r.size.y
			while k < r.size.x:
				draw_line(Vector2(k, 0), Vector2(k + r.size.y, r.size.y), Color(Ink.PENCIL, 0.08), 1.0)
				draw_line(Vector2(k + r.size.y, 0), Vector2(k, r.size.y), Color(Ink.PENCIL, 0.08), 1.0)
				k += d
			# A coffee ring someone left behind.
			var c := Vector2(r.size.x * 0.78, r.size.y * 0.3)
			Ink.arc(self, c, 70.0, 0.3, TAU - 0.4, 48, Color("8a5a2b", 0.16), 7.0)
			Ink.arc(self, c + Vector2(4, 3), 66.0, 1.0, TAU - 0.2, 48, Color("8a5a2b", 0.08), 3.0)
			return
		"sticky":
			draw_rect(r, Ink.PAPER if Ink.night else Color("fbf1b0"))
			var sy := RULE_SPACING * 2.5
			while sy < r.size.y:
				draw_line(Vector2(0, sy), Vector2(r.size.x, sy), Color(Ink.RULE, Ink.RULE.a * 0.5), 1.5)
				sy += RULE_SPACING
			draw_rect(Rect2(0, 0, r.size.x, 18), Color(0, 0, 0, 0.05)) # The glue strip.
			return
	draw_rect(r, Ink.PAPER)
	var y := RULE_SPACING * 2.5
	while y < r.size.y:
		draw_line(Vector2(0, y), Vector2(r.size.x, y), Ink.RULE, 2.0)
		y += RULE_SPACING
	draw_line(Vector2(MARGIN_X, 0), Vector2(MARGIN_X, r.size.y), Ink.MARGIN, 2.0)
	draw_line(Vector2(MARGIN_X + 5, 0), Vector2(MARGIN_X + 5, r.size.y), Color(Ink.MARGIN, 0.25), 1.5)
	for f in [0.2, 0.5, 0.8]:
		var c := Vector2(26, r.size.y * f)
		Ink.disc(self, c + Vector2(1.5, 2), 11.0, Color(0, 0, 0, 0.08))
		Ink.disc(self, c, 11.0, Ink.HOLE)
