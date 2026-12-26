class_name InfoNote
extends Control
## The "what's this?" window. Phones have no hover, so tooltips never show there (they're switched
## off on phones in project.godot): a tap on something opens this instead. A paper card pops up in
## the middle of the screen with an optional moving picture, a title, a short line, and an optional
## action button (Equip, Use...). Tap outside, the ×, Back or Esc closes it.
##
##   info.open("Not met yet...", tap_point)                       # just the words
##   info.open(desc, at, {"title": name, "picture": draw_fn,      # picture: func(ci, rect, t)
##       "action": "Equip", "on_action": func(): ...})

const W := 600.0
const PAD := 28.0
const PIC_H := 220.0
const BTN := Vector2(280, 76)

var _title: Label
var _label: Label
var _button: Button
var _close: Button
var _box := Rect2()
var _pic_rect := Rect2()
var _picture: Callable
var _on_action: Callable
var _age := 0.0
var _from := Vector2.ZERO


func _init() -> void:
	top_level = true # covers the whole screen, over everything the page draws (figures included)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_title = _make_label(34)
	_label = _make_label(28)
	_button = Button.new()
	_button.custom_minimum_size = BTN
	_button.add_theme_font_size_override("font_size", 32)
	_button.pressed.connect(_act)
	add_child(_button)
	_close = Button.new()
	_close.text = "×"
	_close.flat = true
	_close.custom_minimum_size = Vector2(64, 64)
	_close.add_theme_font_size_override("font_size", 40)
	_close.add_theme_color_override("font_color", Ink.DARK_INK)
	_close.pressed.connect(close)
	add_child(_close)


func _make_label(fs: int) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Ink.DARK_INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## Opens the window. `at` is where the finger was (the card grows out of there).
func open(text: String, at: Vector2, opts := {}) -> void:
	text = text.strip_edges()
	var title := String(opts.get("title", ""))
	if title == "" and text.contains("\n") and text.get_slice("\n", 0).length() <= 40:
		title = text.get_slice("\n", 0) # "Name\nwhat it does": the name becomes the title
		text = text.substr(title.length() + 1).strip_edges()
	if text == "" and title == "":
		return
	_picture = opts.get("picture", Callable())
	_on_action = opts.get("on_action", Callable())
	var action := String(opts.get("action", ""))
	var blocked := String(opts.get("blocked", "")) # the action can't be done now: why (button greyed)
	position = Vector2.ZERO
	size = get_viewport_rect().size
	if blocked != "":
		text = (text + "\n" if text != "" else "") + blocked
	var w := minf(W, size.x - 40.0)
	var inner := w - PAD * 2.0
	var y := PAD + 40.0 # room for the ×
	_pic_rect = Rect2()
	if _picture.is_valid():
		_pic_rect = Rect2(PAD, y, inner, PIC_H)
		y += PIC_H + 12.0
	_title.visible = title != ""
	if _title.visible:
		_title.text = title
		_title.size = Vector2(inner, 0)
		_title.position = Vector2(PAD, y)
		y += _title.get_minimum_size().y + 6.0
	_label.visible = text != ""
	_label.text = text
	if _label.visible:
		_label.size = Vector2(inner, 0)
		_label.position = Vector2(PAD, y)
		y += _label.get_minimum_size().y + 8.0
	_button.visible = action != "" and (_on_action.is_valid() or blocked != "")
	_button.disabled = blocked != ""
	if _button.visible:
		_button.text = action
		y += 12.0
		_button.position = Vector2((w - BTN.x) * 0.5, y)
		y += BTN.y
	var h := y + PAD
	var origin := (size - Vector2(w, h)) * 0.5
	origin.y = clampf(origin.y, 20.0, maxf(20.0, size.y - h - 20.0))
	_box = Rect2(origin, Vector2(w, h))
	for c: Control in [_title, _label, _button]:
		c.position += origin
	_pic_rect.position += origin
	_close.position = Vector2(_box.end.x - 70.0, _box.position.y + 4.0)
	_from = at
	_age = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP # a tap outside closes it and does nothing else
	queue_redraw()
	Audio.play("page")


func close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return visible


## The words showing ("" when closed): for tests.
func text() -> String:
	return (_title.text + " " + _label.text).strip_edges() if visible else ""


## The action button's word ("" when there's none): for tests.
func action() -> String:
	return _button.text if visible and _button.visible else ""


func press_action() -> void:
	_act()


func _act() -> void:
	var f := _on_action
	close()
	if f.is_valid():
		f.call()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _box.has_point(event.position):
		close()
		accept_event()


func _process(delta: float) -> void:
	if visible:
		_age += delta
		queue_redraw()


func _draw() -> void:
	var k := clampf(_age / 0.16, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.PLAYER, 0.25 * e))
	var c := _from.lerp(_box.get_center(), e)
	var s := _box.size * lerpf(0.3, 1.0, e)
	var r := Rect2(c - s * 0.5, s)
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.2 * e))
	Pics.paper(self, r, Color("#fff6b8"), Ink.DARK_INK, 7, 3.0)
	for ctl: Control in [_title, _label, _button, _close]:
		ctl.modulate.a = e
	if _picture.is_valid() and k >= 1.0:
		_picture.call(self, _pic_rect, _age)
