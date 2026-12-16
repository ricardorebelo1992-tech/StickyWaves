class_name EnemyShot
extends Node2D
## An ink blot thrown by a ranged Scribble. It flies at the Doodle and splats on hit.

var source := "" ## Which Scribble type threw it.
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
	position += velocity * delta
	if position.distance_to(battlefield.ring.position) <= battlefield.player_radius + 6.0:
		battlefield.hurt_player(damage, source)
		battlefield.spawn_splat(position, color, 9.0)
		queue_free()
		return
	if _life > 6.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var back := -velocity.normalized()
	for i in 3:
		draw_circle(back * (7.0 + i * 6.0), 3.0 - i * 0.8, Color(color, 0.55 - i * 0.15))
	draw_circle(Vector2.ZERO, 7.0, color)
	Ink.circle(self, Vector2.ZERO, 7.5, color.darkened(0.4), 2.0, Ink.boil_seed(_seed), 1.5)
