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


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Watch fingers (and a held mouse) on the page, to keep a flick going after it lets go.
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if event.pressed and get_global_rect().has_point(event.position):
			_touching = true
			_fling = 0.0
			_target = -1.0
			_velocity = 0.0
			_last_value = _bar().value
		elif not event.pressed and _touching:
			_touching = false
			if absf(_velocity) > 120.0:
				_fling = clampf(_velocity, -4000.0, 4000.0)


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
