class_name WeaponRing
extends Node2D
## The ring of weapon slots orbiting the Doodle. Each weapon attacks outward
## on its own cooldown when a Scribble is in front of it.

class Slot:
	var weapon: Dictionary = {}
	var cooldown := 0.0
	var anim := 0.0 ## 1 right after attacking, fades to 0.
	var seed_value := 0

var battlefield: Battlefield
var radius := 92.0
var angle := 0.0
var slots: Array[Slot] = []

const WEAPON_SCALE := 1.35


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
			s.cooldown = float(Balance.weapon(w["type"])["cooldown"]) * randf()
		slots.append(s)


func slot_direction(i: int) -> Vector2:
	return Vector2.from_angle(angle + TAU * i / maxi(1, slots.size()))


func _process(delta: float) -> void:
	var speed := float(Balance.section("ring")["rotation_speed"]) * GameState.attack_speed
	angle = wrapf(angle + speed * delta, 0.0, TAU)
	for i in slots.size():
		var s := slots[i]
		s.anim = move_toward(s.anim, 0.0, delta * 3.0)
		if s.weapon.is_empty() or not battlefield.combat_active():
			continue
		s.cooldown -= delta * GameState.attack_speed
		if s.cooldown > 0.0:
			continue
		var dir := slot_direction(i)
		if _try_attack(s, position + dir * radius, dir):
			s.cooldown = float(Balance.weapon(s.weapon["type"])["cooldown"])
			s.anim = 1.0
	queue_redraw()


func _weapon_damage(w: Dictionary) -> float:
	return float(Balance.weapon(w["type"])["damage"]) * float(Balance.rarity(w["rarity"])["damage_mult"]) * GameState.damage_mult


## `origin` (the weapon) and `dir` are in battlefield coordinates. Targets are
## looked for in a cone from the Doodle's center, so Scribbles that got inside
## the ring are still hit as the ring sweeps over them.
func _try_attack(s: Slot, origin: Vector2, dir: Vector2) -> bool:
	var type_id: String = s.weapon["type"]
	var def := Balance.weapon(type_id)
	var dmg := _weapon_damage(s.weapon)
	var color := Balance.rarity_color(s.weapon["rarity"])
	var reach := float(def["range"])
	var center := position
	match type_id:
		"sword":
			var half := deg_to_rad(float(def["cone_degrees"])) * 0.5
			var hits := battlefield.enemies_in_cone(center, dir, radius + reach, half)
			if hits.is_empty():
				return false
			for e in hits:
				e.take_hit(dmg, e.body_center() - origin, 170.0)
			battlefield.spawn_slash(origin, dir, reach, half, color)
			return true
		"bow", "staff":
			var half := deg_to_rad(float(def["aim_degrees"])) * 0.5
			var target := battlefield.nearest_in_cone(center, dir, radius + reach, half)
			if target == null:
				return false
			var aim := (target.body_center() - origin).normalized()
			battlefield.spawn_projectile(type_id, origin, aim * float(def["projectile_speed"]), dmg, reach,
				float(def.get("aoe_radius", 0.0)), color, float(Balance.rarity(s.weapon["rarity"])["glow"]))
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
		var charge := 1.0 - clampf(s.cooldown / float(Balance.weapon(type_id)["cooldown"]), 0.0, 1.0)
		var swing := 0.0
		if type_id == "sword":
			swing = sin((1.0 - s.anim) * TAU) * 0.9 * s.anim
		draw_set_transform(pos, dir.angle() + swing, Vector2.ONE * WEAPON_SCALE)
		_draw_weapon(type_id, color, strength, charge, s.anim, Ink.boil_seed(s.seed_value))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws one weapon in local space, pointing along +x (outward).
func _draw_weapon(type_id: String, glow_color: Color, strength: float, charge: float, anim: float, s: int) -> void:
	var ink := Ink.PLAYER
	var shapes: Array[PackedVector2Array] = []
	match type_id:
		"sword":
			shapes = [
				PackedVector2Array([Vector2(-6, 0), Vector2(24, 0)]),
				PackedVector2Array([Vector2(-6, -7), Vector2(-6, 7)]),
				PackedVector2Array([Vector2(-6, 0), Vector2(-15, 0)]),
			]
		"bow":
			var arc := PackedVector2Array()
			for j in 9:
				var a := lerpf(-1.15, 1.15, j / 8.0)
				arc.append(Vector2(-4, 0) + Vector2(cos(a), sin(a)) * 16.0)
			var pull := -4.0 - 9.0 * charge * (1.0 - anim)
			var top := arc[0]
			var bottom := arc[arc.size() - 1]
			shapes = [arc, PackedVector2Array([top, Vector2(pull, 0), bottom])]
			if charge > 0.3 and anim < 0.5:
				shapes.append(PackedVector2Array([Vector2(pull, 0), Vector2(pull + 24, 0)]))
				shapes.append(PackedVector2Array([Vector2(pull + 19, -4), Vector2(pull + 24, 0), Vector2(pull + 19, 4)]))
		"staff":
			shapes = [PackedVector2Array([Vector2(-18, 0), Vector2(12, 0)])]
	for pts in shapes:
		Ink.glow(self, pts, glow_color, 3.0, strength)
	if type_id == "staff":
		var orb_r := 5.0 + 2.5 * charge + 3.0 * anim
		Ink.glow_dot(self, Vector2(18, 0), orb_r, glow_color, strength + anim * 0.5)
		Ink.circle(self, Vector2(18, 0), orb_r, ink, 2.2, s + 3, 0.8)
	for k in shapes.size():
		Ink.stroke(self, shapes[k], ink, 2.6, s + k * 5, 0.8)
