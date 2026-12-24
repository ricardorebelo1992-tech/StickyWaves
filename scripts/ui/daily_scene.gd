class_name DailyScene
extends ComicScene
## The Daily Page's twist as a little live picture, no words: the day's Book paper, the
## player's Doodle and that Book's real Scribble (or boss), looping every few seconds.
##   fast        - the Scribble zips past the Doodle and back with speed lines, a ">>" sign
##   one_weapon  - one glowing bow goes round the ring; the other slots are crossed out
##   giant       - the Book's boss grows huge over a tiny Doodle, the page shakes
##   ink_rain    - drops fall: a dashed ring marks the spot, then SPLAT; the Doodle dodges

const FOOT := 330.0 ## Where feet stand, in design units (the panel is 400 high).
const LOOP := {"fast": 1.6, "one_weapon": 4.0, "giant": 3.6, "ink_rain": 2.4}
const SLOTS := 6

var twist := ""
var page: Dictionary = {}
var paper: Dictionary = {}
var ink := Ink.DARK_INK
var _doodle: StripScene.StripDoodle
var _foe: Enemy
var _boss: Enemy
var _boss_h := 1.0


func _init(day_page: Dictionary, panel_size: Vector2) -> void:
	super("daily_" + String(day_page.get("twist", "")), panel_size)
	page = day_page
	twist = String(page.get("twist", "fast"))
	var w := Daily.world_def(page)
	paper = BookTheme.get_theme(String(w.get("theme", "notebook")))
	ink = StripScene.ink_on(paper)
	_scale_to(400.0)
	var r := Rect2(Vector2(-20, -20), vsize() + Vector2(40, 40))
	_layer(stage, func(ci: CanvasItem) -> void: BookTheme.draw_page(ci, r, paper, 0.6), true)
	_layer(stage, _paint_under)
	var vw := vsize().x
	match twist:
		"giant":
			var boss_id := String(w.get("boss", "eraser"))
			_boss_h = float(Balance.enemy(boss_id).get("size", 130.0))
			_boss = _scribble(boss_id, stage, Vector2(vw * 0.66, FOOT + 10.0), 1.0)
			_boss.facing = -1.0
			_doodle_at(Vector2(vw * 0.2, FOOT + 10.0), 1.5)
		"fast":
			_doodle_at(Vector2(vw * 0.28, FOOT), 2.2)
			_foe = _scribble(Daily.scribble_of(page), stage, Vector2(vw, FOOT + 30.0), 2.3)
		"one_weapon":
			_doodle_at(Vector2(vw * 0.5, FOOT - 30.0), 2.4)
		_:
			_doodle_at(Vector2(vw * 0.5, FOOT), 2.2)
	_layer(stage, _paint_over)
	_layer(self, _paint_halftone)
	play(0.0)


func _doodle_at(pos: Vector2, s: float) -> void:
	_doodle = StripScene.StripDoodle.new()
	_doodle.ink = ink
	_doodle.position = pos
	_doodle.scale = Vector2.ONE * s
	stage.add_child(_doodle)
	_player = _doodle


func _cues() -> Array:
	return []


func _process(delta: float) -> void:
	play(t + delta)


## Seconds into the current loop.
func _lt() -> float:
	return fposmod(t, float(LOOP.get(twist, 3.0)))


