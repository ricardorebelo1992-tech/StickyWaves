class_name Projectile
extends Node2D
## An arrow (bow), an ink orb that bursts on impact (staff) or an ink drop (quill).

var battlefield: Battlefield
var kind := "bow"
var velocity := Vector2.ZERO
var damage := 1.0
var max_range := 500.0
var aoe_radius := 0.0
var glow_color := Color.WHITE
var glow_strength := 0.5
var element := "" ## Fire, frost, spark, ink...: applied to every Scribble it hits.
var bonus := {} ## The weapon's hit extras (crit, vs bosses).
var pierce := 1 ## How many Scribbles an arrow passes through (a Legendary bow: 3).
var _travelled := 0.0
var _hit: Dictionary = {}
var _seed := 0


func _ready() -> void:
	_seed = randi() % 100000


func _process(delta: float) -> void:
	var step := velocity * delta
	position += step
	_travelled += step.length()
	var hit: Enemy = null
	var radius := 10.0 if kind == "staff" else 6.0
	for e in battlefield.enemies:
		if not _hit.has(e) and e.is_targetable() and e.touches(position, radius):
			hit = e
			break
	if hit != null:
		if hit.blocks(velocity):
			# Blocked by a shield: arrows glance off, orbs burst on the shield and splash
			# everyone else nearby.
			battlefield.spawn_block(position)
			if aoe_radius > 0.0:
				battlefield.blast(position, aoe_radius, damage, glow_color, hit, element, bonus)
			queue_free()
			return
		if aoe_radius > 0.0:
			battlefield.blast(position, aoe_radius, damage, glow_color, null, element, bonus)
		else:
			hit.take_hit(damage, velocity, 90.0, element, bonus)
			battlefield.spawn_splat(hit.body_center(), hit.ink_color, 7.0)
			_hit[hit] = true
			if _hit.size() < pierce:
				return # A piercing arrow keeps flying.
		queue_free()
		return
	if _travelled >= max_range:
		if aoe_radius > 0.0:
			battlefield.blast(position, aoe_radius, damage, glow_color, null, element, bonus)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var s := Ink.boil_seed(_seed)
	if kind == "bow":
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		var shaft := PackedVector2Array([Vector2(-18, 0), Vector2(6, 0)])
		Ink.glow(self, shaft, glow_color, 2.0, glow_strength)
		Ink.stroke(self, shaft, Ink.PLAYER, 2.2, s, 0.6)
		Ink.stroke(self, PackedVector2Array([Vector2(0, -4), Vector2(6, 0), Vector2(0, 4)]), Ink.PLAYER, 2.2, s + 3, 0.4)
		Ink.stroke(self, PackedVector2Array([Vector2(-18, 0), Vector2(-22, -4)]), Ink.PLAYER, 1.6, s + 5, 0.3)
		Ink.stroke(self, PackedVector2Array([Vector2(-18, 0), Vector2(-22, 4)]), Ink.PLAYER, 1.6, s + 7, 0.3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif kind == "quill":
		# A small teardrop of ink with a glowing trail.
		var back := -velocity.normalized()
		Ink.glow_dot(self, Vector2.ZERO, 5.0, glow_color, glow_strength)
		draw_line(Vector2.ZERO, back * 12.0, Color(glow_color, 0.5), 2.5)
		draw_circle(Vector2.ZERO, 4.0, Ink.PLAYER)
		draw_colored_polygon(PackedVector2Array([back.orthogonal() * 3.5, back * 9.0, -back.orthogonal() * 3.5]), Ink.PLAYER)
	else:
		var back := -velocity.normalized()
		for i in 3:
			draw_circle(back * (8.0 + i * 7.0), 3.5 - i, Color(glow_color, 0.5 - i * 0.12))
		Ink.glow_dot(self, Vector2.ZERO, 7.0, glow_color, glow_strength + 0.3)
		draw_circle(Vector2.ZERO, 6.0, Color(Ink.PLAYER, 0.85))
		Ink.circle(self, Vector2.ZERO, 7.0, Ink.PLAYER, 2.0, s, 1.2)
