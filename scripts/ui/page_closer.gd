class_name PageCloser
extends Control
## Closes a notebook screen back to the fight: the screen's top-right corner is folded
## down like a dog-eared page, with a pencil ✕ on the flap. Pressing folds it further.

signal tapped

const SIZE := 84.0

var _pressed := false
## The page's own colour for the flap's back (a favourite paper's tone); clear = `Ink.PAPER`.
var tone := Color(0, 0, 0, 0)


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
	# The corner folded back onto the page, like a real dog-ear: the page's back (a shade darker,
	# no pencil outline) with a soft shadow fanning out under it. The only strong line is the
	# fold itself, the same 3 px as the page's edge.
	var t := DogEarBox.EDGE
	var corner := Vector2(size.x, 0)
	var inner := DogEarBox.fold_inner(corner)
	var ends := DogEarBox.fold_ends(corner)
	var ax := inner[0].x
	var by := inner[1].y
	var tip := Vector2(ax, by)
	for k in 4:
		var o := 2.0 + k * 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax, t), Vector2(corner.x - t, by),
			Vector2(corner.x - t - o * 0.4, by + o), tip + Vector2(-o, o), Vector2(ax - o, t + o * 0.4)]), Color(0, 0, 0, 0.05))
	var back := (tone if tone.a > 0.0 else Ink.PAPER).darkened(0.12 if _pressed else 0.06).lerp(Ink.PLAYER, 0.06)
	draw_colored_polygon(PackedVector2Array([Vector2(ax, t), Vector2(ends[0].x + t * 0.5, t),
		Vector2(corner.x - t, ends[1].y - t * 0.5), Vector2(corner.x - t, by), tip]), back)
	# The flap's edges: just a faint crease, not a pencil line.
	draw_line(Vector2(ax, t), tip, Color(Ink.PLAYER, 0.25), 1.0, true)
	draw_line(tip, Vector2(corner.x - t, by), Color(Ink.PLAYER, 0.25), 1.0, true)
	draw_line(ends[0], ends[1], Ink.PLAYER, t, true)
	var a := inner[0]
	var b := inner[1]
	# The pencil ✕ on the flap.
	var c := (a + b + tip) / 3.0 + Vector2(-3, 3) # clear of the fold line
	var r := 7.0
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), Ink.PLAYER, 3.0, true)
	draw_line(c + Vector2(r, -r), c + Vector2(-r, r), Ink.PLAYER, 3.0, true)
