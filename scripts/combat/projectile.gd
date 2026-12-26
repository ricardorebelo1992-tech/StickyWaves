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
var weapon_type := "" ## Thrown weapons are drawn as the weapon itself.
var homing := 0.0 ## Radians per second it turns toward the nearest Scribble (Paper Plane).
var returns := false ## Boomerang: flies out to its range, then back to the Doodle.
var bounces := 0 ## Jumps to another Scribble after a hit, this many times.
var stun := 0.0 ## Seconds a hit Scribble is stopped for.
var knock := 90.0 ## How hard a hit pushes the Scribble back (the Pirate Cannon: a lot).
var lock: Enemy = null ## Missiles: the Scribble it chases (Barrage gives each its own).
var wobble := 0.0 ## Bottle Rocket: how much it swerves about in flight.
var sparkles := 0 ## Firework: little sparks its blast throws out.
var sparkle_damage := 0.0
var arc_half := 0.0 ## A sound wave ("wave"): half the angle of its arc (PI = a full ring).
var _origin := Vector2.ZERO
var _returning := false
var _spin := 0.0
var pierce := 1 ## How many Scribbles an arrow passes through (a Legendary bow: 3).
var _travelled := 0.0
var _hit: Dictionary = {}
var _seed := 0


func _ready() -> void:
	_seed = randi() % 100000
	_origin = position


## A sound wave: an arc of `arc_half` round where it started, growing as it rolls out. It passes
## through every Scribble the arc crosses (once each), pushing them back.
func _wave_step(delta: float) -> void:
	var step := velocity.length() * delta
	position += velocity * delta
	_travelled += step
	var a0 := velocity.angle()
	for e in battlefield.enemies.duplicate():
		if _hit.has(e) or not e.is_targetable():
			continue
		var d: Vector2 = e.body_center() - _origin
		if absf(d.length() - _travelled) > 18.0 + e.body_width():
			continue
		if arc_half < PI and absf(angle_difference(a0, d.angle())) > arc_half:
			continue
		_hit[e] = true
		e.take_hit(damage, d, knock, element, bonus)
	if _travelled >= max_range:
		queue_free()
		return
	queue_redraw()


func _draw_wave() -> void:
	var c := _origin - position
	var fade := 1.0 - smoothstep(0.6, 1.0, _travelled / maxf(max_range, 1.0))
	var ink := Ink.PLAYER
	if Balance.data["weapons"].has(weapon_type) and Balance.weapon(weapon_type).has("ink"):
		ink = Color(String(Balance.weapon(weapon_type)["ink"]))
	var a0 := velocity.angle()
	var lo := a0 - arc_half
	var hi := a0 + arc_half
	var pts := maxi(8, int(arc_half * 20.0))
	draw_arc(c, _travelled, lo, hi, pts, Color(glow_color, 0.35 * fade * glow_strength + 0.1), 10.0)
	for q in 3:
		var rr := _travelled - q * 9.0
		if rr > 4.0:
			draw_arc(c, rr, lo, hi, pts, Color(ink, (0.85 - q * 0.25) * fade), 3.2 - q)


