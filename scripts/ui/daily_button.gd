class_name DailyButton
extends Control
## The Daily Page button: a little tear-off calendar sheet in the margin under Daily Doodles,
## with today's twist drawn on it. An Ink drop bobs on its corner while today's prize is still
## to win; once a run has been played it gets a gold star. Shows up once Book 1 is beaten and
## hides during a run. Tapping it opens the DailyCard.

signal tapped

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Daily Page"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _process(delta: float) -> void:
	_t += delta
	visible = Daily.unlocked() and not Daily.active
	# A gently swaying picture: it steps at OnScreen.ANIM_FPS, not every frame.
	_since += delta
	if visible and _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
		_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
		queue_redraw()


var _since := 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tear_off")
		tapped.emit()
		accept_event()


func _draw() -> void:
	var day := Daily.today()
	var page := Daily.page_for(day)
	var c := Vector2(38, 40)
	var tilt := 0.06 + sin(_t * 1.3) * 0.015
	draw_set_transform(c, tilt, Vector2.ONE)
	var seed_v := Ink.boil_seed(61)
	var r := Rect2(Vector2(-27, -26), Vector2(54, 54))
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.15))
	# The sheet, its paper the colour of today's Book, with the red calendar band on top.
	var paper := BookTheme.get_theme(String(Daily.world_def(page).get("theme", "notebook")))
	draw_rect(r, BookTheme.color(paper, "base", Pics.CREAM))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 14)), Color("#e0574f"))
	Ink.stroke(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]),
		Ink.DARK_INK, 2.0, seed_v, 0.4)
	for x: float in [-13.0, 13.0]:
		Ink.disc(self, Vector2(x, r.position.y + 1), 4.0, Color.WHITE)
		Ink.circle(self, Vector2(x, r.position.y + 1), 4.0, Ink.DARK_INK, 1.6, seed_v + 2, 0.2)
	var ink := StripScene.ink_on(paper)
	DailyCard.draw_twist_icon(self, String(page["twist"]), Vector2(0, 7), 34.0, _t, ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if Daily.rewarded(day):
		HintPics._star_sticker(self, c + Vector2(24, 24), 13.0, _t * 0.5)
	else:
		Pics.ink_drop(self, c + Vector2(26, -22 + sin(_t * 4.0) * 3.0), 26.0, seed_v + 5)
