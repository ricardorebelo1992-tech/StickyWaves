class_name Hud
extends Control
## Top of the page: the current Line, shavings, the Doodle's HP and announcements.

const HEIGHT := 150.0

var _enemies_left := 0
var _announcement := ""
var _announce_time := 0.0
var _queue: Array[String] = []
var _seed := 0
var _event_id := ""
var _event := "" ## This page's event name ("Ink Rain"), shown as a tag under the HP bar.

# HP bar animation. Lost HP is first scribbled out in pencil, then a little eraser rubs it
# away; healing is drawn back in by the pen; low HP makes the box wobble red.
const SCRIBBLE_TIME := 0.15
const RUB_TIME := 0.4
var _last_hp := -1.0
var _last_max := -1.0
var _fill := 1.0 ## The red part as drawn (catches up when healing).
var _chunks: Array[Dictionary] = [] ## {hi, lo, age}: lost slices of the bar, as fractions.
var _crumbs: Array[Dictionary] = [] ## {pos, vel, life}: eraser crumbs flicked off the bar.
var _bar_shake := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed = randi() % 1000
	for sig: Signal in [GameState.line_changed, GameState.shavings_changed]:
		sig.connect(func(_a = null, _b = null) -> void: queue_redraw())
	GameState.hp_changed.connect(_on_hp_changed)
	Sketchbook.ink_changed.connect(func(_i: int) -> void: queue_redraw())
	GameState.announced.connect(_on_announced)
	GameState.path_changed.connect(func(_id: String) -> void: queue_redraw())
	if GameState.welcome_message != "":
		_show(GameState.welcome_message)
		GameState.welcome_message = ""


func _on_hp_changed(hp: float, max_hp: float) -> void:
	var frac := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if _last_hp < 0.0 or not is_equal_approx(max_hp, _last_max):
		# First time, or the max changed (upgrades, a new page): no animation.
		_fill = frac
		_chunks.clear()
	elif hp < _last_hp - 0.01:
		var hi := clampf(_last_hp / max_hp, 0.0, 1.0)
		_fill = minf(_fill, frac)
		# Lots of small hits in a row join the chunk that's still being scribbled.
		if not _chunks.is_empty() and _chunks[-1]["age"] < SCRIBBLE_TIME and is_equal_approx(float(_chunks[-1]["lo"]), hi):
			_chunks[-1]["lo"] = frac
		else:
			_chunks.append({"hi": hi, "lo": frac, "age": 0.0})
			if _chunks.size() > 10:
				_chunks.pop_front()
		if hi - frac > 0.15:
			_bar_shake = 1.0 # A big hit jolts the bar and flicks crumbs off it.
			for i in 6:
				_crumbs.append({"pos": Vector2(lerpf(frac, hi, randf()), 0.5), "vel": Vector2(randf_range(-60, 60), randf_range(-120, -40)), "life": 0.7})
	_last_hp = hp
	_last_max = max_hp
	queue_redraw()


func set_enemies_left(count: int) -> void:
	_enemies_left = count
	queue_redraw()


## Announcements queue up so a drop message doesn't hide a "Line cleared" one.
func _on_announced(text: String) -> void:
	if _announce_time > 0.6:
		_queue.append(text)
		_announce_time = minf(_announce_time, 1.4)
	else:
		_show(text)


func _show(text: String) -> void:
	_announcement = text
	_announce_time = 2.2


func _process(delta: float) -> void:
	var target := clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0)
	var animating := not _chunks.is_empty() or not _crumbs.is_empty() or _bar_shake > 0.0 or _fill < target - 0.001
	if _fill < target:
		_fill = minf(target, _fill + delta * 0.9) # The pen draws the healed part back in.
	elif _fill > target:
		_fill = target
	for c in _chunks:
		c["age"] = float(c["age"]) + delta
	_chunks = _chunks.filter(func(c: Dictionary) -> bool: return float(c["age"]) < SCRIBBLE_TIME + RUB_TIME)
	for c in _crumbs:
		c["vel"] = Vector2(c["vel"]) + Vector2(0, 500) * delta
		c["pos"] = Vector2(c["pos"]) + Vector2(c["vel"]) * delta * Vector2(0.002, 0.04)
		c["life"] = float(c["life"]) - delta
	_crumbs = _crumbs.filter(func(c: Dictionary) -> bool: return float(c["life"]) > 0.0)
	_bar_shake = maxf(0.0, _bar_shake - delta * 4.0)
	if animating or target < 0.25:
		queue_redraw()
	if _announce_time > 0.0:
		_announce_time -= delta
		if _announce_time <= 0.6 and not _queue.is_empty():
			_show(_queue.pop_front())
		queue_redraw()
	elif Engine.get_frames_drawn() % 8 == 0:
		queue_redraw() # keep the hand-drawn lines boiling


