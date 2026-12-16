class_name HintNote
extends Control
## A tutorial tip on a yellow sticky note, stuck just above the bottom tabs. It slides
## in, stays a few seconds (tap to close it early), and shows queued tips in turn.

const WIDTH := 520.0
const SHOW_TIME := 9.0

var _queue: Array[String] = []
var _label: Label
var _time := 0.0
var _shown := 0.0 ## 0 hidden .. 1 fully in.
var _active := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_bottom = -GameUI.NAV_HEIGHT - 24
	offset_top = offset_bottom - 140
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 26
	_label.offset_right = -26
	_label.offset_top = 22
	_label.offset_bottom = -30
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 25)
	_label.add_theme_color_override("font_color", Ink.DARK_INK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false


func show_hint(text: String) -> void:
	_queue.append(text)
	if not _active:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_active = false
		return
	_active = true
	_label.text = _queue.pop_front()
	_time = SHOW_TIME
	visible = true
	Audio.play("tap")


func _process(delta: float) -> void:
	if not visible:
		return
	_time -= delta
	_shown = move_toward(_shown, 1.0 if _time > 0.0 else 0.0, delta * 4.0)
	modulate.a = _shown
	offset_bottom = -GameUI.NAV_HEIGHT - 24 + (1.0 - _shown) * 40.0 # Slides up as it appears.
	offset_top = offset_bottom - 140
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
	Ink.text(self, Vector2(r.end.x - 70, r.end.y - 10), "tap to close", 16, Color(Ink.DARK_INK, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
