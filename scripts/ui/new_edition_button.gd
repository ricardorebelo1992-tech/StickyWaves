class_name NewEditionButton
extends Button
## The New Edition (prestige) button, shown instead of told: on a loop, the scribbled-in notebook
## closes and slides away, a fresh one slides in and opens, and an Ink drop jumps out of it onto
## the reward number. Tap once to arm it ("Sure?"), tap again to start. Details in the tooltip.

const LOOP := 4.0
const OLD_COVER := Color("c9a46a")
const NEW_COVER := Color("7fb4e6")

var payout := 0
var confirming := false
var _seed := 0
var _t := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, 200)
	_seed = randi() % 10000


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var ink := Ink.PLAYER
	var t := fmod(_t + 0.3, LOOP)
	var h := size.y
	var base := Vector2(150, h * 0.5 + 6)
	var spine := base.x
	var old_name := GameState.edition_name(Sketchbook.pages).get_slice(" ", 0)
	var new_name := GameState.edition_name(Sketchbook.pages + 1).get_slice(" ", 0)
	# 0.0-1.0: the old book closes. 1.0-1.5: it slides off left. 1.5-2.0: the new one slides in.
	# 2.0-2.8: it opens on a clean page. 2.6-3.3: an Ink drop jumps to the number.
	if confirming:
		_reset_picture(t)
	elif t < 1.5:
		var close := _ease(clampf(t / 1.0, 0.0, 1.0))
		var away := _ease(clampf((t - 1.0) / 0.5, 0.0, 1.0))
		_book(spine - away * 70.0, base.y, close, OLD_COVER, old_name, true, 1.0 - away)
	else:
		var into := _ease(clampf((t - 1.5) / 0.5, 0.0, 1.0))
		var open := _ease(clampf((t - 2.0) / 0.8, 0.0, 1.0))
		_book(spine + (1.0 - into) * 70.0, base.y, 1.0 - open, NEW_COVER, new_name, false, into)

	# The reward on the right: "New Edition", and a big Ink drop + number.
	var right := size.x - 24.0
	var font := Ink.FONT
	var title := "Sure?" if confirming else "New Edition"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2(right - tw, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Ink.HIT if confirming else ink)
	var num := "+%s" % Pics.group(payout)
	var land := clampf((t - 3.3) / 0.25, 0.0, 1.0)
	var pop := 1.0 + 0.25 * sin(land * PI) if payout > 0 else 1.0
	var size_n := int(56 * pop)
	var nw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, size_n).x
	var num_col := Color(ink, 1.0 if payout > 0 else 0.35)
	draw_string(font, Vector2(right - nw, 132), num, HORIZONTAL_ALIGNMENT_LEFT, -1, size_n, num_col)
	var drop_at := Vector2(right - nw - 26, 114)
	Pics.ink_drop(self, drop_at, 44.0, _seed, Color(Pics.ink_blue(), 1.0 if payout > 0 else 0.35))
	if payout <= 0:
		# No Ink yet: show the page this Edition has to reach first.
		var goal := GameState.page_words(int(Balance.section("new_page")["min_line"]))
		var gw := font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(right - gw, 168), goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ink, 0.6))
		_flag(Vector2(right - gw - 22, 162))
	elif t > 2.6 and t < 3.3:
		# The drop arcs from the open book onto the number.
		var k := (t - 2.6) / 0.7
		var from := Vector2(spine, base.y - 20)
		var p := from.lerp(drop_at, k) + Vector2(0, -55.0 * sin(k * PI))
		Pics.ink_drop(self, p, 30.0 + 10.0 * k, _seed + 1)


