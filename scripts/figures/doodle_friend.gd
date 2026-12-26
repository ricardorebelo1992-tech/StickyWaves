class_name DoodleFriend
extends Node2D
## A Doodle Friend that tags along with the Doodle and helps in its own way:
##   cat:    pounces on a nearby Scribble and scratches it, then trots back
##   plane:  circles overhead, then dive-bombs straight through a line of Scribbles
##   inkpot: sits beside the Doodle and splashes it with fresh ink to heal it
##   bookworm: wriggles beside the Doodle and gobbles an incoming ink blot or arrow
##   bird:   flies to a Scribble and slaps a sticky note on it, freezing it
##   snake:  slithers to the toughest Scribble nearby and coils round it, holding it still
##   hedgehog: rolls into a Scribble and hoovers up the shavings that fly off it
##   crane:  after a big hit, flies the Doodle a short hop to safety (once a page)
##   duck:   a rubber duck that bounces from Scribble to Scribble, bonking each, then hops home
##   ghost:  a chalk ghost that drifts straight through a line of Scribbles; chalk dust slows them
##   compass: walks to a crowd of Scribbles, draws a circle round them, pulls them into a huddle
##            and stabs the middle (hits all inside)
## With `portrait` set it only idles in place (for the Margin's cards); FriendDemo poses it
## through its action by setting `_state`, `_velocity`, `_bounce` and friends directly.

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
var _curls: Array = [] ## Hedgehog: shavings flying in, {"from": Vector2, "t": 0..1}.
var _wrap_size := Vector2(40, 60) ## Snake: the held Scribble's width and height.
var _carry_from := Vector2.ZERO ## Crane: where the hop starts and lands, and how far along.
var _carry_to := Vector2.ZERO
var _carry_t := 0.0
var _hops_left := 0 ## Duck: bonks left on this bounce.
var _leg_from := Vector2.ZERO ## Duck: where this bounce started (for the arc).
var _circle_c := Vector2.ZERO ## Compass: the circle's centre (page coordinates).
var _circle_t := 0.0 ## Compass: how much of the circle is drawn (0..1), then the pull's progress.
var _mark := 0.0 ## Compass: the pencil circle left on the page, fading 1 -> 0.
## The Line the Crane last carried the Doodle on: once a page, even if friends are swapped.
static var hop_line := -1


func _ready() -> void:
	_seed = randi() % 10000


func _exit_tree() -> void:
	_release()


func _def() -> Dictionary:
	return Balance.data["friends"][friend_id]


func _process(delta: float) -> void:
	_time += delta
	_bounce = move_toward(_bounce, 0.0, delta * 2.5)
	queue_redraw()
	# Over the Scribble it holds or bumps, or the Doodle it carries.
	_mark = move_toward(_mark, 0.0, delta * 1.2)
	z_index = 1 if _state in ["wrap", "carry", "roll", "bounce", "drift"] or not _curls.is_empty() else 0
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
						if e.touches(position, 18.0) and not _dive_hit.has(e) and e.is_targetable():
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
		"snake":
			_snake(def, p, fighting, delta)
		"hedgehog":
			_hedgehog(def, p, fighting, delta)
		"crane":
			_crane(def, p, delta)
		"duck":
			_duck(def, p, fighting, delta)
		"ghost":
			_ghost(def, p, fighting, delta)
		"compass":
			_compass(def, p, fighting, delta)
		"inkpot":
			_go_toward(p + Vector2(62 * battlefield.player.facing, 10), 260.0, delta)
			if _timer <= 0.0:
				_timer = float(def["cooldown"])
				if fighting and GameState.hp < GameState.max_hp and GameState.hp > 0.0:
					var amount := GameState.max_hp * float(def["heal_pct"]) * _power()
					GameState.heal(amount)
					_bounce = 1.0
					battlefield.spawn_heal(p + Vector2(0, -battlefield.player.height), amount)


## Paper Clip Snake: slithers to the toughest free Scribble in reach and coils round it; the
## Scribble is `stuck` (can't move or attack) until the hold runs out, then the snake lets go.
func _snake(def: Dictionary, p: Vector2, fighting: bool, delta: float) -> void:
	match _state:
		"idle", "return":
			_go_toward(p + Vector2(-60 * battlefield.player.facing, 14), 240.0, delta)
			if fighting and _timer <= 0.0:
				_target = _toughest(p, float(def["range"]))
				if _target != null:
					_state = "slither"
		"slither":
			if not is_instance_valid(_target) or _target.dying or not fighting:
				_state = "return"
				return
			_go_toward(_target.position, 460.0, delta)
			if position.distance_to(_target.position) < 16.0:
				_target.stuck = maxf(_target.stuck, float(def["hold"]) * Sketchbook.friend_power(friend_id))
				_target.held = true
				_wrap_size = Vector2(maxf(26.0, _target.hit_radius * 2.2), _target.height)
				_bounce = 1.0
				Audio.play("coil")
				_state = "wrap"
		"wrap":
			if not is_instance_valid(_target) or _target.dying or _target.stuck <= 0.0 or not fighting:
				_release()
				_state = "return"
				_timer = float(def["cooldown"])
				return
			position = _target.position
			_velocity = Vector2.ZERO


