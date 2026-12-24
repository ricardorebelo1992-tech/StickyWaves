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
	# The folded-back corner lying on the page: its long side is the fold (DogEarBox's slanted
	# edge), its two short sides are pixel-exact 3 px edges meeting at the tip, all in the
	# page's edge colour. The fold line is drawn again on top so the flap tucks under it.
	var t := DogEarBox.EDGE
	var corner := Vector2(size.x, 0)
	var inner := DogEarBox.fold_inner(corner)
	var ends := DogEarBox.fold_ends(corner)
	var ax := inner[0].x # the short vertical side's left edge
	var by := inner[1].y # the short horizontal side's bottom edge
	var tip := Vector2(ax, by)
	var flap := Ink.PAPER.darkened(0.16 if _pressed else 0.09)
	# A thin shadow the lifted flap casts on the page (left of and under its short sides).
	draw_rect(Rect2(Vector2(ax - t, t), Vector2(t, by - t + t)), Color(0, 0, 0, 0.10))
	draw_rect(Rect2(Vector2(ax, by), Vector2(corner.x - t - ax, t)), Color(0, 0, 0, 0.10))
	# The flap, reaching up to the fold's centre line (hidden under the fold line).
	draw_colored_polygon(PackedVector2Array([Vector2(ax, t), Vector2(ends[0].x + t * 0.5, t),
		Vector2(corner.x - t, ends[1].y - t * 0.5), Vector2(corner.x - t, by), tip]), flap)
	draw_rect(Rect2(Vector2(ax, t), Vector2(t, by - t)), Ink.PLAYER) # short vertical side
	draw_rect(Rect2(Vector2(ax, by - t), Vector2(corner.x - t - ax, t)), Ink.PLAYER) # short horizontal side
	draw_line(ends[0], ends[1], Ink.PLAYER, t, true)
	var a := inner[0]
	var b := inner[1]
	# The pencil ✕ on the flap.
	var c := (a + b + tip) / 3.0 + Vector2(-3, 3) # clear of the fold line
	var r := 7.0
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), Ink.PLAYER, 3.0, true)
	draw_line(c + Vector2(r, -r), c + Vector2(-r, r), Ink.PLAYER, 3.0, true)
