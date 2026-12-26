class_name DailyCard
extends Control
## The Daily Page's card, two ways, all pictures:
##   intro  - a calendar sheet: today's twist playing live on today's Book paper (DailyScene),
##            the fixed loadout in rarity circles, today's best (a gold star and a number), the
##            prize (an Ink drop, ticked once won today) and a big green Play button.
##   result - a stopwatch with the time survived, a Scribble with how many were erased, the score
##            counting up on a big star (a crown on a new best), the Ink drop falling in when it's
##            today's first run, then "again" (round arrow) or "done" (tick).
## Tap outside the card to close it. The fight pauses while it's open.

signal play_requested
signal done(again: bool)

const CARD := Vector2(640, 880)
const PANEL := Vector2(600, 330)
const BAND := 64.0

var mode := ""
var result: Dictionary = {}
var _t := 0.0
var _scene: DailyScene
var _page: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open_intro() -> void:
	if Daily.active:
		return
	_page = Daily.page_for(Daily.today())
	_open("intro")
	_scene = DailyScene.new(_page, PANEL)
	_scene.name = "DailyScene"
	add_child(_scene)
	_layout()
	Audio.play("daily_open")


func open_result(r: Dictionary) -> void:
	result = r
	_page = Daily.run_page
	_open("result")
	Audio.play("stopwatch")


func _open(m: String) -> void:
	mode = m
	_t = 0.0
	if _scene:
		_scene.queue_free()
		_scene = null
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)


func close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _scene:
		_scene.queue_free()
		_scene = null
	_set_paused(false)


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if _scene:
		_scene.position = card_rect().position + Vector2((CARD.x - PANEL.x) * 0.5, BAND + 16.0)


func card_rect() -> Rect2:
	return Rect2((size - CARD) * 0.5 + Vector2(0, 10), CARD)


## The big button at the bottom: Play (intro) or done (result).
func main_button() -> Rect2:
	var r := card_rect()
	if mode == "result":
		return Rect2(Vector2(r.get_center().x + 30, r.end.y - 170), Vector2(150, 140))
	return Rect2(Vector2(r.get_center().x - 90, r.end.y - 190), Vector2(180, 160))


## "Again" on the result card.
func again_button() -> Rect2:
	var r := card_rect()
	return Rect2(Vector2(r.get_center().x - 180, r.end.y - 170), Vector2(150, 140))


func _gui_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if not tap or _t < 0.3:
		return
	accept_event()
	var pos: Vector2 = event.position
	if mode == "intro":
		if main_button().grow(10).has_point(pos):
			Audio.play("daily_go")
			close()
			play_requested.emit()
		elif not card_rect().has_point(pos):
			Audio.play("page")
			close()
		return
	if again_button().grow(10).has_point(pos):
		Audio.play("tap")
		close()
		done.emit(true)
	elif main_button().grow(10).has_point(pos) or not card_rect().has_point(pos):
		Audio.play("page")
		close()
		done.emit(false)


## The result card's cues, in step with its pictures: ticks while the score counts up (0.8–1.6 s,
## the tally sound's own gap spaces them), the Ink drop falling in, the crown on a new best.
func _result_sounds(before: float) -> void:
	if _t > 0.8 and before < 1.6 and int(result.get("score", 0)) > 0:
		Audio.play("tally", 0.03)
	if int(result.get("reward", 0)) > 0 and before < 1.6 and _t >= 1.6:
		Audio.play("collect")
	if bool(result.get("new_best", false)) and before < 1.7 and _t >= 1.7:
		Audio.play("new_best", 0.0)


func _process(delta: float) -> void:
	if not visible:
		return
	var before := _t
	_t += delta
	if mode == "result":
		_result_sounds(before)
	queue_redraw()


