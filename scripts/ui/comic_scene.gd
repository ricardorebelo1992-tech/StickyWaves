class_name ComicScene
extends Control
## One animated comic panel of a StoryPage: a tiny live scene made of the game's real art (the
## Books' papers, real Scribbles, the player's own Doodle in its outfit), clipped to the panel.
## The story is told by the pictures: only sound effects and a word or two in bubbles.
## Everything is posed from `t`, the seconds since the panel arrived (see `play`), so it looks
## the same however it is reached. A "stage" Node2D holds the scene in design units (scaled to
## the panel by `k`); the effects layer on top draws in panel pixels.

## A node that draws with a function, so each scene's layers can be written inline.
class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)


## The player's Doodle wearing its real look (Doodle Studio drawing, Bookshop outfit and ink),
## always in dark ink so it reads on any paper (the fight's Doodle follows the Book's ink).
class Doodle extends StickFigure:
	func _init() -> void:
		super()
		height = 76.0
		line_width = 4.0

	func _process(delta: float) -> void:
		DoodleSkin.apply(self, Ink.DARK_INK)
		animate(delta)


## Plain cream notebook paper for the comic, whatever the fight's Book or Night mode is.
const COMIC_LINED := {"paper": {"drawer": "lined", "base": "#fbf8ef", "base_night": "#fbf8ef",
	"rule": "#7fa3d455", "rule_night": "#7fa3d455", "margin": "#d9534f88", "margin_night": "#d9534f88",
	"hole": "#e4ded0", "hole_night": "#e4ded0"}, "decor": ["margin", "holes"]}

var art := ""
var t := 0.0
var k := 0.5 ## Panel pixels per design unit.
var stage: Node2D
var _layers: Array[Layer] = []
## The scene's moving parts, by role.
var _figs: Array = []
var _masks: Array[Control] = []
var _ghosts: Array = []
var _player: Doodle
var _under: Enemy


func _init(art_id: String, panel_size: Vector2) -> void:
	art = art_id
	size = panel_size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	stage = Node2D.new()
	add_child(stage)
	match art:
		"inkwell_found":
			_build_sink()
		"unfinished":
			_build_unfinished()
		"lid":
			_build_lid()
		"soak":
			_build_soak()
	_layer(self, _paint_halftone)


## Design-space size of the panel.
func vsize() -> Vector2:
	return size / k


## A drawing layer; a `still` one (a paper) is drawn once, not every frame.
func _layer(parent: Node, paint: Callable, still := false) -> Layer:
	var l := Layer.new()
	l.paint = paint
	parent.add_child(l)
	if not still:
		_layers.append(l)
	return l


func _scale_to(px_high: float) -> void:
	k = size.y / px_high
	stage.scale = Vector2.ONE * k


## A real Scribble from the game, idling in place (Field Guide portrait mode).
func _scribble(id: String, parent: Node, pos: Vector2, s: float) -> Enemy:
	var e := Enemy.new()
	e.setup(id, 1)
	e.portrait = true
	e.portrait_fps = 0.0 # the story's actors move every frame, like the Doodle
	e.reveal = 1.0
	e.position = pos
	e.scale = Vector2.ONE * s
	parent.add_child(e)
	return e


## A clipping box in stage space: things inside only show within `r`.
func _mask(r: Rect2) -> Control:
	var m := Control.new()
	m.position = r.position
	m.size = r.size
	m.clip_contents = true
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(m)
	_masks.append(m)
	return m


## The treasure map of Book 12, laid so its red X lands on `x_at` (design units).
func _treasure(ci: CanvasItem, x_at: Vector2) -> void:
	var r := Rect2(x_at - Vector2(744, 710), Vector2(1200, 1500))
	BookTheme.draw_page(ci, r, BookTheme.get_theme("treasure"))


## Moves the scene on to `local_t` seconds since the panel arrived.
func play(local_t: float) -> void:
	_cue(t, local_t)
	t = local_t
	match art:
		"inkwell_found":
			_update_sink()
		"unfinished":
			_update_unfinished()
		"lid":
			_update_lid()
		"soak":
			pass
	for l in _layers:
		l.queue_redraw()


