class_name PageCloser
extends Control
## Closes a notebook screen back to the fight: the screen's top-right corner is folded
## down like a dog-eared page, with a pencil ✕ on the flap. Pressing folds it further.

signal tapped

const SIZE := 84.0

var _pressed := false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Back to the page"


func _ready() -> void:
	Settings.changed.connect(queue_redraw)


func _process(_delta: float) -> void:
	queue_redraw() # keep the ink boiling


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressed = event.pressed
		if not event.pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
			Audio.play("page")
			tapped.emit()
		accept_event()


func _draw() -> void:
	# The flap lines up exactly with DogEarBox's edge, which sits 1.5 px inside the paper
	# (a 3 px line): same thickness, straight lines, corners meeting cleanly.
	const IN := 1.5
	var fold := DogEarBox.FOLD
	var d := IN * 1.4142
	var a := Vector2(size.x - fold - d + IN, IN) # where the fold leaves the top edge
	var b := Vector2(size.x - IN, fold + d - IN) # where it meets the right edge
	var tip := Vector2(a.x, b.y) # the folded tip lands back on the page
	var seed_v := Ink.boil_seed(31)
	var flap := Ink.PAPER.darkened(0.16 if _pressed else 0.1)
	draw_colored_polygon(PackedVector2Array([a, b, tip]), flap)
	draw_polyline(PackedVector2Array([b, tip, a]), Ink.PLAYER, 3.0)
	draw_line(a, b, Ink.PLAYER, 3.0, true)
	# The pencil ✕ on the flap.
	var c := (a + b + tip) / 3.0 + Vector2(-4, 4) # clear of the fold line
	var r := 8.0
	Ink.stroke(self, PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, r)]), Ink.PLAYER, 3.2, seed_v + 1, 0.6)
	Ink.stroke(self, PackedVector2Array([c + Vector2(r, -r), c + Vector2(-r, r)]), Ink.PLAYER, 3.2, seed_v + 2, 0.6)
