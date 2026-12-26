class_name FoundColourFx
extends Control
## A Volume 2 boss falls and its colour is found: the colour swells out of where it stood, drips
## down into a paint pot, the palette slides up, a dab flies from the pot into its well with a
## splat and the well glows. No words; it never blocks taps and the fight goes on underneath.
## It waits for a big find or a story page already up, and the story strip waits for it
## (`showing()`). Shown by `GameState.colour_found`.

const DURATION := 3.8
const DRIPS := 6
const DRIP_FROM := 0.35 ## When the first drip leaves the blob.
const DRIP_EVERY := 0.18
const DRIP_FALL := 0.45
const PALETTE_IN := 1.7
const FLY := 2.15 ## The dab leaves the pot.
const LAND := 2.6
const FADE := 3.3

var _queue: Array[Dictionary] = []
var _cur: Dictionary = {}
var _t := 0.0
var _cues: Array[String] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	GameState.colour_found.connect(play)


## Plays the find of colour `id`; `at` = where the boss was on screen (default: up the middle).
func play(id: String, at := Vector2(-1, -1)) -> void:
	_queue.append({"id": id, "at": at})
	if _cur.is_empty():
		_next()


func showing() -> bool:
	return not _cur.is_empty()


func _next() -> void:
	if _queue.is_empty():
		_cur = {}
		visible = false
		return
	_cur = _queue.pop_front()
	_t = 0.0
	_cues.clear()
	visible = false # until nothing else is up (see _process)


## Something else is having its moment (a big find, a story page, a strip already up): wait.
func _blocked() -> bool:
	for c in get_parent().get_children():
		if c != self and c.has_method("showing") and c.showing():
			return true
	return false


func _process(delta: float) -> void:
	if _cur.is_empty():
		return
	if _t == 0.0 and _blocked():
		return
	visible = true
	_t += delta
	_cue("pour", DRIP_FROM)
	_cue("zoom", FLY)
	_cue("splat", LAND)
	_cue("sparkle", LAND + 0.1)
	if _t >= DURATION:
		_next()
	queue_redraw()


func _cue(id: String, at: float) -> void:
	if _t >= at and not id in _cues:
		_cues.append(id)
		Audio.play(id, 0.0)


## Where things happen, on a screen of size `view`.
func _blob_at() -> Vector2:
	var view := get_viewport_rect().size
	var at: Vector2 = _cur.get("at", Vector2(-1, -1))
	if at.x < 0.0:
		at = Vector2(view.x * 0.5, view.y * 0.3)
	return Vector2(clampf(at.x, 120.0, view.x - 120.0), clampf(at.y, 200.0, view.y * 0.45))


func _pot_at() -> Vector2:
	return _blob_at() + Vector2(0, 230)


func _palette_at() -> Vector2:
	var view := get_viewport_rect().size
	return Vector2(view.x * 0.5, view.y * 0.7)


func palette_size() -> float:
	return minf(get_viewport_rect().size.x * 0.34, 240.0)


## The well the found colour goes into.
func _well() -> int:
	return FoundColours.slots().find(String(_cur.get("id", "")))


func _draw() -> void:
	if _cur.is_empty():
		return
	var col := FoundColours.color_of(String(_cur["id"]))
	var fade := 1.0 - clampf((_t - FADE) / (DURATION - FADE), 0.0, 1.0)
	modulate = Color(1, 1, 1, fade)
	var view := get_viewport_rect().size
	# A light wash of paper so the moment reads over the fight.
	draw_rect(Rect2(Vector2.ZERO, view), Color(Ink.PAPER, 0.35 * clampf(_t / 0.3, 0.0, 1.0)))
	var seed_v := Ink.boil_seed(4200)
	var blob := _blob_at()
	var pot := _pot_at()
	# 1. The colour swells out of the boss, then shrinks as it drips away.
	var swell := clampf(_t / 0.35, 0.0, 1.0)
	var left := 1.0 - clampf((_t - DRIP_FROM) / (DRIP_EVERY * DRIPS + 0.1), 0.0, 1.0)
	var br: float = 70.0 * Tween.interpolate_value(0.0, 1.0, swell, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT) * left
	if br > 2.0:
		Pics.blob(self, blob + Vector2(0, sin(_t * 9.0) * 3.0), br, col, seed_v)
		# A drip hanging from its bottom.
		Ink.disc(self, blob + Vector2(0, br * 0.95 + 6.0 * sin(_t * 12.0) ** 2), br * 0.18, col)
	# 2. The pot pops in and drips fall into it.
	var pot_in := clampf((_t - 0.15) / 0.3, 0.0, 1.0)
	var arrived := 0
	for i in DRIPS:
		var start := DRIP_FROM + i * DRIP_EVERY
		var k := (_t - start) / DRIP_FALL
		if k >= 1.0:
			arrived += 1
		elif k > 0.0:
			var from := blob + Vector2((i % 3 - 1) * 14.0, br * 0.8)
			var to := pot + Vector2((i % 3 - 1) * 8.0, -34.0)
			var p := from.lerp(to, k * k)
			var r := 9.0 + (i % 2) * 3.0
			Ink.fill(self, PackedVector2Array([p + Vector2(0, -r * 2.2), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), col)
			Ink.disc(self, p, r, col)
			Ink.disc(self, p + Vector2(-r * 0.35, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.5))
	var fly := clampf((_t - FLY) / (LAND - FLY), 0.0, 1.0)
	var pot_fill := float(arrived) / DRIPS * (1.0 - 0.6 * fly)
	if pot_in > 0.0:
		var hop := -sin(clampf((_t - FLY + 0.15) / 0.3, 0.0, 1.0) * PI) * 22.0
		var ps: float = 46.0 * Tween.interpolate_value(0.0, 1.0, pot_in, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
		FoundColours.draw_pot(self, pot + Vector2(0, hop), ps, col, pot_fill, seed_v + 7)
	# 3. The palette slides up from the bottom.
	var pal_k := clampf((_t - PALETTE_IN) / 0.4, 0.0, 1.0)
	var slide: float = Tween.interpolate_value(0.0, 1.0, pal_k, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	var pal := _palette_at() + Vector2(0, (1.0 - slide) * 500.0)
	var s := palette_size()
	var well := _well()
	if pal_k > 0.0:
		FoundColours.draw_palette(self, pal, s, seed_v + 20, well if _t < LAND else -1, well if _t >= LAND else -1, _t)
	# 4. A dab flies from the pot into its well, and lands with a splat and sparkles.
	if well >= 0:
		var dest := FoundColours.well_pos(pal, s, well)
		if fly > 0.0 and fly < 1.0:
			var src := pot + Vector2(0, -40)
			var p := src.lerp(dest, fly) + Vector2(0, -sin(fly * PI) * 160.0)
			Pics.blob(self, p, 18.0 + 6.0 * sin(fly * PI), col, seed_v + 30)
		var land := (_t - LAND) / 0.5
		if land > 0.0 and land < 1.0:
			var rr := FoundColours.well_radius(s) * (1.4 + land * 2.2)
			Ink.circle(self, dest, rr, Color(col, 1.0 - land), 3.0, seed_v + 31, 2.0)
			for k in 8:
				var a := TAU * k / 8.0 + 0.3
				var p1 := dest + Vector2.from_angle(a) * rr * 0.9
				var p2 := dest + Vector2.from_angle(a) * rr * 1.3
				Ink.line(self, PackedVector2Array([p1, p2]), Color(Color("f2c230"), 1.0 - land), 3.0)
