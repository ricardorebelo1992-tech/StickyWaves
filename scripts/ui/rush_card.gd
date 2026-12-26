class_name RushCard
extends DailyCard
## The Boss Rush's card, two ways, all pictures (same card, buttons and taps as the DailyCard):
##   intro  - a dark band with the skull-and-crown medal; every Book's boss in order, each on a
##            little sheet of its own paper (ticked if beaten in your best run); a stopwatch with
##            the best full clear; the Ink drop for a new best; the Crown Ring (padlocked until
##            the first full clear); a big green Play button.
##   result - the stopwatch with the run's time and a skull with bosses beaten; the same row of
##            bosses, the beaten ones crossed out one after another in red pen, the one that
##            erased you ringed, the rest faded; a crown on a new best, the Ink drop falling in,
##            the Crown Ring popping out on the first full clear; then again or done.

const BAND_COL := Color("3b3048")
const CELL := Vector2(132, 112)
const GAP := Vector2(12, 12)
const COLS := 4
const TAB_R := 13.0 ## A sheet's Book number tab.

var _bosses: Array[Enemy] = []
var _sheets: Array[Control] = []
var _marks: Control


func open_intro() -> void:
	if Daily.active:
		return
	_open("intro")
	_build_portraits()
	Audio.play("panel_open")


func open_result(r: Dictionary) -> void:
	result = r
	_open("result")
	_build_portraits()
	Audio.play("stamp" if bool(r.get("new_best", false)) else "panel_open")


func close() -> void:
	super.close()
	_clear_portraits()


func _clear_portraits() -> void:
	for sheet in _sheets:
		sheet.queue_free()
	_sheets.clear()
	_bosses.clear()
	if _marks:
		_marks.queue_free()
		_marks = null


## Every boss as a portrait standing on a sheet of its own paper (the same figures the fight
## draws); each sheet clips its paper's decorations and its boss.
func _build_portraits() -> void:
	_clear_portraits()
	var order := BossRush.order()
	for i in order.size():
		var sheet := Control.new()
		sheet.clip_contents = true
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.visible = false
		var world: Dictionary = Balance.data["worlds"][int(order[i]["world"])]
		sheet.draw.connect(_draw_sheet.bind(sheet, BookTheme.get_theme(String(world.get("theme", "notebook")))))
		if mode == "result" and i > int(result.get("beaten", 0)):
			sheet.modulate = Color(1, 1, 1, 0.35) # never reached
		add_child(sheet)
		_sheets.append(sheet)
		var e := Enemy.new()
		e.setup(String(order[i]["boss"]), 1)
		e.portrait = true
		e.move_speed = 0.0
		sheet.add_child(e)
		_bosses.append(e)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_layout()


func _layout() -> void:
	for i in _sheets.size():
		var t := tile(i)
		_sheets[i].position = t.position
		_sheets[i].size = t.size
		var e := _bosses[i]
		e.scale = Vector2.ONE * clampf(minf(t.size.y * 0.66, t.size.x * 0.7) / maxf(e.height, 1.0), 0.06, 1.0)
		e.position = Vector2(t.size.x * 0.5 + 8.0, t.size.y - 10.0)


## Boss `i`'s little sheet.
func tile(i: int) -> Rect2:
	var r := card_rect()
	var w := COLS * CELL.x + (COLS - 1) * GAP.x
	var top := r.position.y + BAND + (26.0 if mode == "intro" else 150.0)
	var col := i % COLS
	var row := floori(i / float(COLS))
	return Rect2(Vector2(r.get_center().x - w * 0.5 + col * (CELL.x + GAP.x), top + row * (CELL.y + GAP.y)), CELL)


func _process(delta: float) -> void:
	super._process(delta)
	if not visible:
		return
	var shown := _t >= 0.25
	for sheet in _sheets:
		sheet.visible = shown
	if _marks:
		_marks.queue_redraw()
	if mode == "result":
		var crossed := _crossed(_t)
		if crossed > _crossed(_t - delta):
			Audio.play("tap")
		if bool(result.get("crown", false)) and _t >= 2.0 and _t - delta < 2.0:
			Audio.play("crown_win", 0.0) # The Crown Ring pops out.


