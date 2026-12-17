class_name EnemyShot
extends Node2D
## An ink blot thrown by a ranged Scribble, or a Bow Scribble's arrow. It flies in a
## straight line and splats if it reaches the Doodle.

var source := "" ## Which Scribble type threw it.
var kind := "blot" ## "blot" (ink ball) or "arrow" (a Bow Scribble's arrow).
var battlefield: Battlefield
var velocity := Vector2.ZERO
var damage := 1.0
var color := Color.BLACK
var _life := 0.0
var _seed := 0


func _ready() -> void:
	_seed = randi() % 100000


func _process(delta: float) -> void:
	_life += delta
	position += (velocity + battlefield.events.wind) * delta
	if position.distance_to(battlefield.ring.position) <= battlefield.player_radius + 6.0:
		battlefield.hurt_player(damage, source)
		Sketchbook.bump("shots_taken")
		battlefield.spawn_splat(position, color, 9.0)
		queue_free()
		return
	if _life > 6.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if kind == "arrow":
		var s := Ink.boil_seed(_seed)
		var ink := color.darkened(0.3)
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		Ink.glow(self, PackedVector2Array([Vector2(-20, 0), Vector2(6, 0)]), Ink.HIT, 2.0, 0.4)
		Ink.stroke(self, PackedVector2Array([Vector2(-20, 0), Vector2(6, 0)]), ink, 2.4, s, 0.6)
		Ink.stroke(self, PackedVector2Array([Vector2(0, -4), Vector2(7, 0), Vector2(0, 4)]), ink, 2.4, s + 3, 0.4)
		Ink.stroke(self, PackedVector2Array([Vector2(-20, 0), Vector2(-24, -4)]), ink, 1.6, s + 5, 0.3)
		Ink.stroke(self, PackedVector2Array([Vector2(-20, 0), Vector2(-24, 4)]), ink, 1.6, s + 7, 0.3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var back := -velocity.normalized()
	for i in 3:
		Ink.disc(self, back * (7.0 + i * 6.0), 3.0 - i * 0.8, Color(color, 0.55 - i * 0.15))
	Ink.disc(self, Vector2.ZERO, 7.0, color)
	Ink.circle(self, Vector2.ZERO, 7.5, color.darkened(0.4), 2.0, Ink.boil_seed(_seed), 1.5)
