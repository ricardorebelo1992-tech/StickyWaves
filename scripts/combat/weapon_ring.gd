class_name WeaponRing
extends Node2D
## The ring of weapon slots orbiting the Doodle. Each weapon attacks outward
## on its own cooldown when a Scribble is in front of it.

const WEAPON_SCALE := 1.35

class Slot:
	var weapon: Dictionary = {}
	var cooldown := 0.0
	var anim := 0.0 ## 1 right after attacking, fades to 0.
	var seed_value := 0
	var aim_offset := 0.0 ## Radians the weapon turned from straight-out to aim its last shot.
	var traps: Array[Trap] = [] ## Traps this weapon has on the page (oldest first).
	var skill := 0.0 ## 0..1: the family skill charging up; it fires by itself when full.
	var skill_flash := 0.0 ## 1 right after the skill fired, fades out.
	var ammo := 0 ## Guns: shots left in the magazine (empty = reloading).
	var idle := 0.0 ## Guns: seconds with nothing to shoot (tops the magazine back up).
	var auto_left := 0.0 ## Guns: seconds of Full Auto left.
	var auto_angle := 0.0
	var auto_timer := 0.0
	var lunge := 0.0 ## Blades: px the last swing stepped out from the ring (drawn out there while it fades).

var battlefield: Battlefield
var radius := 92.0 ## The Doodle's own ring; outer rings (Second Circle) sit further out, see slot_radius().
var angle := 0.0
var outer_angle := 0.0 ## The outer rings' turn (they go the other way, a bit slower).
var slots: Array[Slot] = []
var sizes: Array[int] = [6] ## Slots per ring, the Doodle's own ring first (GameState.ring_sizes()).
var drain := 1.0 ## Below 1 while a Low Battery drains the weapons (they charge this much slower).


func _ready() -> void:
	radius = float(Balance.section("ring")["radius"])
	GameState.loadout_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	slots.clear()
	sizes = GameState.ring_sizes()
	for w: Dictionary in GameState.equipped:
		var s := Slot.new()
		s.weapon = w
		s.seed_value = randi() % 100000
		if not w.is_empty():
			s.cooldown = GameState.weapon_cooldown(w) * randf()
			s.ammo = magazine(w)
		slots.append(s)


## Which ring slot `i` rides (0 = the Doodle's own) and its place on that ring.
func ring_of(i: int) -> Vector2i:
	var k := 0
	while k < sizes.size() - 1 and i >= sizes[k]:
		i -= sizes[k]
		k += 1
	return Vector2i(k, i)


func slot_angle(i: int) -> float:
	var at := ring_of(i)
	var n := maxi(1, sizes[at.x])
	if at.x == 0:
		return angle + TAU * at.y / n
	# Each outer ring is set half a slot round from the one inside it, so they don't line up.
	return (outer_angle if at.x % 2 == 1 else -outer_angle) + TAU * (at.y + 0.5 * at.x) / n


func slot_direction(i: int) -> Vector2:
	return Vector2.from_angle(slot_angle(i))


func slot_radius(i: int) -> float:
	return radius + ring_of(i).x * float(Balance.section("ring").get("ring_gap", 66.0))


## Where slot `i`'s weapon is, in the battlefield's space.
func slot_origin(i: int) -> Vector2:
	return position + slot_direction(i) * slot_radius(i)


func _process(delta: float) -> void:
	radius = GameState.ring_radius
	if slots.size() != GameState.equipped.size():
		_rebuild()
	var speed := float(Balance.section("ring")["rotation_speed"]) * GameState.attack_speed
	angle = wrapf(angle + speed * delta, 0.0, TAU)
	outer_angle = wrapf(outer_angle + speed * float(Balance.section("ring").get("outer_spin", -0.7)) * delta, 0.0, TAU)
	drain = battlefield.weapon_drain() if battlefield != null else 1.0
	for i in slots.size():
		var s := slots[i]
		s.anim = move_toward(s.anim, 0.0, delta * 3.0)
		s.aim_offset = move_toward(s.aim_offset, 0.0, delta * 1.5)
		s.skill_flash = move_toward(s.skill_flash, 0.0, delta * 2.0)
		if s.weapon.is_empty() or not battlefield.combat_active():
			continue
		s.cooldown -= delta * GameState.attack_speed * drain
		if s.auto_left > 0.0:
			if GameState.weapon_family(s.weapon) == "flame":
				_dragon_breath(s, i, delta)
			elif GameState.weapon_family(s.weapon) == "bolt":
				_thunderstorm(s, delta)
			else:
				_full_auto(s, i, delta)
			continue
		if s.cooldown > 0.0:
			continue
		var dir := slot_direction(i)
		var origin := slot_origin(i)
		# A Scribble that got inside the ring is a threat to the Doodle: the weapons that can
		# reach it turn inward and attack it instead of looking outward.
		var inside := battlefield.nearest_inside_ring(origin, slot_radius(i), GameState.weapon_range(s.weapon))
		var turn := 0.0
		if inside != null:
			var inward := (inside.body_center() - origin).normalized()
			turn = dir.angle_to(inward)
			dir = inward
		var gun := GameState.weapon_family(s.weapon) == "gun"
		if gun and s.ammo <= 0:
			s.ammo = magazine(s.weapon) # The reload (the cooldown) is over.
		if _try_attack(s, origin, dir):
			s.aim_offset = s.aim_offset + turn if GameState.weapon_family(s.weapon) != "blade" else turn
			s.cooldown = GameState.weapon_cooldown(s.weapon)
			s.idle = 0.0
			if gun:
				# A gun fires its magazine fast, then has to reload.
				s.ammo -= 1
				if s.ammo <= 0:
					s.cooldown = float(Balance.weapon(s.weapon["type"]).get("reload", 1.5))
					Audio.play("tap")
			s.anim = 1.0
			if randf() < GameState.sticker_value(s.weapon, "double"):
				s.cooldown = 0.12 # Double Tap: goes again right away.
			_charge_skill(s, origin, dir)
	# Under an open notebook screen's paper (StickFigure.cover) the spinning ring barely shows.
	var reach := radius + (sizes.size() - 1) * float(Balance.section("ring").get("ring_gap", 66.0)) + 60.0
	var above := reach
	for s in slots:
		if s.auto_left > 0.0 and not s.weapon.is_empty() and GameState.weapon_family(s.weapon) == "bolt":
			above = maxf(reach, 270.0) # the Thunderstorm's cloud hangs over the Doodle
	var box := Rect2(position - Vector2(reach, above), Vector2(reach * 2.0, reach + above))
	if not StickFigure.cover.encloses(box) or Engine.get_process_frames() % StickFigure.COVERED_EVERY == 0:
		queue_redraw()