func _process(delta: float) -> void:
	_spin += delta * 14.0
	if kind == "wave":
		_wave_step(delta)
		return
	if wobble > 0.0:
		velocity = velocity.rotated(sin(_spin * 0.9 + _seed) * wobble * delta)
	if homing > 0.0 and not _returning:
		var near := lock if is_instance_valid(lock) and lock.is_targetable() else _nearest_unhit(position, 320.0)
		if near != null:
			var want := (near.body_center() - position).angle()
			velocity = velocity.rotated(clampf(angle_difference(velocity.angle(), want), -homing * delta, homing * delta))
	if battlefield.drift != 0.0 and not _returning:
		velocity = velocity.rotated(battlefield.drift * delta) # The Star Chart's low gravity.
	if is_instance_valid(battlefield.hole) and not _returning:
		# The Black Hole bends shots in toward its middle.
		var to := battlefield.hole.body_center() - position
		if to.length() < 420.0:
			velocity = velocity.rotated(clampf(angle_difference(velocity.angle(), to.angle()), -1.6 * delta, 1.6 * delta))
	if _returning:
		var home := battlefield.ring.position - position
		if home.length() < 24.0:
			queue_free()
			return
		velocity = home.normalized() * velocity.length()
	var step := (velocity + battlefield.events.wind) * delta
	position += step
	_travelled += step.length()
	var hit: Enemy = null
	var radius := 10.0 if kind in ["staff", "cannonball", "comet"] else 6.0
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
			_burst()
		else:
			hit.take_hit(damage, velocity, knock, element, bonus)
			if stun > 0.0 and not hit.dying:
				hit.stuck = maxf(hit.stuck, stun)
			battlefield.spawn_splat(hit.body_center(), hit.ink_color, 7.0)
			_hit[hit] = true
			if returns:
				return # A boomerang cuts through everything, out and back.
			if bounces > 0:
				var next := _nearest_unhit(position, 230.0)
				if next != null:
					bounces -= 1
					velocity = (next.body_center() - position).normalized() * velocity.length()
					return
			if _hit.size() < pierce:
				return # A piercing arrow keeps flying.
		queue_free()
		return
	if _travelled > max_range * 3.0:
		queue_free() # A lost boomerang never hangs about.
		return
	if _travelled >= max_range and returns and not _returning:
		_returning = true
		_hit.clear() # It can hit the same Scribbles again on the way back.
	elif _travelled >= max_range and not returns:
		if aoe_radius > 0.0:
			battlefield.blast(position, aoe_radius, damage, glow_color, null, element, bonus)
			_burst()
		queue_free()
		return
	queue_redraw()


## A Firework's blast throws little glittery sparks out all round.
func _burst() -> void:
	for k in sparkles:
		var spark := battlefield.spawn_projectile("quill", position, Vector2.from_angle(TAU * k / sparkles + randf() * 0.4) * 420.0,
			damage * sparkle_damage, 150.0, 0.0, glow_color, glow_strength)
		spark.element = "glitter"
		spark.bonus = bonus


func _nearest_unhit(from: Vector2, within: float) -> Enemy:
	var best: Enemy = null
	var best_d := within * within
	for e in battlefield.enemies:
		if _hit.has(e) or not e.is_targetable():
			continue
		var d := from.distance_squared_to(e.body_center())
		if d < best_d:
			best_d = d
			best = e
	return best


