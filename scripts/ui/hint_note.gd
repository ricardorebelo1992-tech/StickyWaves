class_name HintNote
extends Control
## A tip on a yellow sticky note, stuck just above the bottom tabs. It slides in, stays a few
## seconds (tap to close it early), and shows queued notes in turn. Tutorial tips are told as
## a tiny looping cartoon with a two- or three-word label (HintPics); other notes are text.

const WIDTH := 520.0
const TEXT_HEIGHT := 140.0
const PIC_HEIGHT := 178.0
const SHOW_TIME := 9.0
const PIC_TIME := 11.0 ## Long enough to watch the cartoon loop about three times.

var _queue: Array[Dictionary] = []
var _label: Label
var _pic := "" ## The HintPics id on show, or "" for a text note.
var _time := 0.0
var _age := 0.0 ## Seconds since this note appeared (drives the cartoon).
var _shown := 0.0 ## 0 hidden .. 1 fully in.
var _active := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	_place()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 26
	_label.offset_right = -70 # Clear of the tap finger.
	_label.offset_top = 22
	_label.offset_bottom = -30
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 25)
	_label.add_theme_color_override("font_color", Ink.DARK_INK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false


## Queues a note. A tip `id` that HintPics knows is shown as its cartoon instead of `text`.
func show_hint(text: String, id := "") -> void:
	_queue.append({"text": text, "id": id})
	if not _active:
		_next()


## The tip on show right now ("" when none, or for a text note).
func showing_pic() -> String:
	return _pic if visible else ""


func _next() -> void:
	if _queue.is_empty():
		_active = false
		return
	_active = true
	var note: Dictionary = _queue.pop_front()
	_pic = String(note["id"]) if HintPics.has(String(note["id"])) else ""
	_label.text = "" if _pic != "" else String(note["text"])
	tooltip_text = String(note["text"]) # The full sentence is still there for a long-press/hover.
	_time = PIC_TIME if _pic != "" else SHOW_TIME
	_age = 0.0
	visible = true
	Audio.play("tap")


func _height() -> float:
	return PIC_HEIGHT if _pic != "" else TEXT_HEIGHT


## Sits above the bottom tabs, sliding up as it appears.
func _place() -> void:
	offset_bottom = -GameUI.NAV_HEIGHT - 24 + (1.0 - _shown) * 40.0
	offset_top = offset_bottom - _height()


func _process(delta: float) -> void:
	if not visible:
		return
	_time -= delta
	_age += delta
	_shown = move_toward(_shown, 1.0 if _time > 0.0 else 0.0, delta * 4.0)
	modulate.a = _shown
	_place()
	if _time <= 0.0 and _shown <= 0.0:
		visible = false
		_next()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_time = minf(_time, 0.0)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_set_transform(size * 0.5, -0.012, Vector2.ONE)
	r.position -= size * 0.5
	draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.12))
	draw_rect(r, Color("#fff3a6"))
	draw_colored_polygon(PackedVector2Array([r.end - Vector2(26, 0), r.end, r.end - Vector2(0, 26)]), Color("#fff3a6").darkened(0.12))
	draw_rect(Rect2(Vector2(-30, r.position.y - 9), Vector2(60, 18)), Color(1, 1, 1, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _pic != "":
		HintPics.draw(self, _pic, Vector2((size.x - HintPics.SIZE.x) * 0.5, 14.0), _age)
		Ink.text(self, Vector2(size.x * 0.5, size.y - 16.0), HintPics.label(_pic), 28, Ink.DARK_INK)
	# "Tap to close", as a small tapping finger in the corner.
	HintPics.tap_finger(self, Vector2(size.x - 44.0, size.y - 48.0), 36.0, _age)
