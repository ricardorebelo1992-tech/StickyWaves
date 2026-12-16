class_name Enemy
extends StickFigure

## Debug: draw the hit area over every Scribble.
static var show_hitboxes := false
## A Scribble: walks to the Doodle and attacks it. Stats come from balance.json.

signal died(enemy: Enemy, rewarded: bool)

var battlefield: Battlefield
var type_id := "basic"
var max_hp := 10.0
var hp := 10.0
var speed := 50.0
var damage := 4.0
var attack_interval := 1.0
var shavings := 1
var knockback_taken := 1.0
var hit_radius := 14.0
var keep_range := 0.0 ## Ranged Scribbles stop this far away and throw ink.
var attack_range := 0.0 ## Bosses: attack from this far away, even while still walking in (0 = only once stopped).
var shot_speed := 0.0
var is_special := false ## Smudges and Eraser Spawn: drop loot, show an HP bar.
var gear := "" ## "sword" (Duelist: telegraphed strike) or "shield" (blocks shots from the front).
var windup := 0.0 ## Seconds a Duelist holds its sword up before striking.
var _windup_left := -1.0 ## >= 0 while winding up.
var stuck := 0.0 ## Seconds left frozen under a Sticky Bird's note.
var portrait := false ## Drawn in the Field Guide: walks in place, never fights.
var aim_at := Vector2.ZERO ## Where a Bow Scribble locked its aim when it started drawing.
var grid_walk := false ## Ruler Scribble: only moves straight across or straight down the grid.
var _grid_axis := 0 ## 0 = moving across, 1 = moving up/down.
var regen_pct := 0.0 ## Soggy Scribble: heals this share of its max HP per second.
var armor_hits := 0 ## Note-Shell: sticky notes left; each hit peels one off instead of hurting.
var blink_interval := 0.0 ## Folded Note: seconds between folds.
var blink_distance := 0.0
var _blink_timer := 0.0
var summon_id := "" ## The Big Spill: what it shakes loose, every `summon_interval` seconds.
var summon_interval := 0.0
var _summon_timer := 0.0
var max_armor := 0
var armor_regen := 0.0 ## Old Sticky: seconds for a peeled note to grow back.
var _armor_timer := 0.0
var slam_radius := 0.0 ## The Compass: size of the circle it marks.

var _attack_timer := 0.4
var _knockback := Vector2.ZERO


func setup(id: String, line: int) -> void:
	var def := Balance.enemy(id)
	var lines := Balance.section("lines")
	type_id = id
	max_hp = float(def["hp"]) * pow(float(lines["hp_growth"]), line - 1)
	if def.get("boss", false):
		var loot := Balance.section("loot")
		var tier := maxi(1, line / int(loot["boss_every"]))
		max_hp *= 1.0 + float(loot["boss_tier_hp_bonus"]) * (tier - 1)
	hp = max_hp
	damage = float(def["damage"]) * pow(float(lines["damage_growth"]), line - 1)
	speed = float(def["speed"]) * randf_range(0.9, 1.1)
	attack_interval = float(def["attack_interval"])
	shavings = int(def["shavings"])
	knockback_taken = float(def["knockback_taken"])
	height = float(def["size"])
	line_width = float(def["line_width"])
	ink_color = Color(String(def["color"]))
	gait = GAIT_BY_NAME.get(String(def["gait"]), Gait.SHAMBLE)
	head_style = String(def.get("head", "scribble"))
	is_special = bool(def.get("special", false))
	keep_range = float(def.get("keep_range", 0.0))
	attack_range = float(def.get("attack_range", 0.0))
	shot_speed = float(def.get("shot_speed", 0.0))
	gear = String(def.get("gear", ""))
	windup = float(def.get("windup", 0.0))
	grid_walk = bool(def.get("grid_walk", false))
	regen_pct = float(def.get("regen_pct", 0.0))
	armor_hits = int(def.get("armor_hits", 0))
	blink_interval = float(def.get("blink_interval", 0.0))
	blink_distance = float(def.get("blink_distance", 0.0))
	_blink_timer = blink_interval * randf_range(0.6, 1.0)
	summon_id = String(def.get("summon", ""))
	summon_interval = float(def.get("summon_interval", 0.0))
	_summon_timer = summon_interval * 0.5
	max_armor = armor_hits
	armor_regen = float(def.get("armor_regen", 0.0))
	slam_radius = float(def.get("slam_radius", 0.0))
	hit_radius = height * 0.26
	reveal = 0.0