func play(local_t: float) -> void:
	super.play(local_t)
	var vw := vsize().x
	var lt := _lt()
	match twist:
		"fast":
			# Zips right to left past the Doodle, then back, legs a blur.
			var f := lt / float(LOOP["fast"])
			var x := lerpf(vw + 80.0, -80.0, f / 0.5) if f < 0.5 else lerpf(-80.0, vw + 80.0, (f - 0.5) / 0.5)
			_foe.facing = -1.0 if f < 0.5 else 1.0
			_foe.position = Vector2(x, FOOT + 30.0)
			_foe.move_speed = 900.0
			# The Doodle turns its head to follow it, a little shaken.
			_doodle.facing = signf(x - _doodle.position.x) if absf(x - _doodle.position.x) > 4.0 else _doodle.facing
			_doodle.hit_flash = 0.35 * maxf(0.0, 1.0 - absf(x - _doodle.position.x) / 120.0)
		"giant":
			# Grows from Doodle-size to towering, holds, then shrinks back for the next loop.
			var grow := smoothstep(0.2, 1.4, lt) * (1.0 - smoothstep(3.1, 3.5, lt))
			var tall := lerpf(110.0, 360.0, grow)
			var sh := sin(t * 60.0) * 4.0 * (smoothstep(1.2, 1.4, lt) - smoothstep(1.6, 2.0, lt))
			_boss.scale = Vector2.ONE * tall / _boss_h
			_boss.position = Vector2(vw * 0.66 + sh, FOOT + 10.0)
			stage.position = Vector2(sh * k, 0)
			_doodle.hit_flash = 0.5 * (smoothstep(1.2, 1.4, lt) - smoothstep(1.7, 2.2, lt))
			_doodle.facing = 1.0
		"one_weapon":
			_doodle.facing = 1.0 if fmod(t, 4.0) < 2.0 else -1.0
		"ink_rain":
			# The Doodle sidesteps the drop that's about to land, then comes back.
			var side := 1.0 if fmod(t, float(LOOP["ink_rain"]) * 2.0) < float(LOOP["ink_rain"]) else -1.0
			var step := smoothstep(0.45, 0.85, lt) * (1.0 - smoothstep(1.7, 2.2, lt))
			_doodle.position = Vector2(vw * 0.5 + side * 110.0 * step, FOOT)
			_doodle.facing = side
			_doodle.move_speed = 160.0 if (lt > 0.45 and lt < 0.85) or (lt > 1.7 and lt < 2.2) else 0.0


## Under the figures: drop shadows and the warning rings of the ink rain.
func _paint_under(ci: CanvasItem) -> void:
	var vw := vsize().x
	var lt := _lt()
	match twist:
		"ink_rain":
			for i in 3:
				var x := _drop_x(i)
				var land := _drop_land(i)
				var warn := clampf(lt / land, 0.0, 1.0) if lt < land else 0.0
				if warn > 0.0:
					var rr := 46.0
					for q in 12:
						Ink.arc(ci, Vector2(x, FOOT + 4.0), rr, TAU * q / 12.0, TAU * (q + 0.5) / 12.0, 3, Color(Ink.HIT, 0.4 + 0.5 * warn), 3.0)
					Ink.disc(ci, Vector2(x, FOOT + 4.0), rr * warn, Color(Ink.HIT, 0.12))
				var after := lt - land
				if after >= 0.0:
					_splat(ci, Vector2(x, FOOT + 4.0), 30.0 + 26.0 * minf(1.0, after * 6.0), 1.0 - clampf((after - 0.8) / 0.6, 0.0, 1.0), 70 + i)
		"one_weapon":
			var c := _ring_c()
			for q in 16:
				Ink.arc(ci, c, 150.0, TAU * q / 16.0, TAU * (q + 0.5) / 16.0, 3, Color(ink, 0.45), 3.0)
		"giant":
			# The boss's shadow spreads as it grows.
			var sw := _boss.scale.x * _boss_h
			ci.draw_set_transform(Vector2(vw * 0.66, FOOT + 12.0), 0.0, Vector2(1.0, 0.22))
			Ink.disc(ci, Vector2.ZERO, sw * 0.4, Color(0, 0, 0, 0.12))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Over the figures: the drops falling, the weapon going round, the boss's outward arrows.
