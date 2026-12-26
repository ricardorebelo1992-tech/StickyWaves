class_name Coach
extends Control
## First-time hints without words: a ghost finger on the page, or a highlighter pencil loop
## round a tab with a tapping finger, shown once, at the moment it helps, and gone as soon as the player does
## the thing. At most one at a time, never over a card or story, and it never takes a touch
## (mouse_filter IGNORE), so just playing skips it. A hint the player keeps ignoring comes
## back a few times (SHOWS) and is then dropped for good. Done hints are kept in
## `Sketchbook.hints_seen` (saved), so they never repeat.
##
## The steps, most urgent first:
##   move          ghost finger holds and slides a ghost stick under the Doodle (until it walks)
##   coach_boss    the first boss gets a red ring; the ghost finger slides away from it
##   coach_raise   the Sharpener is affordable or spares can merge: Pencil Case tab, then the Sharpener or Merge
##   coach_sketch  Ink buys the first upgrade: Sketchbook tab, then an upgrade card
##   coach_weapon  a new weapon turned up: Margin tab (the ring has its own finger inside)
##   coach_guide   the Field Guide tab's red "!": tap it
##   coach_sticker in the Margin with a first sticker: the ghost finger presses and holds a
##                 sticker, then carries it onto a ring weapon's empty slot (until one is stuck on).
##                 New to everyone (drag and drop came later), so a seasoned notebook gets it too.

const START_DELAY := 2.5 ## Seconds on the page before the first hint (the cover fades first).
const SHOW_TIME := 12.0 ## One showing.
const REST_TIME := 40.0 ## Before an ignored hint comes back.
const SHOWS := 3 ## Showings before an ignored hint is dropped for good.
const FADE := 4.0 ## Fade speed (1/s).
const STEPS := ["move", "coach_boss", "coach_raise", "coach_sketch", "coach_weapon", "coach_guide"]
const LATE_STEPS := ["coach_sticker"] ## Shown to every notebook, seasoned or not.
const GLOW := Color("ffd23f") ## The outline's highlighter yellow.
const DANGER := Color("e0483e")
const FINGER := preload("res://scripts/world/finger.gd")

var ui: GameUI
var battlefield: Battlefield
## Returns true while something else is up (a card, a story, a page turn, a hint note).
var busy := func() -> bool: return false

var _current := "" ## The step on show, or "".
var _target := {} ## What it points at: {"kind": "drag"/"tap"/"boss", ...} in this node's coordinates.
var _t := 0.0 ## Seconds this showing has been up.
var _alpha := 0.0
var _on_page := 0.0 ## Seconds spent on the page, not busy.
var _rest: Dictionary = {} ## id -> seconds before it may show again.
var _shown: Dictionary = {} ## id -> showings so far (this session).
var _moved := 0.0 ## Seconds the Doodle has walked by the stick.
var _boss_moved := 0.0 ## Seconds walked while a boss is on the page.
var _weapons_base := -1 ## Weapons owned when the page started (a new one is "a find").
var _hand: Hand


## The finger on top of the outline (Finger draws around its own node's origin).
class Hand extends Control:
	var trail: Array = []
	var alpha := 0.0

	func _draw() -> void:
		if alpha > 0.0:
			FINGER.draw(self, position, trail, alpha, GLOW)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS # Points inside the notebook screens too.
	_hand = Hand.new()
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand)
	# A seasoned notebook (an earlier Edition, or far into Book 2) needs no first-time hints.
	if Sketchbook.pages > 1 or Sketchbook.best_line_ever > 15:
		for id: String in STEPS:
			mark(id)
	_weapons_base = GameState.weapons.size()
	GameState.page_started.connect(func() -> void: _weapons_base = GameState.weapons.size())


## Marks a step done for good (also called from where the thing happens, e.g. the Pencil Case).
static func mark(id: String) -> void:
	if not id in Sketchbook.hints_seen:
		Sketchbook.hints_seen.append(id)


static func is_done(id: String) -> bool:
	return id in Sketchbook.hints_seen


## The step on show right now ("" when none).
func current() -> String:
	return _current