## The body as a capsule: a line from the hips' level down near the feet up to the head,
## `body_width` thick. Matches the drawn figure much better than one circle.
func body_segment() -> PackedVector2Array:
	return PackedVector2Array([position + Vector2(0, -height * 0.12), position + Vector2(0, -height * 0.9)])


func body_width() -> float:
	return height * 0.17


## True if a circle of `radius` at `point` touches the body.
func touches(point: Vector2, radius: float) -> bool:
	var seg := body_segment()
	var closest := Geometry2D.get_closest_point_to_segment(point, seg[0], seg[1])
	return closest.distance_to(point) <= body_width() + radius


## A shield-bearer blocks a shot travelling toward its front (from within about
## 60 degrees of the way it faces). Shots from above, below or behind get through.
func blocks(shot_velocity: Vector2) -> bool:
	if gear != "shield" or dying:
		return false
	var incoming := -shot_velocity.normalized()
	return incoming.dot(Vector2(facing, 0.0)) > 0.5


func is_targetable() -> bool:
	return not dying and reveal > 0.5


func take_hit(amount: float, from_dir: Vector2, knock := 120.0) -> void:
	if dying:
		return
	if armor_hits > 0:
		# Peel one sticky note off instead of taking damage.
		armor_hits -= 1
		hit_flash = 0.6
		_knockback += from_dir.normalized() * knock * 0.5 * knockback_taken
		battlefield.spawn_block(body_center() + Vector2(0, -height * 0.1), "peeled")
		queue_redraw()
		return
	Audio.play("hit")
	hp -= amount
	hit_flash = 1.0
	_knockback += from_dir.normalized() * knock * knockback_taken
	battlefield.spawn_damage_text(body_center() + Vector2(0, -height * 0.5), amount)
	if hp <= 0.0:
		die(true)


func die(rewarded: bool) -> void:
	if dying:
		return
	dying = true
	died.emit(self, rewarded)


func _process(delta: float) -> void:
	if portrait:
		reveal = 1.0
		animate(delta)
		queue_redraw()
		return
	if dying:
		move_speed = 0.0
		animate(delta)
		if death >= 1.0:
			queue_free()
		return
	reveal = minf(1.0, reveal + delta * 2.5)
	if regen_pct > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + max_hp * regen_pct * delta)
	if armor_regen > 0.0 and armor_hits < max_armor:
		_armor_timer += delta
		if _armor_timer >= armor_regen:
			_armor_timer = 0.0
			armor_hits += 1
			queue_redraw()
	if summon_id != "" and reveal >= 1.0 and stuck <= 0.0:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = summon_interval
			lunge = 1.0
			battlefield.summon(self, summon_id)
	if stuck > 0.0:
		# Frozen under a sticky note: no moving, no attacking, a wind-up is cancelled.
		stuck -= delta
		_windup_left = -1.0
		move_speed = 0.0
		_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
		position += _knockback * delta
		animate(delta)
		return

	# Melee Scribbles can't get past the weapon ring: they stop at the dashed circle and
	# scratch at it, so they are always in front of the weapons.
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	var reach := keep_range if keep_range > 0.0 else GameState.ring_radius + hit_radius + 30.0
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	if blink_interval > 0.0 and dist > reach + 60.0:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink(to_player / dist, minf(blink_distance, dist - reach - 20.0))
	var stopped := false # In place at its range, so it can attack (bosses attack on the move too).
	if dist > reach:
		var dir := to_player / dist
		if grid_walk:
			# Along the grid: keep going one way until the other way is clearly further.
			var ax := absf(to_player.x)
			var ay := absf(to_player.y)
			if _grid_axis == 0 and ay > ax * 1.6 + 20.0:
				_grid_axis = 1
			elif _grid_axis == 1 and ax > ay * 1.6 + 20.0:
				_grid_axis = 0
			if _grid_axis == 0 and ax < 8.0:
				_grid_axis = 1
			elif _grid_axis == 1 and ay < 8.0:
				_grid_axis = 0
			dir = Vector2(signf(to_player.x), 0.0) if _grid_axis == 0 else Vector2(0.0, signf(to_player.y))
		var vel := dir * speed * (0.3 if reveal < 1.0 else 1.0) + battlefield.separation(self)
		position += vel * delta
		move_speed = vel.length()
		if absf(dir.x) > 0.15:
			facing = signf(dir.x)
	elif keep_range <= 0.0 and dist < reach - 12.0:
		# The Doodle walked onto it: step back out to the ring's edge, still facing it.
		var back := -to_player / maxf(dist, 0.01)
		position += (back * speed * 1.4 + battlefield.separation(self)) * delta
		move_speed = speed
		if absf(to_player.x) > 2.0:
			facing = signf(to_player.x)
	else:
		stopped = true
		move_speed = move_toward(move_speed, 0.0, 300.0 * delta)
		if absf(to_player.x) > 2.0:
			facing = signf(to_player.x)
	if stopped or (attack_range > 0.0 and dist <= attack_range and reveal >= 1.0):
		_attack_timer -= delta
		if _attack_timer <= 0.0 and _windup_left < 0.0:
			_attack_timer = attack_interval
			if windup > 0.0:
				# Raise the sword / draw the bow first: the Doodle can walk away.
				_windup_left = windup
				aim_at = battlefield.ring.position
				Audio.play("bowdraw" if gear == "bow" else "windup")
				GameState.request_hint("windup")
			else:
				lunge = 1.0
				battlefield.enemy_attacks(self)
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left < 0.0:
			lunge = 1.0
			if gear == "sword":
				_strike(dist <= reach + 25.0)
			elif gear == "compass":
				_compass_strike()
			else:
				battlefield.enemy_attacks(self)
	position += _knockback * delta
	animate(delta)