## Shots in a gun's magazine (bigger on Epic and Legendary ones).
static func magazine(w: Dictionary) -> int:
	return int(Balance.weapon(w["type"]).get("magazine", 0)) + int(GameState.perk(w).get("magazine_bonus", 0))


## Full Auto: the gun spins all the way round the Doodle, spraying shots.
func _full_auto(s: Slot, i: int, delta: float) -> void:
	var def := skill_def(s.weapon)
	var dur := float(def.get("duration", 1.2))
	s.auto_left -= delta
	s.auto_timer -= delta
	var dmg := _weapon_damage(s.weapon) * float(def.get("damage_mult", 0.7))
	var wdef := Balance.weapon(s.weapon["type"])
	var color := Balance.rarity_color(s.weapon["rarity"])
	var glow := float(Balance.rarity(s.weapon["rarity"])["glow"])
	while s.auto_timer <= 0.0:
		s.auto_timer += float(def.get("interval", 0.04))
		s.auto_angle += TAU * float(def.get("interval", 0.04)) / dur
		var aim := Vector2.from_angle(s.auto_angle)
		var origin := slot_origin(i)
		var shot := battlefield.spawn_projectile("bullet", origin, aim * float(wdef.get("projectile_speed", 900.0)),
			dmg, GameState.weapon_range(s.weapon), 0.0, color, glow)
		shot.element = GameState.weapon_element(s.weapon)
		shot.bonus = GameState.hit_bonus(s.weapon)
		shot.pierce = int(wdef.get("pierce", 1))
	s.aim_offset = slot_direction(i).angle_to(Vector2.from_angle(s.auto_angle))
	s.anim = 1.0
	if Engine.get_process_frames() % 4 == 0:
		Audio.play("tap")
	if s.auto_left <= 0.0:
		s.auto_left = 0.0
		s.ammo = magazine(s.weapon)
		s.cooldown = GameState.weapon_cooldown(s.weapon)


## Click weapons: instant hits at a point, no projectile. Cursor Clicker clicks the nearest
## Scribbles, Drag Select boxes the biggest crowd, Delete Key deletes the toughest one.
func _click(s: Slot, def: Dictionary, dmg: float, element: String, bonus: Dictionary, color: Color, reach: float) -> bool:
	var near := battlefield.enemies_near(position, reach)
	if near.is_empty():
		return false
	var perk := GameState.perk(s.weapon)
	if def.has("box"):
		# Drag Select: a box dragged over the biggest crowd in reach.
		var half := Vector2.ONE * float(def["box"]) * float(perk.get("aoe_mult", 1.0))
		var target := battlefield.densest_near(position, reach, half.x)
		if target == null:
			return false
		var center := target.body_center()
		battlefield.spawn_select(center, half, color)
		for e in battlefield.enemies_in_box(center, half):
			e.take_hit(dmg, e.body_center() - center, 40.0, element, bonus)
		Audio.play("tap")
		return true
	if def.has("execute"):
		# Delete Key: one big press on the toughest Scribble in reach.
		var tough: Enemy = near[0]
		for e in near:
			if e.hp > tough.hp:
				tough = e
		var line := float(def["execute"]) + float(perk.get("execute_bonus", 0.0))
		var hit := dmg
		if not tough.is_special and (tough.hp - dmg * tough.damage_taken_mult()) <= tough.max_hp * line:
			hit = tough.hp + 1.0
			battlefield.spawn_combo_text(tough.body_center() + Vector2(0, -tough.height * 0.7), "DELETED!", Ink.HIT)
		tough.take_hit(hit, tough.body_center() - position, 200.0, element, bonus)
		battlefield.spawn_click(tough.body_center(), color, 34.0)
		battlefield.spawn_select(tough.body_center(), Vector2(tough.height * 0.45, tough.height * 0.6), color, 0.35)
		battlefield.shake(3.0)
		Audio.play("blast")
		return true
	# Cursor Clicker: click the nearest few.
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	var n := int(def.get("targets", 1)) + int(perk.get("targets_bonus", 0))
	for e in near.slice(0, n):
		e.take_hit(dmg, e.body_center() - position, 30.0, element, bonus)
		battlefield.spawn_click(e.body_center(), color)
	if Engine.get_process_frames() % 2 == 0:
		Audio.play("tap")
	return true

## One lightning strike from a bolt weapon onto `target`.
func _strike(s: Slot, target: Enemy, dmg: float, chain_extra: float, sky := Vector2.INF) -> void:
	var def := Balance.weapon(s.weapon["type"])
	var chains := int(round((int(def.get("chains", 2)) + int(GameState.perk(s.weapon).get("chains_bonus", 0))) * chain_extra))
	battlefield.lightning_strike(target, dmg, chains, float(def.get("chain_range", 150.0)), float(def.get("chain_mult", 0.7)),
		GameState.weapon_element(s.weapon), GameState.hit_bonus(s.weapon), _beam_color(def, Balance.rarity_color(s.weapon["rarity"])),
		float(def.get("aoe_radius", 0.0)), sky)