func _process(delta: float) -> void:
	if ui == null or battlefield == null:
		return
	_track(delta)
	for id: String in _rest:
		_rest[id] = maxf(0.0, float(_rest[id]) - delta)
	var blocked: bool = busy.call()
	if not blocked and _page_view():
		_on_page += delta
	# Done steps retire, even ones never shown.
	for id: String in STEPS + LATE_STEPS:
		if not is_done(id) and _done(id):
			mark(id)
	if _current != "":
		_t += delta
		var aim := {} if blocked or is_done(_current) or not _wanted(_current) else _target_of(_current)
		if aim.is_empty() or _t >= SHOW_TIME:
			_end(not is_done(_current)) # It fades out where it was.
		else:
			_target = aim
	elif not blocked:
		_current = _pick()
		if _current != "":
			_t = 0.0
			_shown[_current] = int(_shown.get(_current, 0)) + 1
			_target = _target_of(_current)
			Audio.play("coach_pop", 0.1)
	_alpha = move_toward(_alpha, 1.0 if _current != "" else 0.0, delta * FADE)
	if _alpha <= 0.0 and _current == "":
		_target = {}
	if _alpha > 0.0 or _current != "" or _hand.alpha > 0.0:
		queue_redraw()


## The first step that wants showing now, or "".
func _pick() -> String:
	for id: String in STEPS + LATE_STEPS:
		if is_done(id) or float(_rest.get(id, 0.0)) > 0.0:
			continue
		if _wanted(id) and not _target_of(id).is_empty():
			return id
	return ""


func _end(rest: bool) -> void:
	if rest and _t < 3.0:
		# Cut short (a card came up, the tab moved away): it doesn't count as a showing.
		_shown[_current] = int(_shown.get(_current, 1)) - 1
	elif rest:
		_rest[_current] = REST_TIME
		if int(_shown.get(_current, 0)) >= SHOWS:
			mark(_current) # Ignored three times: the player clearly doesn't need it.
	_current = ""


func _track(delta: float) -> void:
	var walking := battlefield.joystick.direction() != Vector2.ZERO
	if walking:
		_moved += delta
		if _boss() != null:
			_boss_moved += delta


func _page_view() -> bool:
	return ui.current_tab() == "Page"


func _screen_open(tab: String) -> bool:
	return ui.current_tab() == tab


## Whether step `id` has been done by the player.
func _done(id: String) -> bool:
	match id:
		"move": return _moved >= 0.6
		"coach_boss": return _boss_moved >= 1.0 or Sketchbook.stat_value("bosses") > 0
		"coach_raise": return false # Marked by the Pencil Case on the first merge or Sharpener buy.
		"coach_sketch": return not Sketchbook.ranks.is_empty()
		"coach_weapon": return _screen_open("Margin")
		"coach_guide": return _screen_open("Field Guide")
		"coach_sticker": return not StickerSheet.show_finger()
	return true


## Whether step `id`'s moment has come (the target may still be off screen).
func _wanted(id: String) -> bool:
	if Daily.active or Daily.swapping:
		return false
	match id:
		"move": return _page_view() and _on_page >= START_DELAY and battlefield.combat_active()
		"coach_boss": return _page_view() and _boss() != null and battlefield.combat_active()
		"coach_raise": return (_page_view() and _on_page >= START_DELAY or _screen_open("Pencil Case")) and _can_raise()
		"coach_sketch": return (_page_view() and _on_page >= START_DELAY or _screen_open("Sketchbook")) and _can_buy()
		"coach_weapon": return _page_view() and _on_page >= START_DELAY and GameState.weapons.size() > _weapons_base
		"coach_guide": return _page_view() and _on_page >= START_DELAY and Sketchbook.unread_guide
		"coach_sticker": return _screen_open("Margin") and not GameState.stickers.is_empty()
	return false


## The Pencil Case has something to do: a weapon can merge up, or the Sharpener is affordable.
static func _can_raise() -> bool:
	return not GameState.any_mergeable().is_empty() or GameState.can_sharpen()