## Each scene's sound effects: [art, seconds since it arrived, sound, loop length (0 = once)].
const CUES := [["inkwell_found", 1.25, "glub", 0.0], ["inkwell_found", 2.3, "glub", 0.0], ["inkwell_found", 3.05, "plink", 0.0],
	["unfinished", 3.5, "zoom", CROWD_LOOP], ["lid", HOP + 0.5, "creak", 0.0], ["lid", HOP + 1.25, "creak", 0.0],
	["lid", CLICK, "click", 0.0], ["soak", 0.5, "glub", 0.0]]


## This panel's sound cues: [art, seconds, sound, loop seconds or 0].
func _cues() -> Array:
	return CUES


## Plays the sounds whose moment came between `from` and `to`.
func _cue(from: float, to: float) -> void:
	for c: Array in _cues():
		var at := float(c[1])
		var loop := float(c[3])
		if c[0] == art and to > from and (fposmod(to - at, loop) < to - from if loop > 0.0 and to >= at else from < at and to >= at):
			Audio.play(String(c[2]))


func _paint_halftone(ci: CanvasItem) -> void:
	ComicArt.halftone(ci, Rect2(Vector2.ZERO, size), Vector2(size.x, size.y), Color(0, 0, 0, 0.1))


# --- 1. The Ink Kraken sinks; its pool shrinks into a tipped-over inkwell on the X -------------

const SINK_X := Vector2(560, 280)
const KRAKEN_S := 1.75
## [type, offset from the X, scale, when it starts sinking]
const SINK_CAST := [["kraken_tentacle", Vector2(-300, 30), 1.5, 0.5], ["kraken_tentacle", Vector2(290, 20), 1.45, 0.75],
	["kraken_tentacle", Vector2(-190, 70), 1.15, 0.95], ["ink_kraken", Vector2(0, 30), KRAKEN_S, 1.2]]
const SINK_TIME := 0.75


func _build_sink() -> void:
	_scale_to(400.0)
	_layer(stage, func(ci: CanvasItem) -> void:
		_treasure(ci, SINK_X)
		# The dotted trail across the map to the X.
		var trail := PackedVector2Array([Vector2(40, 120), Vector2(150, 90), Vector2(230, 170), Vector2(180, 260), Vector2(300, 330), Vector2(SINK_X.x - 80, SINK_X.y + 40)])
		for i in trail.size() - 1:
			for q in 5:
				var a := trail[i].lerp(trail[i + 1], q / 5.0)
				var b := trail[i].lerp(trail[i + 1], (q + 0.5) / 5.0)
				ci.draw_line(a, b, Color(0.45, 0.25, 0.1, 0.8), 5.0, true)
		_big_x(ci, SINK_X + Vector2(0, 30), 70.0), true)
	_layer(stage, _paint_sink_pools)
	for c: Array in SINK_CAST:
		var foot: Vector2 = SINK_X + (c[1] as Vector2)
		var m := _mask(Rect2(foot - Vector2(300, 600), Vector2(600, 600 + 6)))
		var e := _scribble(String(c[0]), m, Vector2(300, 600), float(c[2]))
		e.facing = -1.0 if foot.x > SINK_X.x else 1.0
		_figs.append(e)
	_under = _scribble("ink_kraken", stage, SINK_X + Vector2(0, 30), KRAKEN_S)
	_under.phased = true
	_under.visible = false
	_layer(stage, _paint_sink_inkwell)
	_layer(self, _paint_sink_fx)


func _sunk(i: int) -> float:
	return clampf((t - float(SINK_CAST[i][3])) / SINK_TIME, 0.0, 1.0)


func _update_sink() -> void:
	for i in _figs.size():
		var e: Enemy = _figs[i]
		var s := _sunk(i)
		e.position.y = 600.0 + s * s * e.height * float(SINK_CAST[i][2]) * 1.15
		e.visible = s < 1.0
		if i == _figs.size() - 1:
			# Beaten: it reels, flashing red, then thrashes as it goes down.
			e.hit_flash = clampf(1.0 - t * 1.5, 0.0, 1.0)
			e.lunge = 0.5 + 0.5 * sin(t * 11.0)
	var shrink := smoothstep(2.0, 3.2, t)
	_under.visible = t >= 1.9 and shrink < 0.96
	_under.scale = Vector2.ONE * KRAKEN_S * (1.0 - shrink)