func _draw() -> void:
	var a := clampf(_t / 0.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size).grow(200.0), Color(0, 0, 0, 0.55 * a)) # also over a phone notch
	var r := card_rect()
	var pop := ComicArt.pop(_t, 0.0, 0.25)
	draw_set_transform(r.get_center(), 0.0, Vector2.ONE * lerpf(0.85, 1.0, pop))
	var lr := Rect2(-r.size * 0.5, r.size)
	var seed_v := Ink.boil_seed(17)
	draw_rect(Rect2(lr.position + Vector2(6, 8), lr.size), Color(0, 0, 0, 0.2))
	draw_rect(lr, Pics.CREAM)
	# The calendar band with its two rings and today's date.
	draw_rect(Rect2(lr.position, Vector2(lr.size.x, BAND)), Color("#e0574f"))
	for x: float in [-lr.size.x * 0.3, lr.size.x * 0.3]:
		Ink.disc(self, Vector2(x, lr.position.y + 4), 12.0, Color.WHITE)
		Ink.circle(self, Vector2(x, lr.position.y + 4), 12.0, Ink.DARK_INK, 3.0, seed_v + 1, 0.4)
	var date := Time.get_datetime_dict_from_unix_time(Daily.today() * 86400)
	Ink.text(self, Vector2(0, lr.position.y + BAND - 12), str(int(date["day"])), 48, Color.WHITE)
	Ink.stroke(self, PackedVector2Array([lr.position, Vector2(lr.end.x, lr.position.y), lr.end, Vector2(lr.position.x, lr.end.y), lr.position]),
		Ink.DARK_INK, 3.0, seed_v, 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if pop < 1.0:
		return
	if mode == "intro":
		_draw_intro(r)
	else:
		_draw_result(r)


func _draw_intro(r: Rect2) -> void:
	var seed_v := Ink.boil_seed(23)
	var panel := Rect2(r.position + Vector2((CARD.x - PANEL.x) * 0.5, BAND + 16.0), PANEL)
	Ink.stroke(self, PackedVector2Array([panel.position, Vector2(panel.end.x, panel.position.y), panel.end, Vector2(panel.position.x, panel.end.y), panel.position]),
		Ink.DARK_INK, 3.0, seed_v, 0.6)
	# The fixed loadout: the same weapons for everyone today.
	var kit := Daily.loadout(_page)
	var y := panel.end.y + 70.0
	for i in kit.size():
		var c := Vector2(r.get_center().x + (i - (kit.size() - 1) * 0.5) * 120.0, y)
		var col := Balance.rarity_color(String(kit[i]["rarity"]))
		Ink.disc(self, c, 44.0, Color(col, 0.25))
		Ink.circle(self, c, 44.0, col, 4.0, seed_v + 3 + i, 0.8)
		draw_set_transform(c + Vector2(-6, 6), -PI * 0.25, Vector2.ONE * 2.2)
		WeaponArt.draw(self, String(kit[i]["type"]), col, 1.0, 0.0, _t, seed_v + 10 + i, Ink.DARK_INK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Today's best (if played) on the left; the prize on the right.
	var day := Daily.today()
	var row := y + 120.0
	var best := Daily.best_score(day)
	var lc := Vector2(r.position.x + 150, row)
	if not Daily.best_of(day).is_empty():
		HintPics._star_sticker(self, lc + Vector2(-50, 0), 34.0, _t * 0.4)
		Ink.text(self, lc + Vector2(30, 14), Pics.group(best), 44, Ink.DARK_INK)
	var rc := Vector2(r.end.x - 150, row)
	Pics.ink_drop(self, rc + Vector2(-40, sin(_t * 3.0) * 4.0 - 4.0), 70.0, seed_v + 30)
	Ink.text(self, rc + Vector2(30, 14), "+%d" % Daily.REWARD_INK, 44, Ink.DARK_INK)
	if Daily.rewarded(day):
		Pics.tick_stamp(self, rc + Vector2(-10, 0), 40.0, seed_v + 31)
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


func _draw_result(r: Rect2) -> void:
	var seed_v := Ink.boil_seed(29)
	var cx := r.get_center().x
	var y := r.position.y + BAND + 110.0
	# Time survived and Scribbles erased, popping in one after the other.
	var p1 := ComicArt.pop(_t, 0.2)
	if p1 > 0.0:
		var c := Vector2(cx - 150, y)
		stopwatch(self, c + Vector2(-60, 0), 44.0 * p1, _t, seed_v)
		var secs := int(result.get("time", 0.0))
		Ink.text(self, c + Vector2(50, 16), "%d:%02d" % [secs / 60, secs % 60], int(52 * p1), Ink.DARK_INK)
	var p2 := ComicArt.pop(_t, 0.45)
	if p2 > 0.0:
		var c := Vector2(cx + 150, y)
		HintPics._scribble(self, c + Vector2(-60, 0), 34.0 * p2, 7, sin(_t * 6.0) * 4.0)
		Ink.text(self, c + Vector2(40, 16), Pics.group(int(result.get("kills", 0))), int(52 * p2), Ink.DARK_INK)
	# The score, counting up on a big star.
	var sc := Vector2(cx, y + 230.0)
	var p3 := ComicArt.pop(_t, 0.7, 0.3)
	if p3 > 0.0:
		var star := PackedVector2Array()
		for i in 11:
			star.append(sc + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0 + sin(_t * 1.5) * 0.04) * (150.0 if i % 2 == 0 else 72.0) * p3)
		# A star isn't convex: fill it as a fan from its middle.
		var fan := PackedVector2Array([sc])
		fan.append_array(star)
		Ink.fill(self, fan, Pics.GOLD)
		Ink.stroke(self, star, Ink.DARK_INK, 4.0, seed_v + 2, 0.8)
		var shown := int(float(result.get("score", 0)) * clampf((_t - 0.8) / 0.8, 0.0, 1.0))
		var txt := Pics.group(shown)
		var fs := maxi(1, int(66 * p3)) # 0 makes the text server log an error
		var tw := Ink.FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(Ink.FONT, sc + Vector2(-tw * 0.5, 24), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color.WHITE)
		draw_string(Ink.FONT, sc + Vector2(-tw * 0.5, 24), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ink.DARK_INK)
	if bool(result.get("new_best", false)):
		var pc := ComicArt.pop(_t, 1.7, 0.3)
		if pc > 0.0:
			Pics.crown(self, sc + Vector2(0, -170), 70.0 * pc, seed_v + 3)
	elif _t > 1.7:
		# Not a new best: today's best, small, beside it.
		HintPics._star_sticker(self, sc + Vector2(-230, 120), 26.0, _t * 0.4)
		Ink.text(self, sc + Vector2(-170, 134), Pics.group(int(result.get("best", 0))), 36, Ink.DARK_INK)
	# Today's prize falls in, the first time.
	if int(result.get("reward", 0)) > 0:
		var f := clampf((_t - 1.2) / 0.4, 0.0, 1.0)
		if f > 0.0:
			var dc := Vector2(cx + 220, lerpf(r.position.y - 40, sc.y + 120, f * f))
			Pics.ink_drop(self, dc, 76.0, seed_v + 5)
			if f >= 1.0:
				Ink.text(self, dc + Vector2(0, 66), "+%d" % int(result["reward"]), 40, Ink.DARK_INK)
	if _t < 2.0:
		return
	# Again (round arrow) and done (tick).
	var ab := again_button().get_center()
	Ink.disc(self, ab, 58.0, Color("#fff3a6"))
	Ink.circle(self, ab, 58.0, Ink.DARK_INK, 4.0, seed_v + 10, 0.8)
	again_arrow(self, ab, 30.0, seed_v + 11)
	var db := main_button().get_center()
	Ink.disc(self, db, 58.0, Pics.GREEN)
	Ink.circle(self, db, 58.0, Ink.DARK_INK, 4.0, seed_v + 12, 0.8)
	Pics.tick(self, db + Vector2(4, -2), 60.0, Color.WHITE, seed_v + 13, 1.0, 9.0)


## A stopwatch with its hand going round.
static func stopwatch(ci: CanvasItem, c: Vector2, r: float, t: float, seed_v: int) -> void:
	if r <= 1.0:
		return
	ci.draw_rect(Rect2(c + Vector2(-r * 0.18, -r * 1.32), Vector2(r * 0.36, r * 0.24)), Ink.DARK_INK)
	Ink.disc(ci, c, r, Color.WHITE)
	Ink.circle(ci, c, r, Ink.DARK_INK, maxf(2.0, r * 0.1), seed_v, 0.6)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0)
		Ink.line(ci, PackedVector2Array([c + d * r * 0.72, c + d * r * 0.86]), Ink.DARK_INK, 2.5)
	var hand := Vector2.from_angle(-PI * 0.5 + t * 2.0)
	Ink.line(ci, PackedVector2Array([c, c + hand * r * 0.7]), Ink.HIT, maxf(2.0, r * 0.08))
	Ink.disc(ci, c, r * 0.1, Ink.DARK_INK)


