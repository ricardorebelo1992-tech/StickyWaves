class_name RingView
extends Control
## The Margin's ring, drawn: a big pencil circle with the six weapon slots around a little
## Doodle (plus an outer ring or two from the Second Circle Margin Note, the inner one shrinking
## to make room). The picked-up weapon glows; while one is picked up the other slots pulse (with a
## green up or red down arrow when it would be stronger or weaker there). The first time, a
## finger shows the tap-tap: pick one up, put it down somewhere else.
## Round each weapon its slot pips (KitPics.pips): its stickers and gems, and dashed outlines for
## the empty slots. While a sticker or gem is carried or picked (`drag_item`), the weapons that can
## take it glow with their matching empty pips big and pulsing; the rest dim. A weapon that just
## got one shows the burst (KitDrag.flash_of).

signal slot_pressed(slot: int)

const HINT := "margin_ring" ## Sketchbook.hints_seen id: the finger stops once you've used the ring.
const FINGER := preload("res://scripts/world/finger.gd")
const TAP_LOOP := 2.6 ## Seconds per tap-tap of the tutorial finger.

var selected: Dictionary = {} ## The picked-up weapon (in the ring or a spare), or empty.
var takers: Array[int] = [] ## Slots that can take the sticker or gem being held: they pulse.
var drag_item: Dictionary = {} ## The sticker or gem carried or picked ({} = none): see KitDrag.fits.
var _t := 0.0
var _seed := 0
var _doodle: Player
var _finger: _Finger


## Green up arrows on ring weapons that can merge right now (nothing picked up or held).
var show_merge := false
var _press_at := Vector2.INF ## Where the current press started (INF = none).


func _init() -> void:
	add_to_group("no_hold_info") # press-and-hold here lifts / moves (HoldInfo stays out)
	custom_minimum_size = Vector2(0, 600)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed = randi() % 10000
	_doodle = Player.new()
	_doodle.scale = Vector2.ONE * 2.0
	add_child(_doodle)
	if show_finger():
		_finger = _Finger.new()
		add_child(_finger)


## True until the ring has been used once (the tutorial finger is showing).
static func show_finger() -> bool:
	return not HINT in Sketchbook.hints_seen


## Remembers that the ring was used, so the finger never shows again.
static func mark_used() -> void:
	if show_finger():
		Sketchbook.hints_seen.append(HINT)


func ring_center() -> Vector2:
	return size * 0.5


## The radius of ring `k` (0 = the Doodle's own): with outer rings the inner one shrinks so the
## outermost stays where a lone ring would be.
func ring_radius(k := 0) -> float:
	var rings := GameState.ring_sizes().size()
	var outer := minf(size.x, size.y) * (0.36 if rings == 1 else 0.4)
	var inner := outer * (1.0 if rings == 1 else (0.55 if rings == 2 else 0.42))
	return inner if rings == 1 else lerpf(inner, outer, k / float(rings - 1))


func slot_radius() -> float:
	return minf(size.x, size.y) * [0.105, 0.075, 0.06][clampi(GameState.ring_sizes().size() - 1, 0, 2)]


## Which ring slot `i` is on, and its place along it.
static func ring_of(i: int) -> Vector2i:
	var sizes := GameState.ring_sizes()
	var k := 0
	while k < sizes.size() - 1 and i >= sizes[k]:
		i -= sizes[k]
		k += 1
	return Vector2i(k, i)


## Where ring `k`'s first slot sits: the top, and the second ring half an inner slot round, so
## its slots sit in the gaps between the inner ones.
static func ring_start(k: int) -> float:
	return -PI / 2.0 + (PI / maxi(1, GameState.ring_sizes()[0]) if k % 2 == 1 else 0.0)


## Slot `i`'s center: slot 1 at the top, then clockwise, ring by ring.
func slot_pos(i: int) -> Vector2:
	var at := ring_of(i)
	var n := maxi(1, GameState.ring_sizes()[at.x])
	return ring_center() + Vector2.from_angle(ring_start(at.x) + TAU * at.y / n) * ring_radius(at.x)


