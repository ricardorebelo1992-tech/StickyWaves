class_name DailyBar
extends Control
## During a Daily Page run (or a Boss Rush: its medal and bosses beaten instead), under the top bar: a calendar tag with today's twist, a ticking
## stopwatch with the time survived and a Scribble with how many were erased. In the margin, a
## little white flag to give up (the run is scored as it stands). Hidden otherwise.

signal give_up

const FLAG := Rect2(Vector2(2, 212), Vector2(76, 76))

var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP # only inside the flag (see _has_point)
	visible = false


func _process(delta: float) -> void:
	_t += delta
	visible = Daily.active
	# A gently swaying picture: it steps at OnScreen.ANIM_FPS, not every frame.
	_since += delta
	if visible and _since + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
		_since = fmod(_since + 0.001, 1.0 / OnScreen.ANIM_FPS)
		queue_redraw()


var _since := 0.0


## Only the flag takes taps; everything else falls through to the page.
func _has_point(point: Vector2) -> bool:
	return visible and not Daily.ended and FLAG.has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		Audio.play("tap")
		give_up.emit()
		accept_event()


func _draw() -> void:
	var seed_v := Ink.boil_seed(83)
	var ink := Ink.PLAYER
	var y := Hud.HEIGHT + 30.0
	var cx := size.x * 0.5
	# Paper strip behind, so it reads on any Book.
	var strip := Rect2(Vector2(cx - 210, y - 30), Vector2(420, 60))
	draw_rect(strip, Color(Pics.CREAM, 0.92))
	Ink.stroke(self, PackedVector2Array([strip.position, Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x, strip.end.y), strip.position]),
		Color(Ink.DARK_INK, 0.7), 2.0, seed_v, 0.4)
	# The calendar tag with today's twist.
	var tag := Rect2(Vector2(cx - 200, y - 24), Vector2(52, 48))
	if BossRush.active:
		# The Boss Rush: its medal on the tag.
		RushCard.medal(self, tag.get_center(), 40.0, _t, seed_v + 5)
	else:
		draw_rect(tag, Color.WHITE)
		draw_rect(Rect2(tag.position, Vector2(tag.size.x, 10)), Color("#e0574f"))
		DailyCard.draw_twist_icon(self, Daily.twist(), tag.get_center() + Vector2(0, 5), 32.0, _t)
	# Time and Scribbles.
	var secs := int(Daily.run_time)
	DailyCard.stopwatch(self, Vector2(cx - 100, y + 2), 20.0, Daily.run_time if not Daily.ended else 0.0, seed_v + 1)
	draw_string(Ink.FONT, Vector2(cx - 72, y + 14), "%d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Ink.DARK_INK)
	if BossRush.active:
		# Bosses beaten so far, out of all of them.
		RushCard.skull(self, Vector2(cx + 70, y), 34.0, seed_v + 6)
		draw_string(Ink.FONT, Vector2(cx + 96, y + 14), "%d/%d" % [BossRush.beaten, BossRush.total()], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Ink.DARK_INK)
	else:
		HintPics._scribble(self, Vector2(cx + 70, y), 17.0, 5, sin(_t * 6.0) * 2.0)
		draw_string(Ink.FONT, Vector2(cx + 96, y + 14), str(Daily.run_kills), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Ink.DARK_INK)
	if Daily.ended:
		return
	# The white flag: give up.
	var c := FLAG.position + Vector2(26, 66)
	var wave := sin(_t * 5.0)
	Ink.stroke(self, PackedVector2Array([c, c + Vector2(0, -56)]), ink, 3.5, seed_v + 2, 0.3)
	var flag := PackedVector2Array([c + Vector2(2, -56), c + Vector2(22, -60 + wave * 3.0), c + Vector2(42, -54 - wave * 2.0),
		c + Vector2(42, -30 - wave * 2.0), c + Vector2(22, -36 + wave * 3.0), c + Vector2(2, -32)])
	Ink.fill(self, flag, Color.WHITE)
	Ink.stroke(self, flag + PackedVector2Array([flag[0]]), Ink.DARK_INK, 2.5, seed_v + 3, 0.4)
