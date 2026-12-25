class_name Bomb
extends Node2D
## A bomb-family weapon's throw: lobbed in an arc to a spot, it lands, its fuse fizzes for a
## moment, then it blows up (Chalk Dust Bomb, Water Balloon, Ink Grenade; "The Big One" skill).
## Scribbles can walk out of the way while the fuse burns, so it pays to throw at crowds.

var battlefield: Battlefield
var weapon_type := "chalk_bomb" ## Which weapon drawing to show while it flies.
var from := Vector2.ZERO
var to := Vector2.ZERO
var flight := 0.55 ## Seconds in the air.
var fuse := 0.6 ## Seconds on the ground before it blows.
var radius := 70.0
var damage := 10.0
var element := ""
var bonus := {}
var color := Color.WHITE
var glow := 0.5
var puddle_radius := 0.0 ## Ink Grenade: leaves a poison puddle this big.
var puddle_life := 0.0
var puddle_damage := 0.0
var big := 1.0 ## Drawing scale (The Big One is huge).
var pull := 0.0 ## Black Hole Bomb: while its fuse burns it drags Scribbles in this fast.
var stamp := false ## A stamp-family weapon: drops straight down, slams at once and leaves its mark.
var _t := 0.0
var _seed := 0


func _ready() -> void:
	_seed = randi() % 100000
	position = from


func _process(delta: float) -> void:
	if not battlefield.combat_active():
		queue_free()
		return
	_t += delta
	if _t < flight:
		var k := _t / flight
		position = from.lerp(to, k)
	else:
		position = to
		if _t >= flight + fuse:
			_explode()
			return
		if pull > 0.0:
			for e in battlefield.enemies:
				if e.is_special or e.dying:
					continue
				var d := position - e.body_center()
				if d.length() < radius * 2.2 and d.length() > 6.0:
					e.position += d.normalized() * minf(pull * delta, d.length())
	queue_redraw()


func _explode() -> void:
	battlefield.blast(position, radius, damage, color, null, element, bonus)
	battlefield.shake(3.0 + 4.0 * (big - 1.0) + radius * 0.02)
	if element != "":
		battlefield.spawn_splat(position, Color(String(Balance.element(element).get("color", "#888888")), 0.5), radius * 0.45)
	if stamp:
		var mark := battlefield.spawn_trap("mark", weapon_type, position, puddle_damage, element, bonus, puddle_radius, puddle_life, color, glow)
		mark.slows = false
		Audio.play("wax_sizzle" if weapon_type == "wax_seal" else "stamp_thunk", 0.1)
		queue_free()
		return
	if puddle_radius > 0.0:
		battlefield.spawn_trap("puddle", weapon_type, position, puddle_damage, element, bonus, puddle_radius, puddle_life, color, glow)
	queue_free()


## Height above the ground while flying: a lob.
func _lift() -> float:
	if _t >= flight:
		return 0.0
	if stamp:
		var f := _t / flight
		return 260.0 * (1.0 - f * f) # falls straight, faster and faster
	var k := _t / flight
	return sin(k * PI) * (90.0 + from.distance_to(to) * 0.25)


func _draw() -> void:
	var landed := _t >= flight
	# Its shadow on the paper, and a dashed ring showing where it'll blow once it lands.
	Ink.disc(self, Vector2.ZERO, 9.0 * big, Color(0, 0, 0, 0.15))
	if landed:
		var k := clampf((_t - flight) / fuse, 0.0, 1.0)
		# In the weapon's own colour (red rings mean danger to the Doodle), dashed like a target.
		var ring := color.darkened(0.25)
		Ink.disc(self, Vector2.ZERO, radius, Color(color, 0.04 + 0.08 * k))
		var n := 16
		for i in n:
			if i % 2 == 0:
				Ink.arc(self, Vector2.ZERO, radius, TAU * i / n, TAU * (i + 1) / n, 3, Color(ring, 0.35 + 0.4 * k), 2.0, false)
	if landed and pull > 0.0:
		# The pull: purple streaks spiralling in from round the edge of the blast.
		for arm in 5:
			var pts := PackedVector2Array()
			for i in 10:
				var q := float(i) / 9.0
				pts.append(Vector2.from_angle(arm * TAU / 5.0 + _t * 4.0 + q * 2.2) * radius * 2.0 * (1.0 - 0.85 * q))
			Ink.line(self, pts, Color("8a6bff", 0.5), 2.0)
	if stamp:
		# Pad down, coming down on its shadow, which grows darker as it nears.
		var f := clampf(_t / flight, 0.0, 1.0)
		Ink.disc(self, Vector2.ZERO, radius * (0.4 + 0.5 * f), Color(0, 0, 0, 0.06 + 0.12 * f))
		draw_set_transform(Vector2(0, -_lift() - 14.0), PI * 0.5, Vector2.ONE * 1.5)
		WeaponArt.draw(self, weapon_type, color, glow, 1.0, 0.0, Ink.boil_seed(_seed))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var spin := 0.0 if landed else _t * 9.0
	draw_set_transform(Vector2(0, -_lift() - 8.0 * big), spin, Vector2.ONE * big)
	WeaponArt.draw(self, weapon_type, color, glow, 1.0, 0.0, Ink.boil_seed(_seed))
	if landed and fmod(_t * 8.0, 1.0) < 0.5:
		# The fuse sparks.
		Ink.disc(self, Vector2(16, -9), 3.5, Color("ffb020"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
