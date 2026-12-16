class_name Paper
extends Node2D
## The notebook page: ruled lines, a red margin and punched holes.

const RULE_SPACING := 44.0
const MARGIN_X := 64.0


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	Settings.changed.connect(queue_redraw)


func _draw() -> void:
	var r := get_viewport_rect()
	draw_rect(r, Ink.PAPER)
	var y := RULE_SPACING * 2.5
	while y < r.size.y:
		draw_line(Vector2(0, y), Vector2(r.size.x, y), Ink.RULE, 2.0)
		y += RULE_SPACING
	draw_line(Vector2(MARGIN_X, 0), Vector2(MARGIN_X, r.size.y), Ink.MARGIN, 2.0)
	draw_line(Vector2(MARGIN_X + 5, 0), Vector2(MARGIN_X + 5, r.size.y), Color(Ink.MARGIN, 0.25), 1.5)
	for f in [0.2, 0.5, 0.8]:
		var c := Vector2(26, r.size.y * f)
		draw_circle(c + Vector2(1.5, 2), 11.0, Color(0, 0, 0, 0.08))
		draw_circle(c, 11.0, Ink.HOLE)
