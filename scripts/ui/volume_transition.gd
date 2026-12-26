class_name VolumeTransition
extends Control
## The way through from Volume 1 to Volume 2, in pictures, no words. Three cuts:
##   LONG  (the first time ever): the white book slides away, Volume 2's book comes to the middle
##         and its ink stain beats like a heart; the cover swings open on the last page of
##         Volume 1 (the Kraken's page); the page flips over to its back (the verso: mirrored
##         lines, the front's writing showing through backwards); grey ink soaks through in blots
##         and drips; the Doodle tumbles in from the top, lands in a puff, looks round "?!", and a
##         big red "2" stamps down (the screen shakes, if Settings allow).
##   SHORT (later switches to Volume 2): the page flips to its back, ink soaks, the "2" stamps.
##   BACK  (switching back to The Last Page): the ink drains away, the page flips to its front
##         and the endless loop draws itself on it.
## A tap skips to the end. `finished` fires once at the end (or on the skip); then the picture
## fades out and `done` fires (and the node frees itself if `free_when_done`).

signal finished
signal done

enum Mode { LONG, SHORT, BACK }

const HINT := "volume_2_transition" ## In Sketchbook.hints_seen once the long one has played.
const FADE := 0.3
const DESK := Color(0.16, 0.15, 0.19)
const STAMP_RED := Color(0.83, 0.18, 0.2, 0.92)
const SOAK := Color(0.27, 0.27, 0.35)

## When each part runs, per Mode, in seconds: [start, end]. "end" is when `finished` fires.
const TIMES := {
	Mode.LONG: {"books": [0.0, 0.7], "beat": [0.6, 1.6], "open": [1.6, 2.3], "zoom": [2.2, 2.7],
		"flip": [2.75, 3.35], "ink": [3.2, 4.3], "fall": [4.1, 4.65], "look": [4.65, 5.3],
		"stamp": [5.3, 5.48], "end": [6.1, 6.1]},
	Mode.SHORT: {"flip": [0.0, 0.6], "ink": [0.45, 1.3], "stamp": [1.3, 1.48], "end": [2.1, 2.1]},
	Mode.BACK: {"drain": [0.0, 0.8], "flip": [0.75, 1.35], "loop": [1.35, 1.95], "end": [2.2, 2.2]},
}
## Sounds, per Mode: [seconds, sfx id].
const CUES := {
	Mode.LONG: [[0.8, "ink_beat"], [1.0, "ink_beat"], [1.3, "ink_beat"], [1.5, "ink_beat"], [1.6, "creak"], [2.75, "page_turn"],
		[3.2, "ink_seep"], [3.6, "glub"], [4.65, "fwump"], [4.85, "note_pop"], [5.48, "stamp"]],
	Mode.SHORT: [[0.0, "page_turn"], [0.45, "ink_seep"], [1.48, "stamp"]],
	Mode.BACK: [[0.0, "ink_drain"], [0.75, "page_turn"], [1.35, "pen"]],
}

var mode := Mode.LONG
var from_rect := Rect2() ## Where Volume 2's book lay (VolumeChoice), for the long one.
var other_rect := Rect2() ## Where The Last Page's book lay (it slides away); empty = none.
var free_when_done := false
var _t := 0.0
var _finished := false
var _fade := -1.0
var _cue := 0
var _shake := 0.0
var _doodle: StripScene.StripDoodle
var _top: Control
var _front_theme: Dictionary = ComicScene.COMIC_LINED
var _verso_theme: Dictionary = {}


## The one to play when moving to track `to_track`: back to The Last Page, or on to Volume 2
## (the long one only the first time).
static func mode_for(to_track: String) -> Mode:
	if to_track != GameState.TRACK_V2:
		return Mode.BACK
	return Mode.SHORT if HINT in Sketchbook.hints_seen else Mode.LONG


## The Bookshelf's switch: plays the transition over everything and switches track at its end.
static func play_switch(from: Node, to_track: String) -> VolumeTransition:
	var tree := from.get_tree()
	var layer := CanvasLayer.new()
	layer.name = "VolumeTransitionLayer"
	layer.layer = 9
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	var vt := VolumeTransition.new(mode_for(to_track))
	vt.name = "VolumeTransition"
	layer.add_child(vt)
	var was_paused := tree.paused
	if DisplayServer.get_name() != "headless":
		tree.paused = true # the fight waits behind the page
	vt.finished.connect(func() -> void:
		tree.paused = was_paused
		GameState.switch_track(to_track))
	vt.done.connect(layer.queue_free)
	return vt


