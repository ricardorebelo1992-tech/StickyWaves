class_name FriendDemo
extends Node2D
## A tiny looping picture of what a Doodle Friend does, for its card in the Margin: a little
## Doodle, a Scribble or two, and the friend (the real DoodleFriend art) acting it out every
## three seconds. Drawn in a 160 × 100 box, ground at y = 92.

const W := 160.0
const GROUND := 92.0
const LOOP := 3.0
const BAD := Color("#c0392b") ## The Scribbles: red means trouble.
## The Rubber Duck's hops: home, onto each of the three Scribbles (standing on its top), home.
const DUCK_STOPS: Array[Vector2] = [Vector2(66, GROUND), Vector2(98, GROUND - 19), Vector2(124, GROUND - 19), Vector2(150, GROUND - 19), Vector2(66, GROUND)]
const DUCK_LEGS: Array[float] = [0.12, 0.32, 0.5, 0.68, 0.92] ## When each hop starts (the last is home).
const DUCK_HOP: Array[float] = [30.0, 26.0, 26.0, 30.0] ## Each hop's height over its higher end.

var friend_id := ""
var _fig: DoodleFriend
var _time := 0.0
var _step := 1.0 ## Time since the last step: the demo moves at OnScreen.ANIM_FPS.
var _doodle := Vector2(40, GROUND)
var _hurt := 0.0 ## 1 = the Doodle flashes red.
var _doodle_h := 56.0
var _bad: Array = [] ## Scribbles this frame: {"at": Vector2, "r": float, "hit": 0..1}.
var _fx: Array = [] ## Extra marks: {"kind": "note"/"blot"/"plus"/"splat"/"dust"/"text", "at": Vector2, "a": alpha}.


func _init(id: String) -> void:
	friend_id = id
	_fig = DoodleFriend.new()
	_fig.friend_id = id
	_fig.portrait = true
	add_child(_fig)


func _ready() -> void:
	_fig.set_process(false) # stepped by the demo, see _process


## Plays only while on screen, at OnScreen.ANIM_FPS (the friend steps along with it).
func _process(delta: float) -> void:
	_step += delta
	if _step + 0.001 < 1.0 / OnScreen.ANIM_FPS or not OnScreen.seen(self):
		return
	_time += _step
	_pose(fmod(_time, LOOP) / LOOP)
	_fig._process(minf(_step, 0.1))
	_step = 0.0
	queue_redraw()