## A round arrow: "go again".
static func again_arrow(ci: CanvasItem, c: Vector2, r: float, seed_v: int) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(c + Vector2.from_angle(-PI * 0.35 + TAU * 0.78 * i / 12.0) * r)
	Ink.stroke(ci, pts, Ink.DARK_INK, 6.0, seed_v, 0.4)
	var tip := pts[0]
	var d := (pts[0] - pts[1]).normalized()
	Ink.fill(ci, PackedVector2Array([tip + d * 14.0, tip + d.orthogonal() * 13.0 - d * 4.0, tip - d.orthogonal() * 13.0 - d * 4.0]), Ink.DARK_INK)


## Today's twist as a small icon (the Daily Page button): ">>", one bow, a big Scribble with
## arrows out, or ink drops.
static func draw_twist_icon(ci: CanvasItem, twist: String, c: Vector2, s: float, t: float, ink := Ink.DARK_INK) -> void:
	var seed_v := Ink.boil_seed(twist.length() * 11)
	match twist:
		"fast":
			for q in 2:
				var o := c + Vector2((-0.2 + q * 0.3) * s, 0)
				Ink.fill(ci, PackedVector2Array([o + Vector2(-0.18, -0.3) * s, o + Vector2(0.2, 0) * s, o + Vector2(-0.18, 0.3) * s]), Ink.HIT)
			for q in 3:
				var y := (q - 1) * 0.2 * s
				var k := fposmod(t * 2.0 + q * 0.3, 1.0)
				Ink.line(ci, PackedVector2Array([c + Vector2(-0.55 * s, y), c + Vector2((-0.55 + 0.18 * (1.0 - k)) * s, y)]), Color(ink, 0.6), 2.0)
		"one_weapon":
			for q in 6:
				Ink.arc(ci, c, s * 0.38, TAU * q / 6.0 + t, TAU * (q + 0.5) / 6.0 + t, 3, Color(ink, 0.5), 1.6)
			var p := c + Vector2.from_angle(t * 1.6) * s * 0.38
			var col := Balance.rarity_color("epic")
			Ink.glow_dot(ci, p, s * 0.25, col, 0.8)
			ci.draw_set_transform(p, t * 1.6, Vector2.ONE * s / 48.0)
			WeaponArt.draw(ci, "bow", col, 1.0, 0.0, t, seed_v, ink)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"giant":
			var g := 0.8 + 0.2 * sin(t * 3.0)
			HintPics._scribble(ci, c + Vector2(0, 0.04 * s), s * 0.3 * g, 9, sin(t * 6.0) * 2.0)
			for q in 4:
				var d := Vector2.from_angle(-PI * 0.25 - PI * 0.5 * q)
				Ink.line(ci, PackedVector2Array([c + d * s * 0.36 * g, c + d * s * 0.52]), Ink.HIT, 2.2)
		_:
			for q in 3:
				var k := fposmod(t * 1.2 + q * 0.33, 1.0)
				var x := (q - 1) * 0.32 * s
				Pics.ink_drop(ci, c + Vector2(x, lerpf(-0.35, 0.3, k) * s), s * 0.34, seed_v + q, Color("2b3a8c"))
