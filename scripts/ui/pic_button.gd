class_name PicButton
extends Button
## A flat button that is only a picture: `paint.call(button, t)` draws it each frame (`t` =
## seconds since it appeared). The details go in its tooltip. A Button, so the notebook page
## can still be dragged from it.

var paint: Callable
var _t := 0.0


func _init(size_px: Vector2, painter: Callable, tip := "") -> void:
	paint = painter
	custom_minimum_size = size_px
	focus_mode = Control.FOCUS_NONE
	tooltip_text = tip
	flat = true
	var none := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, none)


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	# Pictures are decoration: they step at OnScreen.ANIM_FPS, and not at all off screen.
	if _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS and OnScreen.seen(self):
		_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
		queue_redraw()


var _since := 0.0


func _draw() -> void:
	if paint.is_valid():
		paint.call(self, _t)
