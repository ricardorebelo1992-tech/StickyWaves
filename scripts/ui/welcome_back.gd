class_name WelcomeBack
extends Control
## "Welcome back!": a little note taped over the page saying what the pencils earned while
## the player was away, with an optional rewarded ad that pays the same amount again.
## The ad is never needed: "Thanks!" closes the note and the shavings are already paid.

const WIDTH := 520.0

var amount := 0 ## Shavings paid for the time away.
var doubled := false
var _card: PanelContainer
var _text: Label
var _ad: Button
var _waiting := false
var _tape: Control


func _init(paid := 0) -> void:
	amount = paid
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP # The note sits over the page until it's closed.
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.18)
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
	# A cream sticky card with dark pencil text on every page, night pages too (it can appear
	# before the page's theme is set, so it doesn't follow the page's colours).
	box.bg_color = Color("f7f1e3")
	_card.add_theme_stylebox_override("panel", box)
	_card.add_theme_color_override("font_color", Ink.DARK_INK)
	_card.custom_minimum_size = Vector2(WIDTH, 0)
	_card.rotation = -0.02
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_card.add_child(col)
	var heading := Label.new()
	heading.text = "Welcome back!"
	heading.add_theme_font_size_override("font_size", 44)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Ink.DARK_INK)
	col.add_child(heading)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH - 56, 0)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 28)
	_text.add_theme_color_override("font_color", Ink.DARK_INK)
	col.add_child(_text)
	_ad = Button.new()
	_ad.text = "Watch an ad: double it"
	_ad.focus_mode = Control.FOCUS_NONE
	_ad.custom_minimum_size = Vector2(0, 72)
	_ad.pressed.connect(watch_ad)
	col.add_child(_ad)
	var ok := Button.new()
	ok.text = "Thanks!"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(0, 64)
	ok.pressed.connect(close)
	col.add_child(ok)
	var small := Label.new()
	small.text = "Ads are optional: the shavings are already yours."
	small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	small.custom_minimum_size = Vector2(WIDTH - 56, 0)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.add_theme_font_size_override("font_size", 20)
	small.modulate.a = 0.55
	small.add_theme_color_override("font_color", Ink.DARK_INK)
	col.add_child(small)
	_tape = Control.new()
	_tape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.draw.connect(_draw_tape)
	add_child(_tape)
	_card.resized.connect(_place)
	_refresh()


func _place() -> void:
	_card.pivot_offset = _card.size * 0.5
	_tape.queue_redraw()


func _refresh() -> void:
	if doubled:
		_text.text = "Doubled! +%d more shavings\n(+%d in all)" % [amount, amount * 2]
	else:
		_text.text = "While you were away, your pencils\nkept sharpening: +%d shavings" % amount
	_ad.visible = can_double()
	_ad.disabled = _waiting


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
		GameState.add_shavings(amount)
		Audio.play("loot")
	if is_instance_valid(_text):
		_refresh()


func close() -> void:
	Audio.play("tap")
	queue_free()


## A strip of tape holding the note to the page (drawn over the card).
func _draw_tape() -> void:
	var c := _card.get_global_transform() * Vector2(_card.size.x * 0.5, 0) - get_global_position()
	_tape.draw_set_transform(c, 0.04, Vector2.ONE)
	_tape.draw_rect(Rect2(Vector2(-60, -14), Vector2(120, 28)), Color(1, 1, 1, 0.6))
	_tape.draw_rect(Rect2(Vector2(-60, -14), Vector2(120, 28)), Color(Ink.PLAYER, 0.15), false, 1.5)
	_tape.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
