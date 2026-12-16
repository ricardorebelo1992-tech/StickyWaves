class_name Enemy
extends StickFigure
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
	hit_radius = height * 0.3
	reveal = 0.0


func is_targetable() -> bool:
	return not dying and reveal > 0.5


func take_hit(amount: float, from_dir: Vector2, knock := 120.0) -> void:
	if dying:
		return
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

	var to_player := -position
	var dist := to_player.length()
	var reach := keep_range if keep_range > 0.0 else battlefield.player_radius + hit_radius + 6.0
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	if dist > reach:
		var dir := to_player / dist
		var vel := dir * speed * (0.3 if reveal < 1.0 else 1.0) + battlefield.separation(self)
		position += vel * delta
		move_speed = vel.length()
		if absf(dir.x) > 0.15:
			facing = signf(dir.x)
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
	if is_special and not dying and reveal >= 1.0:
		var bar := Rect2(-height * 0.4, -height * 1.32, height * 0.8, 9)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)), Color(ink_color, 0.6))
		draw_rect(bar, Ink.PLAYER, false, 2.0)