## The slot under `p`, or -1.
func slot_at(p: Vector2) -> int:
	for i in GameState.equipped.size():
		if p.distance_to(slot_pos(i)) <= slot_radius() * 1.3:
			return i
	return -1


## A tap is a press and a release close together (mouse only: on phones a touch also arrives
## as a mouse click, and counting both picked a weapon up and put it straight back down).
## A finger that moves away is scrolling the page, not tapping.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_press_at = event.position
		return
	if _press_at == Vector2.INF or event.position.distance_to(_press_at) > SmoothScroll.DRAG_START:
		_press_at = Vector2.INF
		return
	_press_at = Vector2.INF
	var i := slot_at(event.position)
	if i >= 0:
		accept_event()
		Audio.play("page")
		slot_pressed.emit(i)


func _process(delta: float) -> void:
	_t += delta
	_doodle.scale = Vector2.ONE * (2.0 if GameState.ring_sizes().size() == 1 else 1.4)
	_doodle.position = ring_center() + Vector2(0, _doodle.height * _doodle.scale.y * 0.5)
	if _finger:
		_update_finger()
	# Phones: a full ring of weapons with their pips is costly to draw. Off screen it doesn't
	# redraw; something moving (a pick-up, a carry, a burst, gems twinkling, a spinning ring
	# style, the finger) steps at OnScreen.ANIM_FPS; otherwise it only follows the ink's boil.
	_since += delta
	if not OnScreen.seen(self):
		return
	var sig := _signature()
	if sig != _sig:
		_sig = sig
		_since = 0.0
		queue_redraw()
	elif _animating():
		if _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
			_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
			queue_redraw()
	elif OnScreen.boil_step() != _boil:
		_boil = OnScreen.boil_step()
		queue_redraw()


var _since := 0.0
var _boil := -1
var _sig := 0


## Changes when what the ring shows changes (a weapon moved, a sticker or gem went on or off,
## a pick-up or carry began or ended), so those show at once.
func _signature() -> int:
	var parts: Array = [int(selected.get("id", 0)), drag_item.hash(), takers.hash(), show_merge, size, GameState.ring_sizes().size()]
	for w: Dictionary in GameState.equipped:
		parts.append(int(w.get("id", 0)))
		parts.append(w.get("rarity", ""))
		parts.append((w.get("stickers", []) as Array).hash())
		parts.append((w.get("gems", []) as Array).hash())
	return parts.hash()


## True while anything on the ring moves between boil steps.
func _animating() -> bool:
	if not selected.is_empty() or not takers.is_empty() or not drag_item.is_empty() or (_finger and _finger.visible):
		return true
	var style := Store.ring_style()
	if style != "dashes" and style != "":
		return true
	for w: Dictionary in GameState.equipped:
		if not w.is_empty() and (not (w.get("gems", []) as Array).is_empty() or not KitDrag.flash_of(w).is_empty()):
			return true
	return false


## The tutorial: which two slots the finger taps (the first weapon, then the next slot).
func _demo_slots() -> Vector2i:
	var n := GameState.equipped.size()
	for i in n:
		if not GameState.equipped[i].is_empty():
			return Vector2i(i, (i + 1) % n)
	return Vector2i(-1, -1)


## 0..1 progress through the current tap-tap, and the finger's place along it.
func _update_finger() -> void:
	var demo := _demo_slots()
	_finger.visible = demo.x >= 0 and selected.is_empty() and takers.is_empty() and drag_item.is_empty()
	if not _finger.visible:
		return
	var k := fmod(_t, TAP_LOOP) / TAP_LOOP
	var a := slot_pos(demo.x)
	var b := slot_pos(demo.y)
	var move := smoothstep(0.38, 0.6, k)
	_finger.position = a.lerp(b, move) + Vector2(6, 6)
	# A press is a quick dip: at 0.2 on slot A, at 0.68 on slot B.
	_finger.press = maxf(_bump(k, 0.2), _bump(k, 0.68))
	_finger.scale = Vector2.ONE * (1.0 - 0.12 * _finger.press)
	_finger.alpha = smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.88, 1.0, k))
	_finger.queue_redraw()


