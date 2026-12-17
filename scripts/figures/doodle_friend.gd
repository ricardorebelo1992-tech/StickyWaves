class_name DoodleFriend
extends Node2D
## A Doodle Friend that tags along with the Doodle and helps in its own way:
##   cat:    pounces on a nearby Scribble and scratches it, then trots back
##   plane:  circles overhead, then dive-bombs straight through a line of Scribbles
##   inkpot: sits beside the Doodle and splashes it with fresh ink to heal it
##   bookworm: wriggles beside the Doodle and gobbles an incoming ink blot or arrow
##   bird:   flies to a Scribble and slaps a sticky note on it, freezing it
## With `portrait` set it only idles in place (for the Margin's cards).

var friend_id := "cat"
var battlefield: Battlefield
var portrait := false

var _state := "idle"
var _timer := 1.0
var _time := 0.0
var _target: Enemy
var _velocity := Vector2.ZERO
var _dive_left := 0.0
var _dive_hit: Dictionary = {}
var _orbit := 0.0
var _facing := 1.0
var _bounce := 0.0 ## 1 right after acting, fades out.
var _seed := 0


func _ready() -> void:
	_seed = randi() % 10000


func _def() -> Dictionary:
	return Balance.data["friends"][friend_id]


func _process(delta: float) -> void:
	_time += delta
	_bounce = move_toward(_bounce, 0.0, delta * 2.5)
	queue_redraw()
	if portrait or battlefield == null:
		return
	var def := _def()
	var p := battlefield.player.position
	var fighting := battlefield.combat_active()
	_timer -= delta * (1.0 + GameState.note_bonus("friend_speed")) # "Best Friend" Margin Note
	match friend_id:
		"cat":
			match _state:
				"idle", "return":
					_go_toward(p + Vector2(-70 * battlefield.player.facing, 8), 300.0, delta)
					if fighting and _timer <= 0.0:
						_target = _nearest(p, float(def["range"]))
						if _target != null:
							_state = "pounce"
				"pounce":
					if not is_instance_valid(_target) or _target.dying or not fighting:
						_state = "return"
						return
					var aim := _target.position + Vector2(0, -6)
					_go_toward(aim, 650.0, delta)
					if position.distance_to(aim) < 26.0:
						_target.take_hit(float(def["damage"]) * _power(), aim - p, 140.0)
						battlefield.spawn_splat(aim, Ink.PLAYER, 6.0)
						_bounce = 1.0
						_state = "return"
						_timer = float(def["cooldown"])
		"plane":
			match _state:
				"idle":
					_orbit += delta * 1.3
					var spot := p + Vector2(cos(_orbit) * 140.0, -90.0 + sin(_orbit) * 50.0)
					var step := (spot - position).limit_length(420.0 * delta)
					if step.length() > 0.1:
						_facing = signf(step.x) if absf(step.x) > 0.5 else _facing
					position += step
					_velocity = step / maxf(delta, 0.001)
					if fighting and _timer <= 0.0:
						var t := _nearest(p, float(def["range"]))
						if t != null:
							_velocity = (t.body_center() - position).normalized() * 720.0
							_dive_left = 560.0
							_dive_hit.clear()
							_state = "dive"
							Audio.play("bow")
				"dive":
					var step := _velocity * delta
					position += step
					_dive_left -= step.length()
					_facing = signf(_velocity.x) if absf(_velocity.x) > 0.5 else _facing
					for e in battlefield.enemies:
						if not _dive_hit.has(e) and e.is_targetable() and e.touches(position, 18.0):
							_dive_hit[e] = true
							e.take_hit(float(def["damage"]) * _power(), _velocity, 110.0)
					if _dive_left <= 0.0 or not fighting:
						_state = "idle"
						_timer = float(def["cooldown"])
		"bookworm":
			_go_toward(p + Vector2(-56 * battlefield.player.facing, 14), 220.0, delta)
			if _timer <= 0.0 and fighting:
				for shot in battlefield.incoming_shots():
					if shot.position.distance_to(battlefield.ring.position) < float(def["range"]):
						battlefield.spawn_splat(shot.position, shot.color, 6.0)
						shot.queue_free()
						position = position.lerp(shot.position, 0.5) # Lunges at it.
						_bounce = 1.0
						_timer = float(def["cooldown"])
						Audio.play("block")
						_timer = float(def["cooldown"]) / Sketchbook.friend_power(friend_id) # Bites more often as it levels.
						break
		"bird":
			match _state:
				"idle", "return":
					var t := _time * 2.0
					_go_toward(p + Vector2(40.0 * cos(t * 0.7), -150.0 + 10.0 * sin(t)), 320.0, delta)
					if fighting and _timer <= 0.0:
						_target = _nearest_unstuck(p, float(def["range"]))
						if _target != null:
							_state = "fly"
				"fly":
					if not is_instance_valid(_target) or _target.dying or not fighting:
						_state = "return"
						return
					var aim := _target.position + Vector2(0, -_target.height * 0.55)
					_go_toward(aim, 560.0, delta)
					if position.distance_to(aim) < 20.0:
						_target.stuck = float(def["freeze"]) * _power()
						_bounce = 1.0
						Audio.play("page")
						_state = "return"
						_timer = float(def["cooldown"])
		"inkpot":
			_go_toward(p + Vector2(62 * battlefield.player.facing, 10), 260.0, delta)
			if _timer <= 0.0:
				_timer = float(def["cooldown"])
				if fighting and GameState.hp < GameState.max_hp and GameState.hp > 0.0:
					var amount := GameState.max_hp * float(def["heal_pct"]) * _power()
					GameState.heal(amount)
					_bounce = 1.0
					battlefield.spawn_heal(p + Vector2(0, -battlefield.player.height), amount)


