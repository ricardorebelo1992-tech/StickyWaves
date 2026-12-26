class_name KitDrag
extends Control
## Carrying a sticker or gem onto a weapon in the Margin. Press and hold one (HOLD seconds, the
## finger still): it lifts off and wiggles under the finger, with a little card of what it does,
## and every weapon that can take it shows its empty slots glowing (the others dim). Let go over a
## weapon to slap it on; anywhere else it flies back. A quick drag is never a hold: the page
## scrolls as usual (SmoothScroll), and a quick tap still picks it up for tap-then-tap.
## Carried near the top or bottom of the page, the page scrolls along.
##
## Lives on top of the Margin screen (top level, never takes a touch). The screen gives it the
## item on a press (`press`) and answers `on_lift(item)` and `on_drop(item, point)`.

const HOLD := 0.25 ## Seconds a finger must stay still on a sticker or gem to lift it.
const EDGE := 120.0 ## How close to the page's top or bottom edge the page starts scrolling along.
const EDGE_SPEED := 1100.0 ## Pixels per second right at the edge.
const LIFT := Vector2(0, -46) ## The carried item floats this far above the fingertip.
const FLASH_TIME := 0.8 ## Seconds a weapon shows the burst after something is slapped on.
const FLY_TIME := 0.32 ## Seconds a sticker takes to fly back to the sheet.

## Weapon id -> {"item": item, "msec": when}: the bursts on weapons that just got something.
static var flashes: Dictionary = {}

var screen: Node ## The Margin screen (on_lift, on_drop, kit_scroll).
var item: Dictionary = {} ## What's pressed or carried ({} = nothing).
var lifted := false
var point := Vector2.ZERO ## The fingertip, in canvas pixels.
var _pressing := false
var _press_at := Vector2.ZERO
var _last_down := Vector2.INF ## Where the last press landed (seen here before the buttons get it).
var _held_for := 0.0
var _t := 0.0
var _flyers: Array = [] ## {"item", "from", "to", "t"}


func _init() -> void:
	top_level = true
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO


## Starts watching a press on `it` (called from the sticker's or gem's button_down). `at` is only
## a fallback: the press's own position (seen in _input first) is more reliable on phones, where
## the mouse position may not have caught up with the finger yet.
func press(it: Dictionary, at := Vector2.INF) -> void:
	item = it
	_pressing = true
	lifted = false
	_press_at = _last_down if _last_down != Vector2.INF else (at if at != Vector2.INF else Vector2.ZERO)
	point = _press_at
	_held_for = 0.0


## The point that counts for a drop: the carried item's centre, a little above the finger.
func drop_point() -> Vector2:
	return point + LIFT


## Remembers that `w` just got `it`, so the ring and cards show the burst.
static func flash(w: Dictionary, it: Dictionary) -> void:
	flashes[int(w.get("id", -1))] = {"item": it, "msec": Time.get_ticks_msec()}


## The burst on `w` now: {"item", "k" 0..1}, or {} when none.
static func flash_of(w: Dictionary) -> Dictionary:
	if w.is_empty():
		return {}
	var f: Dictionary = flashes.get(int(w.get("id", -1)), {})
	if f.is_empty():
		return {}
	var k := (Time.get_ticks_msec() - int(f["msec"])) / 1000.0 / FLASH_TIME
	if k >= 1.0:
		flashes.erase(int(w.get("id", -1)))
		return {}
	return {"item": f["item"], "k": k}


## Can weapon `w` take `it` (a loose one, or one carried off another weapon)?
static func fits(w: Dictionary, it: Dictionary) -> bool:
	if w.is_empty() or it.is_empty():
		return false
	if it.has("from") and int((it["from"] as Dictionary).get("id", -1)) == int(w.get("id", -2)):
		return false
	if it.has("gem"):
		var key := String(it["gem"])
		return w.get("gems", []).size() < GameState.gem_sockets(w) and GameState.gem_tier(key) <= GameState.gem_max_tier(w)
	return w.get("stickers", []).size() < GameState.sticker_slots(w)


## The sound of `it` going on a weapon: a sticker slaps, a gem clinks into its socket.
static func drop_sound(it: Dictionary) -> String:
	return "gem_clink" if it.has("gem") else "sticker_slap"