static func _bump(k: float, at: float) -> float:
	return clampf(1.0 - absf(k - at) / 0.06, 0.0, 1.0)


func _draw() -> void:
	var s := Ink.boil_seed(_seed)
	var c := ring_center()
	# The orbits: the ring style you wear (plain pencil by default), with little arrowheads
	# showing which way each ring turns (outer rings turn the other way).
	var style := Store.ring_style()
	var sizes := GameState.ring_sizes()
	for ring in sizes.size():
		var r := ring_radius(ring)
		if style == "dashes" or style == "":
			Ink.line(self, Ink.circle_points(c, r, s + ring * 3, 1.4, maxi(14, int(r / 7.0))), Ink.PENCIL, 3.0)
		else:
			draw_set_transform(c, 0.0, Vector2.ONE)
			RingStyle.draw_ring(self, style, r, Ink.PENCIL, _t * 0.4 * (1.0 if ring % 2 == 0 else -0.7), false, 7 + ring)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var way := 1.0 if ring % 2 == 0 else -1.0
		var n: int = sizes[ring]
		for i in n:
			var a := ring_start(ring) + TAU * (i + 0.5) / n
			var p := c + Vector2.from_angle(a) * r
			var along := Vector2.from_angle(a + PI / 2.0) * way
			var out := Vector2.from_angle(a)
			Ink.stroke(self, PackedVector2Array([p - along * 9 + out * 8, p, p - along * 9 - out * 8]), Ink.PENCIL, 3.0, s + i + ring * 10, 0.6)
	# The demo's fake pick-up, so the finger's first tap visibly does something.
	var demo := _demo_slots() if _finger and _finger.visible else Vector2i(-1, -1)
	var k := fmod(_t, TAP_LOOP) / TAP_LOOP
	var demo_held := demo.x >= 0 and k > 0.2 and k < 0.72
	var held := GameState.slot_of(selected) if not selected.is_empty() else -1
	for i in GameState.equipped.size():
		var w := GameState.equipped[i]
		var lifted := i == held or (demo_held and i == demo.x)
		var takes := not drag_item.is_empty() and KitDrag.fits(w, drag_item)
		var target := (not selected.is_empty() and i != held and drag_item.is_empty()) or (demo_held and i == demo.y) or i in takers or takes
		_draw_slot(i, w, lifted, target, s)
		if not w.is_empty():
			var dim := not drag_item.is_empty() and not takes
			var want := ("g" if KitPics.is_gem(drag_item) else "s") if takes else ""
			var fl := KitDrag.flash_of(w)
			var bump := 1.0 + (0.22 * sin(float(fl["k"]) * PI) if not fl.is_empty() else 0.0)
			var sr := slot_radius() * (1.12 if lifted else 1.0) * bump
			var p := slot_pos(i) + (Vector2(0, -6) if lifted else Vector2.ZERO)
			if dim:
				Ink.disc(self, p, sr + 2.0, Color(Ink.PAPER, 0.6))
			KitPics.pips(self, w, p, sr, maxf(9.0, sr * 0.22), _t, want, 0.45 if dim else 1.0)
			if not fl.is_empty():
				KitPics.burst(self, fl["item"], p, sr, float(fl["k"]))