## Lets go of the Scribble the snake is holding, if any.
func _release() -> void:
	if friend_id == "snake" and is_instance_valid(_target) and _target.held:
		_target.held = false
		_target.stuck = 0.0


## Shavings Hedgehog: curls into a ball, rolls into the nearest Scribble (a light bump) and a few
## shavings fly off it into the hedgehog: a share of that Scribble's shavings, paid right away.
func _hedgehog(def: Dictionary, p: Vector2, fighting: bool, delta: float) -> void:
	for c: Dictionary in _curls:
		c["t"] = float(c["t"]) + delta * 1.8
	_curls = _curls.filter(func(c: Dictionary) -> bool: return float(c["t"]) < 1.0)
	match _state:
		"idle", "return":
			_go_toward(p + Vector2(66 * battlefield.player.facing, 12), 260.0, delta)
			if fighting and _timer <= 0.0:
				_target = _nearest(p, float(def["range"]))
				if _target != null:
					Audio.play("roll")
					_state = "roll"
		"roll":
			if not is_instance_valid(_target) or _target.dying or not fighting:
				_state = "return"
				return
			var aim := _target.position + Vector2(0, -8)
			_go_toward(aim, 560.0, delta)
			if position.distance_to(aim) < 22.0:
				var e := _target
				var got := GameState.earn_shavings(e.shavings * float(def["shavings_pct"]) * Sketchbook.friend_power(friend_id))
				e.take_hit(float(def["damage"]) * _power(), aim - p, 120.0)
				for k in 3:
					_curls.append({"from": e.body_center() + Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.9) * 34.0, "t": -0.15 * k})
				if got > 0:
					battlefield.spawn_combo_text(position + Vector2(0, -40), "+%d" % got, Pics.PAINT.darkened(0.25))
				_bounce = 1.0
				Audio.play("shavings")
				_state = "return"
				_timer = float(def["cooldown"])


## Origami Crane: hovers over the Doodle's shoulder. `on_hurt` sends it swooping in after a big
## hit; it lifts the Doodle a short hop to the emptiest spot nearby (no hits land meanwhile).
func _crane(def: Dictionary, p: Vector2, delta: float) -> void:
	var pl := battlefield.player
	match _state:
		"idle":
			_go_toward(p + Vector2(-46 * pl.facing, -pl.height - 34 + sin(_time * 2.2) * 6.0), 300.0, delta)
		"swoop":
			_go_toward(p + Vector2(0, -pl.height - 14), 1100.0, delta)
			if position.distance_to(p + Vector2(0, -pl.height - 14)) < 14.0:
				_state = "carry"
				_carry_t = 0.0
				Audio.play("page")
		"carry":
			_carry_t = minf(1.0, _carry_t + delta / float(def["carry_time"]))
			var k := ease(_carry_t, -1.8)
			pl.position = _carry_from.lerp(_carry_to, k) + Vector2(0, -sin(_carry_t * PI) * 60.0)
			battlefield.ring.position = pl.position + Vector2(0, -pl.height * 0.5)
			pl.facing = signf(_carry_to.x - _carry_from.x) if absf(_carry_to.x - _carry_from.x) > 1.0 else pl.facing
			_facing = pl.facing
			_velocity = (_carry_to - _carry_from) / float(def["carry_time"])
			position = pl.position + Vector2(0, -pl.height - 14)
			if _carry_t >= 1.0:
				_bounce = 1.0
				_state = "idle"


## Rubber Duck: bounces off the nearest Scribble, then on to the nearest one it hasn't bonked
## yet (within `bounce_range`), up to `bounces` bonks, and hops back to the Doodle.
func _duck(def: Dictionary, p: Vector2, fighting: bool, delta: float) -> void:
	match _state:
		"idle", "return":
			_go_toward(p + Vector2(58 * battlefield.player.facing, 12), 300.0 if _state == "idle" else 520.0, delta)
			if _state == "return" and position.distance_to(p + Vector2(58 * battlefield.player.facing, 12)) < 20.0:
				_state = "idle"
			if fighting and _timer <= 0.0:
				_target = _nearest(p, float(def["range"]))
				if _target != null:
					_hops_left = int(def["bounces"])
					_dive_hit.clear()
					_leg_from = position
					_state = "bounce"
		"bounce":
			if not is_instance_valid(_target) or _target.dying or not fighting:
				_next_bounce(def)
				return
			var aim := _target.body_center()
			_go_toward(aim, 640.0, delta)
			if position.distance_to(aim) < 18.0:
				var e := _target
				_dive_hit[e] = true
				e.take_hit(float(def["damage"]) * _power(), aim - _leg_from, 90.0)
				battlefield.spawn_splat(aim, Color("#ffd23a"), 5.0)
				_bounce = 1.0
				Audio.play("duck_squeak", 0.15)
				_hops_left -= 1
				_leg_from = position
				_next_bounce(def)


