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

var battlefield: Battlefield
var radius := 92.0
var angle := 0.0
var slots: Array[Slot] = []


func _ready() -> void:
	radius = float(Balance.section("ring")["radius"])
	GameState.loadout_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	slots.clear()
	for w: Dictionary in GameState.equipped:
		var s := Slot.new()
		s.weapon = w
		s.seed_value = randi() % 100000
		if not w.is_empty():
			s.cooldown = GameState.weapon_cooldown(w) * randf()
		slots.append(s)


func slot_direction(i: int) -> Vector2:
	return Vector2.from_angle(angle + TAU * i / maxi(1, slots.size()))


func _process(delta: float) -> void:
	radius = GameState.ring_radius
	if slots.size() != GameState.equipped.size():
		_rebuild()
	var speed := float(Balance.section("ring")["rotation_speed"]) * GameState.attack_speed
	angle = wrapf(angle + speed * delta, 0.0, TAU)
	for i in slots.size():
		var s := slots[i]
		s.anim = move_toward(s.anim, 0.0, delta * 3.0)
		s.aim_offset = move_toward(s.aim_offset, 0.0, delta * 1.5)
		if s.weapon.is_empty() or not battlefield.combat_active():
			continue
		s.cooldown -= delta * GameState.attack_speed
		if s.cooldown > 0.0:
			continue
		var dir := slot_direction(i)
		var origin := position + dir * radius
		# A Scribble that got inside the ring is a threat to the Doodle: the weapons that can
		# reach it turn inward and attack it instead of looking outward.
		var inside := battlefield.nearest_inside_ring(origin, radius, GameState.weapon_range(s.weapon))
		var turn := 0.0
		if inside != null:
			var inward := (inside.body_center() - origin).normalized()
			turn = dir.angle_to(inward)
			dir = inward
		if _try_attack(s, origin, dir):
			s.aim_offset = s.aim_offset + turn if GameState.weapon_family(s.weapon) != "blade" else turn
			s.cooldown = GameState.weapon_cooldown(s.weapon)
			s.anim = 1.0
	queue_redraw()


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
			if hits.is_empty():
				return false
			for e in hits:
				e.take_hit(dmg, e.body_center() - origin, 170.0, element, bonus)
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
	return false


func _draw() -> void:
	var boil := Ink.boil_seed(7)
	# Dashed pencil orbit.
	var dashes := 28
	for k in dashes:
		if k % 2 == 1:
			continue
		var a0 := TAU * k / dashes
		var a1 := TAU * (k + 1) / dashes
		var pts := PackedVector2Array()
		for j in 4:
			pts.append(Vector2.from_angle(lerpf(a0, a1, j / 3.0)) * (radius + Ink.rand_signed(boil, k * 4 + j)))
		draw_polyline(pts, Ink.PENCIL, 1.5, true)

	for i in slots.size():
		var s := slots[i]
		var dir := slot_direction(i)
		var pos := dir * radius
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