## How many of the beaten bosses have been crossed out on the result card by time `t`.
func _crossed(t: float) -> int:
	return clampi(floori((t - 0.5) / 0.12) + 1, 0, int(result.get("beaten", 0))) if t >= 0.5 else 0


func _draw() -> void:
	var a := clampf(_t / 0.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(200.0), Color(0, 0, 0, 0.55 * a)) # also over a phone notch
	var r := card_rect()
	var pop := ComicArt.pop(_t, 0.0, 0.25)
	draw_set_transform(r.get_center(), 0.0, Vector2.ONE * lerpf(0.85, 1.0, pop))
	var lr := Rect2(-r.size * 0.5, r.size)
	var seed_v := Ink.boil_seed(19)
	draw_rect(Rect2(lr.position + Vector2(6, 8), lr.size), Color(0, 0, 0, 0.2))
	draw_rect(lr, Pics.CREAM)
	draw_rect(Rect2(lr.position, Vector2(lr.size.x, BAND)), BAND_COL)
	Ink.stroke(self, PackedVector2Array([lr.position, Vector2(lr.end.x, lr.position.y), lr.end, Vector2(lr.position.x, lr.end.y), lr.position]),
		Ink.DARK_INK, 3.0, seed_v, 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	medal(self, Vector2(r.get_center().x, r.position.y + BAND * 0.56), 52.0, _t, seed_v + 1)
	if pop < 1.0:
		return
	for i in _sheets.size():
		var t := tile(i)
		draw_rect(Rect2(t.position + Vector2(3, 4), t.size), Color(0, 0, 0, 0.15))
	if mode == "intro":
		_draw_rush_intro(r)
	else:
		_draw_rush_result(r)


## A boss's sheet: its Book's paper (clipped to the sheet) and a pencil edge.
func _draw_sheet(sheet: Control, theme: Dictionary) -> void:
	var t := Rect2(Vector2.ZERO, sheet.size)
	sheet.draw_rect(t, BookTheme.color(theme, "base", Pics.CREAM))
	BookTheme.draw_page(sheet, t, theme, 0.5)


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])


## Over the portraits: ticks (intro: beaten in the best run) or red crosses and a ring (result).
func _draw_marks() -> void:
	if ComicArt.pop(_t, 0.0, 0.25) < 1.0:
		return
	var ci := _marks
	if mode == "intro":
		for i in mini(BossRush.furthest, _bosses.size()):
			var t := tile(i)
			Pics.tick_stamp(ci, Vector2(t.end.x - 18, t.position.y + 18), 13.0, 340 + i)
		_draw_tabs(ci)
		return
	var crossed := _crossed(_t)
	for i in crossed:
		var t := tile(i).grow(-14.0)
		var k := clampf((_t - 0.5 - i * 0.12) / 0.1, 0.0, 1.0)
		Ink.stroke(ci, PackedVector2Array([t.position, t.end]), Ink.HIT, 5.0, 360 + i, 1.5, k)
		Ink.stroke(ci, PackedVector2Array([Vector2(t.end.x, t.position.y), Vector2(t.position.x, t.end.y)]), Ink.HIT, 5.0, 380 + i, 1.5, k)
	var lost := int(result.get("beaten", 0))
	if not bool(result.get("cleared", false)) and lost < _bosses.size() and crossed >= lost:
		var t := tile(lost)
		var k := clampf((_t - 0.6 - lost * 0.12) / 0.3, 0.0, 1.0)
		Ink.line(ci, Ink.trim(lost_loop(t), k), Ink.HIT, 4.0)
	_draw_tabs(ci)


## The red loop round the boss on sheet `t` that erased you: round the figure (right of the
## sheet's centre), clear of the Book number tab in its top-left corner.
static func lost_loop(t: Rect2) -> PackedVector2Array:
	return Ink.loop_points(t.get_center() + Vector2(10, 6), Vector2(t.size.x * 0.36, t.size.y * 0.4), 399, 2.5, 1.12)


## Where sheet `t`'s Book number tab sits (radius TAB_R).
static func tab_at(t: Rect2) -> Vector2:
	return Vector2(t.position.x + 16, t.position.y + 16)


