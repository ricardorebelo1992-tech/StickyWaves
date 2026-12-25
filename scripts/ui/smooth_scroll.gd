class_name SmoothScroll
extends Control
## A scrolling notebook page that feels soft instead of chopped off:
## - the content fades into the paper at the top and bottom edges (only where there's more to see),
## - the mouse wheel glides to where it's going instead of jumping,
## - a finger flick keeps scrolling and slows to a stop.
## Put the content in `content` (a VBoxContainer inside a ScrollContainer).

const FADE := 60.0 ## How tall the soft fade at each edge is.
const WHEEL_STEP := 110.0
const GLIDE := 14.0 ## How fast the wheel glide catches up (higher = snappier).
const FRICTION := 3.2 ## How fast a flick slows down.

var scroll: ScrollContainer
var _target := -1.0 ## Where a wheel glide is heading (-1 = not gliding).
var _fling := 0.0 ## Flick speed, pixels per second.
var _touching := false
var _dragging := false ## The finger moved far enough: the page follows it, whatever it started on.
var _press_pos := Vector2.ZERO
var _press_value := 0.0
var _swallow_until := -1 ## Frame until which the finger's release is kept from the buttons.
var _last_value := 0.0
var _velocity := 0.0
var _fade: Control


func _init() -> void:
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 10
	add_child(scroll)
	scroll.gui_input.connect(_on_scroll_input)
	_fade = Control.new()
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.draw.connect(_draw_fade)
	add_child(_fade)
	clip_contents = true


func _bar() -> VScrollBar:
	return scroll.get_v_scroll_bar()


func _max_value() -> float:
	var bar := _bar()
	return maxf(0.0, bar.max_value - bar.page)


func _on_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var dir := 0.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			dir = -1.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dir = 1.0
		if dir != 0.0:
			var from := _target if _target >= 0.0 else _bar().value
			_target = clampf(from + dir * WHEEL_STEP * maxf(event.factor, 1.0), 0.0, _max_value())
			_fling = 0.0
			scroll.accept_event()


const DRAG_START := 14.0 ## Pixels a finger moves before it counts as a scroll, not a tap.
const CANCEL_AT := Vector2(-99999, -99999) ## Where the fake release that cancels a tap is sent.


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Our own fake release (sent to cancel a button's tap once a drag starts): let it through.
	if _is_cancel(event):
		return
	# Watch fingers (and a held mouse) on the page. Dragging scrolls the page even when the
	# finger started on a button or a card, and a flick keeps going after it lets go.
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if event.pressed and get_global_rect().has_point(event.position):
			_touching = true
			_dragging = false
			_press_pos = event.position
			_press_value = _bar().value
			_fling = 0.0
			_target = -1.0
			_velocity = 0.0
			_last_value = _bar().value
		elif not event.pressed:
			if _dragging:
				# The finger was scrolling: its release mustn't press whatever is under it now.
				_swallow_until = Engine.get_process_frames() + 2
			if _touching:
				_touching = false
				if _dragging and absf(_velocity) > 120.0:
					_fling = clampf(_velocity, -4000.0, 4000.0)
			_dragging = false
			if Engine.get_process_frames() <= _swallow_until:
				get_viewport().set_input_as_handled()
	elif _touching and (event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		var dy: float = event.position.y - _press_pos.y
		if not _dragging and absf(dy) > DRAG_START:
			_dragging = true
			_press_pos = event.position
			_press_value = _bar().value
			dy = 0.0
			_cancel_tap()
		if _dragging:
			_bar().value = clampf(_press_value - dy, 0.0, _max_value())
			get_viewport().set_input_as_handled()


## Our own fake mouse event. It's sent in window pixels and Godot scales it into the game's
## 720×1280 view, so on a phone it no longer lands exactly on CANCEL_AT: anything that far
## off-screen is ours. (Matching it exactly broke scrolling on every screen but 720×1280: the
## fake move was taken for the finger and threw the page to its end.)
static func _is_cancel(event: InputEvent) -> bool:
	return (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventMouseMotion) \
			and event.position.x < -9999.0 and event.position.y < -9999.0


## A drag started on a button: move the "mouse" far away (so the button sees it leave: a
## toggle card would otherwise still count the release as a press), then release it there.
func _cancel_tap() -> void:
	cancel_tap()


func dragging() -> bool:
	return _dragging


## True while a finger (or the held mouse) is down on the page.
func touching() -> bool:
	return _touching


## Lets go of the finger that's down without scrolling (something else, e.g. a sticker lifted
## by press-and-hold, follows it now). The next press is watched as usual.
func let_go() -> void:
	_touching = false
	_dragging = false
	_fling = 0.0
	_velocity = 0.0


## Scrolls by `dy` pixels right away (clamped), e.g. while something is carried near an edge.
func nudge(dy: float) -> void:
	_target = -1.0
	_fling = 0.0
	_bar().value = clampf(_bar().value + dy, 0.0, _max_value())


## Cancels a pressed button's tap the same way a scroll does (see _cancel_tap).
static func cancel_tap() -> void:
	var away := InputEventMouseMotion.new()
	away.button_mask = MOUSE_BUTTON_MASK_LEFT
	away.position = CANCEL_AT
	away.global_position = CANCEL_AT
	Input.parse_input_event(away)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = CANCEL_AT
	up.global_position = CANCEL_AT
	Input.parse_input_event(up)


func _process(delta: float) -> void:
	var bar := _bar()
	if _touching:
		# How fast the finger is moving the page, smoothed over a few frames.
		if delta > 0.0:
			_velocity = lerpf(_velocity, (bar.value - _last_value) / delta, 0.35)
		_last_value = bar.value
	elif _target >= 0.0:
		var v := lerpf(bar.value, _target, 1.0 - exp(-GLIDE * delta))
		if absf(v - _target) < 0.5:
			v = _target
			_target = -1.0
		bar.value = v
	elif _fling != 0.0:
		bar.value = clampf(bar.value + _fling * delta, 0.0, _max_value())
		_fling *= exp(-FRICTION * delta)
		if absf(_fling) < 20.0 or bar.value <= 0.0 or bar.value >= _max_value():
			_fling = 0.0
	_fade.queue_redraw()


func _draw_fade() -> void:
	var bar := _bar()
	var w := size.x - (bar.size.x + 4.0 if bar.visible else 0.0)
	var paper := Color(Ink.PAPER, 0.96)
	var clear := Color(Ink.PAPER, 0.0)
	# Only fade an edge when there's more to scroll that way, easing in over the first few pixels.
	var top := clampf(bar.value / FADE, 0.0, 1.0)
	var bottom := clampf((_max_value() - bar.value) / FADE, 0.0, 1.0)
	if top > 0.0:
		var c := Color(paper, paper.a * top)
		_fade.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, FADE), Vector2(0, FADE)]),
			PackedColorArray([c, c, clear, clear]))
	if bottom > 0.0:
		var c := Color(paper, paper.a * bottom)
		var y := size.y
		_fade.draw_polygon(PackedVector2Array([Vector2(0, y - FADE), Vector2(w, y - FADE), Vector2(w, y), Vector2(0, y)]),
			PackedColorArray([clear, clear, c, c]))
