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
var shot_speed := 0.0
var is_special := false ## Smudges and Eraser Spawn: drop loot, show an HP bar.

var _attack_timer := 0.4
var _knockback := Vector2.ZERO


func setup(id: String, line: int) -> void:
	var def := Balance.enemy(id)
	var lines := Balance.section("lines")
	type_id = id
	max_hp = float(def["hp"]) * pow(float(lines["hp_growth"]), line - 1)
	if id == "eraser":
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
	shot_speed = float(def.get("shot_speed", 0.0))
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


func is_targetable() -> bool:
	return not dying and reveal > 0.5


func take_hit(amount: float, from_dir: Vector2, knock := 120.0) -> void:
	if dying:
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
	if dying:
		move_speed = 0.0
		animate(delta)
		if death >= 1.0:
			queue_free()
		return
	reveal = minf(1.0, reveal + delta * 2.5)

	# Melee Scribbles can't get past the weapon ring: they stop at the dashed circle and
	# scratch at it, so they are always in front of the weapons.
	var to_player := battlefield.ring.position - body_center()
	var dist := to_player.length()
	var reach := keep_range if keep_range > 0.0 else GameState.ring_radius + hit_radius + 30.0
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	if dist > reach:
		var dir := to_player / dist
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
		move_speed = move_toward(move_speed, 0.0, 300.0 * delta)
		if absf(to_player.x) > 2.0:
			facing = signf(to_player.x)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			lunge = 1.0
			battlefield.enemy_attacks(self)
	position += _knockback * delta
	animate(delta)


func _draw() -> void:
	super()
	if show_hitboxes:
		# Debug: the capsule weapons actually test against, in local coordinates.
		var seg := body_segment()
		var w := body_width()
		draw_line(seg[0] - position, seg[1] - position, Color(1, 0, 1, 0.25), w * 2.0)
		draw_circle(seg[0] - position, w, Color(1, 0, 1, 0.25))
		draw_circle(seg[1] - position, w, Color(1, 0, 1, 0.25))
	if is_special and not dying and reveal >= 1.0:
		var bar := Rect2(-height * 0.4, -height * 1.32, height * 0.8, 9)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)), Color(ink_color, 0.6))
		draw_rect(bar, Ink.PLAYER, false, 2.0)