## The duck's next Scribble: the nearest un-bonked one in bounce range, or home.
func _next_bounce(def: Dictionary) -> void:
	_target = null
	if _hops_left > 0:
		var best_d := float(def["bounce_range"])
		for e in battlefield.enemies:
			if _dive_hit.has(e) or not e.is_targetable():
				continue
			var d := position.distance_to(e.body_center())
			if d < best_d:
				best_d = d
				_target = e
	if _target == null:
		_state = "return"
		_timer = float(def["cooldown"])


## Chalk Ghost: floats beside the Doodle; then drifts slowly in a straight line through the
## nearest Scribble and on past it. Every Scribble it passes through takes a little damage and is
## dusted with chalk: `chalked` slows it (Enemy._speed_mult) for `slow_time` seconds.
func _ghost(def: Dictionary, p: Vector2, fighting: bool, delta: float) -> void:
	match _state:
		"idle":
			_go_toward(p + Vector2(-64 * battlefield.player.facing, -40 + sin(_time * 1.7) * 10.0), 200.0, delta)
			if fighting and _timer <= 0.0:
				var t := _nearest(p, float(def["range"]))
				if t != null:
					_velocity = (t.body_center() - position).normalized() * float(def["speed"])
					_dive_left = float(def["sweep"])
					_dive_hit.clear()
					_state = "drift"
					Audio.play("chalk_whoosh", 0.15)
		"drift":
			var step := _velocity * delta
			position += step
			_dive_left -= step.length()
			if absf(_velocity.x) > 0.5:
				_facing = signf(_velocity.x)
			for e in battlefield.enemies:
				if e.touches(position + Vector2(0, -14), 20.0) and not _dive_hit.has(e) and e.is_targetable():
					_dive_hit[e] = true
					e.chalked = maxf(e.chalked, float(def["slow_time"]) * Sketchbook.friend_power(friend_id))
					e.chalk_slow = float(def["slow"])
					e.take_hit(float(def["damage"]) * _power(), _velocity, 30.0)
					battlefield.spawn_splat(e.body_center(), Color(1, 1, 1, 0.8), 7.0)
					_bounce = 1.0
			if _dive_left <= 0.0 or not fighting:
				_state = "idle"
				_timer = float(def["cooldown"])


## Compass: walks to the middle of the biggest crowd of Scribbles in reach, sticks its needle in
## and swings its pencil leg round (a circle of `radius`), then pulls every Scribble inside in
## towards the needle (bosses and ones that never move stay put) and stabs: a hit on all inside.
func _compass(def: Dictionary, p: Vector2, fighting: bool, delta: float) -> void:
	var radius := float(def["radius"])
	match _state:
		"idle", "return":
			_go_toward(p + Vector2(60 * battlefield.player.facing, 10), 260.0, delta)
			if fighting and _timer <= 0.0:
				var c := crowd_center(p, float(def["range"]), radius)
				if c != Vector2.INF:
					_circle_c = c
					_state = "walk"
		"walk":
			if not fighting:
				_state = "return"
				return
			_go_toward(_circle_c, 480.0, delta)
			if position.distance_to(_circle_c) < 10.0:
				position = _circle_c
				_circle_t = 0.0
				_state = "circle"
				Audio.play("compass_scratch", 0.08)
		"circle":
			position = _circle_c
			_velocity = Vector2.ZERO
			_circle_t = minf(1.0, _circle_t + delta / float(def["draw_time"]))
			if _circle_t >= 1.0:
				_circle_t = 0.0
				_state = "pull"
		"pull":
			position = _circle_c
			_circle_t = minf(1.0, _circle_t + delta / float(def["pull_time"]))
			for e in _inside(radius):
				if e.is_special or e.speed <= 0.0:
					continue
				var d := _circle_c - e.position
				if d.length() > 14.0:
					e.position += d.normalized() * minf(float(def["pull"]) * delta, d.length() - 14.0)
			if _circle_t >= 1.0 or not fighting:
				if fighting:
					for e in _inside(radius):
						e.take_hit(float(def["damage"]) * _power(), e.position - _circle_c, 60.0)
					battlefield.spawn_splat(_circle_c, Ink.PLAYER, 8.0)
					Audio.play("compass_stab", 0.1)
				_bounce = 1.0
				_mark = 1.0
				_state = "return"
				_timer = float(def["cooldown"])