## A sticker or gem flies from `from` to `to` (canvas pixels): back to the sheet, or home.
func fly(it: Dictionary, from: Vector2, to: Vector2) -> void:
	_flyers.append({"item": it, "from": from, "to": to, "t": 0.0})


func cancel() -> void:
	_pressing = false
	lifted = false
	item = {}


func _input(event: InputEvent) -> void:
	if SmoothScroll._is_cancel(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_last_down = event.position
	if item.is_empty():
		return
	if event is InputEventMouseMotion:
		if lifted:
			point = event.position
			get_viewport().set_input_as_handled()
		elif _pressing and event.position.distance_to(_press_at) > SmoothScroll.DRAG_START:
			_pressing = false # A quick drag: the page scrolls instead.
			item = {}
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if lifted:
			point = event.position
			get_viewport().set_input_as_handled()
			var it := item
			cancel()
			if screen:
				screen.on_drop(it, drop_point())
		else:
			cancel() # A quick tap: the button presses as usual.


func _scroll() -> SmoothScroll:
	return screen.kit_scroll() if screen else null


func _process(delta: float) -> void:
	_t += delta
	size = get_viewport_rect().size
	var sc := _scroll()
	if _pressing and not lifted:
		_held_for += delta
		if sc and sc.dragging():
			cancel()
		elif _held_for >= HOLD:
			_lift(sc)
	if lifted and sc:
		var r := sc.get_global_rect()
		var top := (r.position.y + EDGE) - point.y
		var bottom := point.y - (r.end.y - EDGE)
		# Only toward where the finger went: a sticker lifted near the bottom edge mustn't run off
		# down the page before it has even moved.
		if top > 0.0 and point.y < _press_at.y - 30.0:
			sc.nudge(-EDGE_SPEED * delta * clampf(top / EDGE, 0.0, 1.0))
		elif bottom > 0.0 and point.y > _press_at.y + 30.0:
			sc.nudge(EDGE_SPEED * delta * clampf(bottom / EDGE, 0.0, 1.0))
	for f: Dictionary in _flyers:
		f["t"] = float(f["t"]) + delta / FLY_TIME
	_flyers = _flyers.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.0)
	queue_redraw() # Cheap when nothing is carried: it draws nothing.


func _lift(sc: SmoothScroll) -> void:
	_pressing = false
	lifted = true
	# The button under the finger lets go without pressing, and the page stops following it.
	SmoothScroll.cancel_tap()
	if sc:
		sc.let_go()
	Audio.play("sticker_lift")
	if screen:
		screen.on_lift(item)


func _draw() -> void:
	for f: Dictionary in _flyers:
		var k := smoothstep(0.0, 1.0, float(f["t"]))
		var a: Vector2 = f["from"]
		var b: Vector2 = f["to"]
		var p := a.lerp(b, k) + Vector2(0, -60.0 * sin(k * PI))
		KitPics.item(self, f["item"], p, 34.0 * (1.0 - 0.2 * k), 701, 1.0, _t)
	if not lifted:
		# The press is being held: a ring fills round the finger until it lifts.
		if _pressing and _held_for > 0.06:
			var k := clampf(_held_for / HOLD, 0.0, 1.0)
			Ink.arc(self, _press_at, 52.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, Color(Ink.HIGHLIGHT, 0.9), 6.0)
		return
	var c := drop_point()
	# What it does, on a card at the top or the bottom of the page, whichever is further from the
	# finger (so it never hides the weapon being aimed at for long).
	var view := _scroll().get_global_rect() if _scroll() else get_viewport_rect()
	var card := Rect2(Vector2(view.get_center().x - 140.0, view.position.y + 8.0), Vector2(280, 150))
	if point.y < view.get_center().y:
		card.position.y = view.end.y - card.size.y - 8.0
	KitPics.info_card(self, item, card, _t + 0.5) # Starts just before the hit, so the effect shows at once.
	# The shadow, then the item itself wiggling, a bit bigger than on the sheet.
	Ink.disc(self, c + Vector2(8, 14), 34.0, Color(0, 0, 0, 0.25))
	draw_set_transform(c, sin(_t * 9.0) * 0.14, Vector2.ONE * 1.25)
	KitPics.item(self, item, Vector2.ZERO, 36.0, 702, 1.0, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
