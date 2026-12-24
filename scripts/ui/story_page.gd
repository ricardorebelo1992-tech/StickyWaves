class_name StoryPage
extends Control
## A full page of story, shown at the big moments (the end of a Volume): the fight pauses,
## a clean notebook page covers the screen, a little ink drawing sits at the top, and the
## paragraphs are written in one after another. A button at the bottom carries on.
## Shown by `GameState.story_page_requested`.

const PARA_TIME := 1.6 ## Seconds between paragraphs.

var _title := ""
var _paras: Array[String] = []
var _footer := ""
var _button_text := ""
var _art := ""
var _t := 0.0
var _labels: Array[Label] = []
var _box: VBoxContainer
var _button: Button
var _footer_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	GameState.story_page_requested.connect(show_page)


func showing() -> bool:
	return visible


func show_page(page: Dictionary) -> void:
	_title = String(page.get("title", ""))
	_paras.assign(page.get("paragraphs", []))
	_footer = String(page.get("footer", ""))
	_button_text = String(page.get("button", "Carry on"))
	_art = String(page.get("art", ""))
	_t = 0.0
	_build()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("boss_beaten", 0.0)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_labels.clear()
	var view := get_viewport_rect().size
	_box = VBoxContainer.new()
	_box.position = Vector2(70, 430)
	_box.size = Vector2(view.x - 140, view.y - 640)
	_box.add_theme_constant_override("separation", 22)
	add_child(_box)
	for p in _paras:
		var l := Label.new()
		l.text = p
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(view.x - 140, 0)
		l.add_theme_font_override("font", Ink.FONT)
		l.add_theme_font_size_override("font_size", 29)
		l.add_theme_color_override("font_color", Ink.DARK_INK)
		l.modulate.a = 0.0
		_box.add_child(l)
		_labels.append(l)
	_footer_label = Label.new()
	_footer_label.text = _footer
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_label.position = Vector2(40, view.y - 215)
	_footer_label.size = Vector2(view.x - 80, 40)
	_footer_label.add_theme_font_override("font", Ink.FONT)
	_footer_label.add_theme_font_size_override("font_size", 27)
	_footer_label.add_theme_color_override("font_color", Ink.HIT)
	_footer_label.modulate.a = 0.0
	add_child(_footer_label)
	_button = Button.new()
	_button.text = _button_text
	_button.add_theme_font_override("font", Ink.FONT)
	_button.add_theme_font_size_override("font_size", 32)
	_button.position = Vector2(view.x * 0.5 - 220, view.y - 160)
	_button.size = Vector2(440, 84)
	_button.visible = false
	_button.pressed.connect(_close)
	add_child(_button)


func _close() -> void:
	Audio.play("page")
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_paused(false)


## Pauses the fight while the page is up (not in headless tests and sims, which keep their
## own clock).
func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


## Skips ahead: a tap shows every paragraph at once.
func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap and visible and _t < _done_time():
		_t = _done_time()
		accept_event()


func _done_time() -> float:
	return 1.0 + PARA_TIME * _paras.size()


func _process(delta: float) -> void:
	if not visible:
		return
	var before := _t
	_t += delta
	for i in _labels.size():
		var start := 1.0 + PARA_TIME * i
		if before < start and _t >= start:
			Audio.play("pen", 0.0)
		_labels[i].modulate.a = clampf((_t - start) / 0.6, 0.0, 1.0)
	_footer_label.modulate.a = clampf((_t - _done_time()) / 0.6, 0.0, 1.0)
	_button.visible = _t >= _done_time() + 0.3
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var a := clampf(_t / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(Ink.PAPER, a))
	# Faint ruled lines and the red margin, like a fresh notebook page.
	for y in range(160, int(view.y), 48):
		draw_line(Vector2(0, y), Vector2(view.x, y), Color(0.45, 0.6, 0.85, 0.18 * a), 2.0)
	draw_line(Vector2(48, 0), Vector2(48, view.y), Color(0.9, 0.35, 0.35, 0.35 * a), 2.0)
	var seed_v := Ink.boil_seed(57)
	var font := Ink.FONT
	var tsize := 56
	var tw := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	draw_string(font, Vector2(view.x * 0.5 - tw * 0.5, 120), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(Ink.DARK_INK, a))
	var under := clampf((_t - 0.3) / 0.6, 0.0, 1.0)
	if under > 0.0:
		var y := 140.0
		Ink.stroke(self, PackedVector2Array([Vector2(view.x * 0.5 - tw * 0.5, y), Vector2(view.x * 0.5 - tw * 0.5 + tw * under, y + 4)]), Ink.HIT, 4.0, seed_v, 0.6)
	if _art == "inkwell":
		_draw_inkwell(Vector2(view.x * 0.5, 290), seed_v, a)


## A little inkwell standing up with its lid screwed on, a last drop of ink beside it.
func _draw_inkwell(c: Vector2, seed_v: int, a: float) -> void:
	var ink := Color(Ink.DARK_INK, a)
	var body := PackedVector2Array([c + Vector2(-70, 90), c + Vector2(-80, 20), c + Vector2(-40, -10), c + Vector2(40, -10), c + Vector2(80, 20), c + Vector2(70, 90)])
	Ink.fill(self, body, Color(0.15, 0.2, 0.45, 0.85 * a))
	var outline := body.duplicate()
	outline.append(body[0])
	Ink.stroke(self, outline, ink, 4.0, seed_v + 1, 0.8)
	var neck := PackedVector2Array([c + Vector2(-28, -10), c + Vector2(-28, -40), c + Vector2(28, -40), c + Vector2(28, -10)])
	Ink.stroke(self, neck, ink, 4.0, seed_v + 2, 0.6)
	# The lid closes down over the neck as the page is written.
	var lid := clampf((_t - 0.8) / 1.2, 0.0, 1.0)
	var lift := (1.0 - lid) * 50.0
	var lid_pts := PackedVector2Array([c + Vector2(-36, -40 - lift), c + Vector2(-36, -66 - lift), c + Vector2(36, -66 - lift), c + Vector2(36, -40 - lift)])
	Ink.fill(self, lid_pts, Color(0.75, 0.6, 0.25, a))
	var lid_line := lid_pts.duplicate()
	lid_line.append(lid_pts[0])
	Ink.stroke(self, lid_line, ink, 4.0, seed_v + 3, 0.6)
	for k in 3:
		var x := -24.0 + k * 24.0
		Ink.stroke(self, PackedVector2Array([c + Vector2(x, -44 - lift), c + Vector2(x, -62 - lift)]), ink, 2.0, seed_v + 4 + k, 0.4)
	# Shine, and the last drop on the page.
	Ink.stroke(self, PackedVector2Array([c + Vector2(-55, 30), c + Vector2(-50, 70)]), Color(1, 1, 1, 0.6 * a), 5.0, seed_v + 9, 0.4)
	Ink.disc(self, c + Vector2(115, 82), 9.0, Color(0.15, 0.2, 0.45, a))