func _init(m := Mode.LONG) -> void:
	mode = m
	if mode == Mode.LONG and not HINT in Sketchbook.hints_seen:
		Sketchbook.hints_seen.append(HINT)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_verso_theme = BookTheme.get_theme("verso")
	if mode == Mode.LONG:
		_doodle = StripScene.StripDoodle.new()
		_doodle.visible = false
		_doodle.scale = Vector2.ONE * 3.2
		add_child(_doodle)
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.draw.connect(_draw_top)
	add_child(_top)


## How long until `finished`, in seconds.
func length() -> float:
	return float(TIMES[mode]["end"][0])


func playing() -> bool:
	return not _finished


## 0..1 through part `key` (0 before it, 1 after; 0 if this Mode has no such part).
func part(key: String) -> float:
	var w: Array = TIMES[mode].get(key, [])
	if w.is_empty():
		return 0.0
	return clampf((_t - float(w[0])) / maxf(float(w[1]) - float(w[0]), 0.001), 0.0, 1.0)


func has_part(key: String) -> bool:
	return TIMES[mode].has(key)


func _begun(key: String) -> bool:
	return has_part(key) and _t >= float(TIMES[mode][key][0])


func _process(delta: float) -> void:
	if _fade >= 0.0:
		_fade += delta
		modulate.a = 1.0 - clampf(_fade / FADE, 0.0, 1.0)
		if _fade >= FADE:
			_fade = -1.0
			done.emit()
			if free_when_done:
				queue_free()
		return
	_t += delta
	var cues: Array = CUES[mode]
	while _cue < cues.size() and _t >= float(cues[_cue][0]):
		Audio.play(String(cues[_cue][1]), 0.05)
		if String(cues[_cue][1]) == "stamp" and Settings.screen_shake:
			_shake = 0.35
		_cue += 1
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		position = Vector2(Ink.rand_signed(77, int(_t * 60.0)), Ink.rand_signed(78, int(_t * 60.0))) * 16.0 * (_shake / 0.35)
	else:
		position = Vector2.ZERO
	_pose_doodle()
	if _t >= length():
		_finish()
	queue_redraw()
	_top.queue_redraw()


## Skips to the end: the pick is made now.
func skip() -> void:
	_t = maxf(_t, length())
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	position = Vector2.ZERO
	_fade = 0.0
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	# Mouse only: on phones a touch also arrives as a mouse click.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if _t > 0.25:
			skip()


static func _ease(f: float) -> float:
	return f * f * (3.0 - 2.0 * f)


# --- drawing ------------------------------------------------------------------------------------

func _view() -> Rect2:
	return Rect2(Vector2.ZERO, size)


func _draw() -> void:
	var view := _view()
	draw_rect(view.grow(40.0), DESK)
	if mode == Mode.LONG and _t < float(TIMES[mode]["zoom"][1]):
		_draw_books()
		return
	_draw_sheet()


