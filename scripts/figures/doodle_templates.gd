class_name DoodleTemplates
extends RefCounted
## Starter drawings for the Doodle Studio's "Draw anything": a cat, a robot, a ghost, a knight
## and a blob, in pencil ink only (the player colours them with the pens and bucket they have).
## Same format as a saved "free" drawing (DoodleSkin): unit box, y = -1 the top, +1 the feet.
## The ghost and the blob have no legs, so in a fight they get the added walking legs.

const IDS := ["cat", "robot", "ghost", "knight", "blob"]
const W := 0.32 ## Medium pen.
const FINE := 0.2

static var _cache: Dictionary = {}


## Template `id`'s strokes (a fresh copy, safe to edit), or [] if there is none.
static func strokes(id: String) -> Array:
	if not _cache.has(id):
		var made: Array = []
		match id:
			"cat": made = _cat()
			"robot": made = _robot()
			"ghost": made = _ghost()
			"knight": made = _knight()
			"blob": made = _blob()
		_cache[id] = made
	return (_cache[id] as Array).duplicate(true)


static func _st(pts: Array[Vector2], w := W) -> Dictionary:
	var p: Array = []
	for q in pts:
		p.append_array([snappedf(clampf(q.x, -1.0, 1.0), 0.001), snappedf(clampf(q.y, -1.0, 1.0), 0.001)])
	return {"c": "ink", "w": w, "p": p}


static func _line(a: Vector2, b: Vector2, w := W) -> Dictionary:
	return _st([a, b], w)


static func _dot(c: Vector2, w := 0.5) -> Dictionary:
	return _st([c], w)


## An ellipse (closed), from angle `from` round by `turn`.
static func _oval(c: Vector2, r: Vector2, n := 22, from := 0.0, turn := TAU, w := W) -> Dictionary:
	var pts: Array[Vector2] = []
	for i in n + 1:
		var a := from + turn * i / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return _st(pts, w)


static func _box(a: Vector2, b: Vector2, w := W) -> Dictionary:
	return _st([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a], w)


static func _cat() -> Array:
	var out: Array = []
	out.append(_oval(Vector2(0.05, 0.35), Vector2(0.55, 0.3)))
	# Head with two pointy ears.
	out.append(_st([Vector2(-0.62, -0.12), Vector2(-0.7, -0.55), Vector2(-0.48, -0.32), Vector2(-0.22, -0.32),
		Vector2(0.0, -0.55), Vector2(-0.04, -0.1), Vector2(-0.1, 0.05), Vector2(-0.35, 0.12),
		Vector2(-0.58, 0.04), Vector2(-0.62, -0.12)]))
	out.append(_dot(Vector2(-0.45, -0.12), 0.4))
	out.append(_dot(Vector2(-0.18, -0.12), 0.4))
	out.append(_st([Vector2(-0.36, -0.0), Vector2(-0.31, 0.04), Vector2(-0.26, -0.0)], FINE))
	for side in [-1.0, 1.0]:
		out.append(_line(Vector2(-0.31 + side * 0.08, 0.0), Vector2(-0.31 + side * 0.42, -0.05), FINE))
	# Tail curling up.
	out.append(_st([Vector2(0.58, 0.3), Vector2(0.8, 0.2), Vector2(0.85, -0.05), Vector2(0.75, -0.25), Vector2(0.62, -0.2)]))
	for x in [-0.35, -0.15, 0.25, 0.45]:
		out.append(_line(Vector2(x, 0.6), Vector2(x, 1.0)))
	return out