## Some Sketchbook upgrade is affordable.
static func _can_buy() -> bool:
	for e: Dictionary in Sketchbook.entries():
		var c := Sketchbook.cost(String(e["id"]))
		if c >= 0 and c <= Sketchbook.ink:
			return true
	return false


func _boss() -> Node2D:
	for e in battlefield.enemies:
		if is_instance_valid(e) and bool(Balance.enemy(e.type_id).get("boss", false)) and e.hp > 0.0:
			return e
	return null


## Where step `id` points, in this node's coordinates; {} when there's nothing to point at.
func _target_of(id: String) -> Dictionary:
	match id:
		"move":
			return {"kind": "drag", "at": _to_screen(battlefield.player.position) + Vector2(0, 190)}
		"coach_boss":
			var b := _boss()
			if b == null:
				return {}
			var me := _to_screen(battlefield.player.position)
			var at := _to_screen(b.position)
			return {"kind": "boss", "boss": at, "r": 70.0 * battlefield.zoom, "me": me, "away": (me - at).normalized() if me != at else Vector2.DOWN}
		"coach_raise":
			if _screen_open("Pencil Case"):
				return _tap_on(_raise_button())
			return _tap_on(ui.tab_button("Pencil Case"))
		"coach_sketch":
			if _screen_open("Sketchbook"):
				return _tap_on(_sketch_card())
			return _tap_on(ui.tab_button("Sketchbook"))
		"coach_weapon":
			return _tap_on(ui.tab_button("Margin"))
		"coach_guide":
			return _tap_on(ui.tab_button("Field Guide"))
		"coach_sticker":
			var margin := ui.screen("Margin")
			var carry: Dictionary = margin.coach_carry() if margin and margin.has_method("coach_carry") else {}
			if carry.is_empty():
				return {}
			var inv := get_global_transform_with_canvas().affine_inverse()
			return {"kind": "carry", "from": inv * (carry["from"] as Vector2), "to": inv * (carry["to"] as Vector2), "sticker": carry["kind"]}
	return {}