func _draw() -> void:
	var w := size.x
	var s := Ink.boil_seed(_seed)
	var ink := Ink.PLAYER
	var font := Ink.FONT

	# Where you are, written on the page like a heading: "Book 2 · Page 4", then the Book's
	# 10 pages as little boxes (ticked, circled for this one, a boss face on the last).
	draw_string(font, Vector2(84, 58), "Book %d · " % GameState.book_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(ink, 0.7))
	var bw := font.get_string_size("Book %d · " % GameState.book_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2(84 + bw, 60), "Page %d" % GameState.page_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, ink)
	Ink.stroke(self, PackedVector2Array([Vector2(82, 70), Vector2(84 + bw + font.get_string_size("Page %d" % GameState.page_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 4, 68)]), Color(ink, 0.7), 2.0, s, 1.5)
	var left_text := "Scribbles left: %d" % _enemies_left
	draw_string(font, Vector2(86, 100), left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.65))
	_draw_page_boxes(Vector2(86 + font.get_string_size(left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 18, 83), s)

	# Shavings, top right.
	var shav := "%d shavings" % GameState.shavings
	var sw := font.get_string_size(shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_rect(Rect2(w - sw - 34, 30, sw + 16, 34), Ink.HIGHLIGHT)
	draw_string(font, Vector2(w - sw - 26, 58), shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)
	var ink_text := "%d Ink  ·  %s" % [Sketchbook.ink, GameState.edition_name(Sketchbook.pages)]
	var iw := font.get_string_size(ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(w - iw - 26, 98), ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.75))

	_draw_hp_bar(w, s)
	if _event != "" or GameState.path != "":
		_draw_event_tag(w, s)

	# Announcement under the HUD, fading out.
	if _announce_time > 0.0:
		var a := clampf(_announce_time / 0.5, 0.0, 1.0)
		# In the dark of Lights Out, announcements are written in light ink.
		var col := Color("f4f1e6") if _event_id == "lights_out" else ink
		Ink.text(self, Vector2(w * 0.5, HEIGHT + 60), _announcement, 36 if _announcement.length() > 28 else 40, Color(col, a))


func set_page_event(id: String) -> void:
	_event_id = id
	_event = "" if id == "" else String(Balance.section("page_events").get("events", {}).get(id, {}).get("name", id))
	queue_redraw()


## 3.0 -> "3", 2.5 -> "2.5".
static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else String.num(v, 2)


## A little orange tag hanging under the HP bar: the page's event, and its bonus.
func _draw_event_tag(w: float, s: int) -> void:
	var font := Ink.FONT
	var mult := float(Balance.section("page_events").get("reward_mult", 1.5))
	var parts: Array[String] = []
	if GameState.path != "":
		parts.append(String(GameState.path_def(GameState.path).get("name", "")))
		mult = GameState.path_value("reward_mult", 1.0)
		if GameState.path_value("kill_mult", 1.0) > 1.0:
			parts.append("×%s per Scribble" % _num(GameState.path_value("kill_mult", 1.0)))
			mult = 1.0
	if _event != "":
		parts.append(_event)
	if mult > 1.0:
		parts.append("×%s shavings" % _num(mult))
	var text := "  ·  ".join(parts)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var r := Rect2(Vector2(w - tw - 48, 140), Vector2(tw + 22, 30))
	draw_rect(r, Color("f6a85a", 0.85))
	Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y), r.position]), Color(Ink.PLAYER, 0.7), 1.6, s + 150, 0.8)
	draw_string(font, r.position + Vector2(11, 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ink.DARK_INK)


## The Book's 10 pages as tiny boxes: done ones ticked, this one circled, the last one the boss.
func _draw_page_boxes(origin: Vector2, s: int) -> void:
	var ink := Ink.PLAYER
	var here := GameState.page_of(GameState.line)
	const BOX := 13.0
	const GAP := 5.0
	for i in GameState.PAGES_PER_BOOK:
		var p := origin + Vector2(i * (BOX + GAP), 0)
		var r := Rect2(p, Vector2(BOX, BOX))
		var col := Color(ink, 0.75 if i + 1 <= here else 0.35)
		var last := i + 1 == GameState.PAGES_PER_BOOK
		if last:
			# The boss page: a little angry face instead of a box.
			var c := r.get_center()
			Ink.circle(self, c, BOX * 0.62, Color(Ink.HIT, 0.85), 1.6, s + 70 + i, 0.6)
			draw_line(c + Vector2(-3.5, -2.5), c + Vector2(-1, -1), Color(Ink.HIT, 0.85), 1.4)
			draw_line(c + Vector2(3.5, -2.5), c + Vector2(1, -1), Color(Ink.HIT, 0.85), 1.4)
			draw_line(c + Vector2(-2.5, 3), c + Vector2(2.5, 3), Color(Ink.HIT, 0.85), 1.4)
		else:
			Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
				Vector2(r.position.x, r.end.y), r.position]), col, 1.4, s + 70 + i, 0.5)
		if i + 1 < here:
			Ink.stroke(self, PackedVector2Array([p + Vector2(2, 6), p + Vector2(5, 9), p + Vector2(11, 1)]), ink, 1.8, s + 90 + i, 0.4)
		elif i + 1 == here:
			Ink.circle(self, r.get_center(), BOX * 0.95, Color(Ink.HIT, 0.9), 1.8, s + 110, 1.0)