## Thunderstorm: a cloud over the Doodle strikes Scribbles all over the page.
func _thunderstorm(s: Slot, delta: float) -> void:
	var def := skill_def(s.weapon)
	s.auto_left -= delta
	s.auto_timer -= delta
	while s.auto_timer <= 0.0 and s.auto_left > 0.0:
		s.auto_timer += float(def.get("duration", 4.0)) / float(def.get("strikes", 12))
		var near := battlefield.enemies_near(position, GameState.weapon_range(s.weapon) * float(def.get("reach_mult", 1.6)))
		if not near.is_empty():
			# Out of the cloud hanging over the Doodle.
			var sky := position + Vector2(randf_range(-90, 90), -195)
			_strike(s, near.pick_random(), _weapon_damage(s.weapon) * float(def.get("damage_mult", 1.5)), 1.0, sky)
			battlefield.shake(3.0)
	s.anim = 1.0
	if s.auto_left <= 0.0:
		s.auto_left = 0.0
		s.cooldown = GameState.weapon_cooldown(s.weapon)


## Dragon's Breath: the flame sweeps all the way round the Doodle, then leaves a ring of fire.
func _dragon_breath(s: Slot, i: int, delta: float) -> void:
	var def := skill_def(s.weapon)
	var wdef := Balance.weapon(s.weapon["type"])
	var dur := float(def.get("duration", 2.5))
	var color := _beam_color(wdef, Balance.rarity_color(s.weapon["rarity"]))
	var element := GameState.weapon_element(s.weapon)
	var bonus := GameState.hit_bonus(s.weapon)
	var dmg := _weapon_damage(s.weapon) * float(def.get("damage_mult", 1.0))
	var reach := GameState.weapon_range(s.weapon) * float(def.get("reach_mult", 1.4))
	s.auto_left -= delta
	s.auto_timer -= delta
	while s.auto_timer <= 0.0:
		s.auto_timer += float(def.get("interval", 0.1))
		s.auto_angle += TAU * float(def.get("interval", 0.1)) / dur
		var dir := Vector2.from_angle(s.auto_angle)
		var origin := slot_origin(i)
		var half := deg_to_rad(50.0) * 0.5
		for e in battlefield.enemies_in_cone(origin, dir, reach, half):
			e.take_hit(dmg, e.body_center() - origin, 30.0, element, bonus)
		battlefield.spawn_flame(origin, dir, reach, half, color)
	s.aim_offset = slot_direction(i).angle_to(Vector2.from_angle(s.auto_angle))
	s.anim = 1.0
	if s.auto_left <= 0.0:
		s.auto_left = 0.0
		s.cooldown = GameState.weapon_cooldown(s.weapon)
		# The ring of fire it leaves behind.
		var n := int(def.get("patches", 8))
		for k in n:
			var at := position + Vector2.from_angle(TAU * k / n) * (radius + 70.0)
			var t := battlefield.spawn_trap("puddle", String(s.weapon["type"]), at, dmg * 0.5, element if element != "" else "fire",
				bonus, 46.0, float(def.get("patch_life", 4.0)), color, 0.6)
			t.slows = element == "frost"
		battlefield.shake(5.0)


## Fires one launcher shot: a missile (homing, blows up) or a cannonball (rolls on, knocks back).
func _launch(s: Slot, type_id: String, origin: Vector2, aim: Vector2, dmg: float, reach: float, target: Enemy) -> Projectile:
	var def := Balance.weapon(type_id)
	var perk := GameState.perk(s.weapon)
	var kind := String(def.get("shot", "missile"))
	var shot := battlefield.spawn_projectile(kind if kind in ["cannonball", "comet"] else "missile", origin, aim * float(def.get("projectile_speed", 400.0)),
		dmg, reach, float(def.get("aoe_radius", 0.0)) * float(perk.get("aoe_mult", 1.0)),
		Balance.rarity_color(s.weapon["rarity"]), float(Balance.rarity(s.weapon["rarity"])["glow"]))
	shot.element = GameState.weapon_element(s.weapon)
	shot.bonus = GameState.hit_bonus(s.weapon)
	shot.homing = float(def.get("homing", 0.0))
	shot.lock = target
	shot.wobble = float(def.get("wobble", 0.0))
	shot.pierce = int(def.get("pierce", 1)) + int(perk.get("pierce", 0))
	shot.knock = float(def.get("knock", 90.0))
	shot.sparkles = int(def.get("sparkles", 0))
	shot.sparkle_damage = float(def.get("sparkle_damage", 0.4))
	return shot


func _weapon_damage(w: Dictionary) -> float:
	return GameState.weapon_damage(w) * GameState.damage_mult


