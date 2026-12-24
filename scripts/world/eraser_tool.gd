class_name EraserTool
extends Node2D
## A pink school eraser that comes onto the page and rubs the Doodle out with its
## corner, stroke by stroke (the pen's redraw in reverse), shedding crumbs, then lifts
## away. `target` is where its rubbing corner is; the node's origin is that corner.

var target := Vector2.ZERO
var rubbing := false
var digital := false ## In the digital world: a selection box dragged over the Doodle, then Delete.
var touch := false ## On the phone: a finger swiping the Doodle away, sparkles instead of crumbs.
var pixel := false ## In the Arcade: a blocky 8-bit eraser that leaves square crumbs.
var chalk := false ## On the Chalkboard: a felt board duster that wipes the Doodle into a chalky smear.
var _trail: Array = []
const FINGER := preload("res://scripts/world/finger.gd")
var _anchor := Vector2.INF ## Where the selection drag started (digital).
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
		var rub := Vector2(sin(_time * 34.0) * 7.0, cos(_time * 27.0) * 4.0) if rubbing and not digital else Vector2.ZERO
		if touch and rubbing:
			rub = Vector2(sin(_time * 9.0) * 46.0, 0.0) # Big side-to-side swipes.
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
	if touch:
		FINGER.track(_trail, position, delta, 0.3)
	if _leaving and _alpha <= 0.0 and _crumbs.is_empty() and _puffs.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if pixel:
		_draw_pixel_eraser()
		return
	if chalk:
		_draw_duster()
		return
	if touch:
		_draw_swipe()
		return
	if digital:
		_draw_select()
		return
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


## The digital eraser: a dashed selection box dragged down over the Doodle, the cursor at its
## corner, a "Delete" key pressed, and the bits it deletes flying off as pixels.
func _draw_select() -> void:
	var a := _alpha
	if _anchor == Vector2.INF:
		_anchor = target + Vector2(-60, -30)
	var box := Rect2(_anchor, Vector2.ZERO).expand(position + Vector2(60, 20))
	var local := Rect2(box.position - position, box.size)
	if not _leaving:
		draw_rect(local, Color(0.25, 0.5, 0.95, 0.12 * a))
		var march := fmod(_time * 30.0, 12.0)
		var corners := [local.position, local.position + Vector2(local.size.x, 0), local.end, local.position + Vector2(0, local.size.y)]
		for k in 4:
			var p0: Vector2 = corners[k]
			var p1: Vector2 = corners[(k + 1) % 4]
			var length := p0.distance_to(p1)
			var d := march
			while d < length:
				draw_line(p0.lerp(p1, d / length), p0.lerp(p1, minf(d + 6.0, length) / length), Color(0.1, 0.25, 0.7, 0.9 * a), 2.0)
				d += 12.0
		# The cursor dragging the box's corner.
		var c := local.end
		var arrow := PackedVector2Array([c, c + Vector2(0, 30), c + Vector2(8, 23), c + Vector2(14, 36), c + Vector2(19, 33),
			c + Vector2(13, 21), c + Vector2(23, 21), c])
		draw_colored_polygon(arrow, Color(1, 1, 1, a))
		draw_polyline(arrow, Color(0.05, 0.05, 0.08, a), 2.0)
		# A "Delete" key being pressed beside it.
		var press := 2.0 if fmod(_time, 0.5) < 0.25 else 0.0
		var key := Rect2(local.end + Vector2(30, -10 + press), Vector2(62, 30))
		draw_rect(Rect2(key.position + Vector2(0, 5 - press), key.size), Color(0.45, 0.45, 0.5, a))
		draw_rect(key, Color(0.93, 0.93, 0.9, a))
		draw_rect(key, Color(0.1, 0.1, 0.12, a), false, 1.6)
		Ink.text(self, key.position + Vector2(31, 21), "Delete", 16, Color(0.1, 0.1, 0.12, a))
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		var fade: float = (1.0 - smoothstep(0.6, 1.0, c["age"] / CRUMB_LIFE)) * 0.9
		var r: float = c["size"] * 1.3
		draw_rect(Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)), Color(Ink.PLAYER, fade))
	for pf in _puffs:
		var k: float = clampf(pf["age"] / 0.8, 0.0, 1.0)
		if k > 0.0:
			var sz: float = pf["size"] * 0.35 * (1.0 - k)
			draw_rect(Rect2(pf["pos"] - position + Vector2(0, -k * 30.0) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0.25, 0.5, 0.95, 0.6 * (1.0 - k)))