## HP bar: red highlighter inside a wobbly ink box. Lost slices are scribbled over, then
## rubbed out by a little eraser; the box wobbles red when HP is low.
func _draw_hp_bar(w: float, s: int) -> void:
	var ink := Ink.PLAYER
	var shake := Vector2(randf_range(-4, 4), randf_range(-2, 2)) * _bar_shake
	var bar := Rect2(Vector2(84, 114) + shake, Vector2(w - 84 - 26, 22))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _fill, bar.size.y)), Color(Ink.HIT, 0.55))
	for c in _chunks:
		var hi := float(c["hi"])
		var lo := float(c["lo"])
		var age := float(c["age"])
		var x0 := bar.position.x + bar.size.x * lo
		var x1 := bar.position.x + bar.size.x * hi
		# How much of the slice the eraser has rubbed out, from its right end leftward.
		var rub := clampf((age - SCRIBBLE_TIME) / RUB_TIME, 0.0, 1.0)
		var right := lerpf(x1, x0, rub)
		if right <= x0 + 0.5:
			continue
		draw_rect(Rect2(Vector2(x0, bar.position.y), Vector2(right - x0, bar.size.y)), Color(Ink.HIT, 0.3))
		# The pencil scribble across it, drawn in quickly.
		var draw_in := clampf(age / SCRIBBLE_TIME, 0.0, 1.0)
		var zig := PackedVector2Array()
		var steps := maxi(3, int((x1 - x0) / 6.0))
		for i in steps + 1:
			var x := lerpf(x0, x1, float(i) / steps)
			if x > right:
				break
			zig.append(Vector2(x, bar.position.y + (3.0 if i % 2 == 0 else bar.size.y - 3.0)))
		if zig.size() >= 2:
			Ink.stroke(self, Ink.trim(zig, draw_in), Color(Ink.PENCIL.darkened(0.3), 0.9), 1.8, s + 40, 0.6)
		if rub > 0.0 and rub < 1.0:
			# The little eraser, held at an angle, rubbing back and forth.
			var ex := right + sin(age * 60.0) * 3.0
			var ep := Vector2(ex + 8, bar.position.y + 2)
			draw_set_transform(ep, -0.5, Vector2.ONE)
			draw_rect(Rect2(Vector2(-7, -16), Vector2(14, 12)), Color("6d9fe0"))
			draw_rect(Rect2(Vector2(-7, -4), Vector2(14, 10)), Color("f4a6b8"))
			draw_rect(Rect2(Vector2(-7, -16), Vector2(14, 22)), ink, false, 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for c in _crumbs:
		var p := Vector2(c["pos"])
		var cp := Vector2(bar.position.x + bar.size.x * p.x, bar.position.y + bar.size.y * p.y)
		Ink.disc(self, cp, 2.0, Color("f4a6b8", clampf(float(c["life"]) / 0.3, 0.0, 1.0)))
	var low := _fill < 0.25 and GameState.hp > 0.0
	var box := PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end,
		Vector2(bar.position.x, bar.end.y), bar.position])
	if low:
		# Low HP: the box is redrawn every frame in red pencil, shaking a little.
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 130.0)
		Ink.stroke(self, box, Ink.HIT.lerp(ink, 0.3 * pulse), 2.6 + pulse, Ink.boil_seed(_seed + Engine.get_frames_drawn()), 2.4)
	else:
		Ink.stroke(self, box, ink, 2.2, s + 3, 1.2)
	draw_string(Ink.FONT, bar.position + Vector2(8, 18), "%d / %d" % [ceili(GameState.hp), int(GameState.max_hp)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ink.HIT.darkened(0.3) if low else ink)