func _draw() -> void:
	var s := Ink.boil_seed(_seed)
	if kind == "wave":
		_draw_wave()
		return
	if kind == "thrown":
		# The weapon itself, spinning (planes fly nose first).
		var rot := velocity.angle() if homing > 0.0 else _spin
		draw_set_transform(Vector2.ZERO, rot, Vector2.ONE * 0.85)
		WeaponArt.draw(self, weapon_type, glow_color, glow_strength, 1.0, 0.0, s)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if kind == "bow":
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		var shaft := PackedVector2Array([Vector2(-18, 0), Vector2(6, 0)])
		Ink.glow(self, shaft, glow_color, 2.0, glow_strength)
		Ink.stroke(self, shaft, Ink.PLAYER, 2.2, s, 0.6)
		Ink.stroke(self, PackedVector2Array([Vector2(0, -4), Vector2(6, 0), Vector2(0, 4)]), Ink.PLAYER, 2.2, s + 3, 0.4)
		Ink.stroke(self, PackedVector2Array([Vector2(-18, 0), Vector2(-22, -4)]), Ink.PLAYER, 1.6, s + 5, 0.3)
		Ink.stroke(self, PackedVector2Array([Vector2(-18, 0), Vector2(-22, 4)]), Ink.PLAYER, 1.6, s + 7, 0.3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif kind == "missile":
		# A little rocket nose first, with a puff of flame behind it.
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		var flick := 0.7 + 0.3 * sin(_spin * 3.0)
		Ink.fill(self, PackedVector2Array([Vector2(-10, -4), Vector2(-10, 4), Vector2(-10 - 12 * flick, 0)]), Color("ffb020", 0.9))
		Ink.glow_dot(self, Vector2(-12, 0), 6.0, glow_color, glow_strength)
		Ink.fill(self, PackedVector2Array([Vector2(-10, -4), Vector2(6, -4), Vector2(12, 0), Vector2(6, 4), Vector2(-10, 4)]), Color(Ink.PAPER, 0.95))
		Ink.line(self, PackedVector2Array([Vector2(-10, -4), Vector2(6, -4), Vector2(12, 0), Vector2(6, 4), Vector2(-10, 4), Vector2(-10, -4)]), Ink.PLAYER, 2.0)
		Ink.line(self, PackedVector2Array([Vector2(-6, -4), Vector2(-10, -8)]), Ink.PLAYER, 1.6)
		Ink.line(self, PackedVector2Array([Vector2(-6, 4), Vector2(-10, 8)]), Ink.PLAYER, 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif kind == "comet":
		# A little comet: a hot glowing head with a fading tail of sparks.
		var back := -velocity.normalized()
		for i in 6:
			Ink.disc(self, back * (6.0 + i * 6.0) + back.orthogonal() * sin(_spin + i) * 2.0, 6.0 - i * 0.8, Color(Color("ffb046").lerp(glow_color, i / 6.0), 0.7 - i * 0.1))
		Ink.glow_dot(self, Vector2.ZERO, 12.0, Color("ff8a3a"), glow_strength + 0.3)
		Ink.disc(self, Vector2.ZERO, 6.5, Color("ffe08a"))
		Ink.disc(self, Vector2(-1.5, -1.5), 2.5, Color(1, 1, 1, 0.9))
	elif kind == "cannonball":
		# A heavy black ball that rolls on through the crowd.
		var back := -velocity.normalized()
		for i in 3:
			Ink.disc(self, back * (10.0 + i * 8.0), 5.0 - i * 1.2, Color(Ink.PENCIL, 0.4 - i * 0.1))
		Ink.glow_dot(self, Vector2.ZERO, 11.0, glow_color, glow_strength)
		Ink.disc(self, Vector2.ZERO, 9.0, Color(Ink.PLAYER, 0.9))
		Ink.disc(self, Vector2(-3, -3), 2.5, Color(1, 1, 1, 0.6))
	elif kind == "bullet":
		# A short, fast dash of ink (staples, nails, squirts, rivets) with a glow behind it.
		var back := -velocity.normalized()
		Ink.line(self, PackedVector2Array([back * 16.0, Vector2.ZERO]), Color(glow_color, 0.55), 3.5)
		Ink.line(self, PackedVector2Array([back * 7.0, Vector2.ZERO]), Ink.PLAYER, 3.0)
	elif kind == "quill":
		# A small teardrop of ink with a glowing trail.
		var back := -velocity.normalized()
		Ink.glow_dot(self, Vector2.ZERO, 5.0, glow_color, glow_strength)
		draw_line(Vector2.ZERO, back * 12.0, Color(glow_color, 0.5), 2.5)
		Ink.disc(self, Vector2.ZERO, 4.0, Ink.PLAYER)
		Ink.fill(self, PackedVector2Array([back.orthogonal() * 3.5, back * 9.0, -back.orthogonal() * 3.5]), Ink.PLAYER)
	else:
		var back := -velocity.normalized()
		for i in 3:
			Ink.disc(self, back * (8.0 + i * 7.0), 3.5 - i, Color(glow_color, 0.5 - i * 0.12))
		Ink.glow_dot(self, Vector2.ZERO, 7.0, glow_color, glow_strength + 0.3)
		Ink.disc(self, Vector2.ZERO, 6.0, Color(Ink.PLAYER, 0.85))
		Ink.circle(self, Vector2.ZERO, 7.0, Ink.PLAYER, 2.0, s, 1.2)