## The two books, then Volume 2's opening and zooming in on its first page.
func _draw_books() -> void:
	var view := _view()
	var b := _ease(part("books"))
	draw_rect(view.grow(40.0), Color(StoryPage.COMIC_PAPER, 1.0 - 0.75 * _ease(part("zoom"))))
	ComicArt.halftone(self, view, view.size, Color(Ink.DARK_INK, 0.05))
	if other_rect.has_area() and b < 1.0:
		draw_set_transform(Vector2(-view.size.x * 0.8 * b, 40.0 * b), -0.25 * b, Vector2.ONE)
		VolumeChoice.draw_last_page_book(self, other_rect, _t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var w := view.size.x * 0.56
	var goal := Rect2(view.get_center() - Vector2(w, w * 1.38) * 0.5 + Vector2(0, -20), Vector2(w, w * 1.38))
	var start := from_rect if from_rect.has_area() else Rect2(goal.get_center() - goal.size * 0.2, goal.size * 0.4)
	var r := Rect2(start.position.lerp(goal.position, b), start.size.lerp(goal.size, b))
	var o := _ease(part("open"))
	r.position.x += r.size.x * 0.5 * o # the open spread sits in the middle
	var z := _ease(part("zoom"))
	if not _begun("open"):
		var beat := _heartbeat()
		var c := r.get_center()
		Ink.glow_dot(self, r.position + Vector2(r.size.x * 0.55, r.size.y * 0.62), r.size.x * (0.45 + 0.25 * beat), Color(1.0, 0.45, 0.55), 0.6 * beat)
		draw_set_transform(c * (1.0 - (1.0 + 0.05 * beat)), 0.0, Vector2.ONE * (1.0 + 0.05 * beat))
		VolumeChoice.draw_volume_2_book(self, r, _t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if beat > 0.3: # thump marks either side
			for sd: float in [-1.0, 1.0]:
				var x := c.x + sd * (r.size.x * 0.5 + 18.0)
				for q in 2:
					var arc := PackedVector2Array()
					for j in 5:
						var a := (j / 4.0 - 0.5) * 1.2
						arc.append(Vector2(x + sd * (q * 16.0 + cos(a) * 14.0), c.y + sin(a) * (40.0 + q * 14.0)))
					Ink.stroke(self, arc, Color(Ink.DARK_INK, beat), 3.0, 40 + q, 0.5)
		return
	# The page under the cover: the end of Volume 1, growing to fill the screen.
	var page := Rect2(r.position.lerp(view.position, z), r.size.lerp(view.size, z))
	if z < 1.0:
		for k in 3:
			draw_rect(Rect2(r.position + Vector2(r.size.x - 4.0 + k * 3.0, 4.0 + k * 3.0), Vector2(5, r.size.y - 8.0 - k * 6.0)).grow(0.0), Color(0.9, 0.89, 0.85, 1.0 - z))
	_draw_front(page, 1.0)
	if z < 1.0:
		_draw_cover(r, o, z)


## lub-dub, lub-dub: 0..1 pulses while Volume 2's book sits in the middle.
func _heartbeat() -> float:
	if not _begun("beat"):
		return 0.0
	var x := fposmod(_t - float(TIMES[mode]["beat"][0]), 0.5)
	return exp(-pow(x / 0.05, 2.0)) + 0.7 * exp(-pow((x - 0.2) / 0.05, 2.0))


## Volume 2's cover swinging open on its spine: a skewed quad, its outside then its inside.
func _draw_cover(r: Rect2, o: float, z: float) -> void:
	var a := o * PI
	var hinge := r.position.x
	var far := r.size.y * (1.0 + 0.22 * sin(a)) # the swinging edge comes towards you: taller
	var x1 := hinge + r.size.x * cos(a) - r.size.x * 1.2 * z
	var hx := hinge - r.size.x * 1.2 * z
	var cy := r.get_center().y
	var tl := Vector2(hx, r.position.y)
	var bl := Vector2(hx, r.end.y)
	var tr := Vector2(x1, cy - far * 0.5)
	var br := Vector2(x1, cy + far * 0.5)
	var quad := PackedVector2Array([tl, tr, br, bl])
	var map := func(u: float, v: float) -> Vector2: return tl.lerp(tr, u).lerp(bl.lerp(br, u), v)
	draw_colored_polygon(PackedVector2Array([tl + Vector2(8, 10), tr + Vector2(8, 10), br + Vector2(8, 10), bl + Vector2(8, 10)]), Color(0, 0, 0, 0.18))
	if cos(a) >= 0.0:
		var cover := Color("4a4b55").darkened(0.35 * sin(a))
		draw_colored_polygon(quad, cover)
		draw_colored_polygon(PackedVector2Array([map.call(0.0, 0.0), map.call(0.12, 0.0), map.call(0.12, 1.0), map.call(0.0, 1.0)]), cover.darkened(0.3))
		var label := PackedVector2Array([map.call(0.25, 0.08), map.call(0.85, 0.08), map.call(0.85, 0.3), map.call(0.25, 0.3)])
		draw_colored_polygon(label, Color(0.95, 0.94, 0.9))
		var lc: Vector2 = map.call(0.55, 0.19)
		var sx := maxf(cos(a), 0.05)
		draw_set_transform(lc, 0.0, Vector2(sx, 1.0))
		Ink.text(self, Vector2(0, r.size.y * 0.07), "2", int(r.size.y * 0.2), Ink.DARK_INK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var blot := PackedVector2Array()
		for q in 30:
			var ang := TAU * q / 30.0
			var wob := 1.0 + 0.24 * sin(ang * 3.0 + 1.0) + 0.12 * sin(ang * 7.0 + _t * 0.7)
			blot.append(map.call(0.55 + cos(ang) * 0.3 * wob, 0.62 + sin(ang) * 0.17 * wob))
		draw_colored_polygon(blot, Color(0.07, 0.06, 0.14, 0.95))
	else:
		# The inside of the cover: a pale endpaper with ink already soaking into it.
		draw_colored_polygon(quad, Color("5c5d68"))
		var inner := PackedVector2Array([map.call(0.06, 0.04), map.call(0.94, 0.04), map.call(0.94, 0.96), map.call(0.06, 0.96)])
		draw_colored_polygon(inner, Color(0.86, 0.85, 0.82))
		for q in 3:
			Ink.disc(self, map.call(0.3 + q * 0.2, 0.3 + 0.2 * q), absf(x1 - hx) * 0.06 * (q + 1), Color(SOAK, 0.25))
	Ink.stroke(self, PackedVector2Array([tl, tr, br, bl, tl]), Ink.DARK_INK, 3.0, 31, 0.5)


## The full-screen sheet: its front (the end of Volume 1), flipping over to its back (Volume 2),
## soaking with ink; or the other way round.
func _draw_sheet() -> void:
	var view := _view()
	var p := part("flip")
	if mode == Mode.BACK:
		p = 1.0 - p
	var w := cos(p * PI)
	var lift := 1.0 + 0.06 * sin(p * PI)
	var sx := maxf(absf(w), 0.02)
	var c := view.get_center()
	draw_set_transform(Vector2(c.x * (1.0 - sx), c.y * (1.0 - lift)), 0.0, Vector2(sx, lift))
	if w >= 0.0:
		_draw_front(view, 1.0)
		if mode == Mode.BACK and part("loop") > 0.0:
			_draw_loop(view, part("loop"))
	else:
		_draw_back(view)
	# The page bending: shade on the far half, a bright fold on the near edge.
	if p > 0.0 and p < 1.0:
		var shade := 0.45 * (1.0 - absf(w))
		draw_rect(Rect2(view.position, Vector2(view.size.x * 0.5, view.size.y)), Color(0, 0, 0, shade * (1.0 if w > 0.0 else 0.3)))
		draw_rect(Rect2(Vector2(c.x, 0), Vector2(view.size.x * 0.5, view.size.y)), Color(0, 0, 0, shade * (0.3 if w > 0.0 else 1.0)))
		draw_rect(Rect2(Vector2(view.end.x - 18.0, 0), Vector2(18.0, view.size.y)), Color(1, 1, 0.97, 0.6 * (1.0 - absf(w))))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The front of the sheet: lined paper, the Ink Kraken drawn in pencil and crossed out, the end.
func _draw_front(r: Rect2, alpha: float) -> void:
	BookTheme.draw_page(self, r, _front_theme, maxf(0.2, r.size.y / 1280.0))
	var s := r.size.y / 1280.0
	_kraken(self, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5), s, Color(Ink.DARK_INK, 0.85 * alpha), false)
	Ink.text(self, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.74), "~ the end ~", int(maxf(10.0, 44.0 * s)), Color(Ink.DARK_INK, 0.8 * alpha))


## The back of the sheet: the verso paper, the Kraken showing through back to front, and the
## ink soaking through (or draining away).
func _draw_back(r: Rect2) -> void:
	BookTheme.draw_page(self, r, _verso_theme, r.size.y / 1280.0)
	var s := r.size.y / 1280.0
	draw_set_transform(Vector2(r.position.x + r.size.x * 0.5, 0), 0.0, Vector2(-1, 1))
	_kraken(self, Vector2(0, r.position.y + r.size.y * 0.5), s, Color(0.3, 0.3, 0.38, 0.16), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var soak := part("ink") if mode != Mode.BACK else 1.0 - _ease(part("drain"))
	_draw_soak(r, soak)


## The front's boss, a few pencil strokes: a round head, its tentacles, X-ed out eyes.
static func _kraken(ci: CanvasItem, c: Vector2, s: float, col: Color, ghost: bool) -> void:
	var rad := 70.0 * s
	Ink.circle(ci, c + Vector2(0, -rad * 0.6), rad, col, maxf(1.5, 4.0 * s), 51, 1.5 * s)
	for q in 5:
		var pts := PackedVector2Array()
		var x0 := (q - 2) * rad * 0.42
		for j in 7:
			var f := j / 6.0
			pts.append(c + Vector2(x0 + sin(f * 5.0 + q) * rad * 0.22 + x0 * f * 0.6, rad * 0.25 + f * rad * 1.5))
		Ink.stroke(ci, pts, col, maxf(1.5, 3.5 * s), 60 + q, 1.0 * s)
	for j in 2:
		var e := c + Vector2((j - 0.5) * rad * 0.7, -rad * 0.75)
		var d := rad * 0.14
		ci.draw_line(e - Vector2(d, d), e + Vector2(d, d), col, maxf(1.5, 3.0 * s), true)
		ci.draw_line(e + Vector2(-d, d), e + Vector2(d, -d), col, maxf(1.5, 3.0 * s), true)
	if not ghost: # crossed out: beaten
		ci.draw_line(c + Vector2(-rad * 1.6, -rad * 1.8), c + Vector2(rad * 1.6, rad * 1.9), Color(Ink.HIT, col.a * 0.7), maxf(2.0, 5.0 * s), true)


## Grey ink soaking through from the other side: blots blooming, `f` = 0 none .. 1 all spread,
## each with drips running down.
func _draw_soak(r: Rect2, f: float) -> void:
	if f <= 0.0:
		return
	var s := r.size.y / 1280.0
	for i in 7:
		var start := i * 0.08
		var g := clampf((f - start) / 0.45, 0.0, 1.0)
		if g <= 0.0:
			continue
		g = 1.0 - pow(1.0 - g, 3.0)
		var c := r.position + Vector2((0.12 + 0.76 * Ink.rand01(1700, i)) * r.size.x, (0.1 + 0.62 * Ink.rand01(1701, i)) * r.size.y)
		var rad := lerpf(80.0, 200.0, Ink.rand01(1702, i)) * s * g
		var blot := PackedVector2Array()
		var core := PackedVector2Array()
		var halo := PackedVector2Array()
		for q in 28:
			var a := TAU * q / 28.0
			var wob := 1.0 + 0.22 * sin(a * 3.0 + i) + 0.1 * sin(a * 7.0 + _t * 0.8 + i) + 0.08 * Ink.rand_signed(1703 + i, q)
			var v := Vector2(cos(a), sin(a) * 0.85) * rad * wob
			blot.append(c + v)
			core.append(c + v * 0.55 + Vector2(rad * 0.08, rad * 0.05))
			halo.append(c + v * 1.18)
		draw_colored_polygon(halo, Color(SOAK, 0.07))
		draw_colored_polygon(blot, Color(SOAK, 0.2 + 0.06 * Ink.rand01(1704, i)))
		draw_colored_polygon(core, Color(SOAK, 0.12))
		Ink.stroke(self, blot, Color(SOAK, 0.25), maxf(1.0, 2.0 * s), 1710 + i, 1.5) # the wet rim
		# A drip or two running down from the bottom of the blot.
		for q in 1 + i % 2:
			var x := c.x + (Ink.rand01(1705 + i, q) - 0.5) * rad
			var len := r.size.y * 0.14 * clampf((g - 0.55) * 2.2, 0.0, 1.0) * (0.5 + 0.7 * Ink.rand01(1706 + i, q))
			if len > 1.0:
				var y0 := c.y + rad * 0.6
				draw_line(Vector2(x, y0), Vector2(x, y0 + len), Color(SOAK, 0.3), maxf(2.0, 6.0 * s), true)
				Ink.disc(self, Vector2(x, y0 + len), maxf(2.5, 6.0 * s), Color(SOAK, 0.35))


## The endless loop drawing itself on The Last Page as you come back to it.
func _draw_loop(r: Rect2, f: float) -> void:
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.26)
	var rx := r.size.x * 0.22
	var pts := PackedVector2Array()
	for q in 49:
		var a := TAU * q / 48.0
		pts.append(c + Vector2(sin(a) * rx, sin(a) * cos(a) * rx * 0.7))
	Ink.stroke(self, pts, Color(Ink.DARK_INK, 0.85), 6.0, 902, 0.6, f)
	var head := f * TAU
	var pen := c + Vector2(sin(head) * rx, sin(head) * cos(head) * rx * 0.7)
	Ink.glow_dot(self, pen, 40.0, Color("ffd84a"), 0.7)
	Ink.disc(self, pen, 7.0, Ink.DARK_INK)


## The Doodle tumbling in, landing, looking round.
func _pose_doodle() -> void:
	if _doodle == null:
		return
	_doodle.visible = _begun("fall") and not _finished
	if not _doodle.visible:
		return
	var floor_y := size.y * 0.7
	var hh := 38.0 * _doodle.scale.y # feet to the middle of the body
	var f := part("fall")
	var rot := (1.0 - f) * TAU * 1.25
	var mid := Vector2(size.x * 0.5, lerpf(-160.0, floor_y - hh, f * f))
	_doodle.rotation = rot
	_doodle.position = mid - Vector2(0, -hh).rotated(rot)
	_doodle.move_speed = 0.0
	_doodle.gait = StickFigure.Gait.WALK
	var land := float(TIMES[mode]["look"][0])
	_doodle.hit_flash = clampf(1.0 - (_t - land) * 5.0, 0.0, 1.0) * 0.6 if _t >= land else 0.0
	var look := part("look")
	_doodle.facing = 1.0 if look <= 0.0 or look >= 1.0 or fmod(look, 0.5) < 0.25 else -1.0
	var stamp_at := float(TIMES[mode]["stamp"][1])
	_doodle.cheer = clampf(1.0 - (_t - stamp_at) * 2.0, 0.0, 1.0) if _t >= stamp_at else 0.0


## Over the Doodle: speed lines, the dust puff, "?!", and the big red "2" stamp.
func _draw_top() -> void:
	var view := _view()
	if _doodle != null and _doodle.visible:
		var land := float(TIMES[mode]["look"][0])
		var feet := Vector2(view.size.x * 0.5, view.size.y * 0.7)
		if _t < land:
			ComicArt.speed_lines(_top, _doodle.position + Vector2(0, -120), Vector2.DOWN, 140.0, 50.0, _t, Color(Ink.DARK_INK, 0.6))
		StripScene.puff(_top, feet, 90.0, clampf((_t - land) / 0.7, 0.0, 1.0), 7)
		var head := _doodle.position + _doodle._head * _doodle.scale
		ComicArt.bubble(_top, head + Vector2(-60, -130), "?!", 48, head + Vector2(-10, -40), ComicArt.pop(_t, land + 0.2) * (1.0 - part("stamp")))
	if has_part("stamp") and _begun("stamp"):
		_draw_stamp(Vector2(view.size.x * 0.5, view.size.y * 0.33), part("stamp"))


func _draw_stamp(c: Vector2, p: float) -> void:
	var sc := lerpf(2.8, 1.0, p * p)
	_top.draw_set_transform(c, -0.12, Vector2.ONE * sc)
	var col := Color(STAMP_RED, STAMP_RED.a * clampf(p * 1.5, 0.0, 1.0))
	if p < 1.0: # the stamp's shadow coming down
		Ink.disc(_top, Vector2(10, 14), 150.0, Color(0, 0, 0, 0.18 * p))
	Ink.circle(_top, Vector2.ZERO, 150.0, col, 10.0, 81, 4.0)
	Ink.circle(_top, Vector2.ZERO, 128.0, col, 4.0, 82, 3.0)
	Ink.text(_top, Vector2(0, 76), "2", 230, col)
	_top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if p >= 1.0:
		var after := clampf((_t - float(TIMES[mode]["stamp"][1])) / 0.5, 0.0, 1.0)
		for q in 12: # ink flecks flung out by the hit
			var d := Vector2.from_angle(TAU * q / 12.0 + Ink.rand_signed(83, q) * 0.3)
			Ink.disc(_top, c + d * (170.0 + 70.0 * after * Ink.rand01(84, q)), 5.0 + 6.0 * Ink.rand01(85, q), col)
		if after < 1.0:
			ComicArt.focus_lines(_top, c, 260.0, 180.0, _t, Color(Ink.DARK_INK, 0.5 * (1.0 - after)))