## Scribbles that can be hit inside the Compass's circle.
func _inside(radius: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in battlefield.enemies:
		if e.is_targetable() and e.position.distance_to(_circle_c) <= radius + e.hit_radius * 0.5:
			out.append(e)
	return out


## Where a circle of `radius` would catch the most Scribbles, among Scribbles within `reach` of
## `from` (the middle of that crowd), or Vector2.INF if none are in reach.
func crowd_center(from: Vector2, reach: float, radius: float) -> Vector2:
	var best := Vector2.INF
	var best_n := 0
	for e in battlefield.enemies:
		if not e.is_targetable() or from.distance_to(e.position) > reach:
			continue
		var sum := Vector2.ZERO
		var n := 0
		for o in battlefield.enemies:
			if o.is_targetable() and o.position.distance_to(e.position) <= radius:
				sum += o.position
				n += 1
		if n > best_n:
			best_n = n
			best = sum / n
	return best


## The Doodle was hurt (and is still standing). The Crane answers a big hit, once a page.
func on_hurt(amount: float) -> void:
	if friend_id != "crane" or _state != "idle" or hop_line == GameState.line:
		return
	var def := _def()
	if amount * (1.0 - GameState.armor) < GameState.max_hp * float(def["big_hit_pct"]):
		return
	hop_line = GameState.line
	_carry_from = battlefield.player.position
	_carry_to = safe_spot(_carry_from, float(def["hop"]))
	_state = "swoop"
	Audio.play("wing")
	battlefield.lifted = float(def["carry_time"]) + 0.3 + float(def["safe_time"]) * Sketchbook.friend_power(friend_id)


## Of eight spots `hop` px around `from` (kept on the page), the one with the fewest Scribbles near it.
func safe_spot(from: Vector2, hop: float) -> Vector2:
	var r := battlefield.walk_rect()
	var best := from
	var best_score := INF
	for k in 8:
		var spot := (from + Vector2.from_angle(TAU * k / 8.0) * hop).clamp(r.position, r.end)
		var score := -spot.distance_to(from) * 0.2 # Prefer a real hop over hugging a wall.
		for e in battlefield.enemies:
			if not e.dying:
				score += maxf(0.0, 220.0 - spot.distance_to(e.position))
		if score < best_score:
			best_score = score
			best = spot
	return best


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


## The free Scribble (not frozen, not a boss or Smudge) with the most HP in reach.
func _toughest(from: Vector2, reach: float) -> Enemy:
	var best: Enemy = null
	for e in battlefield.enemies:
		if not e.is_targetable() or e.stuck > 0.0 or e.is_special or from.distance_to(e.position) > reach:
			continue
		if best == null or e.hp > best.hp:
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
		"snake":
			if _state == "wrap":
				_draw_snake_coils(ink, s)
			else:
				_draw_snake(ink, s, moving)
		"hedgehog":
			_draw_hedgehog(ink, s, moving)
		"crane":
			_draw_crane(ink, s, moving)
		"duck":
			_draw_duck(ink, s, moving)
		"ghost":
			_draw_ghost(ink, s)
		"compass":
			_draw_compass(ink, s, moving)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


const WIRE := Color("#a7b0bd") ## A paper clip's steel.
const HOG := Color("#b98a5e")
const CRANE := Color("#ff9fa8")
const CRANE_FOLD := Color("#e0707c")


## A wire stroke: dark pencil underneath, steel on top.
func _wire(pts: PackedVector2Array, ink: Color, s: int, w := 3.0) -> void:
	Ink.stroke(self, pts, ink, w + 2.0, s, 0.3)
	Ink.stroke(self, pts, WIRE, w, s, 0.3)


## A paper clip bent into a snake: the clip's loop is its tail, the free end lifts into a head.
func _draw_snake(ink: Color, s: int, moving: bool) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing * 1.25, 1.25))
	var amp := 3.5 if moving or portrait else 1.6
	var body := PackedVector2Array()
	for k in 8:
		body.append(Vector2(-16.0 + k * 4.6, -4.0 + sin(_time * 7.0 - k * 0.9) * amp))
	var t0 := body[0]
	# The tail: the clip's inner loop doubling back under the body.
	var tail := PackedVector2Array([t0 + Vector2(8, 4), t0 + Vector2(-4, 4), t0 + Vector2(-7, 0), t0 + Vector2(-4, -3), t0])
	_wire(tail, ink, s + 1)
	_wire(body, ink, s)
	var lift := 3.0 * _bounce
	var head := body[body.size() - 1] + Vector2(5, -4 - lift)
	Ink.disc(self, head, 5.0, WIRE)
	Ink.circle(self, head, 5.0, ink, 1.6, s + 2, 0.3)
	Ink.disc(self, head + Vector2(1.5, -1.5), 1.3, ink)
	if fmod(_time, 1.6) < 0.35:
		# A quick flick of a forked tongue.
		var tip := head + Vector2(10, 1)
		Ink.stroke(self, PackedVector2Array([head + Vector2(4, 1), tip, tip + Vector2(3, -2)]), Ink.HIT, 1.3, s + 3, 0.1)
		Ink.stroke(self, PackedVector2Array([tip, tip + Vector2(3, 2)]), Ink.HIT, 1.3, s + 4, 0.1)