## While armed: what a New Edition takes and what it keeps, as pictures. Shavings and weapons
## get crossed out in red; Ink and the Sketchbook's upgrades get a green tick. A finger taps.
func _reset_picture(t: float) -> void:
	var h := size.y
	var x0 := 40.0
	var gone_y := h * 0.3
	var kept_y := h * 0.72
	var cross := clampf(t / 0.35, 0.0, 1.0)
	var ticked := clampf((t - 0.3) / 0.35, 0.0, 1.0)
	# Gone: shavings and a weapon, crossed out.
	Pics.shaving(self, Vector2(x0 + 26, gone_y), 50.0, -PI * 0.5, _seed + 60)
	draw_set_transform(Vector2(x0 + 104, gone_y + 4), -0.8, Vector2.ONE * 1.5)
	WeaponArt.draw(self, "sword", Balance.rarity_color("rare"), 1.0, 1.0, 0.0, _seed + 65)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 2:
		var c := Vector2(x0 + 26 + k * 80, gone_y)
		Ink.stroke(self, PackedVector2Array([c + Vector2(-28, -26), c + Vector2(28, 26)]), Ink.HIT, 5.0, _seed + 61 + k, 0.5, cross)
		Ink.stroke(self, PackedVector2Array([c + Vector2(28, -26), c + Vector2(-28, 26)]), Ink.HIT, 5.0, _seed + 63 + k, 0.5, cross)
	# Kept: Ink and an upgrade (a pencil going up), ticked.
	Pics.ink_drop(self, Vector2(x0 + 26, kept_y), 50.0, _seed + 70)
	NoteIcon.effect(self, "damage", Vector2(x0 + 100, kept_y), 24.0, _seed + 71)
	HintPics._up_arrow(self, Vector2(x0 + 136, kept_y - 4), 20.0, Pics.GREEN, 1.0)
	Pics.tick(self, Vector2(x0 + 196, kept_y), 46.0, Pics.GREEN, _seed + 72, ticked)
	# Tap again.
	HintPics.tap_finger(self, Vector2(size.x - 250, h * 0.36), 64.0, _t, 0.8)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## A notebook seen from above with its spine at x. `closed` 0 = open flat, 1 = shut, with the
## right page swinging over onto the left. `used` books have scribbles on their pages.
func _book(x: float, y: float, closed: float, cover: Color, label: String, used: bool, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var pw := 96.0
	var ph := 136.0
	var ink := Color(Ink.DARK_INK, alpha)
	var paper := Color("fbf8ee", alpha)
	var top := y - ph * 0.5
	# The left page (or, once shut, the back cover underneath).
	var swing := cos(closed * PI) # 1 = flat to the right, -1 = flat over the left page.
	if swing > -0.98:
		_page(Rect2(x - pw, top, pw, ph), paper, ink, used, alpha, _seed + 10)
	var w := absf(swing) * pw
	if swing >= 0.0:
		_page(Rect2(x, top, w, ph), paper, ink, used and w > 30.0, alpha, _seed + 20)
	else:
		# The front cover coming over: its outside shows.
		var r := Rect2(x - w, top - 2, w, ph + 4)
		Pics.paper(self, r, Color(cover, alpha), ink, _seed + 30, 3.0)
		if w > pw * 0.8:
			Ink.text(self, Vector2(x - w * 0.5, y + 10), label, 30, ink)
			Ink.stroke(self, PackedVector2Array([Vector2(x - w + 12, top + 18), Vector2(x - 12, top + 18)]), Color(ink, alpha * 0.5), 2.0, _seed + 31, 0.5)
	Ink.stroke(self, PackedVector2Array([Vector2(x, top - 4), Vector2(x, top + ph + 4)]), ink, 3.0, _seed + 40, 0.3)


func _page(r: Rect2, paper: Color, ink: Color, used: bool, alpha: float, s: int) -> void:
	if r.size.x < 2.0:
		return
	Pics.paper(self, r, paper, ink, s, 2.5)
	var y := r.position.y + 22.0
	while y < r.end.y - 8.0:
		draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), Color(0.45, 0.62, 0.85, 0.35 * alpha), 1.5)
		y += 16.0
	if used:
		# Scribbles from the Edition that's ending.
		for i in 3:
			var c := r.position + Vector2(r.size.x * (0.3 + 0.35 * Ink.rand01(s, i)), r.size.y * (0.25 + 0.25 * i))
			Ink.circle(self, c, 9.0 + 4.0 * Ink.rand01(s, i + 5), Color(ink, alpha * 0.7), 2.0, s + i, 2.0)


func _flag(at: Vector2) -> void:
	Ink.stroke(self, PackedVector2Array([at + Vector2(0, 8), at + Vector2(0, -20)]), Ink.PLAYER, 2.5, _seed + 50, 0.2)
	Ink.fill(self, PackedVector2Array([at + Vector2(0, -20), at + Vector2(16, -14), at + Vector2(0, -8)]), Ink.HIT)