## Sets the friend, the Doodle and the Scribbles for moment `t` (0..1) of the loop.
func _pose(t: float) -> void:
	_doodle = Vector2(40, GROUND)
	_doodle_h = 56.0
	_hurt = 0.0
	_bad = []
	_fx = []
	var f := _fig
	f._velocity = Vector2.ZERO
	f._facing = 1.0
	f._state = "idle"
	match friend_id:
		"cat":
			_bad.append({"at": Vector2(128 + _bump(t, 0.5) * 10.0, GROUND), "r": 11.0, "hit": _bump(t, 0.5)})
			if t < 0.3:
				f.position = Vector2(16, GROUND)
			elif t < 0.5:
				f._state = "pounce"
				f.position = Vector2(16, GROUND).lerp(Vector2(112, GROUND - 4), (t - 0.3) / 0.2) + Vector2(0, -sin((t - 0.3) / 0.2 * PI) * 22.0)
				f._velocity = Vector2(400, 0)
			elif t < 0.85:
				f.position = Vector2(112, GROUND).lerp(Vector2(16, GROUND), (t - 0.5) / 0.35)
				f._velocity = Vector2(-300, 0)
				f._facing = -1.0
			else:
				f.position = Vector2(16, GROUND)
		"plane":
			_bad.append({"at": Vector2(112, GROUND), "r": 10.0, "hit": _bump(t, 0.62)})
			_bad.append({"at": Vector2(142, GROUND), "r": 10.0, "hit": _bump(t, 0.72)})
			if t < 0.45:
				var a := t * 9.0
				f.position = Vector2(40 + cos(a) * 26.0, 30 + sin(a) * 8.0)
				f._velocity = Vector2(-sin(a), cos(a) * 0.3) * 100.0
			elif t < 0.85:
				f._state = "dive"
				f.position = Vector2(50, 22).lerp(Vector2(170, 104), (t - 0.45) / 0.4)
				f._velocity = Vector2(120, 82)
			else:
				f.position = Vector2(40, 30)
		"inkpot":
			f.position = Vector2(72, GROUND)
			_hurt = 0.6 if t < 0.4 else 0.0
			if t >= 0.4 and t < 0.43:
				f._bounce = 1.0
			if t >= 0.42 and t < 0.9:
				_fx.append({"kind": "plus", "at": _doodle + Vector2(0, -62 - (t - 0.42) * 50.0), "a": 1.0 - (t - 0.42) / 0.48})
		"bookworm":
			f.position = Vector2(70, GROUND)
			_bad.append({"at": Vector2(140, GROUND), "r": 11.0, "hit": 0.0})
			if t < 0.45:
				_fx.append({"kind": "blot", "at": Vector2(130, 70).lerp(Vector2(76, 76), t / 0.45), "a": 1.0})
			if t >= 0.45 and t < 0.48:
				f._bounce = 1.0
			if t >= 0.45 and t < 0.6:
				f.position = Vector2(76, GROUND - 6)
				_fx.append({"kind": "splat", "at": Vector2(80, 76), "a": 1.0 - (t - 0.45) / 0.15})
		"bird":
			var frozen := t >= 0.45 and t < 0.95
			var wob := 0.0 if frozen else sin(_time * 12.0) * 3.0
			_bad.append({"at": Vector2(122 + wob, GROUND), "r": 12.0, "hit": 0.0})
			var top := Vector2(122, GROUND - 26)
			if t < 0.25:
				f.position = Vector2(40, 30)
			elif t < 0.45:
				f.position = Vector2(40, 30).lerp(top, (t - 0.25) / 0.2)
				f._velocity = Vector2(200, 0)
			elif t < 0.8:
				f.position = top.lerp(Vector2(40, 30), (t - 0.45) / 0.35)
				f._velocity = Vector2(-200, 0)
				f._facing = -1.0
			else:
				f.position = Vector2(40, 30)
			if frozen:
				_fx.append({"kind": "note", "at": Vector2(122, GROUND - 13), "a": 1.0})
		"snake":
			var held := t >= 0.45 and t < 0.92
			var x := 150.0 - minf(t, 0.45) * 60.0 if t < 0.92 else 123.0 - (t - 0.92) * 60.0
			var shake := sin(_time * 30.0) * 1.5 if held else 0.0
			var enemy := Vector2(x + shake, GROUND)
			_bad.append({"at": enemy, "r": 13.0, "hit": 0.0})
			if t < 0.2:
				f.position = Vector2(18, GROUND)
			elif t < 0.45:
				f._state = "slither"
				f.position = Vector2(18, GROUND).lerp(enemy, (t - 0.2) / 0.25)
				f._velocity = Vector2(200, 0)
			elif held:
				f._state = "wrap"
				f.position = enemy
				f._wrap_size = Vector2(30, 28)
			else:
				f.position = enemy.lerp(Vector2(18, GROUND), (t - 0.92) / 0.08)
				f._velocity = Vector2(-200, 0)
				f._facing = -1.0
		"hedgehog":
			var enemy := Vector2(124, GROUND)
			_bad.append({"at": enemy + Vector2(_bump(t, 0.45) * 8.0, 0), "r": 12.0, "hit": _bump(t, 0.45)})
			f._curls = []
			if t < 0.25:
				f.position = Vector2(74, GROUND)
			elif t < 0.45:
				f._state = "roll"
				f.position = Vector2(74, GROUND).lerp(enemy + Vector2(-16, 0), (t - 0.25) / 0.2)
				f._velocity = Vector2(300, 0)
			else:
				f.position = (enemy + Vector2(-16, 0)).lerp(Vector2(74, GROUND), minf(1.0, (t - 0.45) / 0.25))
				if t < 0.7:
					f._velocity = Vector2(-200, 0)
					f._facing = -1.0
				else:
					f._facing = 1.0
				for k in 3:
					var ct := (t - 0.47) / 0.35 - 0.12 * k
					if ct >= 0.0 and ct < 1.0:
						f._curls.append({"from": enemy + Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.9) * 26.0 + Vector2(0, -14), "t": ct})
				if t > 0.75:
					_fx.append({"kind": "text", "at": Vector2(74, GROUND - 34 - (t - 0.75) * 40.0), "a": 1.0 - (t - 0.75) / 0.25})
		"crane":
			var from := Vector2(74, GROUND)
			var to := Vector2(26, GROUND)
			var k := clampf((t - 0.4) / 0.3, 0.0, 1.0)
			_doodle = from.lerp(to, ease(k, -1.8)) + Vector2(0, -sin(k * PI) * 12.0)
			_doodle_h = 44.0 # A little smaller, so the crane fits above it.
			_bad.append({"at": Vector2(132, GROUND), "r": 14.0, "hit": 0.0})
			if t < 0.25:
				_fx.append({"kind": "blot", "at": Vector2(126, 64).lerp(from + Vector2(6, -38), t / 0.25), "a": 1.0})
			_hurt = 1.0 if t >= 0.25 and t < 0.4 else 0.0
			var hold := _doodle + Vector2(0, -_doodle_h - 2)
			var rest := _doodle + Vector2(20, -_doodle_h - 8 + sin(_time * 2.2) * 3.0)
			if t < 0.28:
				f.position = rest
			elif t < 0.4:
				f._state = "swoop"
				f.position = rest.lerp(hold, (t - 0.28) / 0.12)
			elif t < 0.7:
				f._state = "carry"
				f.position = hold
				f._facing = -1.0
			else:
				f.position = hold.lerp(_doodle + Vector2(20, -_doodle_h - 8), minf(1.0, (t - 0.7) / 0.15))
				if t < 0.72:
					f._bounce = 1.0


		"duck":
			# Three Scribbles in a row; the duck springs from home onto each one in a high arc
			# (a dashed pencil line traces the hop, and it hangs a moment at the top), bonks it,
			# then arcs back home.
			for k in 3:
				_bad.append({"at": Vector2(DUCK_STOPS[k + 1].x, GROUND), "r": 10.0, "hit": _bump(t, DUCK_LEGS[k + 1])})
			f.position = DUCK_STOPS[0]
			for leg in 4:
				var t0: float = DUCK_LEGS[leg]
				var t1: float = DUCK_LEGS[leg + 1]
				var q := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
				# The dashed line of this hop: drawn in as it goes, fading after it lands.
				var fade := 1.0 - clampf((t - t1) / 0.12, 0.0, 1.0)
				if t >= t0 and fade > 0.0:
					_fx.append({"kind": "arc", "at": Vector2.ZERO, "from": DUCK_STOPS[leg], "to": DUCK_STOPS[leg + 1], "h": DUCK_HOP[leg], "q": _hang(q), "a": fade})
				if t >= t0 and t < t1:
					var a: Vector2 = DUCK_STOPS[leg]
					var b: Vector2 = DUCK_STOPS[leg + 1]
					f.position = _arc_at(a, b, DUCK_HOP[leg], _hang(q))
					f._state = "bounce" if leg < 3 else "return"
					f._velocity = (b - a) * 6.0
					f._facing = signf(b.x - a.x)
				elif t >= t1:
					f.position = DUCK_STOPS[leg + 1]
			for k in 3:
				var at: float = DUCK_LEGS[k + 1]
				if t >= at and t < at + 0.03:
					f._bounce = 1.0
				if t >= at and t < at + 0.1:
					_fx.append({"kind": "bonk", "at": Vector2(DUCK_STOPS[k + 1].x, GROUND - 12), "a": 1.0 - (t - at) / 0.1})
		"ghost":
			# Two Scribbles walk in; the ghost drifts through them and the chalk dust slows them.
			var home := Vector2(26, GROUND - 34)
			for k in 2:
				var start := 118.0 + k * 30.0
				var hit_t := (start + 49.0) / 340.0 # When the ghost (26 + 300 (t - 0.25)) reaches it.
				var x := start - 40.0 * minf(t, hit_t) - 10.0 * maxf(0.0, t - hit_t)
				_bad.append({"at": Vector2(x, GROUND), "r": 11.0, "hit": _bump(t, hit_t) * 0.5})
				if t > hit_t:
					_fx.append({"kind": "dust", "at": Vector2(x, GROUND - 24), "a": 1.0})
			if t >= 0.25 and t < 0.75:
				f._state = "drift"
				f.position = Vector2(26.0 + 300.0 * (t - 0.25), GROUND - 8)
				f._velocity = Vector2(300, 0)
			elif t >= 0.75:
				# Floats back in from the left edge.
				f.position = Vector2(-12, GROUND - 20).lerp(home, clampf((t - 0.75) / 0.2, 0.0, 1.0))
				f._velocity = Vector2(80, 0)
			else:
				f.position = home
		"compass":
			# Three Scribbles spread out; the compass walks over, draws its circle round them,
			# pulls them into a huddle and stabs the middle.
			var mid := 126.0
			var pull := clampf((t - 0.5) / 0.22, 0.0, 1.0)
			for k in 3:
				var x0 := 96.0 + k * 30.0
				_bad.append({"at": Vector2(lerpf(x0, mid + (k - 1) * 13.0, ease(pull, 0.6)), GROUND), "r": 10.0, "hit": _bump(t, 0.74)})
			f._circle_c = Vector2.ZERO
			if t < 0.25:
				f.position = Vector2(62, GROUND).lerp(Vector2(mid, GROUND), t / 0.25)
				f._velocity = Vector2(200, 0)
			elif t < 0.5:
				f.position = Vector2(mid, GROUND)
				f._state = "circle"
				f._circle_t = (t - 0.25) / 0.25
			elif t < 0.74:
				f.position = Vector2(mid, GROUND)
				f._state = "pull"
				f._circle_t = pull
			else:
				f.position = Vector2(mid, GROUND).lerp(Vector2(62, GROUND), clampf((t - 0.8) / 0.18, 0.0, 1.0))
				f._mark = clampf(1.0 - (t - 0.74) / 0.2, 0.0, 1.0)
				if t < 0.77:
					f._bounce = 1.0
				if t > 0.8 and t < 0.98:
					f._velocity = Vector2(-200, 0)
					f._facing = -1.0


