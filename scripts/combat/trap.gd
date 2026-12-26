class_name Trap
extends Node2D
## Something a trap weapon leaves on the page: a mine (a mouse trap that snaps on the first
## Scribble to step on it), a turret (a stapler that keeps shooting) or a puddle (glue that
## slows and poisons whatever walks through it). It goes away when its time is up.

var battlefield: Battlefield
var kind := "mine" ## "mine", "turret" or "puddle".
var weapon_type := "mouse_trap" ## Which weapon drawing to show.
var damage := 10.0
var element := ""
var bonus := {}
var radius := 26.0 ## How close a Scribble has to come to set it off / be in the puddle.
var life := 8.0
var slows := true ## Glue slows whatever's in it; a patch of fire only burns.
var color := Color.WHITE
var glow := 0.5
var _timer := 0.0
var _seed := 0
var _age := 0.0


func _ready() -> void:
	_seed = randi() % 100000
	pass


func _process(delta: float) -> void:
	_age += delta
	life -= delta
	if life <= 0.0 or not battlefield.combat_active():
		queue_free()
		return
	_timer -= delta
	match kind:
		"mine":
			for e in battlefield.enemies:
				if e.touches(position, radius) and _grounded(e) and e.is_targetable():
					battlefield.blast(position, radius * 2.2, damage, color, null, element, bonus)
					queue_free()
					return
		"turret":
			if _timer <= 0.0:
				var target := battlefield.nearest_in_cone(position, Vector2.RIGHT, 300.0, PI)
				if target != null:
					_timer = 0.8
					var aim := (target.body_center() - position).normalized()
					var shot := battlefield.spawn_projectile("bow", position, aim * 650.0, damage, 320.0, 0.0, color, glow)
					shot.element = element
					shot.bonus = bonus
					Audio.play("tap")
		"puddle", "mark":
			if _timer <= 0.0:
				_timer = 0.5
				for e in battlefield.enemies:
					if e.touches(position, radius) and _grounded(e) and e.is_targetable():
						e.take_hit(damage, Vector2.ZERO, 0.0, element, bonus)
						if slows:
							# Glue: stuck-ish while standing in it.
							e.chill = maxi(e.chill, 3)
							e.chill_time = maxf(e.chill_time, 0.6)
	queue_redraw()


## Fliers float over mouse traps and glue, but a boss is too big to float clear of one.
func _grounded(e: Enemy) -> bool:
	return not e.flier or (e.is_special and bool(Balance.enemy(e.type_id).get("boss", false)))


func _draw() -> void:
	var fade := clampf(life / 0.6, 0.0, 1.0) * clampf(_age / 0.15, 0.0, 1.0)
	var s := Ink.boil_seed(_seed)
	if kind == "mark":
		# The stamp's print: a square inky seal with a star in the middle, fading out.
		var ink := Color(String(Balance.weapon(weapon_type).get("ink", "#2e2e33"))) if Balance.data["weapons"].has(weapon_type) else Color("2e2e33")
		var r := radius
		var box := PackedVector2Array([Vector2(-r, -r * 0.8), Vector2(r, -r * 0.8), Vector2(r, r * 0.8), Vector2(-r, r * 0.8), Vector2(-r, -r * 0.8)])
		Ink.fill(self, box, Color(ink, 0.22 * fade))
		Ink.stroke(self, box, Color(ink, 0.7 * fade), 3.0, s, 1.2)
		var inner := PackedVector2Array()
		for k in 10:
			inner.append(Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (r * 0.5 if k % 2 == 0 else r * 0.22))
		Ink.fill(self, inner, Color(ink, 0.55 * fade))
		for k in 5: # speckles where the ink didn't take
			Ink.disc(self, Vector2(Ink.rand_signed(_seed, k) * r * 0.8, Ink.rand_signed(_seed, k + 9) * r * 0.6), 2.0, Color(1, 1, 1, 0.35 * fade))
		return
	if kind == "puddle":
		var col := Color("e8f0d0") if element == "" else Color(String(Balance.element(element).get("color", "#e8f0d0")))
		Ink.disc(self, Vector2.ZERO, radius, Color(col, 0.35 * fade))
		Ink.circle(self, Vector2.ZERO, radius, Color(Ink.PLAYER, 0.5 * fade), 1.8, s, 3.0)
		return
	modulate.a = fade
	draw_set_transform(Vector2.ZERO, -0.3, Vector2.ONE * 1.1)
	WeaponArt.draw(self, weapon_type, color, glow, 1.0, 0.0, s)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
