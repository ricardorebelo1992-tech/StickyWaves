class_name Joystick
extends Node2D
## The floating joystick: put a finger down anywhere on the page and a stick appears right there.
## Keep holding and slide: the knob follows the finger (up to `RADIUS`), and the Doodle walks that
## way, faster the further you push. Let go and it fades out and the Doodle stops. Drawn in the
## battlefield's own coordinates.

const RADIUS := 70.0 ## How far the knob can go from the middle.
const DEAD_ZONE := 0.18 ## Small wobbles under this share of RADIUS don't move the Doodle.

var active := false
var origin := Vector2.ZERO ## The middle of the stick (where the finger first went down).
var knob := Vector2.ZERO ## The knob's offset from `origin`, at most RADIUS long.
var _alpha := 0.0


func _ready() -> void:
	z_index = 20


## Finger down at `pos`: the stick appears there.
func press(pos: Vector2) -> void:
	active = true
	origin = pos
	knob = Vector2.ZERO


## The finger moved to `pos`. Past the rim, the whole stick is pulled along behind the finger,
## so you never "lose" it by sliding too far.
func drag(pos: Vector2) -> void:
	var off := pos - origin
	if off.length() > RADIUS:
		origin = pos - off.normalized() * RADIUS
		off = off.normalized() * RADIUS
	knob = off


func release() -> void:
	active = false
	knob = Vector2.ZERO


## Where the Doodle should walk: a direction whose length (0..1) is how hard the stick is pushed.
func direction() -> Vector2:
	if not active:
		return Vector2.ZERO
	var k := knob.length() / RADIUS
	if k < DEAD_ZONE:
		return Vector2.ZERO
	return knob.normalized() * remap(k, DEAD_ZONE, 1.0, 0.35, 1.0)


func _process(delta: float) -> void:
	var was := _alpha
	_alpha = move_toward(_alpha, 1.0 if active else 0.0, delta * (8.0 if active else 4.0))
	if active or _alpha != was:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var a := _alpha
	var ink := Ink.PLAYER
	# The base: a soft disc with a hand-drawn rim and four little direction ticks.
	Ink.disc(self, origin, RADIUS + 14.0, Color(ink, 0.07 * a))
	Ink.stroke(self, Ink.circle_points(origin, RADIUS + 14.0, Ink.boil_seed(57), 1.5, 28), Color(ink, 0.45 * a), 2.2, Ink.boil_seed(58), 0.6)
	for k in 4:
		var d := Vector2.from_angle(k * PI * 0.5)
		var tip := origin + d * (RADIUS + 4.0)
		Ink.line(self, PackedVector2Array([tip - d * 9.0 + d.orthogonal() * 6.0, tip, tip - d * 9.0 - d.orthogonal() * 6.0]), Color(ink, 0.3 * a), 2.0)
	# The knob: a filled circle under the finger.
	var c := origin + knob
	Ink.disc(self, c, 30.0, Color(Ink.PAPER, 0.85 * a))
	Ink.disc(self, c, 30.0, Color(ink, 0.12 * a))
	Ink.circle(self, c, 30.0, Color(ink, 0.75 * a), 2.6, Ink.boil_seed(59), 0.8)