func _paint_sink_pools(ci: CanvasItem) -> void:
	for i in _figs.size():
		var e: Enemy = _figs[i]
		var s := float(SINK_CAST[i][2])
		var foot: Vector2 = SINK_X + (SINK_CAST[i][1] as Vector2)
		var is_kraken := i == _figs.size() - 1
		if is_kraken and t >= 1.9:
			continue
		# A tentacle's pool dries up once it is gone.
		var left := 1.0 if is_kraken else 1.0 - clampf((t - float(SINK_CAST[i][3]) - SINK_TIME) / 0.4, 0.0, 1.0)
		var rx := e.height * s * (0.6 if is_kraken else 0.32) * left
		ComicArt.pool(ci, foot, rx, rx * 0.3, t)
		var s2 := _sunk(i)
		if s2 > 0.05 and s2 < 1.0:
			# Splashes as it goes under.
			for q in 4:
				var a := PI + PI * (q + 0.5) / 4.0
				var d := Vector2.from_angle(a) * rx * (0.7 + s2 * 0.5)
				Ink.disc(ci, foot + Vector2(d.x, d.y * 0.6 - s2 * 30.0 * sin(s2 * PI)), 6.0 * s, ComicArt.INK_POOL)


func _paint_sink_inkwell(ci: CanvasItem) -> void:
	var p := ComicArt.pop(t, 3.05, 0.35)
	if p <= 0.05:
		return
	var at := SINK_X + Vector2(0, 34)
	# The little spill out of its mouth, right on the X.
	var spill := clampf((t - 3.2) / 0.6, 0.0, 1.0)
	ComicArt.pool(ci, at + Vector2(-110, 6), 90.0 * spill + 1.0, 20.0 * spill + 1.0, t)
	ComicArt.inkwell(ci, at + Vector2(40, -8), -1.4, 150.0 * p, 0.35, 0.6, false, 0.0, 0.0, 0.0, 411)


## A big red X, marking the spot.
func _big_x(ci: CanvasItem, c: Vector2, r: float) -> void:
	var red := Color(0.75, 0.15, 0.1, 0.85)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(-r, -r * 0.6), c + Vector2(r, r * 0.6)]), red, 11.0, 5, 1.0)
	Ink.stroke(ci, PackedVector2Array([c + Vector2(r, -r * 0.6), c + Vector2(-r, r * 0.6)]), red, 11.0, 6, 1.0)


func _paint_sink_fx(ci: CanvasItem) -> void:
	var c := (SINK_X + Vector2(0, -60)) * k
	# The Kraken shrinking into the ink: lines rushing in.
	if t > 1.9 and t < 3.4:
		ComicArt.focus_lines(ci, (SINK_X + Vector2(0, 30)) * k, 200.0, 40.0 * (1.0 - smoothstep(1.9, 3.3, t)) + 15.0, t, Color(Ink.DARK_INK, 0.55))
	ComicArt.burst(ci, c + Vector2(110, -70), "GLUB!", 34, ComicArt.YELLOW, Ink.HIT, -0.15, ComicArt.window(t, 1.25, 2.6))
	ComicArt.burst(ci, Vector2(size.x * 0.2, size.y * 0.25), "glub...", 24, Color(0.85, 0.92, 1.0), Ink.DARK_INK, 0.1, ComicArt.window(t, 2.3, 3.1))
	ComicArt.burst(ci, (SINK_X + Vector2(-200, -150)) * k, "PLINK!", 30, ComicArt.YELLOW, Ink.HIT, -0.1, ComicArt.window(t, 3.05, 4.2))
	# Bubbles still popping out of the inkwell's spill.
	if t > 3.6:
		for b in 3:
			var ph := fposmod(t * 0.8 + b * 0.33, 1.0)
			var p := (SINK_X + Vector2(-150 + b * 30, 20)) * k + Vector2(0, -ph * 40.0)
			ci.draw_arc(p, 3.0 + 3.0 * ph, 0, TAU, 12, Color(0.3, 0.25, 0.55, 1.0 - ph), 2.0, true)