## 1 right at `at` (a hit), fading over the next tenth of the loop.
## Point `q` (0..1) along a hop from `a` to `b` rising `h` over the higher end.
static func _arc_at(a: Vector2, b: Vector2, h: float, q: float) -> Vector2:
	return a.lerp(b, q) + Vector2(0, -4.0 * q * (1.0 - q) * h)


## Eases a hop so it lingers at the top (where the arc reads) and is quick at take-off and landing.
static func _hang(q: float) -> float:
	var c := q - 0.5
	return lerpf(q, 0.5 + 4.0 * c * c * c, 0.55)


func _bump(t: float, at: float) -> float:
	return clampf(1.0 - (t - at) / 0.1, 0.0, 1.0) if t >= at else 0.0


func _draw() -> void:
	var ink := Ink.PLAYER
	var s := Ink.boil_seed(7)
	# The page line everyone stands on.
	Ink.stroke(self, PackedVector2Array([Vector2(4, GROUND + 2), Vector2(W - 4, GROUND + 2)]), Color(ink, 0.25), 1.4, 3, 0.6)
	_draw_doodle(_doodle, _doodle_h, ink.lerp(BAD, _hurt), s)
	for b: Dictionary in _bad:
		_draw_scribble(b["at"], float(b["r"]), float(b["hit"]), s + 10)
	for fx: Dictionary in _fx:
		var at: Vector2 = fx["at"]
		var a := clampf(float(fx["a"]), 0.0, 1.0)
		match String(fx["kind"]):
			"note":
				draw_set_transform(at, 0.2, Vector2.ONE)
				draw_rect(Rect2(-9, -8, 18, 16), Color("#fff3a6"))
				draw_rect(Rect2(-9, -8, 18, 16), Color(ink, 0.5), false, 1.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"blot":
				Ink.disc(self, at, 5.0, Color(BAD, a))
				Ink.circle(self, at, 5.0, Color(ink, a), 1.4, s + 20, 0.4)
			"splat":
				for k in 5:
					Ink.disc(self, at + Vector2.from_angle(k * 1.3) * 8.0 * (1.2 - a), 2.2 * a, Color(BAD, a))
			"plus":
				var c := Color("#3a9a4a", a)
				Ink.stroke(self, PackedVector2Array([at + Vector2(-6, 0), at + Vector2(6, 0)]), c, 3.0, s + 21, 0.3)
				Ink.stroke(self, PackedVector2Array([at + Vector2(0, -6), at + Vector2(0, 6)]), c, 3.0, s + 22, 0.3)
			"dust":
				for k in 3:
					var y := fmod(_time * 10.0 + k * 7.0, 18.0)
					Ink.disc(self, at + Vector2((k - 1) * 6.0, -y), 2.6, Color(1, 1, 1, a * (1.0 - y / 18.0)))
					Ink.circle(self, at + Vector2((k - 1) * 6.0, -y), 2.6, Color(ink, 0.3 * a * (1.0 - y / 18.0)), 1.0, s + 24 + k, 0.2)
			"arc":
				# A hop's path as pencil dashes, up to where the duck is now.
				var from: Vector2 = fx["from"]
				var to: Vector2 = fx["to"]
				var n := 16
				var upto := int(ceil(float(fx["q"]) * n))
				for k in range(0, upto, 2):
					var p0 := _arc_at(from, to, float(fx["h"]), float(k) / n) + Vector2(0, -8)
					var p1 := _arc_at(from, to, float(fx["h"]), minf(float(k + 1) / n, float(fx["q"]))) + Vector2(0, -8)
					Ink.line(self, PackedVector2Array([p0, p1]), Color(ink, 0.45 * a), 1.6)
			"bonk":
				# Little impact strokes round the bonk.
				for k in 5:
					var d := Vector2.from_angle(PI + PI * (k + 0.5) / 5.0)
					var r0 := 13.0 + 4.0 * (1.0 - a)
					Ink.line(self, PackedVector2Array([at + d * r0, at + d * (r0 + 5.0)]), Color(ink, 0.8 * a), 1.6)
			"text":
				Pics.shaving(self, at + Vector2(-10, -4), 12.0, -0.6, s + 23)
				Ink.text(self, at + Vector2(0, 4), "+", 20, Color(ink, a))


## A little stick-figure Doodle standing at `feet`, `h` tall.
func _draw_doodle(feet: Vector2, h: float, ink: Color, s: int) -> void:
	var r := h * 0.15
	var head := feet + Vector2(0, -h + r)
	var neck := head + Vector2(0, r)
	var hip := feet + Vector2(0, -h * 0.38)
	Ink.circle(self, head, r, ink, 2.2, s, 0.4)
	Ink.stroke(self, PackedVector2Array([neck, hip]), ink, 2.2, s + 1, 0.3)
	Ink.stroke(self, PackedVector2Array([feet + Vector2(-8, 0), hip, feet + Vector2(8, 0)]), ink, 2.2, s + 2, 0.3)
	Ink.stroke(self, PackedVector2Array([neck + Vector2(-10, 12), neck + Vector2(0, 4), neck + Vector2(10, 12)]), ink, 2.0, s + 3, 0.3)


## A red scribble-ball Scribble with angry eyes; `hit` flashes it and squashes it.
func _draw_scribble(feet: Vector2, r: float, hit: float, s: int) -> void:
	var c := feet + Vector2(0, -r - 2)
	var col := BAD.lerp(Color.WHITE, hit * 0.6)
	draw_set_transform(c, 0.0, Vector2(1.0 + 0.2 * hit, 1.0 - 0.2 * hit))
	Ink.scribble_fill(self, Vector2.ZERO, r * 0.9, Color(col, 0.7), 2.0, s)
	Ink.circle(self, Vector2.ZERO, r, Ink.PLAYER, 2.0, s + 1, 0.6)
	Ink.disc(self, Vector2(-r * 0.35, -r * 0.15), 2.0, Color.WHITE)
	Ink.disc(self, Vector2(r * 0.35, -r * 0.15), 2.0, Color.WHITE)
	Ink.stroke(self, PackedVector2Array([Vector2(-r * 0.6, -r * 0.5), Vector2(-r * 0.15, -r * 0.3)]), Ink.PLAYER, 1.6, s + 2, 0.2)
	Ink.stroke(self, PackedVector2Array([Vector2(r * 0.15, -r * 0.3), Vector2(r * 0.6, -r * 0.5)]), Ink.PLAYER, 1.6, s + 3, 0.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
