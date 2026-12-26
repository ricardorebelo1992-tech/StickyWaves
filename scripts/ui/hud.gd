class_name Hud
extends Control
## Top of the page: the current Line, shavings, the Doodle's HP and announcements.
## Counts are little pictures with a number (a Scribble head, a shaving, an Ink drop, a
## notebook with the Edition); common announcements are picture cards (AnnouncePic).

const HEIGHT := 150.0

var _enemies_left := 0
var _announcement := ""
var _announce_time := 0.0
var _queue: Array[Dictionary] = [] ## {text, pic} waiting their turn.
var _pic: AnnouncePic ## The picture announcement showing (null when it's text).
## Set by GameUI: a bottom tab's name -> its centre on screen, or Vector2.INF.
var tab_center := func(_tab: String) -> Vector2: return Vector2.INF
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
		_show({"text": GameState.welcome_message, "pic": {}})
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
	var item := {"text": text, "pic": GameState.announce_pic.duplicate()}
	if _announce_time > 0.6:
		_queue.append(item)
		_announce_time = minf(_announce_time, 1.4)
		if is_instance_valid(_pic):
			_pic.left = minf(_pic.left, _announce_time)
	else:
		_show(item)


## Shows one announcement: as a picture card if it has one, else as a line of text.
func _show(item: Dictionary) -> void:
	var pic: Dictionary = item["pic"]
	# Words only for what has no picture; the "(see the Field Guide)" asides go (the badge says it).
	_announcement = String(item["text"]).replace(" (see the Field Guide)", "").replace(" (see the Margin)", "")
	_pic = null
	_announce_time = 2.2
	queue_redraw()
	if AnnouncePic.handles(pic):
		_announce_time = AnnouncePic.duration(pic)
		_pic = AnnouncePic.new(pic, Vector2(size.x * 0.5, HEIGHT + 135))
		_pic.left = _announce_time
		var tab := String(AnnouncePic.TABS.get(String(pic["kind"]), ""))
		var to: Vector2 = tab_center.call(tab) if tab != "" else Vector2.INF
		if to != Vector2.INF:
			_pic.target = get_global_transform().affine_inverse() * to
		add_child(_pic)


