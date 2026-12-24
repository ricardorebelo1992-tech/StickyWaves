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
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if paint.is_valid():
		paint.call(self, _t)