## The phone eraser: a finger swiping side to side, the bits it wipes off flying away as little
## glowing sparks.
func _draw_swipe() -> void:
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		var fade: float = (1.0 - smoothstep(0.5, 1.0, c["age"] / CRUMB_LIFE)) * 0.9
		Ink.disc(self, p, c["size"] * 1.6, Color(0.42, 0.55, 1.0, 0.25 * fade))
		Ink.disc(self, p, c["size"] * 0.7, Color(1, 1, 1, fade))
	for pf in _puffs:
		var k: float = clampf(pf["age"] / 0.8, 0.0, 1.0)
		if k > 0.0:
			Ink.disc(self, pf["pos"] - position + Vector2(0, -k * 30.0), pf["size"] * 0.3 * (1.0 - k), Color(0.42, 0.55, 1.0, 0.5 * (1.0 - k)))
	FINGER.draw(self, position, _trail, _alpha, Color("ff7a9a"), 0.3)


## The Arcade's eraser: a pink-and-blue block of pixels; the Doodle comes off as square crumbs.
func _draw_pixel_eraser() -> void:
	var a := _alpha
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		var fade: float = (1.0 - smoothstep(0.6, 1.0, c["age"] / CRUMB_LIFE)) * 0.9
		var r: float = c["size"] * 1.4
		draw_rect(Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)), Color(Ink.PLAYER, fade))
	for pf in _puffs:
		var k: float = clampf(pf["age"] / 0.8, 0.0, 1.0)
		if k > 0.0:
			var sz: float = pf["size"] * 0.4 * (1.0 - k)
			draw_rect(Rect2(pf["pos"] - position + Vector2(0, -k * 30.0) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(1.0, 0.48, 0.66, 0.6 * (1.0 - k)))
	var px := 7.0
	var rows := ["..bbbbbbb", ".bbbbbbbb", "ppppbbbbb", "ppppbbbbb", "pppppppp.", "PPPPPPP.."]
	var cols := {"b": Color("4a7ee0", a), "p": Color("ff8fb5", a), "P": Color("d9668e", a)}
	var origin := Vector2(-2, -rows.size()) * px
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			if row[x] != ".":
				draw_rect(Rect2(origin + Vector2(x, y) * px, Vector2(px + 0.5, px + 0.5)), cols[row[x]])


## The Chalkboard's eraser: a wooden board duster with grey felt; what it wipes becomes a pale
## chalk smear and drifting dust instead of rubber crumbs.
func _draw_duster() -> void:
	var a := _alpha
	for c in _crumbs:
		var p: Vector2 = c["pos"] - position
		var fade: float = (1.0 - smoothstep(0.4, 1.0, c["age"] / CRUMB_LIFE)) * 0.35
		Ink.disc(self, p, c["size"] * 2.6, Color(0.95, 0.95, 0.92, fade))
	for pf in _puffs:
		var k: float = clampf(pf["age"] / 0.8, 0.0, 1.0)
		if k > 0.0:
			Ink.disc(self, pf["pos"] - position + Vector2(0, -k * 16.0), pf["size"] * (0.9 + k), Color(0.92, 0.92, 0.88, 0.3 * (1.0 - k)))
	var tilt := -0.3 + sin(_time * 20.0) * (0.05 if rubbing else 0.0)
	draw_set_transform_matrix(Transform2D(tilt, Vector2.ONE * SCALE, 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(40, -20)))
	draw_rect(Rect2(-50, -6, 100, 20), Color(0.55, 0.56, 0.58, 0.95 * a)) # The felt.
	for k in 9:
		draw_line(Vector2(-46 + k * 11, -4), Vector2(-46 + k * 11, 12), Color(0.45, 0.46, 0.48, a), 1.0)
	draw_rect(Rect2(-50, -30, 100, 26), Color(0.66, 0.47, 0.3, 0.97 * a)) # The wooden back.
	draw_rect(Rect2(-50, -30, 100, 26), Color(Ink.PLAYER, a), false, 2.0)
	draw_line(Vector2(-40, -20), Vector2(40, -20), Color(0.5, 0.34, 0.2, a), 2.0)
	draw_rect(Rect2(-50, 10, 100, 4), Color(1, 1, 1, 0.55 * a)) # Chalk on the felt.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