## Every sheet's pencil edge and its Book's number on a little tab, over the ticks, crosses
## and ring, so the number always shows.
func _draw_tabs(ci: Control) -> void:
	for i in _sheets.size():
		# The sheet's edge and its Book's number on a little tab.
		var t := tile(i)
		Ink.stroke(ci, _box(t), Ink.DARK_INK, 2.0, 300 + i, 0.4)
		var tab := tab_at(t)
		Ink.disc(ci, tab, TAB_R, Color.WHITE)
		Ink.circle(ci, tab, TAB_R, Ink.DARK_INK, 1.8, 320 + i, 0.3)
		Ink.text(ci, tab + Vector2(0, 7), str(i + 1), 20, Ink.DARK_INK)


func _draw_rush_intro(r: Rect2) -> void:
	var seed_v := Ink.boil_seed(31)
	var cx := r.get_center().x
	var y := tile(_bosses.size() - 1).end.y + 90.0
	# The best full clear (a dash until the first).
	var wc := Vector2(cx - 230, y)
	stopwatch(self, wc, 40.0, _t, seed_v)
	Ink.text(self, wc + Vector2(100, 16), clock_text(BossRush.best_time) if BossRush.best_time > 0.0 else "-:--", 50, Ink.DARK_INK)
	# Ink for each new best.
	var dc := Vector2(cx + 40, y)
	Pics.ink_drop(self, dc + Vector2(0, sin(_t * 3.0) * 4.0 - 4.0), 64.0, seed_v + 2)
	Ink.text(self, dc + Vector2(58, 14), "+%d" % BossRush.REWARD_INK, 40, Ink.DARK_INK)
	# The Crown Ring, won once by a full clear.
	var rc := Vector2(cx + 220, y)
	crown_ring(self, rc, 44.0, _t, seed_v + 3)
	if BossRush.crowned:
		Pics.tick_stamp(self, rc + Vector2(36, 34), 18.0, seed_v + 4)
	else:
		Pics.padlock(self, rc + Vector2(38, 36), 30.0, seed_v + 5)
	# Play.
	var b := main_button()
	var pulse := 1.0 + 0.05 * sin(_t * 5.0)
	var bc := b.get_center()
	Ink.disc(self, bc + Vector2(4, 6), 70.0 * pulse, Color(0, 0, 0, 0.18))
	Ink.disc(self, bc, 70.0 * pulse, Pics.GREEN)
	Ink.circle(self, bc, 70.0 * pulse, Ink.DARK_INK, 4.0, seed_v + 40, 0.8)
	var tri := PackedVector2Array([bc + Vector2(-22, -34) * pulse, bc + Vector2(36, 0) * pulse, bc + Vector2(-22, 34) * pulse])
	Ink.fill(self, tri, Color.WHITE)
	Ink.stroke(self, tri + PackedVector2Array([tri[0]]), Ink.DARK_INK, 3.0, seed_v + 41, 0.4)


func _draw_rush_result(r: Rect2) -> void:
	var seed_v := Ink.boil_seed(37)
	var cx := r.get_center().x
	var y := r.position.y + BAND + 72.0
	var p1 := ComicArt.pop(_t, 0.2)
	if p1 > 0.0:
		var c := Vector2(cx - 150, y)
		stopwatch(self, c + Vector2(-70, 0), 40.0 * p1, _t, seed_v)
		Ink.text(self, c + Vector2(40, 16), clock_text(float(result.get("time", 0.0))), int(50 * p1), Ink.DARK_INK)
		if bool(result.get("new_time", false)) and _t > 1.6:
			Pics.crown(self, c + Vector2(-70, -46), 36.0, seed_v + 1)
	var p2 := ComicArt.pop(_t, 0.35)
	if p2 > 0.0:
		var c := Vector2(cx + 150, y)
		skull(self, c + Vector2(-70, 0), 46.0 * p2, seed_v + 2)
		Ink.text(self, c + Vector2(40, 16), "%d/%d" % [int(result.get("beaten", 0)), int(result.get("total", 0))], int(50 * p2), Ink.DARK_INK)
	var row := tile(_bosses.size() - 1).end.y + 62.0
	# A crown on a new best (more bosses, or a faster clear).
	if bool(result.get("new_best", false)):
		var pc := ComicArt.pop(_t, 1.7, 0.3)
		if pc > 0.0:
			Pics.crown(self, Vector2(cx, row), 70.0 * pc, seed_v + 3)
	# The Ink prize falls in.
	if int(result.get("reward", 0)) > 0:
		var f := clampf((_t - 1.2) / 0.4, 0.0, 1.0)
		if f > 0.0:
			var dc := Vector2(cx + 200, lerpf(r.position.y - 40, row, f * f))
			Pics.ink_drop(self, dc, 64.0, seed_v + 5)
			if f >= 1.0:
				Ink.text(self, dc + Vector2(56, 14), "+%d" % int(result["reward"]), 38, Ink.DARK_INK)
	# The first full clear: the Crown Ring pops out.
	if bool(result.get("crown", false)):
		var pr := ComicArt.pop(_t, 2.0, 0.4)
		if pr > 0.0:
			var rc := Vector2(cx - 200, row)
			Ink.glow_dot(self, rc, 60.0 * pr, Pics.GOLD, 0.6)
			crown_ring(self, rc, 40.0 * pr, _t, seed_v + 6)
	if _t < 2.0:
		return
	var ab := again_button().get_center()
	Ink.disc(self, ab, 58.0, Color("#fff3a6"))
	Ink.circle(self, ab, 58.0, Ink.DARK_INK, 4.0, seed_v + 10, 0.8)
	again_arrow(self, ab, 30.0, seed_v + 11)
	var db := main_button().get_center()
	Ink.disc(self, db, 58.0, Pics.GREEN)
	Ink.circle(self, db, 58.0, Ink.DARK_INK, 4.0, seed_v + 12, 0.8)
	Pics.tick(self, db + Vector2(4, -2), 60.0, Color.WHITE, seed_v + 13, 1.0, 9.0)


