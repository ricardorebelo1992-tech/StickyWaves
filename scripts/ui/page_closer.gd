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
	# The flap is DogEarBox's cut corner folded down: the same 3 px edge, drawn as filled shapes
	# with mitred corners, and the slanted edges smoothed with a hairline so they don't step.
	var fold := DogEarBox.FOLD
	var a := Vector2(size.x - fold, 0) # where the fold leaves the top edge
	var b := Vector2(size.x, fold) # where it meets the right edge
	var tip := Vector2(a.x, b.y) # the folded tip lands back on the page
	var seed_v := Ink.boil_seed(31)
	var flap := Ink.PAPER.darkened(0.16 if _pressed else 0.1)
	var outer := PackedVector2Array([a, b, tip])
	draw_colored_polygon(outer, Ink.PLAYER)
	var inner := Geometry2D.offset_polygon(outer, -3.0, Geometry2D.JOIN_MITER)
	if not inner.is_empty():
		var hole: PackedVector2Array = inner[0]
		draw_colored_polygon(hole, flap)
		# Smooth both sides of the slanted strip.
		draw_line(a, b, Ink.PLAYER, 1.0, true)
		var best := 0.0
		var i0 := 0
		for i in hole.size():
			var len := hole[i].distance_to(hole[(i + 1) % hole.size()])
			var dir := (hole[(i + 1) % hole.size()] - hole[i]).normalized()
			if absf(dir.x) > 0.5 and absf(dir.y) > 0.5 and len > best:
				best = len
				i0 = i
		if best > 0.0:
			draw_line(hole[i0], hole[(i0 + 1) % hole.size()], Ink.PLAYER.lerp(flap, 0.5), 1.0, true)
	# The pencil ✕ on the flap.
	var c := (a + b + tip) / 3.0 + Vector2(-4, 4) # clear of the fold line
	var r := 8.0
	Ink.stroke(self, PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, r)]), Ink.PLAYER, 3.2, seed_v + 1, 0.6)
	Ink.stroke(self, PackedVector2Array([c + Vector2(r, -r), c + Vector2(-r, r)]), Ink.PLAYER, 3.2, seed_v + 2, 0.6)