func _power() -> float:
	return Sketchbook.friend_power(friend_id) * GameState.damage_mult


func _go_toward(spot: Vector2, speed: float, delta: float) -> void:
	var step := (spot - position).limit_length(speed * delta)
	if absf(step.x) > 0.5:
		_facing = signf(step.x)
	position += step
	_velocity = step / maxf(delta, 0.001)


func _nearest(from: Vector2, reach: float) -> Enemy:
	var best: Enemy = null
	var best_d := reach
	for e in battlefield.enemies:
		if not e.is_targetable():
			continue
		var d := from.distance_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _nearest_unstuck(from: Vector2, reach: float) -> Enemy:
	var best: Enemy = null
	var best_d := reach
	for e in battlefield.enemies:
		if not e.is_targetable() or e.stuck > 0.0 or e.is_special:
			continue
		var d := from.distance_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _draw() -> void:
	var ink := Ink.PLAYER
	var s := Ink.boil_seed(_seed)
	var moving := _velocity.length() > 20.0
	match friend_id:
		"cat":
			var stretch := 1.35 if _state == "pounce" else 1.0
			var hop := -absf(sin(_time * 12.0)) * 5.0 if moving else 0.0
			draw_set_transform(Vector2(0, hop), 0.0, Vector2(_facing * stretch, 1.0))
			# Body, head with ears, legs and a swishing tail.
			Ink.stroke(self, PackedVector2Array([Vector2(-14, -10), Vector2(-4, -14), Vector2(10, -12), Vector2(14, -8)]), ink, 2.6, s, 0.6)
			Ink.stroke(self, PackedVector2Array([Vector2(-14, -10), Vector2(-2, -5), Vector2(12, -7)]), ink, 2.2, s + 1, 0.5)
			Ink.circle(self, Vector2(17, -17), 7.0, ink, 2.4, s + 2, 0.6)
			Ink.stroke(self, PackedVector2Array([Vector2(12, -21), Vector2(13, -29), Vector2(17, -23), Vector2(22, -29), Vector2(22, -20)]), ink, 2.0, s + 3, 0.4)
			Ink.disc(self, Vector2(19, -18), 1.4, ink)
			var step := sin(_time * 14.0) * 4.0 if moving else 0.0
			for x in [-11.0, -6.0, 7.0, 11.0]:
				var swing: float = step if int(x) % 2 == 0 else -step
				Ink.stroke(self, PackedVector2Array([Vector2(x, -8), Vector2(x + swing, 0)]), ink, 2.0, s + 4 + int(x), 0.3)
			var wag := sin(_time * 3.0) * 6.0
			Ink.stroke(self, PackedVector2Array([Vector2(-14, -10), Vector2(-22, -16), Vector2(-26 + wag * 0.3, -26), Vector2(-22 + wag, -32)]), ink, 2.2, s + 9, 0.5)
		"plane":
			var ang := _velocity.angle() if moving else (0.0 if _facing > 0 else PI)
			var y := sin(_time * 3.0) * 3.0 if not portrait else 0.0
			draw_set_transform(Vector2(0, -20 + y), ang, Vector2.ONE)
			# A folded paper plane: two wings and a centre crease.
			Ink.fill(self, PackedVector2Array([Vector2(16, 0), Vector2(-14, -11), Vector2(-9, 0)]), Color(1, 1, 1, 0.9))
			Ink.fill(self, PackedVector2Array([Vector2(16, 0), Vector2(-14, 9), Vector2(-9, 0)]), Color(0.92, 0.92, 0.92, 0.9))
			Ink.stroke(self, PackedVector2Array([Vector2(16, 0), Vector2(-14, -11), Vector2(-9, 0), Vector2(-14, 9), Vector2(16, 0)]), ink, 2.0, s, 0.4)
			Ink.stroke(self, PackedVector2Array([Vector2(16, 0), Vector2(-9, 0)]), ink, 1.4, s + 1, 0.3)
			if _state == "dive":
				for k in 3:
					Ink.stroke(self, PackedVector2Array([Vector2(-18 - k * 8, -4 + k * 4), Vector2(-26 - k * 8, -4 + k * 4)]), Color(ink, 0.4), 1.4, s + 2 + k, 0.3)
		"inkpot":
			var squash := 1.0 + 0.25 * _bounce
			draw_set_transform(Vector2.ZERO, sin(_time * 2.0) * 0.05, Vector2(squash, 2.0 - squash))
			# A little ink bottle with a face; ink sloshes out when it heals.
			var bottle := PackedVector2Array([Vector2(-11, 0), Vector2(-12, -16), Vector2(-6, -20), Vector2(-6, -26), Vector2(6, -26), Vector2(6, -20), Vector2(12, -16), Vector2(11, 0), Vector2(-11, 0)])
			Ink.fill(self, PackedVector2Array([Vector2(-10, -1), Vector2(-11, -11), Vector2(11, -11), Vector2(10, -1)]), Color("#2a3a8c"))
			Ink.stroke(self, bottle, ink, 2.4, s, 0.5)
			Ink.disc(self, Vector2(-4, -6), 1.6, Color.WHITE)
			Ink.disc(self, Vector2(4, -6), 1.6, Color.WHITE)
			Ink.stroke(self, PackedVector2Array([Vector2(-3, -3), Vector2(0, -1.5), Vector2(3, -3)]), Color.WHITE, 1.2, s + 1, 0.2)
			if _bounce > 0.2:
				for k in 3:
					var d := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.5)
					Ink.disc(self, Vector2(0, -28) + d * 14.0 * (1.2 - _bounce), 3.0 * _bounce, Color("#2a3a8c"))
		"bookworm":
			# A wiggly green worm with round glasses; it opens wide when it bites.
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing * 1.5, 1.5))
			var pts := PackedVector2Array()
			for k in 7:
				var x := -18.0 + k * 5.0
				pts.append(Vector2(x, -5.0 + sin(_time * 6.0 + k * 0.9) * (3.0 if moving or portrait else 1.5)))
			for k in pts.size():
				Ink.disc(self, pts[k], 5.5, Color("#9bd37a"))
			Ink.stroke(self, pts, ink, 1.6, s, 0.3)
			var head := pts[pts.size() - 1] + Vector2(5, -3)
			Ink.disc(self, head, 7.0, Color("#9bd37a"))
			Ink.circle(self, head, 7.0, ink, 2.0, s + 1, 0.4)
			Ink.circle(self, head + Vector2(2, -2), 2.6, ink, 1.2, s + 2, 0.2)
			Ink.circle(self, head + Vector2(-3, -2), 2.6, ink, 1.2, s + 3, 0.2)
			var bite := 2.0 + 4.0 * _bounce
			Ink.stroke(self, PackedVector2Array([head + Vector2(3, 3), head + Vector2(7, 2 + bite * 0.5)]), ink, 1.6, s + 4, 0.2)
		"bird":
			var flap := sin(_time * (14.0 if moving else 5.0))
			draw_set_transform(Vector2(0, -14), 0.0, Vector2(_facing * 1.6, 1.6))
			# A round yellow sticky-note bird with a beak and flapping wings.
			Ink.disc(self, Vector2.ZERO, 9.0, Color("#ffe066"))
			Ink.circle(self, Vector2.ZERO, 9.0, ink, 2.0, s, 0.5)
			Ink.fill(self, PackedVector2Array([Vector2(8, -2), Vector2(15, 0), Vector2(8, 3)]), Color("#f08a24"))
			Ink.disc(self, Vector2(4, -3), 1.5, ink)
			Ink.stroke(self, PackedVector2Array([Vector2(-3, -2), Vector2(-12, -6 - flap * 8.0), Vector2(-6, 2)]), ink, 2.0, s + 1, 0.4)
			Ink.stroke(self, PackedVector2Array([Vector2(-8, 4), Vector2(-14, 7), Vector2(-9, 8)]), ink, 1.6, s + 2, 0.3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