static func clock_text(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


## The Crown Ring spinning with three weapons riding it (as in the Bookshop).
static func crown_ring(ci: CanvasItem, c: Vector2, r: float, t: float, seed_v: int) -> void:
	if r <= 1.0:
		return
	var spin := t * 1.4
	ci.draw_set_transform(c, 0.0, Vector2.ONE)
	RingStyle.draw_ring(ci, BossRush.CROWN, r, Color(Ink.DARK_INK, 0.55), spin, false, seed_v)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A little skull.
static func skull(ci: CanvasItem, c: Vector2, s: float, seed_v: int) -> void:
	if s <= 1.0:
		return
	var head := c + Vector2(0, -0.08 * s)
	var jaw := Rect2(c + Vector2(-0.22, 0.12) * s, Vector2(0.44, 0.24) * s)
	Ink.disc(ci, head, s * 0.4, Color.WHITE)
	ci.draw_rect(jaw, Color.WHITE)
	Ink.circle(ci, head, s * 0.4, Ink.DARK_INK, maxf(1.6, s * 0.06), seed_v, 0.4)
	Ink.stroke(ci, PackedVector2Array([jaw.position + Vector2(0, -2), Vector2(jaw.position.x, jaw.end.y), jaw.end, Vector2(jaw.end.x, jaw.position.y - 2)]),
		Ink.DARK_INK, maxf(1.6, s * 0.06), seed_v + 1, 0.3)
	for side: float in [-1.0, 1.0]:
		Ink.disc(ci, head + Vector2(side * 0.15, 0.04) * s, s * 0.1, Ink.DARK_INK)
	Ink.fill(ci, PackedVector2Array([c + Vector2(0, 0.04) * s, c + Vector2(-0.05, 0.13) * s, c + Vector2(0.05, 0.13) * s]), Ink.DARK_INK)
	for k in 3:
		var x := jaw.position.x + jaw.size.x * (k + 1) / 4.0
		Ink.line(ci, PackedVector2Array([Vector2(x, jaw.position.y + s * 0.06), Vector2(x, jaw.end.y)]), Ink.DARK_INK, maxf(1.2, s * 0.035))


## The Boss Rush's medal: a skull wearing a gold crown, on a round dark badge.
static func medal(ci: CanvasItem, c: Vector2, s: float, t: float, seed_v: int) -> void:
	Ink.disc(ci, c, s * 0.62, Color("5a4a6e"))
	Ink.circle(ci, c, s * 0.62, Pics.GOLD, maxf(2.0, s * 0.07), seed_v, 0.5)
	skull(ci, c + Vector2(0, s * 0.1), s * 0.8, seed_v + 1)
	Pics.crown(ci, c + Vector2(0, -s * 0.34 + sin(t * 2.5) * s * 0.03), s * 0.5, seed_v + 2)