## Folded Note: vanishes in a puff and is redrawn further along toward the Doodle.
func _blink(dir: Vector2, distance: float) -> void:
	_blink_timer = blink_interval
	if distance < 20.0:
		return
	battlefield.spawn_splat(position + Vector2(0, -height * 0.4), Color(ink_color, 0.5), height * 0.18)
	position += dir * distance
	reveal = 0.35 # Quickly drawn back in at the new spot.
	Audio.play("page")


## The Compass digs in: it only hurts if the Doodle is still inside the marked circle.
func _compass_strike() -> void:
	battlefield.spawn_splat(aim_at, Color(ink_color, 0.5), slam_radius * 0.35)
	battlefield.shake(6.0)
	Audio.play("blast")
	if battlefield.ring.position.distance_to(aim_at) <= slam_radius:
		battlefield.hurt_player(damage, type_id)


## The Duelist's slash lands only if the Doodle is still in reach.
func _strike(in_reach: bool) -> void:
	var dir := (battlefield.ring.position - body_center()).normalized()
	battlefield.spawn_slash(body_center() + dir * height * 0.3, dir, height * 0.9, 0.7, ink_color)
	if in_reach:
		battlefield.enemy_attacks(self)
	else:
		Audio.play("sword")


func _draw() -> void:
	super()
	if stuck > 0.0 and not dying:
		# The sticky note slapped across its middle.
		draw_set_transform(Vector2(0, -height * 0.55), 0.2, Vector2.ONE)
		var r := Rect2(Vector2(-height * 0.22, -height * 0.18), Vector2(height * 0.44, height * 0.36))
		draw_rect(r, Color("#fff3a6", minf(1.0, stuck * 2.0)))
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.3, -3), Vector2(r.size.x * 0.4, 7)), Color(1, 1, 1, 0.6 * minf(1.0, stuck * 2.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if armor_hits > 0 and not dying:
		# The sticky notes stuck over its body, one per hit it can still shrug off.
		for i in armor_hits:
			draw_set_transform(Vector2(facing * height * 0.03 * i, -height * (0.5 - 0.12 * i)), -0.15 + 0.3 * i, Vector2.ONE)
			var r := Rect2(Vector2(-height * 0.2, -height * 0.16), Vector2(height * 0.4, height * 0.32))
			draw_rect(r, Color("#ffe873", 0.92 * reveal))
			draw_rect(r, Color(ink_color.darkened(0.3), 0.6 * reveal), false, 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not dying and reveal >= 1.0:
		_draw_gear()
	if show_hitboxes:
		# Debug: the capsule weapons actually test against, in local coordinates.
		var seg := body_segment()
		var w := body_width()
		draw_line(seg[0] - position, seg[1] - position, Color(1, 0, 1, 0.25), w * 2.0)
		draw_circle(seg[0] - position, w, Color(1, 0, 1, 0.25))
		draw_circle(seg[1] - position, w, Color(1, 0, 1, 0.25))
	if is_special and not dying and reveal >= 1.0 and not portrait:
		var bar := Rect2(-height * 0.4, -height * 1.32, height * 0.8, 9)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)), Color(ink_color, 0.6))
		draw_rect(bar, Ink.PLAYER, false, 2.0)