## Coiled round a held Scribble: three squeezing wire loops and the head peeking over the top.
func _draw_snake_coils(ink: Color, s: int) -> void:
	var w := _wrap_size.x * 0.55 * (1.0 - 0.06 * sin(_time * 9.0))
	var h := _wrap_size.y
	for k in 3:
		var y := -h * (0.3 + 0.17 * k)
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI * i / 12.0 # The front half of each loop, over the Scribble.
			pts.append(Vector2(cos(a) * w, y + sin(a) * 6.0 + i * 0.6))
		_wire(pts, ink, s + k)
	var head := Vector2(w * 0.8, -h * 0.82 + sin(_time * 4.0) * 2.0)
	_wire(PackedVector2Array([Vector2(w, -h * 0.64), head]), ink, s + 5)
	Ink.disc(self, head, 5.5, WIRE)
	Ink.circle(self, head, 5.5, ink, 1.6, s + 6, 0.3)
	Ink.disc(self, head + Vector2(2, -1.5), 1.4, ink)


## A round little hedgehog whose spines are pencil shavings. Rolling, it's a spiky spinning ball;
## while shavings fly in, its snout twitches and sucks them up.
func _draw_hedgehog(ink: Color, s: int, moving: bool) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing * 1.5, 1.5))
	if _state == "roll":
		var c := Vector2(0, -11)
		var spin := _time * 22.0
		for k in 12:
			var a := spin + TAU * k / 12.0
			var d := Vector2.from_angle(a)
			Ink.stroke(self, PackedVector2Array([c + d * 9.0, c + d * 15.0]), Pics.PAINT if k % 2 == 0 else ink, 2.2, s + k, 0.2)
		Ink.disc(self, c, 10.0, HOG)
		Ink.circle(self, c, 10.0, ink, 2.0, s + 20, 0.4)
		for k in 3:
			Ink.stroke(self, PackedVector2Array([Vector2(-16 - k * 5, -6 - k * 5), Vector2(-24 - k * 5, -6 - k * 5)]), Color(ink, 0.4), 1.4, s + 30 + k, 0.3)
		return
	var breathe := 1.0 + 0.04 * sin(_time * 3.0) + 0.15 * _bounce
	var trot := absf(sin(_time * 12.0)) * 2.0 if moving else 0.0
	draw_set_transform(Vector2(0, -trot), 0.0, Vector2(_facing * 1.5, 1.5 * breathe))
	# Spines: shavings fanned round the back.
	for k in 9:
		var a := PI * (1.05 + 0.85 * k / 8.0)
		var d := Vector2.from_angle(a)
		var base := Vector2(-2, -6) + Vector2(d.x * 13.0, d.y * 10.0)
		Ink.stroke(self, PackedVector2Array([base, base + d * (7.0 + 2.0 * sin(_time * 2.0 + k))]), Pics.PAINT if k % 2 == 0 else Pics.WOOD.darkened(0.2), 3.0, s + k, 0.3)
		Ink.stroke(self, PackedVector2Array([base, base + d * 7.0]), ink, 1.0, s + 10 + k, 0.3)
	var body := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		body.append(Vector2(-2, -1) + Vector2(cos(a) * 14.0, sin(a) * 11.0))
	body.append(Vector2(12, -1))
	Ink.fill(self, body, HOG)
	Ink.stroke(self, body, ink, 2.0, s + 22, 0.4)
	# A pointy snout with a black nose, an eye, little feet.
	var sniff := sin(_time * 30.0) * 1.2 if not _curls.is_empty() else 0.0
	var nose := Vector2(19 + sniff, -3)
	Ink.fill(self, PackedVector2Array([Vector2(9, -9), nose, Vector2(10, -1)]), HOG.lightened(0.25))
	Ink.stroke(self, PackedVector2Array([Vector2(9, -9), nose, Vector2(10, -1)]), ink, 1.6, s + 23, 0.2)
	Ink.disc(self, nose, 2.0, ink)
	Ink.disc(self, Vector2(8, -7), 1.4, ink)
	for x in [-9.0, 5.0]:
		var step := sin(_time * 14.0 + x) * 2.0 if moving else 0.0
		Ink.stroke(self, PackedVector2Array([Vector2(x, -1), Vector2(x + step, 2)]), ink, 2.0, s + 24 + int(x), 0.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for c: Dictionary in _curls:
		var t := float(c["t"])
		if t < 0.0:
			continue
		var at: Vector2 = (c["from"] as Vector2).lerp(position + Vector2(26 * _facing, -8), ease(t, 2.2)) - position
		Pics.shaving(self, at, 18.0 * (1.0 - t * 0.6), _time * 8.0 + t * 5.0, s + 40)
		if t > 0.5:
			# Suction lines in front of the snout.
			Ink.stroke(self, PackedVector2Array([Vector2(34 * _facing, -10), Vector2(46 * _facing, -14)]), Color(ink, 0.35), 1.2, s + 41, 0.3)
			Ink.stroke(self, PackedVector2Array([Vector2(34 * _facing, -4), Vector2(46 * _facing, -2)]), Color(ink, 0.35), 1.2, s + 42, 0.3)


## A folded paper crane: diamond body, two flapping wings, a long neck and a pointed tail. When
## carrying, its feet dangle down to grab the Doodle.
func _draw_crane(ink: Color, s: int, moving: bool) -> void:
	var busy := _state == "carry" or _state == "swoop"
	var flap := sin(_time * (16.0 if busy else (9.0 if moving else 3.5)))
	var bob := 0.0 if busy else sin(_time * 2.2) * 2.0
	var size := 1.25 if portrait else 1.7
	draw_set_transform(Vector2(0, bob), 0.0, Vector2(_facing * size, size))
	if busy:
		# Feet hooked under the Doodle's arms.
		Ink.stroke(self, PackedVector2Array([Vector2(-3, 2), Vector2(-6, 9)]), ink, 1.6, s + 9, 0.2)
		Ink.stroke(self, PackedVector2Array([Vector2(4, 2), Vector2(6, 9)]), ink, 1.6, s + 10, 0.2)
	var far := PackedVector2Array([Vector2(-4, -2), Vector2(6, -2), Vector2(-6 + flap * 2.0, -6 - 15.0 * (0.55 + 0.45 * flap))])
	Ink.fill(self, far, CRANE_FOLD)
	Ink.stroke(self, PackedVector2Array([far[0], far[2], far[1]]), ink, 1.4, s, 0.3)
	var body := PackedVector2Array([Vector2(-14, -4), Vector2(0, -7), Vector2(12, -2), Vector2(0, 3), Vector2(-14, -4)])
	Ink.fill(self, body, CRANE)
	Ink.stroke(self, body, ink, 1.8, s + 1, 0.3)
	Ink.stroke(self, PackedVector2Array([Vector2(-14, -4), Vector2(12, -2)]), Color(ink, 0.45), 1.0, s + 2, 0.2)
	# Neck and head with a beak; tail up behind.
	var neck := PackedVector2Array([Vector2(10, -3), Vector2(16, -16), Vector2(22, -14), Vector2(17, -14)])
	Ink.fill(self, PackedVector2Array([Vector2(8, -3), Vector2(16, -16), Vector2(12, -2)]), CRANE)
	Ink.stroke(self, neck, ink, 1.6, s + 3, 0.2)
	Ink.fill(self, PackedVector2Array([Vector2(-12, -4), Vector2(-21, -14), Vector2(-8, -3)]), CRANE)
	Ink.stroke(self, PackedVector2Array([Vector2(-12, -4), Vector2(-21, -14), Vector2(-8, -3)]), ink, 1.6, s + 4, 0.2)
	var near := PackedVector2Array([Vector2(-5, -3), Vector2(7, -3), Vector2(-2 - flap * 2.0, -5 - 18.0 * (0.55 + 0.45 * flap))])
	Ink.fill(self, near, CRANE)
	Ink.stroke(self, PackedVector2Array([near[0], near[2], near[1]]), ink, 1.6, s + 5, 0.3)
	Ink.stroke(self, PackedVector2Array([Vector2(0, -3), near[2]]), Color(ink, 0.35), 1.0, s + 6, 0.2)


const DUCK := Color("#ffd23a")
const DUCK_BEAK := Color("#f08a24")
const CHALK := Color("#f4f1e8")
const BRASS := Color("#c9a24a")


## A yellow rubber duck: round body, a head with an orange beak and a wing. It bobs as if on
## water when idle; bouncing, it hops in arcs and squashes on each bonk.
func _draw_duck(ink: Color, s: int, moving: bool) -> void:
	var hop := 0.0
	if _state == "bounce" and is_instance_valid(_target):
		var gone := _leg_from.distance_to(position)
		var done := gone / maxf(1.0, gone + position.distance_to(_target.body_center()))
		hop = -sin(done * PI) * 26.0
	elif moving:
		hop = -absf(sin(_time * 10.0)) * 6.0
	var bob := sin(_time * 2.6) * 0.08 if not moving else 0.0
	var squash := 1.0 + 0.15 * _bounce
	var size := 1.4 if portrait else 1.7
	draw_set_transform(Vector2(0, hop), bob, Vector2(_facing * size * squash, size / squash))
	# Bath-water ripple under it when idle.
	if not moving and _state != "bounce":
		Ink.stroke(self, PackedVector2Array([Vector2(-16, 1), Vector2(-8, -1 + sin(_time * 3.0)), Vector2(0, 1), Vector2(8, -1 - sin(_time * 3.0)), Vector2(16, 1)]), Color("#6fb6e8", 0.8), 1.6, s + 9, 0.3)
	var body := PackedVector2Array()
	for i in 15:
		var a := PI * 0.05 + PI * 0.95 * i / 14.0
		body.append(Vector2(-2, -8) + Vector2(cos(a) * 13.0, sin(a) * 8.0))
	body.append(Vector2(-15, -12))
	body.append(Vector2(-11, -12))
	body.append(Vector2(4, -12))
	body.append(body[0])
	Ink.fill(self, body, DUCK)
	Ink.stroke(self, body, ink, 2.0, s, 0.4)
	var head := Vector2(6, -18)
	Ink.disc(self, head, 7.0, DUCK)
	Ink.circle(self, head, 7.0, ink, 2.0, s + 1, 0.4)
	var open := 2.0 * _bounce
	var beak := PackedVector2Array([head + Vector2(5, -1), head + Vector2(12, 0 - open), head + Vector2(12, 2 + open), head + Vector2(5, 3)])
	Ink.fill(self, beak, DUCK_BEAK)
	Ink.stroke(self, beak, ink, 1.4, s + 2, 0.2)
	Ink.disc(self, head + Vector2(2, -2), 1.5, ink)
	var flap := sin(_time * 18.0) * 3.0 if _state == "bounce" else 0.0
	Ink.stroke(self, PackedVector2Array([Vector2(-8, -9), Vector2(-2, -5 - flap), Vector2(4, -8)]), ink, 1.6, s + 3, 0.3)


## A little chalk ghost: a dusty white sheet with a wavy hem, two dark eyes and a round mouth,
## drawn in broken chalk strokes. Drifting, it stretches and leaves puffs of dust behind.
func _draw_ghost(ink: Color, s: int) -> void:
	var drifting := _state == "drift"
	var sway := sin(_time * 2.0) * 0.08
	var size := 1.5 if not portrait else 1.35
	draw_set_transform(Vector2(0, sin(_time * 1.7) * 3.0), sway, Vector2(_facing * size * (1.15 if drifting else 1.0), size))
	if drifting:
		for k in 4:
			var at := Vector2(-18 - k * 9, -10 + sin(_time * 6.0 + k) * 3.0)
			Ink.disc(self, at, 3.2 - k * 0.6, Color(CHALK, 0.6 - k * 0.12))
	var sheet := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		sheet.append(Vector2(0, -16) + Vector2(cos(a) * 11.0, sin(a) * 12.0))
	for i in 7:
		var x := 11.0 - i * (22.0 / 6.0)
		sheet.append(Vector2(x, -2.0 + (3.0 if i % 2 == 1 else 0.0) + sin(_time * 5.0 + i) * 1.5))
	sheet.append(sheet[0])
	Ink.fill(self, sheet, Color(CHALK, 0.92))
	# Chalk outline: a dark shadow pass, then a broken pale line on top.
	Ink.stroke(self, sheet, Color(ink, 0.55), 2.0, s, 0.6)
	for k in 3:
		var a := PI * (1.15 + 0.25 * k)
		Ink.stroke(self, PackedVector2Array([Vector2(0, -16) + Vector2.from_angle(a) * 8.0, Vector2(0, -16) + Vector2.from_angle(a + 0.3) * 8.0]), Color(1, 1, 1, 0.8), 1.4, s + 5 + k, 0.3)
	var blink := 0.3 if fmod(_time + _seed * 0.01, 3.2) < 0.12 else 2.0
	Ink.fill(self, PackedVector2Array([Vector2(1, -19 - blink), Vector2(4, -19 - blink), Vector2(4, -19 + blink), Vector2(1, -19 + blink)]), ink)
	Ink.fill(self, PackedVector2Array([Vector2(6, -19 - blink), Vector2(9, -19 - blink), Vector2(9, -19 + blink), Vector2(6, -19 + blink)]), ink)
	var o := 1.5 + 1.5 * _bounce + (1.0 if drifting else 0.0)
	Ink.circle(self, Vector2(5, -12), o, ink, 1.4, s + 9, 0.1)


## A drawing compass walking on its two legs (a needle and a pencil). Drawing, it stands on its
## needle and the pencil leg swings round, leaving the circle behind; pulling, the circle shrinks
## a little and squiggles; after, the circle stays on the page and fades.
func _draw_compass(ink: Color, s: int, moving: bool) -> void:
	var radius := float(_def()["radius"]) if not portrait else 38.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _state in ["circle", "pull"] or _mark > 0.0:
		var c := _circle_c - position if not portrait else Vector2.ZERO
		var drawn := _circle_t if _state == "circle" else 1.0
		var r := radius * (1.0 - 0.12 * _circle_t if _state == "pull" else 1.0)
		var a := 1.0 if _state in ["circle", "pull"] else _mark
		var pts := PackedVector2Array()
		var n := maxi(2, int(40 * drawn))
		for i in n + 1:
			var q := -PI * 0.5 + TAU * drawn * i / n
			pts.append(c + Vector2(cos(q) * r, sin(q) * r * 0.55))
		Ink.stroke(self, pts, Color(ink, 0.7 * a), 2.2, s + 20, 0.5)
		if _state == "pull":
			for k in 6:
				var q := TAU * k / 6.0 + _time
				var from := c + Vector2(cos(q) * r * 0.9, sin(q) * r * 0.5)
				var to := from.lerp(c, 0.35)
				Ink.stroke(self, PackedVector2Array([from, to]), Color(ink, 0.35), 1.4, s + 30 + k, 0.3)
	if _state in ["circle", "pull"]:
		# Standing on its needle at the centre, the pencil leg pointing out to the circle's edge.
		var ang := -PI * 0.5 + TAU * (_circle_t if _state == "circle" else 1.0)
		var r2 := radius * (1.0 - 0.12 * _circle_t if _state == "pull" else 1.0)
		var tip := (_circle_c - position if not portrait else Vector2.ZERO) + Vector2(cos(ang) * r2, sin(ang) * r2 * 0.55)
		var hinge := Vector2(tip.x * 0.5, -46 + tip.y * 0.3)
		_compass_legs(ink, s, Vector2.ZERO, tip, hinge)
		return
	var walk := sin(_time * 12.0) if moving else 0.0
	var sway := sin(_time * 2.0) * 1.5 if not moving else 0.0
	var spread := 9.0 + 2.0 * sin(_time * 1.5) if not moving else 9.0
	var needle := Vector2(-spread + walk * 5.0, -absf(walk) * 3.0 * float(walk > 0.0))
	var pencil := Vector2(spread - walk * 5.0, -absf(walk) * 3.0 * float(walk < 0.0))
	var hinge := Vector2(sway, -36 - 4.0 * _bounce)
	if _facing < 0:
		var t := needle
		needle = Vector2(-pencil.x, pencil.y)
		pencil = Vector2(-t.x, t.y)
	if not portrait:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.3)
	_compass_legs(ink, s, needle, pencil, hinge)