## A count in a few characters: 950 -> "950", 12345 -> "12.3K", 223512528 -> "223.5M".
static func compact(v: float) -> String:
	var a := absf(v)
	if a < 10000.0:
		return str(int(v))
	for unit: Array in [[1e15, "Q"], [1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]:
		if a >= float(unit[0]) * 0.99995:
			var txt := String.num(v / float(unit[0]), 1)
			if txt.ends_with(".0"):
				txt = txt.substr(0, txt.length() - 2)
			return txt + String(unit[1])
	return str(int(v))


var _boil := 0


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
	var fading := false
	if _announce_time > 0.0:
		_announce_time -= delta
		if _announce_time <= 0.6 and not _queue.is_empty():
			_show(_queue.pop_front())
		# Only a text announcement's fade (its last half second) needs every frame: a picture
		# draws itself, and the text sits still until then.
		fading = _announce_time < 0.5 and not is_instance_valid(_pic)
	if fading:
		queue_redraw()
	elif OnScreen.boil_step() != _boil:
		_boil = OnScreen.boil_step()
		queue_redraw() # keep the hand-drawn lines boiling (Ink.BOIL_FPS, whatever the frame rate)


func _draw() -> void:
	var w := size.x
	var s := Ink.boil_seed(_seed)
	var ink := Ink.PLAYER
	var font := Ink.FONT

	# Where you are, written on the page like a heading: "Book 2 · Page 4", then the Book's
	# 10 pages as little boxes (ticked, circled for this one, a boss face on the last).
	var book_n := Daily.book() if Daily.active else GameState.book_of(GameState.line)
	draw_string(font, Vector2(84, 58), "Book %d · " % book_n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(ink, 0.7))
	var bw := font.get_string_size("Book %d · " % book_n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2(84 + bw, 60), "Page %d" % GameState.page_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, ink)
	Ink.stroke(self, PackedVector2Array([Vector2(82, 70), Vector2(84 + bw + font.get_string_size("Page %d" % GameState.page_of(GameState.line), HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 4, 68)]), Color(ink, 0.7), 2.0, s, 1.5)
	# Scribbles still to beat: a little Scribble head and the number, then the Book's pages.
	_draw_scribble_head(Vector2(96, 90), s)
	var left_text := str(_enemies_left)
	draw_string(font, Vector2(114, 101), left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
	_draw_page_boxes(Vector2(114 + font.get_string_size(left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 16, 83), s)

	# Shavings, top right: a shaving and a short number on a highlighter stripe.
	var shav := compact(GameState.shavings)
	var sw := font.get_string_size(shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_rect(Rect2(w - sw - 72, 28, sw + 56, 38), Ink.HIGHLIGHT)
	Pics.shaving(self, Vector2(w - sw - 50, 47), 30, -PI * 0.5, s + 20, ink)
	draw_string(font, Vector2(w - sw - 26, 59), shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, ink)
	# Under it: the Edition as a little notebook with "3rd" on it, and the Ink as a drop.
	var ed := GameState.edition_name(Sketchbook.pages).get_slice(" ", 0)
	var ew := font.get_string_size(ed, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var book := Rect2(Vector2(w - ew - 46, 78), Vector2(ew + 20, 28))
	_draw_notebook(book, ed, s)
	var ink_text := compact(Sketchbook.ink)
	var iw := font.get_string_size(ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var ix := book.position.x - iw - 18
	draw_string(font, Vector2(ix, 102), ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
	Pics.ink_drop(self, Vector2(ix - 14, 91), 26, s + 30)

	_draw_hp_bar(w, s)
	if _event != "" or GameState.path != "":
		_draw_event_tag(w, s)

	# Announcement under the HUD, fading out (pictures draw themselves).
	if _announce_time > 0.0 and not is_instance_valid(_pic):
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


## A tiny red Scribble, arms out (how many are left on this page): `c` is its middle.
func _draw_scribble_head(c: Vector2, s: int) -> void:
	var red := Ink.HIT
	Ink.scribble_fill(self, c + Vector2(0, -8), 5.5, red, 1.6, s + 60)
	Ink.stroke(self, PackedVector2Array([c + Vector2(0, -3), c + Vector2(0, 6)]), red, 2.4, s + 61, 0.3)
	Ink.stroke(self, PackedVector2Array([c + Vector2(-7, 4), c + Vector2(0, -1), c + Vector2(7, 2)]), red, 2.2, s + 62, 0.3)
	Ink.stroke(self, PackedVector2Array([c + Vector2(-5, 14), c + Vector2(0, 6), c + Vector2(5, 14)]), red, 2.2, s + 63, 0.3)


## A little spiral notebook with the Edition written on its cover ("3rd").
func _draw_notebook(r: Rect2, text: String, s: int) -> void:
	draw_rect(r, Color("cfe3ff"))
	Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y), r.position]), Ink.DARK_INK, 1.8, s + 130, 0.6)
	for i in 4:
		Ink.circle(self, Vector2(r.position.x, r.position.y + 5 + i * 6), 2.2, Ink.DARK_INK, 1.2, s + 131 + i, 0.2)
	draw_string(Ink.FONT, r.position + Vector2(10, 21), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ink.DARK_INK)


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
		if Daily.active:
			last = (i + 1) % Daily.boss_every() == 0 # a giant Daily Page has a boss every 5 pages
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
	if String(GameState.world().get("hp_bar", "")) == "battery":
		_draw_battery_bar(Rect2(bar.position, bar.size - Vector2(12, 0)))
		return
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
	# The HP as a small number tucked inside the bar.
	draw_string(Ink.FONT, bar.position + Vector2(8, 16), "%s/%s" % [compact(ceili(GameState.hp)), compact(int(GameState.max_hp))],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Ink.HIT.darkened(0.3) if low else ink, 0.8))


## The phone's HP bar: a battery. Green when full, yellow below half, red and blinking below a
## quarter; lost charge drains away as a pale slice, and a lightning bolt shows while it heals.
func _draw_battery_bar(bar: Rect2) -> void:
	var ink := Ink.PLAYER
	var low := _fill < 0.25 and GameState.hp > 0.0
	var level := Color("4cbf6b") if _fill >= 0.5 else (Color("f2b632") if _fill >= 0.25 else Ink.HIT)
	var inner := bar.grow(-3.0)
	draw_rect(bar, Color(1, 1, 1, 0.55))
	for c in _chunks:
		# Lost charge: a pale slice that drains away to the left.
		var k := clampf(float(c["age"]) / (SCRIBBLE_TIME + RUB_TIME), 0.0, 1.0)
		var x0 := inner.position.x + inner.size.x * float(c["lo"])
		var x1 := lerpf(inner.position.x + inner.size.x * float(c["hi"]), x0, k)
		if x1 > x0 + 0.5:
			draw_rect(Rect2(Vector2(x0, inner.position.y), Vector2(x1 - x0, inner.size.y)), Color(level, 0.3 * (1.0 - k * 0.5)))
	var alpha := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 130.0) if low else 0.9
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _fill, inner.size.y)), Color(level, alpha))
	# Cell lines, like the segments on a battery icon.
	for i in range(1, 10):
		var x := inner.position.x + inner.size.x * i / 10.0
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(1, 1, 1, 0.35), 1.0)
	var round := bar.size.y * 0.35
	var outline := PackedVector2Array()
	var corners := [bar.end - Vector2(round, round), Vector2(bar.position.x + round, bar.end.y - round),
		bar.position + Vector2(round, round), Vector2(bar.end.x - round, bar.position.y + round)]
	for k in 4:
		for q in 5:
			outline.append(corners[k] + Vector2.from_angle(k * PI * 0.5 + q * PI / 8.0) * round)
	outline.append(outline[0])
	Ink.line(self, outline, Ink.HIT if low else ink, 2.4)
	# The terminal cap on the right.
	draw_rect(Rect2(Vector2(bar.end.x + 1, bar.position.y + bar.size.y * 0.28), Vector2(7, bar.size.y * 0.44)), Ink.HIT if low else ink)
	var pct := "%d%%" % ceili(_fill * 100.0)
	var text := "%s/%s" % [compact(ceili(GameState.hp)), compact(int(GameState.max_hp))]
	draw_string(Ink.FONT, bar.position + Vector2(8, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ink, 0.8))
	var pw := Ink.FONT.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(Ink.FONT, Vector2(bar.end.x - pw - 10, bar.position.y + 16), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ink, 0.8))
	if _fill < clampf(GameState.hp / maxf(1.0, GameState.max_hp), 0.0, 1.0) - 0.001:
		# Charging: a little lightning bolt by the percentage.
		var c := Vector2(bar.end.x - pw - 26, bar.get_center().y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(3, -10), c + Vector2(-5, 2), c + Vector2(0, 2), c + Vector2(-3, 10),
			c + Vector2(5, -2), c + Vector2(0, -2)]), Color("f2b632"))
