class_name Hud
extends Control
## Top of the page: the current Line, shavings, the Doodle's HP and announcements.

const HEIGHT := 150.0

var _enemies_left := 0
var _announcement := ""
var _announce_time := 0.0
var _queue: Array[String] = []
var _seed := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed = randi() % 1000
	for sig: Signal in [GameState.line_changed, GameState.shavings_changed, GameState.hp_changed]:
		sig.connect(func(_a = null, _b = null) -> void: queue_redraw())
	Sketchbook.ink_changed.connect(func(_i: int) -> void: queue_redraw())
	GameState.announced.connect(_on_announced)
	if GameState.welcome_message != "":
		_show(GameState.welcome_message)
		GameState.welcome_message = ""


func set_enemies_left(count: int) -> void:
	_enemies_left = count
	queue_redraw()


## Announcements queue up so a drop message doesn't hide a "Line cleared" one.
func _on_announced(text: String) -> void:
	if _announce_time > 0.6:
		_queue.append(text)
		_announce_time = minf(_announce_time, 1.4)
	else:
		_show(text)


func _show(text: String) -> void:
	_announcement = text
	_announce_time = 2.2


func _process(delta: float) -> void:
	if _announce_time > 0.0:
		_announce_time -= delta
		if _announce_time <= 0.6 and not _queue.is_empty():
			_show(_queue.pop_front())
		queue_redraw()
	elif Engine.get_frames_drawn() % 8 == 0:
		queue_redraw() # keep the hand-drawn lines boiling


func _draw() -> void:
	var w := size.x
	var s := Ink.boil_seed(_seed)
	var ink := Ink.PLAYER
	var font := Ink.FONT

	# Line number, written on the page like a heading.
	draw_string(font, Vector2(84, 62), "Line %d" % GameState.line, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, ink)
	Ink.stroke(self, PackedVector2Array([Vector2(82, 72), Vector2(250, 70)]), Color(ink, 0.7), 2.0, s, 1.5)
	draw_string(font, Vector2(86, 100), "Scribbles left: %d" % _enemies_left, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.65))

	# Shavings, top right.
	var shav := "%d shavings" % GameState.shavings
	var sw := font.get_string_size(shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_rect(Rect2(w - sw - 34, 30, sw + 16, 34), Ink.HIGHLIGHT)
	draw_string(font, Vector2(w - sw - 26, 58), shav, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)
	var ink_text := "%d Ink  ·  page %d" % [Sketchbook.ink, Sketchbook.pages]
	var iw := font.get_string_size(ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(w - iw - 26, 98), ink_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.75))

	# HP bar: red highlighter inside a wobbly ink box.
	var bar := Rect2(84, 114, w - 84 - 26, 22)
	var frac := GameState.hp / maxf(1.0, GameState.max_hp)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(Ink.HIT, 0.55))
	var box := PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end,
		Vector2(bar.position.x, bar.end.y), bar.position])
	Ink.stroke(self, box, ink, 2.2, s + 3, 1.2)
	draw_string(font, bar.position + Vector2(8, 18), "%d / %d" % [ceili(GameState.hp), int(GameState.max_hp)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)

	# Announcement under the HUD, fading out.
	if _announce_time > 0.0:
		var a := clampf(_announce_time / 0.5, 0.0, 1.0)
		Ink.text(self, Vector2(w * 0.5, HEIGHT + 60), _announcement, 36 if _announcement.length() > 28 else 40, Color(ink, a))