# --- 2. Ink drips finish half-drawn Scribbles from every Book; they wake up and run ------------

const CROWD := ["basic", "compass", "popup", "parrot", "notification"]
const CROWD_LOOP := 5.4
const CROWD_FOOT := 380.0


func _build_unfinished() -> void:
	_scale_to(400.0)
	_layer(stage, func(ci: CanvasItem) -> void:
		BookTheme.draw_page(ci, Rect2(Vector2(-40, -120), Vector2(vsize().x + 80, 1280)), COMIC_LINED), true)
	var w := vsize().x
	for i in CROWD.size():
		var x := w * (0.11 + 0.195 * i)
		var s := clampf(185.0 / float(Balance.enemy(CROWD[i]).get("size", 60.0)), 1.2, 2.6)
		var ghost := _scribble(CROWD[i], stage, Vector2(x, CROWD_FOOT), s)
		ghost.ink_color = Color(0.35, 0.35, 0.42, 0.45)
		ghost.facing = 1.0
		_ghosts.append(ghost)
		var m := _mask(Rect2(x - 130, 0, 260, 0))
		var e := _scribble(CROWD[i], m, Vector2(130, CROWD_FOOT), s)
		e.figure_seed = ghost.figure_seed
		e.facing = 1.0
		_figs.append(e)
	_layer(stage, _paint_drips)
	_layer(self, _paint_crowd_fx)


func _drop_time(i: int) -> float:
	return 0.45 + 0.38 * i


func _run_time(i: int) -> float:
	return 3.1 + 0.12 * (CROWD.size() - 1 - i)


func _update_unfinished() -> void:
	var lt := fmod(t, CROWD_LOOP)
	var w := vsize().x
	for i in _figs.size():
		var e: Enemy = _figs[i]
		var ghost: Enemy = _ghosts[i]
		var m := _masks[i]
		var x0 := w * (0.11 + 0.195 * i)
		var fill := smoothstep(_drop_time(i), _drop_time(i) + 0.5, lt)
		var run := maxf(0.0, lt - _run_time(i))
		var top := CROWD_FOOT - e.height * e.scale.y * 1.6
		m.position = Vector2(x0 - 130 + run * run * 260.0 + run * 120.0, top)
		m.size = Vector2(260, (CROWD_FOOT + 20.0 - top) * fill)
		e.position = Vector2(130, CROWD_FOOT - top)
		# The pencil sketch is drawn in, then the ink takes over.
		ghost.modulate.a = minf(clampf(lt / 0.3, 0.0, 1.0), 1.0 - fill)
		var wake := _drop_time(i) + 0.5
		e.cheer = clampf(1.0 - (lt - wake) * 1.4, 0.0, 1.0) if lt >= wake and run <= 0.0 else 0.0
		e.hit_flash = clampf(1.0 - (lt - wake) * 4.0, 0.0, 1.0) if lt >= wake else 0.0
		e.move_speed = 260.0 if run > 0.0 else 0.0
		e.gait = StickFigure.Gait.SPRINT