## Draws the Duelist's sword or the shield-bearer's shield in red ink.
func _draw_gear() -> void:
	if _arm_a.is_empty():
		return
	var hand: Vector2 = _arm_a[_arm_a.size() - 1]
	var hand_pos := Vector2(hand.x * facing, hand.y)
	match gear:
		"sword":
			# Angle above horizontal: resting forward, raised high while winding up,
			# slashing down on the strike.
			var raise := -0.4
			if _windup_left >= 0.0:
				raise = lerpf(-0.4, -2.3, clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0) * 3.0)
			raise = lerpf(raise, 0.7, lunge)
			var angle := raise if facing > 0.0 else PI - raise
			var glow := 0.25
			if _windup_left >= 0.0:
				glow = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 40.0)
			draw_set_transform(hand_pos, angle, Vector2.ONE * height / 48.0)
			WeaponArt.draw(self, "sword", Ink.HIT, glow, 1.0, 0.0, Ink.boil_seed(figure_seed), ink_color.darkened(0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"bow":
			# Held out toward the locked aim; the string pulls back as it draws, and a
			# dotted line shows where the arrow will fly.
			var drawing := _windup_left >= 0.0
			var target := position + Vector2(facing * 200.0, -height * 0.5)
			if battlefield != null:
				target = aim_at if drawing else battlefield.ring.position
			var local_target := target - position # Both in the battlefield's space.
			var aim_dir := (local_target - hand_pos).normalized()
			var charge := 0.2
			if drawing:
				charge = clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
				var from := hand_pos + aim_dir * 30.0
				var dash := 0.0
				var length := minf(local_target.distance_to(from), 520.0)
				while dash < length:
					draw_line(from + aim_dir * dash, from + aim_dir * minf(dash + 10.0, length), Color(Ink.HIT, 0.25 + 0.45 * charge), 2.0)
					dash += 22.0
			draw_set_transform(hand_pos, aim_dir.angle(), Vector2.ONE * height / 46.0)
			WeaponArt.draw(self, "bow", Ink.HIT, 0.25 + 0.5 * charge, charge, 0.0, Ink.boil_seed(figure_seed), ink_color.darkened(0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"compass":
			# A drawing compass in its hand: two legs, a pencil on one.
			var top := hand_pos + Vector2(0, -height * 0.18)
			var spread := 0.35 if _windup_left < 0.0 else 0.6
			var leg_len := height * 0.34
			var cs := Ink.boil_seed(figure_seed + 5)
			var leg_a := top + Vector2(sin(spread), cos(spread)) * leg_len
			var leg_b := top + Vector2(-sin(spread), cos(spread)) * leg_len
			Ink.stroke(self, PackedVector2Array([top, leg_a]), ink_color.darkened(0.3), 3.0, cs, 0.4)
			Ink.stroke(self, PackedVector2Array([top, leg_b]), ink_color.darkened(0.3), 3.0, cs + 1, 0.4)
			draw_circle(top, 5.0, ink_color.darkened(0.3))
			Ink.stroke(self, PackedVector2Array([leg_b, leg_b + (leg_b - top).normalized() * 10.0]), Color("e0b040"), 4.0, cs + 2, 0.3)
			if _windup_left >= 0.0 and battlefield != null:
				# The circle it is marking around the Doodle, drawn in as it charges.
				var charge := clampf(1.0 - _windup_left / maxf(windup, 0.01), 0.0, 1.0)
				var c := aim_at - position
				draw_circle(c, slam_radius, Color(Ink.HIT, 0.08 + 0.12 * charge))
				Ink.stroke(self, Ink.trim(Ink.circle_points(c, slam_radius, cs + 3, 1.5, 32), charge), Color(Ink.HIT, 0.75), 3.0, cs + 3, 0.0)
		"shield":
			var c := Vector2(facing * height * 0.2, -height * 0.55)
			var r := height * 0.2
			draw_circle(c, r, Color(0.93, 0.86, 0.7, 0.95))
			var s := Ink.boil_seed(figure_seed + 3)
			Ink.circle(self, c, r, ink_color.darkened(0.3), 3.0, s, 0.8)
			Ink.stroke(self, PackedVector2Array([c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.7)]), ink_color.darkened(0.3), 2.4, s + 1, 0.4)
			Ink.stroke(self, PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(r * 0.7, 0)]), ink_color.darkened(0.3), 2.4, s + 2, 0.4)
	if _windup_left >= 0.0:
		# A warning "!" over its head while it winds up.
		var top := Vector2(0, -height * 1.15)
		draw_circle(top, 14.0, Color(Ink.HIT, 0.9))
		Ink.text(self, top + Vector2(0, 8), "!", 24, Color.WHITE)
