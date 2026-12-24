class_name RedrawPen
extends Node2D
## A fountain pen that flies onto the page, follows the stroke being redrawn
## (its nib at `position`), then lifts away once the Doodle is whole again.

var target := Vector2.ZERO
var digital := false ## In the digital world: a mouse cursor with a pencil tool instead of a pen.
var touch := false ## On the phone: a fingertip drawing with a swipe trail.
var pixel := false ## In the Arcade: an 8-bit pencil made of squares.
var chalk := false ## On the Chalkboard: a stick of chalk, dusting as it writes.
var _trail: Array = []
const FINGER := preload("res://scripts/world/finger.gd")
var _alpha := 0.0
var _leaving := false
var _time := 0.0


func _ready() -> void:
	target = position
	z_index = 5


func leave() -> void:
	_leaving = true


func _process(delta: float) -> void:
	_time += delta
	if _leaving:
		position += Vector2(260, -360) * delta
		_alpha = move_toward(_alpha, 0.0, delta * 2.5)
		if _alpha <= 0.0:
			queue_free()
	else:
		_alpha = move_toward(_alpha, 1.0, delta * 3.0)
		position = position.lerp(target, minf(1.0, delta * 14.0))
	if touch:
		FINGER.track(_trail, position, delta)
	queue_redraw()


func _draw() -> void:
	if pixel:
		_draw_pixel_pencil()
		return
	if chalk:
		_draw_chalk()
		return
	if touch:
		FINGER.draw(self, position, _trail, _alpha, Color("6a8cff"))
		return
	if digital:
		_draw_cursor()
		return
	var s := Ink.boil_seed(31)
	var ink := Color(Ink.PLAYER, _alpha)
	# Leaned to the right like a right hand holds it; a little scratch-wobble while writing.
	var lean := 0.62 + sin(_time * 22.0) * (0.0 if _leaving else 0.04)
	draw_set_transform(Vector2.ZERO, lean, Vector2.ONE)
	# Body: barrel from the grip up, then the cap end.
	var barrel := PackedVector2Array([Vector2(-7, -30), Vector2(7, -30), Vector2(8, -120), Vector2(-8, -120), Vector2(-7, -30)])
	Ink.fill(self, barrel, Color(0.16, 0.2, 0.34, 0.92 * _alpha))
	Ink.stroke(self, barrel, ink, 2.4, s, 0.5)
	# Gold band and clip.
	draw_rect(Rect2(-8, -60, 16, 6), Color(Ink.HIGHLIGHT, _alpha))
	Ink.stroke(self, PackedVector2Array([Vector2(8, -112), Vector2(12, -108), Vector2(12, -72)]), ink, 2.0, s + 3, 0.4)
	# Grip section narrowing to the nib.
	var grip := PackedVector2Array([Vector2(-7, -30), Vector2(-5, -14), Vector2(5, -14), Vector2(7, -30)])
	Ink.fill(self, grip, Color(0.1, 0.1, 0.12, 0.9 * _alpha))
	var nib := PackedVector2Array([Vector2(-5, -14), Vector2(0, 0), Vector2(5, -14)])
	Ink.fill(self, nib, Color(0.85, 0.75, 0.45, _alpha))
	Ink.stroke(self, nib, ink, 1.8, s + 5, 0.3)
	draw_line(Vector2(0, -12), Vector2(0, -3), ink, 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _leaving:
		Ink.disc(self, Vector2.ZERO, 2.2, ink)


## A paint program's cursor: a white arrow with a tiny pencil tool under it, its tip at the origin.
func _draw_cursor() -> void:
	var a := _alpha
	var arrow := PackedVector2Array([Vector2(0, 0), Vector2(0, 34), Vector2(9, 26), Vector2(16, 41), Vector2(22, 38),
		Vector2(15, 24), Vector2(26, 24), Vector2(0, 0)])
	draw_set_transform(Vector2(2, 3), 0.0, Vector2.ONE)
	draw_colored_polygon(arrow, Color(0, 0, 0, 0.18 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_colored_polygon(arrow, Color(1, 1, 1, a))
	draw_polyline(arrow, Color(0.05, 0.05, 0.08, a), 2.0)
	# The pencil tool badge.
	draw_set_transform(Vector2(30, 44), -0.8, Vector2.ONE)
	draw_rect(Rect2(-3, -16, 6, 16), Color("f2c230", a))
	draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(0, 6)]), Color("e8c9a0", a))
	draw_rect(Rect2(-3, -19, 6, 3), Color("e0828f", a))
	draw_rect(Rect2(-3, -19, 6, 25), Color(0.1, 0.1, 0.1, a), false, 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Arcade's pencil: a chunky 8-bit pencil drawn as a staircase of squares, its tip at the origin.
func _draw_pixel_pencil() -> void:
	var px := 6.0
	var a := _alpha
	var cols := {"t": Color(0.1, 0.1, 0.12, a), "w": Color("e8c9a0", a), "y": Color("f2c230", a), "Y": Color("c99a1a", a),
		"g": Color("b8b8c8", a), "p": Color("ff7aa8", a)}
	# Each step up-right along the diagonal is one row of the pencil, from the tip to the eraser end.
	var rows := ["t", "ww", "wwy", "yyY", "yyY", "yyY", "yyY", "yyY", "ggg", "pp"]
	for i in rows.size():
		var row := String(rows[i])
		for k in row.length():
			var p := Vector2(i + k * 0.5, -i + k * 0.5) * px + Vector2(0, -px)
			draw_rect(Rect2(p, Vector2(px + 0.5, px + 0.5)), cols[row[k]])
	if not _leaving:
		draw_rect(Rect2(Vector2(-2, -2), Vector2(4, 4)), Color(Ink.PLAYER, a))


## The Chalkboard's pen: a white stick of chalk held at a slant, worn to a point, with a little
## dust falling off the tip while it writes.
func _draw_chalk() -> void:
	var a := _alpha
	var lean := 0.62 + sin(_time * 22.0) * (0.0 if _leaving else 0.05)
	draw_set_transform(Vector2.ZERO, lean, Vector2.ONE)
	var stick := PackedVector2Array([Vector2(-3, -4), Vector2(3, -4), Vector2(8, -18), Vector2(8, -92), Vector2(-8, -92), Vector2(-8, -18)])
	draw_colored_polygon(stick, Color(0.96, 0.95, 0.9, 0.95 * a))
	Ink.line(self, stick + PackedVector2Array([stick[0]]), Color(0.7, 0.7, 0.68, a), 1.6)
	for k in 4:
		draw_line(Vector2(-8, -34 - k * 15), Vector2(8, -30 - k * 15), Color(0.8, 0.8, 0.76, 0.6 * a), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _leaving:
		for k in 4:
			var y := fmod(_time * 60.0 + k * 9.0, 34.0)
			Ink.disc(self, Vector2(sin(_time * 7.0 + k) * 6.0 + k * 2.0, y), 1.6, Color(1, 1, 1, 0.5 * a * (1.0 - y / 34.0)))