func _paint_drips(ci: CanvasItem) -> void:
	var lt := fmod(t, CROWD_LOOP)
	var w := vsize().x
	var ink := Color(0.12, 0.1, 0.3)
	# The spilt ink along the top of the page, dripping.
	var band := PackedVector2Array([Vector2(-10, -10)])
	for i in 41:
		var x := w * i / 40.0
		band.append(Vector2(x, 26.0 + 10.0 * sin(i * 1.3) + 6.0 * sin(i * 0.5 + t)))
	band.append(Vector2(w + 10, -10))
	ci.draw_colored_polygon(band, ink)
	for i in CROWD.size():
		var e: Enemy = _figs[i]
		var x := w * (0.11 + 0.195 * i)
		var head := CROWD_FOOT - e.height * e.scale.y * 1.05
		var d := _drop_time(i)
		# A drip stretching down from the band, then a drop falling onto the half-drawn Scribble.
		var hang := clampf((lt - d + 0.45) / 0.25, 0.0, 1.0)
		if lt < d + 0.6:
			Ink.disc(ci, Vector2(x, 30 + 22 * hang), 10.0 * hang, ink)
			ci.draw_line(Vector2(x, 26), Vector2(x, 30 + 22 * hang), ink, 10.0 * hang)
		var fall := clampf((lt - d + 0.2) / 0.2, 0.0, 1.0)
		if fall > 0.0 and fall < 1.0:
			var y := lerpf(52.0, head, fall * fall)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 30), Vector2(x + 11, y), Vector2(x, y + 12), Vector2(x - 11, y)]), ink)
		var splat := clampf((lt - d) / 0.3, 0.0, 1.0)
		if splat > 0.0 and splat < 1.0:
			for q in 6:
				var a := -PI * 0.1 - PI * 0.8 * q / 5.0
				Ink.disc(ci, Vector2(x, head) + Vector2.from_angle(a) * 50.0 * splat, 7.0 * (1.0 - splat), ink)


func _paint_crowd_fx(ci: CanvasItem) -> void:
	var lt := fmod(t, CROWD_LOOP)
	var w := vsize().x
	for i in CROWD.size():
		var e: Enemy = _figs[i]
		var x := w * (0.11 + 0.195 * i)
		var head := Vector2(x, CROWD_FOOT - e.height * e.scale.y * 1.2) * k
		ComicArt.burst(ci, head + Vector2(26, -10), "!", 30, ComicArt.YELLOW, Ink.HIT, 0.2, ComicArt.window(lt, _drop_time(i) + 0.5, _drop_time(i) + 1.6))
		var run := lt - _run_time(i)
		if run > 0.0:
			var m := _masks[i]
			var c := (m.position + Vector2(130, CROWD_FOOT - m.position.y - e.height * e.scale.y * 0.5)) * k
			ComicArt.speed_lines(ci, c, Vector2.RIGHT, 90.0, e.height * e.scale.y * k * 0.35, t, Color(Ink.DARK_INK, 0.5))
	ComicArt.burst(ci, Vector2(size.x * 0.13, size.y * 0.25), "drip", 22, Color(0.85, 0.92, 1.0), Ink.DARK_INK, -0.2, ComicArt.window(lt, 0.25, 1.3))
	ComicArt.burst(ci, Vector2(size.x * 0.72, size.y * 0.22), "ZOOM!", 34, ComicArt.YELLOW, Ink.HIT, -0.12, ComicArt.window(lt, 3.5, 5.0))


# --- 3. The Doodle heaves the inkwell upright, hops on and twists the lid shut: CLICK! ----------

const LID_G := Vector2(430, 700) ## The corner the inkwell pivots on.
const WELL_W := 230.0
const UPRIGHT := 1.5 ## Seconds when it stands.
const HOP := 1.7
const CLICK := 3.6


func _build_lid() -> void:
	_scale_to(860.0)
	_layer(stage, func(ci: CanvasItem) -> void: _treasure(ci, LID_G + Vector2(WELL_W * 0.5, 0)), true)
	_layer(stage, _paint_lid_well)
	_player = Doodle.new()
	_player.scale = Vector2.ONE * 3.0
	_player.gait = StickFigure.Gait.WALK
	stage.add_child(_player)
	_layer(self, _paint_lid_fx)


func _well_angle() -> float:
	var k2 := smoothstep(0.35, UPRIGHT, t)
	return lerpf(-PI * 0.5, 0.0, k2)


func _well_origin() -> Vector2:
	var corner := Vector2(-WELL_W * 0.5, 0)
	return LID_G - corner.rotated(_well_angle())


func _lid_top() -> Vector2:
	return _well_origin() + Vector2(0, -WELL_W * 1.04 - WELL_W * 0.2 - _lid_lift())


func _lid_lift() -> float:
	return 26.0 * (1.0 - smoothstep(HOP + 0.4, CLICK, t))


