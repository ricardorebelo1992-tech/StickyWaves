class_name RedrawPen
extends Node2D
## A fountain pen that flies onto the page, follows the stroke being redrawn
## (its nib at `position`), then lifts away once the Doodle is whole again.

var target := Vector2.ZERO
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
	queue_redraw()


func _draw() -> void:
	var s := Ink.boil_seed(31)
	var ink := Color(Ink.PLAYER, _alpha)
	# Leaned to the right like a right hand holds it; a little scratch-wobble while writing.
	var lean := 0.62 + sin(_time * 22.0) * (0.0 if _leaving else 0.04)
	draw_set_transform(Vector2.ZERO, lean, Vector2.ONE)
	# Body: barrel from the grip up, then the cap end.
	var barrel := PackedVector2Array([Vector2(-7, -30), Vector2(7, -30), Vector2(8, -120), Vector2(-8, -120), Vector2(-7, -30)])
	draw_colored_polygon(barrel, Color(0.16, 0.2, 0.34, 0.92 * _alpha))
	Ink.stroke(self, barrel, ink, 2.4, s, 0.5)
	# Gold band and clip.
	draw_rect(Rect2(-8, -60, 16, 6), Color(Ink.HIGHLIGHT, _alpha))
	Ink.stroke(self, PackedVector2Array([Vector2(8, -112), Vector2(12, -108), Vector2(12, -72)]), ink, 2.0, s + 3, 0.4)
	# Grip section narrowing to the nib.
	var grip := PackedVector2Array([Vector2(-7, -30), Vector2(-5, -14), Vector2(5, -14), Vector2(7, -30)])
	draw_colored_polygon(grip, Color(0.1, 0.1, 0.12, 0.9 * _alpha))
	var nib := PackedVector2Array([Vector2(-5, -14), Vector2(0, 0), Vector2(5, -14)])
	draw_colored_polygon(nib, Color(0.85, 0.75, 0.45, _alpha))
	Ink.stroke(self, nib, ink, 1.8, s + 5, 0.3)
	draw_line(Vector2(0, -12), Vector2(0, -3), ink, 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _leaving:
		draw_circle(Vector2.ZERO, 2.2, ink)
