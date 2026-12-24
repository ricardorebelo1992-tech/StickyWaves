class_name WelcomeBack
extends Control
## "Welcome back!", told in a picture: while the player was away the sharpener kept pouring
## shavings into a pile next to the sleeping Doodle; it wakes up and cheers as a big "+N"
## counts up. The TV button (an optional rewarded ad) pours the same amount again and the
## pile doubles. The tick closes the note; the shavings are already paid either way.

const WIDTH := 520.0
const ART := Vector2(464, 400)
const POUR := 1.6 ## Seconds the shavings take to pour (and the number to count up).
const WAKE := 1.7 ## When the Doodle wakes up.

var amount := 0 ## Shavings paid for the time away.
var doubled := false
var _card: PanelContainer
var _art: Control
var _ad: Button
var _ok: Button
var _optional: Label
var _waiting := false
var _tape: Control
var _doodle: StickFigure
var _t := 0.0
var _t2 := -1.0 ## Time since the ad doubled it (-1: not yet).


func _init(paid := 0) -> void:
	amount = paid
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP # The note sits over the page until it's closed.
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# Centred on the page, between the HUD and the bottom tabs.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = Hud.HEIGHT
	center.offset_bottom = -GameUI.NAV_HEIGHT
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var box := GameUI.paper_box()
	# A cream card in dark pencil on every page, night pages too (it can appear before the
	# page's theme is set, so it doesn't follow the page's colours).
	box.bg_color = Pics.CREAM
	box.border_color = Ink.DARK_INK
	box.set_content_margin_all(24)
	_card.add_theme_stylebox_override("panel", box)
	_card.custom_minimum_size = Vector2(WIDTH, 0)
	_card.rotation = -0.02
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_card.add_child(col)

	_art = Control.new()
	_art.custom_minimum_size = ART
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	col.add_child(_art)
	_doodle = StickFigure.new()
	_doodle.height = 120.0
	_doodle.line_width = 4.5
	_doodle.position = Vector2(ART.x - 96, ART.y - 104)
	DoodleSkin.wear(_doodle, DoodleSkin.current(), Ink.DARK_INK)
	_art.add_child(_doodle)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	var ad_col := VBoxContainer.new()
	ad_col.add_theme_constant_override("separation", 2)
	row.add_child(ad_col)
	_ad = Button.new()
	_ad.tooltip_text = "Watch an ad: double it"
	_ad.custom_minimum_size = Vector2(210, 96)
	Pics.style_button(_ad, Color("fff07a"))
	_ad.pressed.connect(watch_ad)
	_ad.draw.connect(_draw_ad_button)
	ad_col.add_child(_ad)
	_optional = Label.new()
	_optional.text = "optional"
	_optional.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_optional.add_theme_font_size_override("font_size", 18)
	_optional.add_theme_color_override("font_color", Color(Ink.DARK_INK, 0.5))
	ad_col.add_child(_optional)
	_ok = Button.new()
	_ok.tooltip_text = "Thanks!"
	_ok.text = "OK"
	_ok.add_theme_font_size_override("font_size", 40)
	_ok.custom_minimum_size = Vector2(170, 96)
	_ok.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	Pics.style_button(_ok, Color.WHITE)
	_ok.pressed.connect(close)
	_ok.draw.connect(_draw_ok_button)
	row.add_child(_ok)

	_tape = Control.new()
	_tape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.draw.connect(_draw_tape)
	add_child(_tape)
	_card.resized.connect(_place)
	_refresh()


func _ready() -> void:
	_doodle.animate(0.0)
	Audio.play("pour", 0.0)


func _place() -> void:
	_card.pivot_offset = _card.size * 0.5
	_tape.queue_redraw()


func _refresh() -> void:
	_ad.visible = can_double()
	_optional.visible = _ad.visible
	_ad.disabled = _waiting
	# Room for the OK button's tick.
	_ok.text = "   OK"


func can_double() -> bool:
	return not doubled and amount > 0 and Ads.can_show("offline_double")


## The optional ad: if the player watches it through, the same amount is paid again.
func watch_ad() -> void:
	if not can_double() or _waiting:
		return
	_waiting = true
	_refresh()
	Ads.show_rewarded("offline_double", _on_ad_done)


func _on_ad_done(rewarded: bool) -> void:
	_waiting = false
	if rewarded and not doubled:
		doubled = true
		_t2 = 0.0
		GameState.add_shavings(amount)
		Audio.play("pour", 0.0)
	if is_instance_valid(_ad):
		_refresh()


func close() -> void:
	Audio.play("tap")
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	if _t2 >= 0.0:
		_t2 += delta
	# Asleep, then up on its feet with a cheer (and again when the pile doubles).
	var wake := clampf((_t - WAKE) / 0.35, 0.0, 1.0)
	_doodle.rotation = lerpf(-PI * 0.5, 0.0, ease(wake, 0.5))
	if _t - delta < WAKE + 0.35 and _t >= WAKE + 0.35:
		_doodle.cheer = 1.0
		Audio.play("pen", 0.0)
	if _t2 >= 0.0 and _t2 - delta < 0.25 and _t2 >= 0.25: Audio.play("stamp") # x2 lands
	if _t2 >= 0.0 and _t2 - delta < 0.6 and _t2 >= 0.6:
		_doodle.cheer = 1.0
	_doodle.animate(delta)
	_art.queue_redraw()
	if _ad.visible:
		_ad.queue_redraw()


