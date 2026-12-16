class_name LoadingScreen
extends Control
## The launch card: the Doodle duels a red Scribble with highlighter swords
## (like the app icon) under the title, then the card fades into the game.

const MIN_TIME := 3.2 ## Seconds the duel plays before the card fades.
const FADE_TIME := 0.5
const DUEL_CYCLE := 1.3 ## One exchange: the Doodle strikes, then the Scribble does.
const SWORD_SCALE := 2.3

var _time := 0.0
var _doodle: StickFigure
var _scribble: StickFigure
var _swords: Node2D
var _sparks: Array[Dictionary] = [] ## {pos, age}
var _last_beat := -1
var _struck := false
var _tips := {} ## figure -> sword tip, for where sparks fly.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var stage := Node2D.new()
	stage.name = "Stage"
	add_child(stage)
	_doodle = _make_figure(Ink.PLAYER, "face", 1.0)
	_scribble = _make_figure(Color("#b83a3a"), "scribble", -1.0)
	stage.add_child(_doodle)
	stage.add_child(_scribble)
	_swords = Node2D.new()
	_swords.draw.connect(_draw_swords)
	stage.add_child(_swords)
	resized.connect(_place)
	_place()


func _make_figure(color: Color, head: String, facing: float) -> StickFigure:
	var f := StickFigure.new()
	f.height = 150.0
	f.line_width = 6.0
	f.ink_color = color
	f.head_style = head
	f.facing = facing
	f.gait = StickFigure.Gait.IDLE
	return f


func _place() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.58)
	_doodle.set_meta("home", c + Vector2(-125, 0))
	_scribble.set_meta("home", c + Vector2(125, 0))


func _process(delta: float) -> void:
	_time += delta
	# Two beats per cycle: the Doodle lunges on beat 0, the Scribble on beat 1.
	# Two beats per cycle: the Doodle strikes on even beats, the Scribble on odd ones.
	var beat_len := DUEL_CYCLE * 0.5
	var beat := int(_time / beat_len)
	if beat != _last_beat:
		_last_beat = beat
		_struck = false
	if not _struck and fmod(_time, beat_len) / beat_len >= 0.42:
		# The slash lands: every third one hits, the others clash blade on blade.
		_struck = true
		var attacker := _doodle if beat % 2 == 0 else _scribble
		var defender := _scribble if beat % 2 == 0 else _doodle
		attacker.lunge = 1.0
		var spark := size * Vector2(0.5, 0.5)
		if beat % 3 == 2:
			defender.hit_flash = 1.0
			spark = defender.body_center()
		elif _tips.size() == 2:
			spark = (_tips[_doodle] + _tips[_scribble]) * 0.5
		_sparks.append({"pos": spark, "age": 0.0})
	for f: StickFigure in [_doodle, _scribble]:
		f.animate(delta)
		var home: Vector2 = f.get_meta("home")
		var step := sin(_time * 3.0 + (0.0 if f == _doodle else PI)) * 6.0
		f.position = home + Vector2(f.facing * (f.lunge * 34.0 + step), 0)
	for sp in _sparks:
		sp["age"] += delta
	_sparks = _sparks.filter(func(sp: Dictionary) -> bool: return sp["age"] < 0.35)
	_swords.queue_redraw()
	queue_redraw()
	if _time >= MIN_TIME:
		modulate.a = 1.0 - (_time - MIN_TIME) / FADE_TIME
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if modulate.a <= 0.0:
			queue_free()


## Sword angle above the horizontal (negative = raised). The attacker winds up
## high, then slashes down across; the other holds a guard.
func _sword_angle(f: StickFigure) -> float:
	var beat_len := DUEL_CYCLE * 0.5
	var t := fmod(_time, beat_len) / beat_len
	var attacking := (_last_beat % 2 == 0) == (f == _doodle)
	var guard := -0.7 + sin(_time * 4.0) * 0.06
	if not attacking:
		return guard
	if t < 0.3:
		return lerpf(guard, -1.75, smoothstep(0.0, 0.3, t))
	if t < 0.45:
		return lerpf(-1.75, 0.55, smoothstep(0.3, 0.45, t))
	return lerpf(0.55, guard, smoothstep(0.45, 1.0, t))


## The sword in a figure's front hand, swinging down as it lunges.
func _draw_sword(f: StickFigure, glow: Color, strength: float, seed_value: int) -> void:
	if f._arm_a.is_empty():
		return
	var hand: Vector2 = f._arm_a[f._arm_a.size() - 1]
	var pos := f.position + Vector2(hand.x * f.facing, hand.y)
	var raise := _sword_angle(f)
	var angle := raise if f.facing > 0 else PI - raise
	_swords.draw_set_transform(pos, angle, Vector2.ONE * SWORD_SCALE)
	_tips[f] = pos + Vector2.from_angle(angle) * 26.0 * SWORD_SCALE
	WeaponArt.draw(_swords, "sword", glow, strength, 1.0, f.lunge, Ink.boil_seed(seed_value))
	_swords.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_swords() -> void:
	_draw_sword(_scribble, Color("#e0524f"), 0.6, 11)
	_draw_sword(_doodle, Balance.rarity_color("legendary"), 1.0, 5)
	for sp in _sparks:
		var t: float = sp["age"] / 0.35
		var p: Vector2 = sp["pos"]
		Ink.glow_dot(_swords, p, 10.0 + 26.0 * t, Ink.HIGHLIGHT, 1.0 - t)
		for k in 6:
			var d := Vector2.from_angle(TAU * k / 6.0 + 0.3)
			_swords.draw_line(p + d * (10.0 + 30.0 * t), p + d * (18.0 + 40.0 * t), Color(Ink.PLAYER, 1.0 - t), 2.5)


func _draw() -> void:
	# Notebook paper, like the page under the game.
	draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER)
	var y := 120.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Ink.RULE, 1.5)
		y += 40.0
	draw_line(Vector2(56, 0), Vector2(56, size.y), Ink.MARGIN, 2.0)
	var top := size.y * 0.24
	Ink.text(self, Vector2(size.x * 0.5, top + 76), "The Last Doodle", 68, Ink.PLAYER)
	# A highlighter swipe under the title.
	var swipe := PackedVector2Array([Vector2(size.x * 0.2, top + 92), Vector2(size.x * 0.8, top + 88)])
	Ink.line(self, swipe, Ink.HIGHLIGHT, 16.0)
	var dots := ".".repeat(1 + int(_time * 3.0) % 3)
	Ink.text(self, Vector2(size.x * 0.5, size.y * 0.82), "sharpening pencils" + dots, 30, Color(Ink.PLAYER, 0.6))
