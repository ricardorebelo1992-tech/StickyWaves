class_name EnemyShot
extends Node2D
## An ink blot thrown by a ranged Scribble, or a Bow Scribble's arrow. It flies in a
## straight line and splats if it reaches the Doodle.

var source := "" ## Which Scribble type threw it.
var kind := "blot" ## "blot" (ink ball), "arrow" (a Bow Scribble's arrow), "error" (a pop-up's error message)
## "bubble" (a Typing Bubble's nasty message), "pixel" (an arcade block shot) or "spark" (a
## neon spark from The Broken Sign).
## "copy" (The Mirror: a grey copy of one of your own weapons, `weapon_type`) or "letter" (a
## Backwards Letter's letter, the wrong way round) or "note" (The Metronome: a black eighth note).
var weapon_type := ""
var shooter: Enemy = null ## Who threw it (an Eraser Shield flicks the shots it rubs out back at them).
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
	if kind == "error":
		# A tiny error dialog: a white box with a red title bar and a red X in a circle.
		var wob := sin(Time.get_ticks_msec() / 90.0 + _seed) * 0.15
		draw_set_transform(Vector2.ZERO, wob, Vector2.ONE)
		var box := Rect2(-13, -10, 26, 20)
		draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0, 0, 0, 0.15))
		draw_rect(box, Color(1, 1, 1, 0.97))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 5)), color)
		Ink.disc(self, Vector2(-5, 3), 4.2, Ink.HIT)
		draw_line(Vector2(-7, 1), Vector2(-3, 5), Color.WHITE, 1.4)
		draw_line(Vector2(-3, 1), Vector2(-7, 5), Color.WHITE, 1.4)
		draw_line(Vector2(1, 1), Vector2(10, 1), Color(0.3, 0.3, 0.35), 1.2)
		draw_line(Vector2(1, 5), Vector2(7, 5), Color(0.3, 0.3, 0.35), 1.2)
		Ink.stroke(self, PackedVector2Array([box.position, box.position + Vector2(box.size.x, 0), box.end, box.position + Vector2(0, box.size.y), box.position]), color.darkened(0.4), 1.6, Ink.boil_seed(_seed), 0.3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if kind == "spark":
		# A buzzing four-pointed neon spark.
		var spin := Time.get_ticks_msec() / 120.0 + _seed
		Ink.glow_dot(self, Vector2.ZERO, 18.0, color, 0.6)
		for k in 4:
			var d := Vector2.from_angle(spin + k * PI * 0.5)
			draw_line(-d * 2.0, d * 11.0, Color(1, 1, 1, 0.9), 2.0)
		Ink.disc(self, Vector2.ZERO, 3.5, color)
		return
	if kind == "copy" and weapon_type != "":
		# A reflection of your own weapon, spinning at you, with a glint.
		var spin := _life * 9.0
		Ink.glow_dot(self, Vector2.ZERO, 20.0, Color(0.85, 0.9, 1.0), 0.5)
		draw_set_transform(Vector2.ZERO, spin, Vector2(-1, 1))
		WeaponArt.draw(self, weapon_type, Color(0.8, 0.85, 0.95), 0.4, 0.0, 0.0, _seed, Color(0.35, 0.36, 0.44))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if kind == "note":
		# A black eighth note tumbling at you: head, stem and flag, with a white edge to read on paper.
		draw_set_transform(Vector2.ZERO, sin(_life * 7.0 + _seed) * 0.4, Vector2.ONE)
		for pass_i in 2:
			var c := Color(1, 1, 1, 0.75) if pass_i == 0 else Color(0.12, 0.12, 0.2)
			var wd := 6.0 if pass_i == 0 else 2.6
			draw_set_transform(Vector2(-4, 5), sin(_life * 7.0 + _seed) * 0.4 - 0.4, Vector2(1.0, 0.72))
			Ink.disc(self, Vector2.ZERO, 7.0 + (2.0 if pass_i == 0 else 0.0), c)
			draw_set_transform(Vector2.ZERO, sin(_life * 7.0 + _seed) * 0.4, Vector2.ONE)
			draw_line(Vector2(2, 4), Vector2(2, -16), c, wd)
			draw_polyline(PackedVector2Array([Vector2(2, -16), Vector2(9, -10), Vector2(10, -4)]), c, wd)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if kind == "letter":
		# A little letter written backwards, tumbling.
		draw_set_transform(Vector2.ZERO, sin(_life * 8.0 + _seed) * 0.5, Vector2(-1, 1))
		var ch := String(["R", "K", "E", "S", "N"][_seed % 5])
		var tw := Ink.FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string_outline(Ink.FONT, Vector2(-tw * 0.5, 9), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 5, Color(1, 1, 1, 0.7))
		draw_string(Ink.FONT, Vector2(-tw * 0.5, 9), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if kind == "pixel":
		# A chunky plus-shaped block of pixels that flickers between two colors.
		var px := 5.0
		var c := color if int(Time.get_ticks_msec() / 80.0 + _seed) % 2 == 0 else Color(1, 1, 1)
		Ink.glow_dot(self, Vector2.ZERO, 16.0, color, 0.5)
		for d in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_rect(Rect2(d * px - Vector2(px, px) * 0.5, Vector2(px, px)), c)
		return
	if kind == "bubble":
		# A small chat bubble with an angry "#!?" in it, wobbling as it flies.
		var wob := sin(Time.get_ticks_msec() / 80.0 + _seed) * 0.2
		draw_set_transform(Vector2.ZERO, wob, Vector2.ONE)
		var r := 9.0
		var box := Rect2(-15, -10, 30, 20)
		draw_colored_polygon(PackedVector2Array([Vector2(-8, 8), Vector2(-14, 16), Vector2(-2, 9)]), color)
		draw_rect(Rect2(box.position + Vector2(r, 0), Vector2(box.size.x - r * 2.0, box.size.y)), color)
		Ink.disc(self, box.position + Vector2(r, r), r + 0.5, color)
		Ink.disc(self, Vector2(box.end.x - r, box.position.y + r), r + 0.5, color)
		Ink.text(self, Vector2(0, 5), "#!?", 14, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var back := -velocity.normalized()
	for i in 3:
		Ink.disc(self, back * (7.0 + i * 6.0), 3.0 - i * 0.8, Color(color, 0.55 - i * 0.15))
	Ink.disc(self, Vector2.ZERO, 7.0, color)
	Ink.circle(self, Vector2.ZERO, 7.5, color.darkened(0.4), 2.0, Ink.boil_seed(_seed), 1.5)