func _draw_slot(i: int, w: Dictionary, lifted: bool, target: bool, s: int) -> void:
	var p := slot_pos(i)
	var sr := slot_radius()
	var fl := KitDrag.flash_of(w)
	if not fl.is_empty():
		sr *= 1.0 + 0.22 * sin(float(fl["k"]) * PI) # The slap: the weapon bounces.
	var pulse := 0.5 + 0.5 * sin(_t * 5.0 + i * 0.7)
	if lifted:
		p += Vector2(0, -6)
		sr *= 1.12
	var col := Balance.rarity_color(w["rarity"]) if not w.is_empty() else Ink.PENCIL
	if lifted:
		Ink.glow_dot(self, p, sr * 1.15, col if not w.is_empty() else Ink.HIGHLIGHT, 0.7 + 0.3 * pulse)
	if target:
		var hl := Color(Ink.HIGHLIGHT, 0.35 + 0.45 * pulse)
		Ink.circle(self, p, sr + 8.0 + 5.0 * pulse, hl, 7.0, s + 30 + i, 1.0)
	Ink.disc(self, p, sr, Color(Ink.PAPER.lerp(col, 0.12), 0.95))
	if w.is_empty():
		_dashed(p, sr * 0.92, s + i)
		return
	Ink.circle(self, p, sr, col.darkened(0.25), 3.5, s + 10 + i, 1.2)
	var rarity := Balance.rarity(w["rarity"])
	var f := sr * 1.5 / 38.0
	draw_set_transform(p + Vector2(-2, 2) * f, -PI / 4.0, Vector2.ONE * f)
	WeaponArt.draw(self, w["type"], Color(String(rarity["color"])), float(rarity["glow"]) + 0.2, 1.0, 0.0, s + 20 + i)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if show_merge and GameState.can_merge(w):
		_compare_arrow(p + Vector2(sr * 0.78, -sr * 0.78), 1.0, s + 50 + i) # Ready to merge.
	if target and not selected.is_empty():
		_compare_arrow(p + Vector2(sr * 0.78, -sr * 0.78), GameState.weapon_power(selected) - GameState.weapon_power(w), s + 40 + i)


## A dashed pencil circle: an empty slot.
func _dashed(p: Vector2, r: float, s: int) -> void:
	for k in 10:
		var a := TAU * k / 10.0
		Ink.arc(self, p, r, a, a + TAU / 20.0, 3, Ink.PENCIL, 3.0)
	Ink.stroke(self, PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0)]), Ink.PENCIL, 3.0, s, 0.5)
	Ink.stroke(self, PackedVector2Array([p + Vector2(0, -9), p + Vector2(0, 9)]), Ink.PENCIL, 3.0, s + 1, 0.5)


## A little green up arrow (the picked-up weapon is stronger than this one) or red down arrow.
func _compare_arrow(p: Vector2, diff: float, s: int) -> void:
	if absf(diff) < 0.001:
		return
	var up := diff > 0.0
	var col := Pics.GREEN if up else Ink.HIT
	var d := -1.0 if up else 1.0
	Ink.disc(self, p, 15.0, Color(Ink.PAPER, 0.95))
	Ink.circle(self, p, 15.0, col, 2.5, s, 0.6)
	Ink.stroke(self, PackedVector2Array([p + Vector2(0, -8 * d), p + Vector2(0, 8 * d)]), col, 3.5, s + 1, 0.4)
	Ink.stroke(self, PackedVector2Array([p + Vector2(-7, -1 * d), p + Vector2(0, 8 * d), p + Vector2(7, -1 * d)]), col, 3.5, s + 2, 0.4)


## The tutorial's fingertip: `press` (0..1) dips it and rings a ripple under the pad.
class _Finger extends Node2D:
	var press := 0.0
	var alpha := 0.0

	func _draw() -> void:
		if alpha <= 0.0:
			return
		if press > 0.0:
			Ink.circle(self, Vector2.ZERO, 22.0 + 16.0 * (1.0 - press), Color(Ink.HIGHLIGHT, 0.8 * press * alpha), 5.0, 7, 0.8)
		RingView.FINGER.draw(self, Vector2.ZERO, [], alpha, Ink.HIGHLIGHT)