func _update_lid() -> void:
	var p := _player
	if t < HOP:
		# Heaving the top end up: leaning in, arms pushing.
		var tip := _well_origin() + Vector2(0, -WELL_W * 1.2).rotated(_well_angle())
		p.position = Vector2(clampf(tip.x - 55.0, 80.0, LID_G.x - 70.0), LID_G.y)
		p.facing = 1.0
		p.lunge = 0.6 + 0.4 * sin(t * 14.0)
		p.move_speed = 30.0 if t > 0.35 else 0.0
		p.cheer = 0.0
	elif t < HOP + 0.45:
		# A hop up onto the lid.
		var f := (t - HOP) / 0.45
		var from := Vector2(LID_G.x - 70.0, LID_G.y)
		var to := _lid_top()
		p.position = from.lerp(to, f) + Vector2(0, -sin(f * PI) * 140.0)
		p.lunge = 0.0
		p.move_speed = 0.0
		p.cheer = 0.4
	elif t < CLICK:
		# Walking on the spot on the lid: twisting it round.
		p.position = _lid_top() + Vector2(0, 30)
		p.facing = 1.0 if fmod(t, 1.2) < 0.6 else -1.0
		p.move_speed = 70.0
		p.lunge = 0.0
		p.cheer = 0.0
	else:
		p.position = _lid_top()
		p.move_speed = 0.0
		p.facing = 1.0
		p.cheer = clampf(1.0 - (t - CLICK) * 0.5, 0.0, 1.0) if t < CLICK + 2.0 else 0.0
		if fmod(t - CLICK, 4.0) < 0.05:
			p.cheer = 1.0


func _paint_lid_well(ci: CanvasItem) -> void:
	var a := _well_angle()
	var slosh := sin(t * 7.0) * 0.5 * (1.0 - smoothstep(UPRIGHT, UPRIGHT + 1.5, t)) - a * 0.8
	var ridge := maxf(0.0, t - HOP - 0.4) * 0.9 if t < CLICK else (CLICK - HOP - 0.4) * 0.9
	var tilt := 0.14 * (1.0 - smoothstep(HOP + 0.4, CLICK, t))
	# The old spill on the X, dried.
	ComicArt.pool(ci, LID_G + Vector2(-60, 6), 120.0, 24.0, 0.0)
	ComicArt.inkwell(ci, _well_origin(), a, WELL_W, 0.55, slosh, true, _lid_lift(), tilt, ridge, 733)


func _paint_lid_fx(ci: CanvasItem) -> void:
	var lid := (_lid_top() + Vector2(0, WELL_W * 0.1)) * k
	if t < UPRIGHT:
		ComicArt.bubble(ci, (_player.position + Vector2(-10, -300)) * k, "HNNG!", 22, (_player.position + Vector2(0, -190)) * k, ComicArt.pop(t, 0.2))
		if t > 0.4:
			# Motion arc of the inkwell rising.
			var o := LID_G * k
			Ink.arc(ci, o, WELL_W * 1.3 * k, -PI * 0.95, -PI * 0.95 + PI * 0.4 * smoothstep(0.4, UPRIGHT, t), 10, Color(Ink.DARK_INK, 0.5), 2.5)
	if t >= HOP + 0.4 and t < CLICK:
		# Turning arrows round the lid.
		var spin := t * 3.0
		for q in 2:
			var a0 := spin + q * PI
			Ink.arc(ci, lid, WELL_W * 0.38 * k, a0, a0 + 1.2, 8, Color(Ink.HIT, 0.8), 3.0)
		var creak_l := ComicArt.window(t, HOP + 0.5, HOP + 1.3)
		var creak_r := ComicArt.window(t, HOP + 1.25, CLICK - 0.1)
		ComicArt.burst(ci, lid + Vector2(-92, 20), "CREAK", 20, Color(0.95, 0.9, 0.8), Ink.DARK_INK, -0.25, creak_l)
		ComicArt.burst(ci, lid + Vector2(52, 72), "CREAK", 20, Color(0.95, 0.9, 0.8), Ink.DARK_INK, 0.2, creak_r)
	var click := ComicArt.pop(t, CLICK, 0.3)
	if click > 0.0:
		# CLICK! and a little shine off the closed lid.
		for q in 8:
			var a := TAU * q / 8.0
			var d := Vector2.from_angle(a)
			ci.draw_line(lid + d * 50.0, lid + d * (60.0 + 16.0 * click), Color(Ink.HIT, 0.8), 3.0, true)
		ComicArt.burst(ci, Vector2(size.x * 0.27, size.y * 0.16), "CLICK!", 38, ComicArt.YELLOW, Ink.HIT, -0.18, click)
	if t > CLICK + 1.2:
		ComicArt.bubble(ci, (_player.position + Vector2(150, -260)) * k, "phew", 20, (_player.position + Vector2(40, -170)) * k, ComicArt.pop(t, CLICK + 1.2))