func _paint_over(ci: CanvasItem) -> void:
	var lt := _lt()
	match twist:
		"ink_rain":
			for i in 3:
				var land := _drop_land(i)
				if lt < land:
					var f := lt / land
					var p := Vector2(_drop_x(i), lerpf(-60.0, FOOT - 10.0, f * f))
					Pics.ink_drop(ci, p, 46.0, Ink.boil_seed(60 + i), _rain())
		"one_weapon":
			var c := _ring_c()
			var spin := t * 1.6
			for q in SLOTS:
				var a := spin + TAU * q / SLOTS
				var p := c + Vector2.from_angle(a) * 150.0
				if q == 0:
					var col := Balance.rarity_color("epic")
					Ink.glow_dot(ci, p, 46.0, col, 0.9)
					ci.draw_set_transform(p, a, Vector2.ONE * 2.6)
					WeaponArt.draw(ci, "bow", col, 1.0, 0.0, t, Ink.boil_seed(66), ink)
					ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					# An empty slot, crossed out in red.
					Ink.circle(ci, p, 20.0, Color(ink, 0.35), 3.0, Ink.boil_seed(67 + q), 0.8)
					var d := 13.0
					Ink.stroke(ci, PackedVector2Array([p + Vector2(-d, -d), p + Vector2(d, d)]), Color(Ink.HIT, 0.8), 4.0, Ink.boil_seed(80 + q), 0.6)
					Ink.stroke(ci, PackedVector2Array([p + Vector2(d, -d), p + Vector2(-d, d)]), Color(Ink.HIT, 0.8), 4.0, Ink.boil_seed(90 + q), 0.6)
		"giant":
			var grow := smoothstep(0.2, 1.4, lt) * (1.0 - smoothstep(3.1, 3.5, lt))
			if grow > 0.05 and grow < 0.98:
				var c := Vector2(vsize().x * 0.66, FOOT - 40.0 - 130.0 * grow)
				for q in 4:
					var dir := Vector2.from_angle(-PI * 0.25 - PI * 0.5 * q)
					var a := c + dir * (80.0 + 90.0 * grow)
					var b := a + dir * 50.0
					Ink.stroke(ci, PackedVector2Array([a, b]), Color(Ink.HIT, 0.85), 6.0, Ink.boil_seed(70 + q), 0.4)
					Ink.stroke(ci, PackedVector2Array([b + dir.rotated(2.5) * 22.0, b, b + dir.rotated(-2.5) * 22.0]), Color(Ink.HIT, 0.85), 6.0, Ink.boil_seed(75 + q), 0.4)
		"fast":
			var x := _foe.position.x
			var dir := Vector2(_foe.facing, 0)
			if x > -60.0 and x < vsize().x + 60.0:
				ComicArt.speed_lines(ci, Vector2(x, FOOT - 70.0), dir, 260.0, 60.0, t, Color(ink, 0.6))
				for q in 3:
					var puff_t := fposmod(t * 4.0 + q * 0.33, 1.0)
					StripScene.puff(ci, Vector2(x, FOOT) - dir * (40.0 + 120.0 * puff_t), 16.0, puff_t, 50 + q)
			# The fast-forward sign in the corner.
			var sc := Vector2(vsize().x - 70.0, 70.0)
			var pulse := 1.0 + 0.08 * sin(t * 10.0)
			Ink.disc(ci, sc, 46.0 * pulse, Color(1, 1, 1, 0.9))
			Ink.circle(ci, sc, 46.0 * pulse, Ink.DARK_INK, 4.0, Ink.boil_seed(64), 0.8)
			for q in 2:
				var o := sc + Vector2(-18.0 + q * 22.0, 0) * pulse
				var tri := PackedVector2Array([o + Vector2(-12, -20) * pulse, o + Vector2(14, 0) * pulse, o + Vector2(-12, 20) * pulse])
				Ink.fill(ci, tri, Ink.HIT)


## Rain ink that shows on this paper: deep blue on light paper, bright blue on dark.
func _rain() -> Color:
	return Color("6f8df5") if ink.get_luminance() > 0.5 else Color("2b3a8c")


func _ring_c() -> Vector2:
	return _doodle.position + Vector2(0, -95.0)


func _drop_x(i: int) -> float:
	var vw := vsize().x
	return [vw * 0.5, vw * 0.2, vw * 0.8][i]


## When drop `i` lands, in seconds into the loop.
func _drop_land(i: int) -> float:
	return [0.9, 1.3, 1.6][i]


func _splat(ci: CanvasItem, c: Vector2, r: float, a: float, seed_v: int) -> void:
	if a <= 0.0:
		return
	var col := Color(_rain(), 0.75 * a)
	Ink.disc(ci, c, r * 0.55, col)
	for q in 8:
		var ang := TAU * q / 8.0 + Ink.rand01(seed_v, q)
		Ink.disc(ci, c + Vector2.from_angle(ang) * r * (0.75 + 0.4 * Ink.rand01(seed_v, q + 9)) * Vector2(1.0, 0.45), r * 0.14, col)
