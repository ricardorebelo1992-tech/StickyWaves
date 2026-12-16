class_name InkEffect
extends Node2D
## Short-lived ink effects: splats, sword slashes, staff blasts and damage numbers.

enum Kind { SPLAT, SLASH, BLAST, TEXT }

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
			var c := Color(Ink.PLAYER, 0.9 * (1.0 - t))
			var g := Color(color, 0.45 * (1.0 - t))
			var base := direction.angle()
			var sweep := clampf(t * 3.0, 0.0, 1.0)
			for r in [size * 0.75, size * 0.95]:
				var pts := PackedVector2Array()
				for j in 10:
					var a := base - spread + 2.0 * spread * sweep * j / 9.0
					pts.append(Vector2.from_angle(a) * r)
				draw_polyline(pts, g, 10.0, true)
				Ink.stroke(self, pts, c, 2.2, _seed + int(r), 1.5)
		Kind.BLAST:
			var r := size * (1.0 - pow(1.0 - t, 3.0))
			draw_circle(Vector2.ZERO, r, Color(color, 0.25 * (1.0 - t)))
			Ink.circle(self, Vector2.ZERO, r, Color(Ink.PLAYER, 1.0 - t), 2.5, Ink.boil_seed(_seed), 3.0)
			Ink.circle(self, Vector2.ZERO, r * 0.7, Color(color, 1.0 - t), 2.0, Ink.boil_seed(_seed + 1), 4.0)
		Kind.TEXT:
			Ink.text(self, Vector2.ZERO, label, 26, Color(color, 1.0 - t * t))