## `origin` (the weapon) and `dir` are in battlefield coordinates.
func _try_attack(s: Slot, origin: Vector2, dir: Vector2) -> bool:
	var type_id: String = s.weapon["type"]
	var family := Balance.weapon_family(type_id)
	var def := Balance.weapon(type_id)
	var element := GameState.weapon_element(s.weapon)
	var bonus := GameState.hit_bonus(s.weapon)
	var dmg := _weapon_damage(s.weapon)
	var color := Balance.rarity_color(s.weapon["rarity"])
	var reach := GameState.weapon_range(s.weapon)
	match family:
		"blade":
			# A swipe from the sword itself, only in front of it: an arc ahead of the blade,
			# pointing out from the ring. The slash effect draws exactly that arc.
			var half := deg_to_rad(float(def["cone_degrees"]) + float(GameState.perk(s.weapon).get("cone_bonus", 0.0))) * 0.5 * Sketchbook.mult("sword_cone")
			var hits := battlefield.enemies_in_cone(origin, dir, reach, half)
			var step := 0.0
			if hits.is_empty():
				# Lunge: nothing in the arc, but a Scribble (a boss keeping its distance) is
				# just past it, so the blade steps out toward it and swings from there.
				var far := battlefield.nearest_in_cone(origin, dir, reach + float(def.get("lunge", 0.0)), half)
				if far == null:
					return false
				step = clampf(origin.distance_to(far.body_center()) - reach * 0.6, 0.0, float(def.get("lunge", 0.0)))
				origin += dir * step
				hits = battlefield.enemies_in_cone(origin, dir, reach, half)
				if hits.is_empty():
					return false
			s.lunge = step
			var execute := float(def.get("execute", 0.0))
			for e in hits:
				var hit := dmg
				if execute > 0.0 and (e.hp - dmg * e.damage_taken_mult()) <= e.max_hp * execute and not e.is_special:
					hit = e.hp + 1.0 # Paper Cutter: chops off anything nearly finished.
					battlefield.spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.6), "CHOP!", Ink.HIT)
				e.take_hit(hit, e.body_center() - origin, float(def.get("knock", 170.0)), element, bonus)
			battlefield.spawn_slash(origin, dir, reach, half, color)
			Audio.play("sword")
			return true
		"bow", "staff":
			var kind := family
			# Every projectile launches from its own weapon and flies straight out, never
			# homing. It looses when a Scribble is roughly ahead and hits whatever it crosses.
			# The weapon turns to aim at the nearest Scribble in its forward arc (never
			# behind it) and fires a straight shot at where that Scribble is now.
			var half_fire := deg_to_rad(float(def["fire_degrees"])) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			var start := origin
			Audio.play(kind)
			var perk := GameState.perk(s.weapon)
			var shot := battlefield.spawn_projectile(kind, start, aim * float(def["projectile_speed"]) * Sketchbook.mult("bow_speed"),
				dmg, reach, float(def.get("aoe_radius", 0.0)) * Sketchbook.mult("staff_aoe") * float(perk.get("aoe_mult", 1.0)),
				color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
			shot.pierce = int(perk.get("pierce", 1))
			shot.bounces = int(def.get("bounces", 0)) + int(perk.get("bounces_bonus", 0))
			shot.element = element
			shot.bonus = bonus
			return true
		"pen":
			# Flicks a fan of ink drops at the nearest Scribble ahead: short range, but the
			# spread catches the ones bunched up beside it.
			var half_fire := deg_to_rad(float(def["fire_degrees"])) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			var drops := int(GameState.perk(s.weapon).get("drops", def["drops"]))
			var spread := deg_to_rad(float(def["spread_degrees"]))
			Audio.play("quill")
			for k in drops:
				var a := (k - (drops - 1) * 0.5) * spread
				var drop := battlefield.spawn_projectile("quill", origin, aim.rotated(a) * float(def["projectile_speed"]),
					dmg, reach, 0.0, color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
				drop.element = element
				drop.bonus = bonus
			return true
		"throw":
			# Thrown weapons fly as themselves, spinning: homing planes, boomerangs that
			# come back and stars that bounce from Scribble to Scribble.
			var half_fire := deg_to_rad(float(def.get("fire_degrees", 120.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			var perk := GameState.perk(s.weapon)
			var shot := battlefield.spawn_projectile("thrown", origin, aim * float(def["projectile_speed"]),
				dmg, reach, 0.0, color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
			shot.weapon_type = type_id
			shot.element = element
			shot.bonus = bonus
			shot.homing = float(def.get("homing", 0.0))
			shot.returns = bool(def.get("returns", false))
			shot.bounces = int(def.get("bounces", 0)) + int(perk.get("bounces_bonus", 0))
			shot.stun = float(def.get("stun", 0.0)) + float(perk.get("stun", 0.0))
			Audio.play("bow")
			return true
		"beam":
			# A straight beam out to its full range: it hits every Scribble along it.
			var half_fire := deg_to_rad(float(def.get("fire_degrees", 60.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			var width := float(def.get("width", 10.0)) * float(GameState.perk(s.weapon).get("width_mult", 1.0))
			battlefield.beam(origin, aim, reach, width, dmg, element, bonus, _beam_color(def, color))
			Audio.play("blast")
			return true
		"aura":
			# Pulses around the Doodle itself, whichever way the ring is facing.
			var r := reach * float(GameState.perk(s.weapon).get("radius_mult", 1.0))
			var blocks := bool(def.get("blocks_shots", false))
			var any := battlefield.enemies_near(position, r).size() > 0
			if not any and not (blocks and battlefield.enemy_shots_near(position, r) > 0):
				return false
			battlefield.pulse(position, r, dmg, element, bonus, _beam_color(def, color), blocks, float(def.get("reflect", 0.0)))
			return true
		"click":
			return _click(s, def, dmg, element, bonus, _beam_color(def, color), reach)
		"bolt":
			# Lightning from the sky onto a Scribble in range (any side), jumping on from there.
			var near := battlefield.enemies_near(position, reach)
			if near.is_empty():
				return false
			var target: Enemy = near.pick_random()
			_strike(s, target, dmg, 1.0)
			return true
		"flame":
			# A quick spray of flame in a short cone ahead: everything in it burns (or freezes).
			var half := deg_to_rad(float(def.get("cone_degrees", 40.0))) * 0.5
			# The nozzle swivels (like a gun) onto the nearest Scribble in its `fire_degrees`.
			var swivel := deg_to_rad(float(def.get("fire_degrees", 0.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, maxf(half, swivel))
			if target == null:
				return false
			if swivel > half:
				var aim := (target.body_center() - origin).normalized()
				s.aim_offset = dir.angle_to(aim)
				dir = aim
			var hits := battlefield.enemies_in_cone(origin, dir, reach, half)
			if hits.is_empty():
				return false
			for e in hits:
				e.take_hit(dmg, e.body_center() - origin, 20.0, element, bonus)
			battlefield.spawn_flame(origin, dir, reach, half, _beam_color(def, color))
			if Engine.get_process_frames() % 3 == 0:
				Audio.play("blast")
			return true
		"launcher":
			# A missile that chases the nearest Scribble ahead and blows up on it (the Pirate
			# Cannon fires a ball instead: no chasing, it rolls on through and knocks back hard).
			var half_fire := deg_to_rad(float(def.get("fire_degrees", 120.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			_launch(s, type_id, origin, aim, dmg, reach, target)
			Audio.play("staff")
			return true
		"gun":
			# One quick shot at the nearest Scribble ahead; the magazine is counted by the caller.
			var half_fire := deg_to_rad(float(def.get("fire_degrees", 50.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				s.idle += 0.016
				if s.idle > 1.5 and s.ammo < magazine(s.weapon):
					s.ammo = magazine(s.weapon) # Reloads quietly when there's nothing to shoot.
				return false
			var aim := (target.body_center() - origin).normalized().rotated(randf_range(-0.04, 0.04))
			s.aim_offset = dir.angle_to(aim)
			var perk := GameState.perk(s.weapon)
			var shot := battlefield.spawn_projectile("bullet", origin, aim * float(def.get("projectile_speed", 900.0)),
				dmg, reach, 0.0, color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
			shot.element = element
			shot.bonus = bonus
			shot.pierce = int(def.get("pierce", 1)) + int(perk.get("pierce", 0))
			shot.stun = float(def.get("stun", 0.0))
			Audio.play("quill")
			return true
		"bomb":
			# Lobs a bomb at the thickest crowd in range; it lands, fizzes, then blows up.
			var r := float(def.get("blast_radius", 70.0)) * float(GameState.perk(s.weapon).get("aoe_mult", 1.0))
			var target := battlefield.densest_near(position, reach, r)
			if target == null:
				return false
			s.aim_offset = dir.angle_to((target.body_center() - origin).normalized())
			var b := battlefield.spawn_bomb(type_id, origin, target.body_center(), dmg, r, element, bonus,
				color, float(Balance.rarity(s.weapon["rarity"])["glow"]), float(def.get("fuse", 0.6)))
			b.pull = float(def.get("pull", 0.0))
			if def.has("puddle_radius"):
				b.puddle_radius = float(def["puddle_radius"])
				b.puddle_life = float(def.get("puddle_life", 4.0))
				b.puddle_damage = dmg * float(def.get("puddle_damage", 0.25))
			Audio.play("tap")
			return true
		"stamp":
			# Slams down from above onto the thickest crowd in range and leaves an inky mark.
			var r := float(def.get("blast_radius", 60.0)) * float(GameState.perk(s.weapon).get("aoe_mult", 1.0))
			var target := battlefield.densest_near(position, reach, r)
			if target == null:
				return false
			s.aim_offset = dir.angle_to((target.body_center() - origin).normalized())
			# Onto its feet; a flier is stamped where it's drawn, up in the air.
			_stamp(s, type_id, target.body_center() if target.flier else target.position, dmg, r)
			return true
		"wave":
			# Toots a wave of sound: an arc that rolls out ahead through every Scribble in it.
			var half_fire := deg_to_rad(float(def.get("fire_degrees", 100.0))) * 0.5
			var target := battlefield.nearest_in_cone(origin, dir, reach, half_fire)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			s.aim_offset = dir.angle_to(aim)
			var half := deg_to_rad(float(def.get("arc_degrees", 60.0))) * 0.5 * float(GameState.perk(s.weapon).get("arc_mult", 1.0))
			_wave(s, type_id, origin, aim, dmg, reach, half)
			Audio.play("note_pop" if element == "" else "plink", 0.1)
			return true
		"trap":
			# Sets a trap down in the path of the nearest Scribble ahead.
			var target := battlefield.nearest_in_cone(origin, dir, reach, PI * 0.6)
			if target == null:
				return false
			var max_traps := int(def.get("max_traps", 2)) + int(GameState.perk(s.weapon).get("extra_traps", 0))
			var alive: Array[Trap] = []
			for t in s.traps:
				if is_instance_valid(t) and not t.is_queued_for_deletion():
					alive.append(t)
			s.traps = alive
			if s.traps.size() >= max_traps:
				return false
			var to := target.body_center() - position
			var spot := position + to.normalized() * minf(to.length() * 0.55, reach)
			if target.keep_range > 0.0 or target.speed <= 0.0:
				# It stops at its range (a boss, an archer) and won't walk onto a trap:
				# set the trap down right under it instead (under a flier's body, up where it hovers).
				spot = target.body_center() if target.flier else target.position
			var trap := battlefield.spawn_trap(String(def["trap"]), type_id, spot, dmg, element, bonus,
				float(def.get("trap_radius", 26.0)), float(def.get("trap_life", 8.0)), color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
			s.traps.append(trap)
			Audio.play("tap")
			return true
	return false


## Every attack charges the weapon's family skill a little; when it's full the skill fires.
func _charge_skill(s: Slot, origin: Vector2, dir: Vector2) -> void:
	var def := skill_def(s.weapon)
	if def.is_empty():
		return
	s.skill += (1.0 + GameState.sticker_value(s.weapon, "charge") + GameState.gem_value(s.weapon, "charge")) * (1.0 + GameState.note_bonus("skill_charge")) / maxf(1.0, float(def["hits"]))
	if s.skill >= 1.0 and fire_skill(s, origin, dir):
		s.skill = 0.0
		s.skill_flash = 1.0


## One stamp of a stamp weapon at `at` (see Bomb.stamp): it drops, slams and leaves its mark.
func _stamp(s: Slot, type_id: String, at: Vector2, dmg: float, r: float) -> void:
	var def := Balance.weapon(type_id)
	var glow := float(Balance.rarity(s.weapon["rarity"])["glow"])
	var b := battlefield.spawn_bomb(type_id, at, at, dmg, r, GameState.weapon_element(s.weapon),
		GameState.hit_bonus(s.weapon), Balance.rarity_color(s.weapon["rarity"]), glow, 0.0)
	b.stamp = true
	b.flight = 0.24
	b.puddle_radius = float(def.get("mark_radius", 40.0)) * r / maxf(float(def.get("blast_radius", 60.0)), 1.0)
	b.puddle_life = float(def.get("mark_life", 3.0))
	b.puddle_damage = dmg * float(def.get("mark_damage", 0.2))


## One sound wave of a wave weapon (see Projectile "wave"): an arc `half` wide, rolling out to `reach`.
func _wave(s: Slot, type_id: String, origin: Vector2, aim: Vector2, dmg: float, reach: float, half: float, speed_mult := 1.0) -> Projectile:
	var def := Balance.weapon(type_id)
	var shot := battlefield.spawn_projectile("wave", origin, aim * float(def.get("wave_speed", 400.0)) * speed_mult, dmg, reach, 0.0,
		Balance.rarity_color(s.weapon["rarity"]), float(Balance.rarity(s.weapon["rarity"])["glow"]))
	shot.weapon_type = type_id
	shot.arc_half = half
	shot.knock = float(def.get("knock", 120.0))
	shot.element = GameState.weapon_element(s.weapon)
	shot.bonus = GameState.hit_bonus(s.weapon)
	return shot


static func skill_def(w: Dictionary) -> Dictionary:
	return Balance.section("skills").get(GameState.weapon_family(w), {})


## Fires `s`'s family skill. Returns false if there was nothing to use it on (it stays charged).
func fire_skill(s: Slot, origin: Vector2, dir: Vector2) -> bool:
	var def := skill_def(s.weapon)
	var type_id: String = s.weapon["type"]
	var wdef := Balance.weapon(type_id)
	var element := GameState.weapon_element(s.weapon)
	var bonus := GameState.hit_bonus(s.weapon)
	var dmg := _weapon_damage(s.weapon)
	var color := Balance.rarity_color(s.weapon["rarity"])
	var reach := GameState.weapon_range(s.weapon)
	var glow := float(Balance.rarity(s.weapon["rarity"])["glow"])
	var target := battlefield.nearest_in_cone(origin, dir, reach * 1.3, PI)
	match GameState.weapon_family(s.weapon):
		"blade":
			# Whirlwind: a full spin, hitting everything around the Doodle.
			var r := radius + reach
			var hits := battlefield.enemies_near(position, r)
			if hits.is_empty():
				return false
			for e in hits:
				e.take_hit(dmg * float(def["damage_mult"]), e.body_center() - position, 220.0, element, bonus)
			battlefield.spawn_slash(position, dir, r, PI, color)
			Audio.play("sword")
		"bow":
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			var n := int(def["arrows"])
			var spread := deg_to_rad(float(def["spread_degrees"]))
			for k in n:
				var a := (k - (n - 1) * 0.5) * spread / maxf(1.0, n - 1)
				var shot := battlefield.spawn_projectile("bow", origin, aim.rotated(a) * float(wdef.get("projectile_speed", 700.0)), dmg, reach * 1.2, 0.0, color, glow)
				shot.element = element
				shot.bonus = bonus
				shot.pierce = 2
			Audio.play("bow")
		"staff":
			if target == null:
				return false
			var r := float(wdef.get("aoe_radius", 80.0)) * float(def["radius_mult"])
			battlefield.blast(target.body_center(), r, dmg * float(def["damage_mult"]), color, null, element, bonus)
			battlefield.shake(6.0)
		"pen":
			if target == null:
				return false
			battlefield.spawn_trap("puddle", type_id, target.position, dmg * float(def["damage_mult"]),
				element if element != "" else "ink", bonus, float(def["radius"]), float(def["life"]), color, glow)
			Audio.play("blot")
		"throw":
			if target == null:
				return false
			var shot := battlefield.spawn_projectile("thrown", origin, (target.body_center() - origin).normalized() * float(wdef.get("projectile_speed", 500.0)),
				dmg, reach * 1.5, 0.0, color, glow)
			shot.weapon_type = type_id
			shot.element = element
			shot.bonus = bonus
			shot.bounces = int(def["bounces"])
			Audio.play("bow")
		"beam":
			if target == null:
				return false
			var width := float(wdef.get("width", 10.0)) * float(def["width_mult"])
			battlefield.beam(origin, (target.body_center() - origin).normalized(), reach * 1.2, width, dmg * float(def["damage_mult"]), element, bonus, _beam_color(wdef, color))
			Audio.play("blast")
		"aura":
			var r := reach * float(def["radius_mult"])
			if battlefield.enemies_near(position, r).is_empty():
				return false
			battlefield.pulse(position, r, dmg * float(def["damage_mult"]), element, bonus, _beam_color(wdef, color), bool(wdef.get("blocks_shots", false)))
			battlefield.shake(4.0)
		"stamp":
			# Stamp Rain: a stamp slams down on each of the biggest crowds at once.
			var near := battlefield.enemies_near(position, reach * 1.4)
			if near.is_empty():
				return false
			near.shuffle()
			var r := float(wdef.get("blast_radius", 60.0))
			for e in near.slice(0, int(def.get("stamps", 5))):
				_stamp(s, type_id, e.position, dmg * float(def.get("damage_mult", 1.5)), r)
			battlefield.shake(5.0)
		"wave":
			# Crescendo: full rings of sound roll out from the Doodle, one after another, each harder.
			if battlefield.enemies_near(position, reach * 1.3).is_empty():
				return false
			var waves := int(def.get("waves", 3))
			for k in waves:
				var shot := _wave(s, type_id, position, dir, dmg * float(def.get("damage_mult", 1.3)) * (1.0 + 0.15 * k), reach * 1.3, PI, 1.0 - 0.22 * k)
				shot.knock = float(wdef.get("knock", 120.0)) * 1.5
			Audio.play("note_pop")
			battlefield.shake(4.0)
		"click":
			# Select All: a box over the whole page, then every Scribble on it takes a hit.
			var all: Array[Enemy] = []
			for e in battlefield.enemies:
				if e.is_targetable():
					all.append(e)
			if all.is_empty():
				return false
			var view := battlefield.get_viewport_rect()
			var top := float(Hud.HEIGHT) + 30.0
			var center := battlefield.to_local(Vector2(view.size.x * 0.5, (top + view.size.y - 150.0) * 0.5))
			var half := Vector2(view.size.x * 0.5 - 16.0, (view.size.y - 150.0 - top) * 0.5)
			battlefield.spawn_select(center, half, _beam_color(Balance.weapon(s.weapon["type"]), Balance.rarity_color(s.weapon["rarity"])), 0.8, "Ctrl+A: Select All")
			var hit_dmg := _weapon_damage(s.weapon) * float(def.get("damage_mult", 1.6))
			var el := GameState.weapon_element(s.weapon)
			var all_bonus := GameState.hit_bonus(s.weapon)
			for e in all:
				e.take_hit(hit_dmg, e.body_center() - position, 60.0, el, all_bonus)
			battlefield.shake(6.0)
			Audio.play("blast")
		"bolt":
			if battlefield.enemies_near(position, reach * 1.6).is_empty():
				return false
			s.auto_left = float(def.get("duration", 4.0))
			s.auto_timer = 0.0
		"flame":
			if battlefield.enemies_near(position, reach * 1.4).is_empty():
				return false
			s.auto_left = float(def.get("duration", 2.5))
			s.auto_timer = 0.0
			s.auto_angle = dir.angle()
		"launcher":
			# Barrage: a fan of small missiles, each chasing a different Scribble.
			var near := battlefield.enemies_near(position, reach * 1.3)
			if near.is_empty():
				return false
			near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
			var n := int(def.get("missiles", 8))
			for k in n:
				var t: Enemy = near[k % near.size()]
				var aim := Vector2.from_angle(dir.angle() + (k - (n - 1) * 0.5) * 0.35)
				var m := _launch(s, type_id, origin, aim, dmg * float(def.get("damage_mult", 0.8)), reach * 1.4, t)
				if m.kind == "cannonball":
					m.kind = "missile" # A Pirate Cannon's Barrage is missiles too.
				m.homing = maxf(m.homing, 4.0)
				m.aoe_radius = maxf(m.aoe_radius, 40.0)
				m.pierce = 1
				m.velocity *= 0.8
			Audio.play("staff")
		"gun":
			if battlefield.enemies_near(position, reach).is_empty():
				return false
			s.auto_left = float(def.get("duration", 1.2))
			s.auto_timer = 0.0
			s.auto_angle = dir.angle()
		"bomb":
			# The Big One: a huge bomb on the biggest crowd; everything near it takes a beating.
			var r := float(wdef.get("blast_radius", 70.0)) * float(def["radius_mult"])
			var spot := battlefield.densest_near(position, reach * 1.3, r * 0.5)
			if spot == null:
				return false
			var b := battlefield.spawn_bomb(type_id, origin, spot.body_center(), dmg * float(def["damage_mult"]), r, element, bonus,
				color, glow, float(def.get("fuse", 0.9)))
			b.big = 2.2
			Audio.play("tap")
		"trap":
			var any := false
			for t in s.traps:
				if is_instance_valid(t) and not t.is_queued_for_deletion():
					battlefield.blast(t.position, t.radius * float(def["radius_mult"]), dmg * float(def["damage_mult"]), color, null, element, bonus)
					t.queue_free()
					any = true
			if not any:
				return false
			s.traps.clear()
			battlefield.shake(5.0)
		_:
			return false
	battlefield.spawn_combo_text(position + dir * (radius + 40.0), String(def["name"]).to_upper(), color.darkened(0.2))
	return true


## The Thunderstorm's cloud, hanging over the Doodle: grey puffs with a dark underside.
func _draw_cloud(at: Vector2, left: float) -> void:
	var a := clampf(left * 2.0, 0.0, 1.0)
	var t := Time.get_ticks_msec() / 1000.0
	for k in 7:
		var off := Vector2((k - 3) * 30.0, absf(k - 3) * 6.0 + sin(t * 2.0 + k) * 3.0)
		Ink.disc(self, at + off, 34.0 - absf(k - 3) * 4.0, Color("6b7280", 0.75 * a))
	for k in 5:
		Ink.disc(self, at + Vector2((k - 2) * 32.0, -18.0), 26.0, Color("9aa3ad", 0.8 * a))
	Ink.line(self, PackedVector2Array([at + Vector2(-110, 28), at + Vector2(110, 28)]), Color(Ink.PLAYER, 0.35 * a), 2.0)


## A gun's magazine: a row of little pips, or a grey bar filling while it reloads.
func _draw_ammo(s: Slot, at: Vector2) -> void:
	var mag := magazine(s.weapon)
	var w := 30.0
	var r := Rect2(at - Vector2(w * 0.5, 3), Vector2(w, 6))
	draw_rect(r, Color(Ink.PAPER, 0.85))
	if s.ammo <= 0 and s.auto_left <= 0.0:
		var reload := float(Balance.weapon(s.weapon["type"]).get("reload", 1.5))
		var k := 1.0 - clampf(s.cooldown / reload, 0.0, 1.0)
		draw_rect(Rect2(r.position, Vector2(w * k, r.size.y)), Color(Ink.PENCIL, 0.8))
	else:
		var pip := w / mag
		for k in mini(s.ammo, mag):
			draw_rect(Rect2(r.position + Vector2(k * pip + 0.5, 1), Vector2(maxf(1.0, pip - 1.0), 4)), Color(Ink.PLAYER, 0.8))
	draw_rect(r, Color(Ink.PLAYER, 0.6), false, 1.0)


## Beams and auras glow in their element's colour, or the rarity colour when plain.
func _beam_color(def: Dictionary, rarity_color: Color) -> Color:
	if def.has("element"):
		return Color(String(Balance.element(String(def["element"])).get("color", "#ffffff")))
	return rarity_color


## A little red low-battery icon over the ring while a Low Battery drains the weapons.
func _draw_low_battery(at: Vector2) -> void:
	var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 150.0)
	var box := Rect2(at - Vector2(17, 9), Vector2(34, 18))
	draw_rect(box, Color(1, 1, 1, 0.85 * blink))
	draw_rect(Rect2(box.position + Vector2(3, 3), Vector2(6, 12)), Color(Ink.HIT, blink))
	draw_rect(box, Color(Ink.PLAYER, blink), false, 2.0)
	draw_rect(Rect2(Vector2(box.end.x, at.y - 4), Vector2(4, 8)), Color(Ink.PLAYER, blink))


func _draw() -> void:
	# The orbit, in the ring style the player picked in the Bookshop (pencil dashes by default).
	RingStyle.draw_ring(self, Store.ring_style(), radius, Ink.PENCIL, angle, drain < 1.0)
	for k in range(1, sizes.size()):
		RingStyle.draw_ring(self, Store.ring_style(), radius + k * float(Balance.section("ring").get("ring_gap", 66.0)),
			Ink.PENCIL, outer_angle if k % 2 == 1 else -outer_angle, drain < 1.0, 7 + k)
	if drain < 1.0:
		_draw_low_battery(Vector2(0, -radius - 26.0))

	for s in slots:
		if s.auto_left > 0.0 and not s.weapon.is_empty() and GameState.weapon_family(s.weapon) == "bolt":
			_draw_cloud(Vector2(0, -210), s.auto_left)
			break
	# The skills charging up: a coloured arc along the ring under each weapon, glowing when
	# it's ready. Over the plain dashes it sits on a strip of paper; a fancier ring shows through.
	var backing := Color(Ink.PAPER, 0.9 if Store.ring_style() == Store.DEFAULT_RING else 0.3)
	for i in slots.size():
		var s := slots[i]
		if s.weapon.is_empty():
			continue
		var color := Color(String(Balance.rarity(s.weapon["rarity"])["color"]))
		var fill := clampf(s.skill, 0.0, 1.0)
		var mid := slot_angle(i)
		var sr := slot_radius(i)
		var half := 0.32 * radius / sr # the same length of arc on a bigger ring
		Ink.arc(self, Vector2.ZERO, sr, mid - half, mid + half, 10, backing, 6.0)
		Ink.arc(self, Vector2.ZERO, sr, mid - half, mid + half, 10, Color(Ink.PENCIL, 0.35), 4.0)
		if fill > 0.0:
			Ink.arc(self, Vector2.ZERO, sr, mid - half, mid - half + 2.0 * half * fill, 10, color.darkened(0.1), 4.0)
		if fill >= 0.99 or s.skill_flash > 0.0:
			for k in 3:
				Ink.glow_dot(self, Vector2.from_angle(mid - half + half * k) * sr, 8.0, color, 0.6 + s.skill_flash)
	# Weapon trails (looks only) go under the weapons: the arc each one just came along.
	var trail := Store.trail_style()
	if trail != "":
		var speed := float(Balance.section("ring")["rotation_speed"]) * GameState.attack_speed
		var back := -1.0 if speed >= 0.0 else 1.0
		var length := clampf(absf(speed) / 1.6, 0.6, 1.4)
		var outer_back := back * signf(float(Balance.section("ring").get("outer_spin", -0.7)))
		for i in slots.size():
			if not slots[i].weapon.is_empty():
				var k := ring_of(i).x
				var way := back if k == 0 else (outer_back if k % 2 == 1 else -outer_back)
				RingStyle.draw_trail(self, trail, slot_radius(i), slot_angle(i), way, length, Ink.PENCIL,
					Time.get_ticks_msec() / 1000.0, slots[i].seed_value)
	for i in slots.size():
		var s := slots[i]
		var dir := slot_direction(i)
		var pos := dir * (slot_radius(i) + s.lunge * s.anim)
		if s.weapon.is_empty():
			Ink.circle(self, pos, 15.0, Ink.PENCIL, 1.5, Ink.boil_seed(s.seed_value + i), 1.0)
			continue
		var type_id: String = s.weapon["type"]
		var rarity := Balance.rarity(s.weapon["rarity"])
		var color := Color(String(rarity["color"]))
		var strength := float(rarity["glow"])
		var charge := 1.0 - clampf(s.cooldown / GameState.weapon_cooldown(s.weapon), 0.0, 1.0)
		var swing := 0.0
		if Balance.weapon_family(type_id) == "blade":
			swing = sin((1.0 - s.anim) * TAU) * 0.9 * s.anim
		draw_set_transform(pos, dir.angle() + swing + s.aim_offset, Vector2.ONE * WEAPON_SCALE)
		WeaponArt.draw(self, type_id, color, strength, charge, s.anim, Ink.boil_seed(s.seed_value))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if Balance.weapon_family(type_id) == "gun":
			_draw_ammo(s, pos + dir * 30.0)
		# Stickers on it: little coloured dots.
		var st: Array = s.weapon.get("stickers", [])
		for k in st.size():
			var sp := pos - dir * 20.0 + dir.orthogonal() * (k - (st.size() - 1) * 0.5) * 9.0
			Ink.disc(self, sp, 4.0, Color.WHITE)
			Ink.disc(self, sp, 3.0, Color(String(GameState.sticker_def(String(st[k])).get("color", "#888888"))))
		# Gems in it: little diamonds a bit further in.
		var gm: Array = s.weapon.get("gems", [])
		for k in gm.size():
			var gp := pos - dir * 31.0 + dir.orthogonal() * (k - (gm.size() - 1) * 0.5) * 12.0
			var r := 4.0 + GameState.gem_tier(String(gm[k])) * 0.6
			Ink.fill(self, PackedVector2Array([gp, gp + Vector2(0, -r - 1.5), gp + Vector2(r + 1.5, 0), gp + Vector2(0, r + 1.5), gp + Vector2(-r - 1.5, 0), gp + Vector2(0, -r - 1.5)]), Ink.DARK_INK)
			Ink.fill(self, PackedVector2Array([gp, gp + Vector2(0, -r), gp + Vector2(r, 0), gp + Vector2(0, r), gp + Vector2(-r, 0), gp + Vector2(0, -r)]), GameState.gem_color(String(gm[k])))
			Ink.disc(self, gp + Vector2(-r * 0.3, -r * 0.3), 1.2, Color(1, 1, 1, 0.9))