# --- 4. The ink soaks through the cover; other notebooks open glowing eyes -----------------------

const SOAK_BOOKS := ["chalkboard", "blueprint", "phone"]


func _build_soak() -> void:
	_scale_to(720.0)
	_layer(stage, _paint_soak)
	_layer(self, _paint_soak_fx)


func _book_rect(i: int) -> Rect2:
	var w := vsize().x
	var bw := w * 0.29
	return Rect2(w * (0.035 + 0.33 * i), 470 + (18 if i == 1 else 0), bw, 210)


func _eyes_open(i: int) -> float:
	var o := clampf((t - 2.5 - 0.5 * i) / 0.25, 0.0, 1.0)
	# Now and then they blink.
	var b := fmod(t + i * 1.3, 3.1)
	return o * (0.15 if b < 0.12 else 1.0)


func _paint_soak(ci: CanvasItem) -> void:
	var w := vsize().x
	var h := vsize().y
	# A desk at night.
	ci.draw_rect(Rect2(0, 0, w, h), Color(0.15, 0.13, 0.17))
	for i in 7:
		var y := 40.0 + i * 105.0
		ci.draw_line(Vector2(0, y), Vector2(w, y + 6), Color(0.24, 0.19, 0.2), 3.0)
	Ink.glow_dot(ci, Vector2(w * 0.5, 210), 280.0, Color(1.0, 0.85, 0.55), 0.35)
	# The notebook, closed: Volume 1.
	var cover := Rect2(w * 0.16, 30, w * 0.68, 360)
	ci.draw_rect(Rect2(cover.position + Vector2(10, 12), cover.size), Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(cover.position + Vector2(cover.size.x - 6, 6), Vector2(10, cover.size.y - 10)), Color(0.96, 0.94, 0.88))
	ci.draw_rect(cover, Color("3f6fb8"))
	ci.draw_rect(Rect2(cover.position, Vector2(34, cover.size.y)), Color("2c518c"))
	for q in 9:
		Ink.disc(ci, cover.position + Vector2(17, 24 + q * 39), 4.0, Color(0.85, 0.88, 0.95, 0.7))
	var label := Rect2(cover.position + Vector2(cover.size.x * 0.24, 46), Vector2(cover.size.x * 0.62, 80))
	ci.draw_rect(label, Color(0.97, 0.95, 0.88))
	ci.draw_rect(label, Ink.DARK_INK, false, 3.0)
	Ink.text(ci, label.get_center() + Vector2(0, 14), "VOL. 1", 46, Ink.DARK_INK)
	# The stain soaking through from inside, spreading over the cover.
	var ink := Color(0.1, 0.08, 0.25, 0.94)
	var soak := smoothstep(0.2, 2.0, t)
	var c := cover.position + Vector2(cover.size.x * 0.55, cover.size.y * 0.72)
	if soak > 0.03:
		var wet := PackedVector2Array()
		var blot := PackedVector2Array()
		for q in 36:
			var a := TAU * q / 36.0
			var wob := 1.0 + 0.22 * sin(a * 3.0 + 1.0) + 0.12 * sin(a * 7.0) + 0.1 * Ink.rand_signed(31, q)
			wet.append(c + Vector2(cos(a) * 150.0, sin(a) * 85.0) * wob * soak * 1.12)
			blot.append(c + Vector2(cos(a) * 150.0, sin(a) * 85.0) * wob * soak)
		ci.draw_colored_polygon(wet, Color(0.1, 0.08, 0.25, 0.3))
		ci.draw_colored_polygon(blot, ink)
		for q in 7:
			# Little splatters round it.
			var d := Vector2.from_angle(q * 0.9 + 0.3) * Vector2(190.0, 110.0) * soak
			Ink.disc(ci, c + d, (5.0 + 6.0 * Ink.rand01(33, q)) * soak, ink)
	# Drips running down off the cover's edge, then ink trickling across the desk to the others.
	for i in SOAK_BOOKS.size():
		var br := _book_rect(i)
		var x0 := c.x + (i - 1) * 90.0
		var down := clampf((t - 1.2 - 0.25 * i) / 0.5, 0.0, 1.0)
		if down > 0.0:
			var y1 := lerpf(c.y + 60.0, cover.end.y + 30.0, down)
			ci.draw_line(Vector2(x0, c.y + 40.0), Vector2(x0, y1), ink, 8.0, true)
			Ink.disc(ci, Vector2(x0, y1), 9.0, ink)
		var run := clampf((t - 1.7 - 0.3 * i) / 0.8, 0.0, 1.0)
		if run > 0.0:
			var to := Vector2(br.get_center().x, br.position.y + 12.0)
			var path := PackedVector2Array()
			for q in 13:
				var f := q / 12.0 * run
				var p := Vector2(x0, cover.end.y + 30.0).lerp(to, f) + Vector2(sin(f * 9.0 + i) * 10.0, 0)
				path.append(p)
			Ink.stroke(ci, path, ink, 6.0, 40 + i, 0.6)
			Ink.disc(ci, path[path.size() - 1], 7.0, ink)
	# The other notebooks.
	for i in SOAK_BOOKS.size():
		var br := _book_rect(i)
		var theme := BookTheme.get_theme(String(SOAK_BOOKS[i]))
		var tilt := (i - 1) * 0.07
		ci.draw_set_transform(br.get_center(), tilt, Vector2.ONE)
		var local := Rect2(-br.size * 0.5, br.size)
		ci.draw_rect(Rect2(local.position + Vector2(6, 8), local.size), Color(0, 0, 0, 0.4))
		if String(SOAK_BOOKS[i]) == "phone":
			ci.draw_rect(local.grow(4), Color(0.08, 0.08, 0.1))
			BookTheme.draw_page(ci, local.grow(-8), theme, 0.35)
			ci.draw_rect(Rect2(Vector2(-18, local.position.y - 2), Vector2(36, 7)), Color(0.08, 0.08, 0.1))
		else:
			ci.draw_rect(local.grow(4), BookTheme.spine(theme))
			BookTheme.draw_page(ci, local.grow(-6), theme, 0.35)
			ci.draw_rect(Rect2(local.position - Vector2(4, 4), Vector2(14, local.size.y + 8)), BookTheme.spine(theme).darkened(0.3))
		# The ink seeping in at the top, darkening the page.
		var seep := clampf((t - 2.2 - 0.5 * i) / 0.6, 0.0, 1.0)
		ci.draw_rect(Rect2(local.position, Vector2(local.size.x, local.size.y * seep)), Color(0.05, 0.03, 0.12, 0.72 * seep))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _paint_soak_fx(ci: CanvasItem) -> void:
	for i in SOAK_BOOKS.size():
		var br := _book_rect(i)
		var col := Color(1.0, 0.85, 0.25) if i != 1 else Color(1.0, 0.45, 0.3)
		ComicArt.eyes(ci, br.get_center() * k, 34.0, 10.0, _eyes_open(i), col)
	var mid := _book_rect(1)
	ComicArt.bubble(ci, Vector2(size.x * 0.5, mid.position.y * k - 26), "...!", 22, Vector2(size.x * 0.5, mid.position.y * k + 6), ComicArt.pop(t, 4.0))
	ComicArt.burst(ci, Vector2(size.x * 0.78, size.y * 0.1), "SOAK", 22, Color(0.75, 0.8, 1.0), Ink.DARK_INK, 0.15, ComicArt.window(t, 0.5, 2.0))
