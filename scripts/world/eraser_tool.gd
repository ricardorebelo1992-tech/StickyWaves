class_name EraserTool
extends Node2D
## A pink school eraser that comes onto the page and rubs the Doodle out with its
## corner, stroke by stroke (the pen's redraw in reverse), shedding crumbs, then lifts
## away. `target` is where its rubbing corner is; the node's origin is that corner.

var target := Vector2.ZERO
var rubbing := false
var _alpha := 0.0
var _leaving := false
var _time := 0.0
var _crumbs: Array[Dictionary] = [] ## {pos, vel, age, floor, size}
var _puffs: Array[Dictionary] = [] ## {pos, age, size}: dust left when it lifts off.
const SCALE := 1.1
const CRUMB_LIFE := 1.4


func _ready() -> void:
	z_index = 5


func leave() -> void:
	_leaving = true
	rubbing = false
	# A puff of eraser dust where the Doodle was.
	for i in 7:
		_puffs.append({"pos": target + Vector2(randf_range(-40, 40), randf_range(-50, 10)), "age": randf_range(-0.1, 0.05), "size": randf_range(16, 30)})


func _process(delta: float) -> void:
	_time += delta
	if _leaving:
		position += Vector2(-280, -320) * delta
		_alpha = move_toward(_alpha, 0.0, delta * 2.5)
	else:
		_alpha = move_toward(_alpha, 1.0, delta * 4.0)
		# Small, quick scrubs right on the line it is rubbing out.
		var rub := Vector2(sin(_time * 34.0) * 7.0, cos(_time * 27.0) * 4.0) if rubbing else Vector2.ZERO
		position = position.lerp(target + rub, minf(1.0, delta * 24.0))
		if rubbing and randf() < 0.6:
			# Rolled-up eraser crumbs flick off the rubbing corner and drop to the page.
			var from := position + Vector2(randf_range(-10, 10), randf_range(-4, 6))
			_crumbs.append({"pos": from, "vel": Vector2(randf_range(-130, 130), randf_range(-120, 0)), "age": 0.0,
				"floor": from.y + randf_range(20, 70), "size": randf_range(2.0, 4.2)})
	for c in _crumbs:
		c["age"] += delta
		if c["pos"].y < c["floor"]:
			c["vel"] += Vector2(0, 700) * delta
			c["pos"] += c["vel"] * delta
		else:
			c["pos"].y = c["floor"] # Landed: it sits there until it fades.
	_crumbs = _crumbs.filter(func(c: Dictionary) -> bool: return c["age"] < CRUMB_LIFE)
	for p in _puffs:
		p["age"] += delta
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return p["age"] < 0.8)
	if _leaving and _alpha <= 0.0 and _crumbs.is_empty() and _puffs.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	var s := Ink.boil_seed(41)
	for p in _puffs:
		var k: float = clampf(p["age"] / 0.8, 0.0, 1.0)
		if k > 0.0:
			Ink.disc(self, p["pos"] - position + Vector2(0, -k * 20.0), p["size"] * (0.6 + k), Color(0.75, 0.7, 0.72, 0.35 * (1.0 - k)))
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		var a: float = (1.0 - smoothstep(0.6, 1.0, c["age"] / CRUMB_LIFE)) * 0.9
		var r: float = c["size"]
		draw_line(p - Vector2(r, 0), p + Vector2(r, 0.5), Color(0.8, 0.42, 0.5, a), r * 0.9)
		draw_line(p - Vector2(r, 0), p + Vector2(r, 0.5), Color(0.45, 0.4, 0.45, a * 0.5), 1.0)
	var ink := Color(Ink.PLAYER, _alpha)
	# Held at a slant from above, its worn bottom-left corner on the page (at the origin),
	# so the block stays above the part of the Doodle still left to rub out.
	var tilt := -0.65 + sin(_time * 34.0) * (0.07 if rubbing else 0.0)
	draw_set_transform_matrix(Transform2D(tilt, Vector2.ONE * SCALE, 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(46, -18)))
	# Pink rubber block with a blue paper sleeve, like a classic school eraser.
	var body := Rect2(-46, -26, 92, 44)
	draw_rect(body, Color(0.93, 0.55, 0.62, 0.95 * _alpha))
	draw_rect(Rect2(-14, -28, 52, 48), Color(0.27, 0.45, 0.78, 0.95 * _alpha))
	draw_line(Vector2(-14, -28), Vector2(-14, 20), Color(1, 1, 1, 0.5 * _alpha), 2.0)
	var outline := PackedVector2Array([Vector2(-46, -26), Vector2(46, -26), Vector2(46, 18), Vector2(-46, 18), Vector2(-46, -26)])
	Ink.stroke(self, outline, ink, 2.6, s, 0.6)
	# Worn, rounded rubbing corner.
	draw_rect(Rect2(-46, 12, 30, 6), Color(0.8, 0.38, 0.46, _alpha))
	draw_rect(Rect2(-46, -4, 6, 22), Color(0.8, 0.38, 0.46, _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
