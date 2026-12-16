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
	var fold := 62.0 if not _pressed else 70.0
	var corner := Vector2(size.x, 0) # the panel's own corner
	var a := corner - Vector2(fold, 0)
	var b := corner + Vector2(0, fold)
	var tip := a + Vector2(0, fold) # the folded tip lands back on the page
	var seed_v := Ink.boil_seed(31)
	# The folded-away corner shows the page underneath.
	var gone := PackedVector2Array([a - Vector2(0, 2), corner + Vector2(2, -2), b + Vector2(2, 0)])
	draw_colored_polygon(gone, Ink.PAPER.darkened(0.04))
	Ink.stroke(self, PackedVector2Array([a, b]), Color(Ink.PLAYER, 0.9), 3.0, seed_v + 5, 0.3)
	# Shadow, then the flap (the paper's back, a shade darker), outlined in pencil.
	draw_colored_polygon(PackedVector2Array([a + Vector2(-2, 4), b + Vector2(-2, 4), tip + Vector2(-5, 6)]), Color(0, 0, 0, 0.14))
	draw_colored_polygon(PackedVector2Array([a, b, tip]), Ink.PAPER.darkened(0.1))
	Ink.stroke(self, PackedVector2Array([a, tip, b]), Color(Ink.PLAYER, 0.9), 2.5, seed_v, 0.5)
	# The pencil ✕ on the flap.
	var c := (a + b + tip) / 3.0 + Vector2(-1, 1)
	var r := 8.0
	Ink.stroke(self, PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, r)]), Ink.PLAYER, 3.2, seed_v + 1, 0.6)
	Ink.stroke(self, PackedVector2Array([c + Vector2(r, -r), c + Vector2(-r, r)]), Ink.PLAYER, 3.2, seed_v + 2, 0.6)