## How far the pour has got (0..1), and how far the doubling pour has got.
func _pour() -> float:
	return clampf(_t / POUR, 0.0, 1.0)


func _pour2() -> float:
	return clampf(_t2 / POUR, 0.0, 1.0) if _t2 >= 0.0 else 0.0


func _draw_art() -> void:
	var ci := _art
	var seed_v := Ink.boil_seed(17)
	var ground := ART.y - 104
	# The desk line.
	Ink.stroke(ci, PackedVector2Array([Vector2(8, ground + 2), Vector2(ART.x - 8, ground + 4)]), Color(Ink.DARK_INK, 0.5), 3.0, seed_v, 1.2)
	# The sharpener up on a shelf, a pencil turning in it, pouring shavings down into the pile.
	var sharp := Vector2(120, 60)
	var pouring := (_t < POUR + 0.2) or (_t2 >= 0.0 and _t2 < POUR + 0.2)
	var turn := sin((_t if _t2 < 0.0 else _t2) * 14.0) * (0.12 if pouring else 0.0)
	var hole := sharp + Vector2(-17, 8)
	Pics.pencil(ci, hole + Vector2(180, -12).rotated(turn), hole + Vector2(10, 0), seed_v + 5, Ink.DARK_INK, 18.0)
	Pics.sharpener(ci, sharp, 70.0, seed_v + 1)
	var pile_base := Vector2(150, ground)
	var fill := _pour() + _pour2()
	var mouth := sharp + Vector2(0, 30)
	# Falling shavings.
	if pouring:
		for i in 7:
			var k := fmod(_t * 1.6 + i / 7.0, 1.0)
			var p := mouth.lerp(pile_base + Vector2(Ink.rand_signed(60, i) * 30.0, -30.0 - 40.0 * fill), k)
			p.x += sin(k * 6.0 + i) * 10.0
			Pics.shaving(ci, p, 18.0, _t * 4.0 + i, seed_v + 30 + i)
	# The pile grows as they land; with the ad it doubles.
	var n := int(round(16.0 * fill))
	if n > 0:
		Pics.pile(ci, pile_base, 120.0 + 70.0 * clampf(fill - 1.0, 0.0, 1.0), n, seed_v + 50)
	# The Doodle asleep beside the pile ("z z z" floating up).
	if _t < WAKE:
		for i in 3:
			var k := fmod(_t * 0.7 + i / 3.0, 1.0)
			var zp := _doodle.position + Vector2(-30 + k * 30.0, -40.0 - k * 60.0)
			Ink.text(ci, zp, "z", int(26 + k * 14), Color(Ink.DARK_INK, 0.7 * (1.0 - k)))
	# The big number, counting up.
	var shown := int(amount * ease(_pour(), 0.6)) + int(amount * ease(_pour2(), 0.6))
	var num_c := Vector2(ART.x * 0.5, ART.y - 44)
	var pop := 1.0
	if _t2 >= 0.0:
		pop = 1.0 + 0.15 * sin(clampf(_t2 / 0.3, 0.0, 1.0) * PI)
	ci.draw_set_transform(num_c, 0.0, Vector2.ONE * pop)
	Pics.amount(ci, Vector2.ZERO, shown, 76, seed_v + 70)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if doubled:
		var k := clampf(_t2 / 0.25, 0.0, 1.0)
		Pics.stamp(ci, Vector2(ART.x - 80, 60), "x2", int(lerpf(90, 54, k)), Ink.HIT, -0.25, seed_v + 80)


func _draw_ad_button() -> void:
	var s := _ad.size
	var bob := sin(_t * 4.0) * 3.0 if not _waiting else 0.0
	Pics.tv(_ad, Vector2(s.x * 0.33, s.y * 0.55 + bob), 52.0, Ink.boil_seed(21))
	var col := Ink.HIT if not _ad.disabled else Color(Ink.DARK_INK, 0.4)
	Ink.text(_ad, Vector2(s.x * 0.74, s.y * 0.5 + 18), "x2", 52, col)


func _draw_ok_button() -> void:
	Pics.tick(_ok, Vector2(_ok.size.x * 0.27, _ok.size.y * 0.5), 46.0, Pics.GREEN, Ink.boil_seed(23))


## A strip of tape holding the note to the page (drawn over the card).
func _draw_tape() -> void:
	var c := _card.get_global_transform() * Vector2(_card.size.x * 0.5, 0) - get_global_position()
	_tape.draw_set_transform(c, 0.04, Vector2.ONE)
	_tape.draw_rect(Rect2(Vector2(-60, -14), Vector2(120, 28)), Color(1, 1, 1, 0.6))
	_tape.draw_rect(Rect2(Vector2(-60, -14), Vector2(120, 28)), Color(Ink.DARK_INK, 0.15), false, 1.5)
	_tape.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