## The compass's two legs from `hinge`: a steel needle to `needle` and a pencil to `pencil`,
## with a brass hinge and a little face on it.
func _compass_legs(ink: Color, s: int, needle: Vector2, pencil: Vector2, hinge: Vector2) -> void:
	_wire(PackedVector2Array([hinge, needle + (hinge - needle).normalized() * 4.0]), ink, s, 2.6)
	Ink.stroke(self, PackedVector2Array([needle + (hinge - needle).normalized() * 4.0, needle]), ink, 1.2, s + 1, 0.0)
	var d := (pencil - hinge).normalized()
	var wood := hinge + d * (hinge.distance_to(pencil) - 8.0)
	Ink.stroke(self, PackedVector2Array([hinge, wood]), ink, 5.0, s + 2, 0.2)
	Ink.stroke(self, PackedVector2Array([hinge, wood]), Pics.PAINT, 3.2, s + 2, 0.2)
	Ink.fill(self, PackedVector2Array([wood + d.orthogonal() * 2.5, pencil, wood - d.orthogonal() * 2.5]), Pics.WOOD)
	Ink.stroke(self, PackedVector2Array([wood + d.orthogonal() * 2.5, pencil, wood - d.orthogonal() * 2.5]), ink, 1.2, s + 3, 0.1)
	Ink.disc(self, pencil, 1.4, ink)
	Ink.disc(self, hinge, 7.0, BRASS)
	Ink.circle(self, hinge, 7.0, ink, 1.8, s + 4, 0.3)
	Ink.stroke(self, PackedVector2Array([hinge + Vector2(0, -7), hinge + Vector2(0, -12)]), ink, 2.0, s + 5, 0.1)
	Ink.disc(self, hinge + Vector2(-2.5, -1), 1.2, ink)
	Ink.disc(self, hinge + Vector2(2.5, -1), 1.2, ink)
	Ink.stroke(self, PackedVector2Array([hinge + Vector2(-2, 2.5), hinge + Vector2(0, 3.5 + _bounce * 2.0), hinge + Vector2(2, 2.5)]), ink, 1.0, s + 6, 0.1)