static func _robot() -> Array:
	var out: Array = []
	out.append(_box(Vector2(-0.4, -0.75), Vector2(0.4, -0.25)))
	out.append(_line(Vector2(0.0, -0.75), Vector2(0.0, -0.92)))
	out.append(_dot(Vector2(0.0, -0.95), 0.45))
	out.append(_box(Vector2(-0.24, -0.6), Vector2(-0.08, -0.45), FINE))
	out.append(_box(Vector2(0.08, -0.6), Vector2(0.24, -0.45), FINE))
	out.append(_line(Vector2(-0.18, -0.34), Vector2(0.18, -0.34), FINE))
	out.append(_box(Vector2(-0.5, -0.18), Vector2(0.5, 0.45)))
	out.append(_oval(Vector2(0.0, 0.12), Vector2(0.13, 0.13), 14, 0.0, TAU, FINE))
	for side in [-1.0, 1.0]:
		out.append(_st([Vector2(side * 0.5, -0.05), Vector2(side * 0.78, 0.15), Vector2(side * 0.78, 0.38)]))
		out.append(_box(Vector2(side * 0.3 - 0.1, 0.45), Vector2(side * 0.3 + 0.1, 1.0)))
	return out


static func _ghost() -> Array:
	var out: Array = []
	var pts: Array[Vector2] = []
	# Dome, sides, then a gently wavy hem (floating: it gets walking legs in a fight).
	for i in 15:
		var a := PI + PI * i / 14.0
		pts.append(Vector2(cos(a) * 0.55, -0.25 + sin(a) * 0.6))
	pts.append(Vector2(0.55, 0.45))
	for i in 9:
		var x := 0.55 - 1.1 * (i + 1) / 9.0
		pts.append(Vector2(x, 0.45 + (0.07 if i % 2 == 0 else 0.0)))
	pts.append(pts[0])
	out.append(_st(pts))
	out.append(_oval(Vector2(-0.2, -0.3), Vector2(0.09, 0.13), 12))
	out.append(_oval(Vector2(0.2, -0.3), Vector2(0.09, 0.13), 12))
	out.append(_oval(Vector2(0.0, 0.0), Vector2(0.1, 0.08), 12, 0.0, TAU, FINE))
	return out


static func _knight() -> Array:
	var out: Array = []
	# Helmet with a visor slit and a plume.
	out.append(_st([Vector2(-0.28, -0.3), Vector2(-0.3, -0.62), Vector2(-0.15, -0.8), Vector2(0.15, -0.8),
		Vector2(0.3, -0.62), Vector2(0.28, -0.3), Vector2(-0.28, -0.3)]))
	out.append(_line(Vector2(-0.2, -0.55), Vector2(0.2, -0.55), FINE))
	out.append(_st([Vector2(0.0, -0.8), Vector2(0.12, -0.96), Vector2(0.32, -0.98)], FINE))
	# Body and shield.
	out.append(_st([Vector2(-0.3, -0.25), Vector2(0.3, -0.25), Vector2(0.25, 0.4), Vector2(-0.25, 0.4), Vector2(-0.3, -0.25)]))
	out.append(_st([Vector2(-0.62, -0.1), Vector2(-0.3, -0.1), Vector2(-0.3, 0.2), Vector2(-0.46, 0.38), Vector2(-0.62, 0.2), Vector2(-0.62, -0.1)]))
	out.append(_line(Vector2(-0.46, -0.02), Vector2(-0.46, 0.26), FINE))
	# Sword held up on the right.
	out.append(_line(Vector2(0.3, 0.0), Vector2(0.55, 0.05)))
	out.append(_line(Vector2(0.6, 0.1), Vector2(0.6, -0.7)))
	out.append(_line(Vector2(0.48, -0.0), Vector2(0.72, -0.0)))
	for x in [-0.14, 0.14]:
		out.append(_line(Vector2(x, 0.4), Vector2(x, 1.0)))
		out.append(_line(Vector2(x, 1.0), Vector2(x + 0.12, 1.0)))
	return out


static func _blob() -> Array:
	var out: Array = []
	var pts: Array[Vector2] = []
	for i in 25:
		var a := TAU * i / 24.0
		var wob := 1.0 + 0.06 * sin(a * 3.0)
		pts.append(Vector2(cos(a) * 0.68 * wob, 0.3 + sin(a) * 0.58 * wob))
	out.append(_st(pts))
	out.append(_dot(Vector2(-0.22, 0.12), 0.5))
	out.append(_dot(Vector2(0.22, 0.12), 0.5))
	out.append(_oval(Vector2(0.0, 0.32), Vector2(0.22, 0.14), 12, 0.2, PI - 0.4))
	return out
