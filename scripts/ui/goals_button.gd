class_name GoalsButton
extends Control
## The Daily Doodles button: a little yellow sticky note under the Settings gear with three
## boxes on it, ticked as today's goals get done. A red badge with a number (and a wiggle)
## when one is ready to collect. Tapping opens the GoalsCard.

signal tapped

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Daily Doodles"
	Goals.changed.connect(queue_redraw)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _process(delta: float) -> void:
	_t += delta
	# The wiggle (a goal is ready) steps at OnScreen.ANIM_FPS; otherwise only the ink boils.
	_since += delta
	if Goals.ready_count() > 0:
		if _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
			_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
			queue_redraw()
	elif OnScreen.boil_step() != _boil or Goals.goals.size() != _shown:
		_boil = OnScreen.boil_step()
		_shown = Goals.goals.size()
		queue_redraw()


var _since := 0.0
var _boil := -1
var _shown := -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tap")
		tapped.emit()
		accept_event()


func _draw() -> void:
	var ready_n := Goals.ready_count()
	var c := Vector2(38, 38)
	var tilt := -0.08
	if ready_n > 0:
		# A little wiggle every couple of seconds: "something for you!".
		var k := fmod(_t, 2.4)
		if k < 0.5:
			tilt += sin(k * 28.0) * 0.12 * (1.0 - k / 0.5)
	draw_set_transform(c, tilt, Vector2.ONE)
	var r := Rect2(Vector2(-27, -27), Vector2(54, 54))
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.15))
	draw_rect(r, Color("#fff3a6"))
	draw_colored_polygon(PackedVector2Array([r.end - Vector2(12, 0), r.end, r.end - Vector2(0, 12)]), Color("#e6d77f"))
	draw_rect(Rect2(Vector2(-14, r.position.y - 6), Vector2(28, 11)), Color(1, 1, 1, 0.6))
	var seed_v := Ink.boil_seed(57)
	# Three little boxes, one per goal; a done goal gets a red tick.
	for i in Goals.goals.size():
		var y := -15.0 + i * 15.0
		var box := Rect2(Vector2(-17, y - 5), Vector2(10, 10))
		Ink.stroke(self, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position]),
			Ink.DARK_INK, 1.6, seed_v + i, 0.3)
		var g: Dictionary = Goals.goals[i]
		var k := clampf(float(g["progress"]) / maxf(1.0, float(g["target"])), 0.0, 1.0)
		# A short bar after the box: how far along it is.
		Ink.line(self, PackedVector2Array([Vector2(-3, y), Vector2(17, y)]), Color(Ink.DARK_INK, 0.2), 4.0)
		if k > 0.0:
			Ink.line(self, PackedVector2Array([Vector2(-3, y), Vector2(-3 + 20.0 * k, y)]), Color("#2f9e57"), 4.0)
		if Goals.done(i):
			Pics.tick(self, box.get_center() + Vector2(2, -2), 16.0, Ink.HIT, seed_v + 5 + i)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if ready_n > 0:
		var b := c + Vector2(26, -24)
		Ink.disc(self, b, 12, Ink.HIT)
		Ink.text(self, b + Vector2(0, 7), str(ready_n), 20, Color.WHITE)
