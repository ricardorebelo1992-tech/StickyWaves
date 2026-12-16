class_name InkEffect
extends Node2D
## Short-lived ink effects: splats, sword slashes, staff blasts and damage numbers.

enum Kind { SPLAT, SLASH, BLAST, TEXT, ZAP, BEAM, PULSE }

var kind: Kind = Kind.SPLAT
var duration := 0.5
var color := Color.BLACK
var size := 10.0
var direction := Vector2.RIGHT
var spread := 0.5
var label := ""
var _life := 0.0
var _seed := 0


func _ready() -> void:
	_seed = randi() % 100000


func _process(delta: float) -> void:
	_life += delta
	if _life >= duration:
		queue_free()
		return
	if kind == Kind.TEXT:
		position.y -= 45.0 * delta
	queue_redraw()


func _draw() -> void:
	var t := _life / duration
	match kind:
		Kind.SPLAT:
			# Pops in fast, then slowly fades: the page gets messier as you fight.
			var pop := clampf(_life / 0.08, 0.0, 1.0)
			var c := Color(color, 0.5 * (1.0 - t))
			draw_circle(Vector2.ZERO, size * pop, c)
			for i in 6:
				var a := Ink.rand01(_seed, i) * TAU
				var d := size * (1.1 + Ink.rand01(_seed, i + 10) * 1.2) * pop
				draw_circle(Vector2.from_angle(a) * d, size * (0.15 + Ink.rand01(_seed, i + 20) * 0.3), c)
		Kind.SLASH:
			# A highlighter wedge sweeping across the swing, edged with an ink arc.
			var base := direction.angle()
			var sweep := clampf(t * 3.0, 0.0, 1.0)
			var fade := 1.0 - t
			var wedge := PackedVector2Array([Vector2.ZERO])
			var arc := PackedVector2Array()
			for j in 13:
				var a := base - spread + 2.0 * spread * sweep * j / 12.0
				wedge.append(Vector2.from_angle(a) * size)
				arc.append(Vector2.from_angle(a) * size)
			if sweep > 0.05:
				draw_colored_polygon(wedge, Color(color, 0.22 * fade))
				Ink.glow(self, arc, color, 4.0, 1.4 * fade)
				Ink.stroke(self, arc, Color(Ink.PLAYER, 0.9 * fade), 2.4, _seed, 1.5)
				var inner := PackedVector2Array()
				for p in arc:
					inner.append(p * 0.82)
				Ink.stroke(self, inner, Color(Ink.PLAYER, 0.5 * fade), 1.6, _seed + 9, 1.5)
		Kind.BLAST:
			var r := size * (1.0 - pow(1.0 - t, 3.0))
			var halo := r * 1.2 # A soft burst of the rarity color instead of a flat disc.
			draw_texture_rect(Ink.soft_brush(), Rect2(-Vector2(halo, halo), Vector2(halo, halo) * 2.0), false, Color(color, 0.5 * (1.0 - t)))
			Ink.circle(self, Vector2.ZERO, r, Color(Ink.PLAYER, 1.0 - t), 2.5, Ink.boil_seed(_seed), 3.0)
			Ink.circle(self, Vector2.ZERO, r * 0.7, Color(color, 1.0 - t), 2.0, Ink.boil_seed(_seed + 1), 4.0)
		Kind.TEXT:
			Ink.text(self, Vector2.ZERO, label, int(size) if size > 12.0 else 26, Color(color, 1.0 - t * t))
		Kind.BEAM:
			# A highlighter stripe out along `direction`, thinning as it fades.
			var pts := PackedVector2Array([Vector2.ZERO, direction])
			Ink.glow(self, pts, color, size, 1.4 * (1.0 - t))
			draw_line(Vector2.ZERO, direction, Color(color, 0.55 * (1.0 - t)), size * (1.0 - t * 0.6))
			draw_line(Vector2.ZERO, direction, Color(Ink.PLAYER, 0.6 * (1.0 - t)), 1.6)
		Kind.PULSE:
			# A ring that swells out to the aura's edge.
			var r := size * (0.3 + 0.7 * (1.0 - pow(1.0 - t, 2.0)))
			draw_circle(Vector2.ZERO, r, Color(color, 0.12 * (1.0 - t)))
			Ink.circle(self, Vector2.ZERO, r, Color(color.darkened(0.2), 0.8 * (1.0 - t)), 3.0, Ink.boil_seed(_seed), 3.0)
		Kind.ZAP:
			# A highlighter zig-zag from here to `direction` (the other end, relative).
			var n := 6
			var pts := PackedVector2Array()
			var side := direction.orthogonal().normalized()
			for j in n + 1:
				var off := 0.0 if j == 0 or j == n else (Ink.rand_signed(_seed, j) * 12.0)
				pts.append(direction * (float(j) / n) + side * off)
			Ink.glow(self, pts, color, 3.0, 1.2 * (1.0 - t))
			draw_polyline(pts, Color(color.darkened(0.3), 1.0 - t), 2.2, true)
