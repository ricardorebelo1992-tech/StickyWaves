class_name RushButton
extends Control
## The Boss Rush button in the margin, under the Daily Page's calendar: a dark book with the
## skull-and-crown medal on its cover. A gold sparkle twinkles on it until the first full clear.
## Shows once the last Book's boss is beaten and hides during a special run. Tap: the RushCard.

signal tapped

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Boss Rush"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _process(delta: float) -> void:
	_t += delta
	visible = BossRush.unlocked() and not Daily.active
	# A gently swaying picture: it steps at OnScreen.ANIM_FPS, not every frame.
	_since += delta
	if visible and _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
		_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
		queue_redraw()


var _since := 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tap")
		tapped.emit()
		accept_event()


func _draw() -> void:
	var c := Vector2(38, 40)
	var seed_v := Ink.boil_seed(67)
	draw_set_transform(c, -0.05 + sin(_t * 1.1) * 0.015, Vector2.ONE)
	var r := Rect2(Vector2(-24, -29), Vector2(50, 60))
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.18))
	# The pages peeking out, then the dark cover with a spine.
	draw_rect(Rect2(r.position + Vector2(4, 3), r.size - Vector2(2, 2)), Color.WHITE)
	draw_rect(Rect2(r.position, r.size - Vector2(4, 4)), RushCard.BAND_COL)
	draw_rect(Rect2(r.position, Vector2(7, r.size.y - 4)), RushCard.BAND_COL.darkened(0.35))
	Ink.stroke(self, RushCard._box(Rect2(r.position, r.size - Vector2(4, 4))), Ink.DARK_INK, 2.0, seed_v, 0.4)
	RushCard.medal(self, Vector2(3, 2), 38.0, _t, seed_v + 1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not BossRush.crowned:
		var k := 0.5 + 0.5 * sin(_t * 4.0)
		var sc := c + Vector2(26, -26)
		Ink.glow_dot(self, sc, 10.0 + 4.0 * k, Pics.GOLD, 0.7)
		for q in 4:
			var d := Vector2.from_angle(PI * 0.5 * q + _t)
			Ink.line(self, PackedVector2Array([sc + d * 3.0, sc + d * (8.0 + 5.0 * k)]), Pics.GOLD.darkened(0.2), 2.2)
