class_name EraserTool
extends Node2D
## A big pink school eraser that comes onto the page and rubs the Doodle out,
## shedding crumbs, then lifts away. `target` is where it rubs.

var target := Vector2.ZERO
var rubbing := false
var _alpha := 0.0
var _leaving := false
var _time := 0.0
var _crumbs: Array[Dictionary] = [] ## {pos, vel, age}


func _ready() -> void:
	z_index = 5


func leave() -> void:
	_leaving = true
	rubbing = false


func _process(delta: float) -> void:
	_time += delta
	if _leaving:
		position += Vector2(-280, -320) * delta
		_alpha = move_toward(_alpha, 0.0, delta * 2.5)
	else:
		_alpha = move_toward(_alpha, 1.0, delta * 4.0)
		var rub := Vector2(sin(_time * 18.0) * 26.0, cos(_time * 9.0) * 22.0) if rubbing else Vector2.ZERO
		position = position.lerp(target + rub, minf(1.0, delta * 16.0))
		if rubbing and randf() < 0.6:
			_crumbs.append({"pos": position + Vector2(randf_range(-30, 30), 14),
				"vel": Vector2(randf_range(-90, 90), randf_range(-40, 30)), "age": 0.0})
	for c in _crumbs:
		c["age"] += delta
		c["vel"] += Vector2(0, 420) * delta
		c["pos"] += c["vel"] * delta
	_crumbs = _crumbs.filter(func(c: Dictionary) -> bool: return c["age"] < 0.7)
	if _leaving and _alpha <= 0.0 and _crumbs.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	var s := Ink.boil_seed(41)
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		draw_circle(p, 2.6, Color(0.85, 0.45, 0.52, (1.0 - c["age"] / 0.7) * 0.9))
	var ink := Color(Ink.PLAYER, _alpha)
	draw_set_transform(Vector2.ZERO, -0.35 + sin(_time * 18.0) * (0.06 if rubbing else 0.0), Vector2.ONE)
	# Pink rubber block with a blue paper sleeve, like a classic school eraser.
	var body := Rect2(-46, -26, 92, 44)
	draw_rect(body, Color(0.93, 0.55, 0.62, 0.95 * _alpha))
	draw_rect(Rect2(-14, -28, 52, 48), Color(0.27, 0.45, 0.78, 0.95 * _alpha))
	draw_line(Vector2(-14, -28), Vector2(-14, 20), Color(1, 1, 1, 0.5 * _alpha), 2.0)
	var outline := PackedVector2Array([Vector2(-46, -26), Vector2(46, -26), Vector2(46, 18), Vector2(-46, 18), Vector2(-46, -26)])
	Ink.stroke(self, outline, ink, 2.6, s, 0.6)
	# Worn, rounded rubbing edge.
	draw_rect(Rect2(-46, 12, 32, 6), Color(0.8, 0.38, 0.46, _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