func _to_screen(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (battlefield.get_global_transform_with_canvas() * p)


## A tap on control `c` while it's on screen (inside its scroll view), else {}.
func _tap_on(c: Control) -> Dictionary:
	if c == null or not c.is_visible_in_tree():
		return {}
	var r := c.get_global_rect()
	var clip := ui.get_global_rect()
	var scroll := c.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		clip = (scroll as Control).get_global_rect()
	if not clip.grow(-8).encloses(r) and not clip.intersects(r):
		return {}
	if r.get_center().y < clip.position.y or r.get_center().y > clip.end.y:
		return {}
	if c is StickyTab:
		# Just the note, not the room it's lifted into when open.
		var top := StickyTab.LIFT + 10.0 - 4.0
		r = Rect2(r.position + Vector2(0, top), r.size - Vector2(0, top))
	var inv := get_global_transform_with_canvas().affine_inverse()
	return {"kind": "tap", "rect": Rect2(inv * r.position, r.size)}


## What to press in the Pencil Case: a merge if one is ready, else the Sharpener.
func _raise_button() -> Control:
	var screen := ui.screen("Pencil Case") as PencilCaseScreen
	if screen == null:
		return null
	for row: PencilCaseRow in screen.rows():
		if is_instance_valid(row) and row.merge_button and not row.merge_button.disabled:
			return row.merge_button
	if is_instance_valid(screen.sharpener) and not screen.sharpener.disabled:
		return screen.sharpener
	return null


## The first Sketchbook card the Ink can buy.
func _sketch_card() -> Control:
	var screen := ui.screen("Sketchbook")
	if screen == null:
		return null
	for c in screen.find_children("*", "SketchCard", true, false):
		if not (c as SketchCard).disabled and not c.is_queued_for_deletion():
			return c
	return null


# --- Drawing -------------------------------------------------------------------------------

func _draw() -> void:
	_hand.alpha = 0.0
	_hand.queue_redraw()
	if _target.is_empty() or _alpha <= 0.0:
		return
	match String(_target["kind"]):
		"drag": _draw_drag(_target["at"], _t, _alpha)
		"tap": _draw_tap(_target["rect"], _t, _alpha)
		"boss": _draw_boss(_target, _t, _alpha)
		"carry": _draw_carry(_target, _t, _alpha)


## A ghost stick under the page: the finger presses, then slides left and right.
func _draw_drag(at: Vector2, t: float, a: float) -> void:
	var k := fposmod(t, 3.2)
	var press := smoothstep(0.0, 0.35, k) * (1.0 - smoothstep(2.8, 3.2, k))
	var push := func(kk: float) -> Vector2:
		return Vector2(sin(clampf((kk - 0.5) / 2.2, 0.0, 1.0) * TAU) * Joystick.RADIUS, 0)
	_ghost_stick(at, push, k, a * press, k > 0.5 and k < 2.7)
	# Arrows either side: this way or that.
	for s: float in [-1.0, 1.0]:
		_chevron(at + Vector2(s * (Joystick.RADIUS + 34), 0), Vector2(s, 0), Color(Ink.PLAYER, 0.35 * a * press))


## The faint stick (a ring and its knob, as the real joystick draws) with the finger on the knob,
## pushed by `push(k)` (an offset from `at`, sampled back in time for the swipe trail).
func _ghost_stick(at: Vector2, push: Callable, k: float, a: float, trail_on: bool) -> void:
	var knob: Vector2 = at + push.call(k)
	var ink := Color(Ink.PLAYER, 0.45 * a)
	_loop(Ink.loop_points(at, Vector2.ONE * Joystick.RADIUS, Ink.boil_seed(5), 2.0), ink, 3.0)
	Ink.disc(self, knob, 26.0, Color(Ink.PLAYER, 0.18 * a))
	_loop(Ink.loop_points(knob, Vector2.ONE * 26.0, Ink.boil_seed(9), 1.2), ink, 2.5)
	var trail: Array = []
	if trail_on:
		for i in 8:
			trail.push_front({"pos": at + push.call(k - i * 0.04), "age": i * 0.04})
	_put_hand(knob, trail, maxf(a, 0.25 * _alpha) * 0.85)


func _chevron(tip: Vector2, dir: Vector2, c: Color) -> void:
	var side := dir.orthogonal() * 12.0
	Ink.stroke(self, PackedVector2Array([tip - dir * 16.0 + side, tip, tip - dir * 16.0 - side]), c, 3.0, Ink.boil_seed(12), 0.8)


## The loop's radii round `r`: an ellipse that just takes in its corners, breathing with `pulse`.
static func tap_radii(r: Rect2, pulse: float) -> Vector2:
	return r.size * 0.5 * 1.2 + Vector2.ONE * (6.0 + 3.0 * pulse)


## A highlighter-yellow pencil loop circling `r` (drawn in, then boiling like every line on
## the page), and a finger tapping it.
func _draw_tap(r: Rect2, t: float, a: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	var c := r.get_center()
	var radii := tap_radii(r, pulse)
	var loop := Ink.trim(Ink.loop_points(c, radii, Ink.boil_seed(21), 3.0, 1.18), clampf(t / 0.45, 0.0, 1.0))
	Ink.glow(self, loop, GLOW, 10.0, (0.7 + 0.6 * pulse) * a)
	_loop(loop, Color(GLOW.darkened(0.3), 0.95 * a), 3.5)
	# A lighter second pass, as a hand going round twice.
	var again := Ink.trim(Ink.loop_points(c, radii + Vector2(4, 3), Ink.boil_seed(22), 3.5, 1.0), clampf((t - 0.3) / 0.4, 0.0, 1.0))
	_loop(again, Color(GLOW.darkened(0.15), 0.5 * a), 2.0)
	var k := fposmod(t, 1.4)
	var down := k > 0.55 and k < 0.8
	var tip := c + Vector2(r.size.x * 0.12, r.size.y * 0.1)
	if down:
		var rr := 18.0 + (k - 0.55) * 60.0
		_loop(Ink.loop_points(tip, Vector2(rr, rr), Ink.boil_seed(23), 1.2, 1.05), Color(GLOW.darkened(0.2), a * 0.8), 2.5)
	var lift := 0.0 if down else 22.0 * (1.0 - absf(k - 0.67) / 0.75)
	var p := tip + Vector2(lift * 0.6, lift)
	_put_hand(p, [], a * 0.95)


## The first boss: a red pulsing ring round it, and a ghost stick on the far side of the Doodle
## pushed away from it.
func _draw_boss(d: Dictionary, t: float, a: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	var bc: Vector2 = d["boss"]
	var r: float = d["r"] + 8.0 * pulse
	var ring := Ink.loop_points(bc, Vector2(r, r), Ink.boil_seed(31), 3.0, 1.12)
	Ink.glow(self, ring, DANGER, 8.0, (0.7 + 0.6 * pulse) * a)
	_loop(ring, Color(DANGER, 0.85 * a), 3.5)
	var away: Vector2 = d["away"]
	var at: Vector2 = d["me"] + away * 190.0
	var room := get_rect().grow_individual(-110, -Hud.HEIGHT - 110, -110, -GameUI.NAV_HEIGHT - 110)
	at = at.clamp(room.position, room.end)
	var k := fposmod(t, 2.4)
	var press := smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(2.1, 2.4, k))
	var push := func(kk: float) -> Vector2: return away * Joystick.RADIUS * smoothstep(0.4, 1.4, kk)
	_ghost_stick(at, push, k, a * press, k > 0.4 and k < 1.5)
	_chevron(at + away * (Joystick.RADIUS + 34), away, Color(Ink.PLAYER, 0.45 * a * press))


## Press and hold a sticker (a ring fills round the finger), it lifts, and the finger carries it
## onto a weapon's empty slot, which glows; then it's slapped on.
func _draw_carry(d: Dictionary, t: float, a: float) -> void:
	var from: Vector2 = d["from"]
	var to: Vector2 = d["to"]
	var k := fposmod(t, 3.0)
	var hold := clampf((k - 0.3) / 0.45, 0.0, 1.0) # Pressing, until it lifts at 0.75.
	var go := smoothstep(0.85, 1.9, k)
	var fade := smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(2.5, 3.0, k))
	var at := from.lerp(to, go) + Vector2(0, -40.0 * sin(go * PI))
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	# The slot it's going to, glowing.
	Ink.glow_dot(self, to, 30.0, GLOW, (0.6 + 0.5 * pulse) * a * fade)
	KitPics.dashed_circle(self, to, 16.0, Color(GLOW, a * fade), 3.0)
	if k > 0.3 and k < 0.8:
		Ink.arc(self, from, 50.0, -PI * 0.5, -PI * 0.5 + TAU * hold, 24, Color(GLOW, 0.9 * a), 6.0)
	if k > 0.75 and k < 2.3:
		draw_set_transform(at + Vector2(0, -40), sin(t * 9.0) * 0.14, Vector2.ONE * 1.1)
		MarginPics.sticker(self, String(d["sticker"]), Vector2.ZERO, 32.0, 41, 0.8 * a * fade)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif k >= 2.3:
		KitPics.burst(self, {"sticker": d["sticker"]}, to, 26.0, (k - 2.3) / 0.7)
	var trail: Array = []
	if go > 0.0 and go < 1.0:
		for i in 8:
			var g := smoothstep(0.85, 1.9, k - i * 0.04)
			trail.push_front({"pos": from.lerp(to, g) + Vector2(0, -40.0 * sin(g * PI)), "age": i * 0.04})
	_put_hand(at, trail, a * fade * 0.9)


## A pencil loop as one polyline: a see-through line drawn segment by segment darkens where
## the pieces overlap and reads as beads, so the Coach's faint loops go down in one piece.
func _loop(pts: PackedVector2Array, c: Color, width: float) -> void:
	if pts.size() >= 2:
		draw_polyline(pts, c, width, true)


func _put_hand(at: Vector2, trail: Array, a: float) -> void:
	_hand.position = at
	_hand.trail = trail
	_hand.alpha = a
