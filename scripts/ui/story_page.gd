class_name StoryPage
extends Control
## A comic-book page of story, shown at the big moments (the end of a Volume): the fight
## pauses, a clean page covers the screen, and the panels slide in one at a time, from the
## left and the right in turn, each with its own little animated drawing (ComicArt) and its
## caption. Then a "THE END" stamp, a teaser line and a button to carry on. A tap brings
## the next panel in straight away. Shown by `GameState.story_page_requested`.
##
## Page: {"title", "panels": [{"text", "art"}], "footer", "button"}.

const PANEL_TIME := 2.6 ## Seconds between panels.
const SLIDE := 0.5 ## Seconds a panel takes to slide in.
const TOP := 150.0
const PANEL_H := 222.0
const GAP := 16.0
const MARGIN := 26.0

var _page: Dictionary = {}
var _t := 0.0
var _arrived: Array[float] = [] ## When each panel started sliding in (-1 = not yet).
var _labels: Array[Label] = []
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
	_page = page
	_t = 0.0
	_arrived.clear()
	for i in _panels().size():
		_arrived.append(-1.0)
	_build()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("boss_beaten", 0.0)


func _panels() -> Array:
	return _page.get("panels", [])


func _panel_rect(i: int) -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(MARGIN, TOP + i * (PANEL_H + GAP), view.x - MARGIN * 2.0, PANEL_H)


## The square the drawing sits in, on the side the panel came in from.
func _art_rect(i: int) -> Rect2:
	var pr := _panel_rect(i)
	var side := PANEL_H - 24.0
	var x := pr.position.x + 12.0 if i % 2 == 0 else pr.end.x - 12.0 - side
	return Rect2(x, pr.position.y + 12.0, side, side)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_labels.clear()
	var view := get_viewport_rect().size
	for i in _panels().size():
		var pr := _panel_rect(i)
		var ar := _art_rect(i)
		var l := Label.new()
		l.text = String(_panels()[i].get("text", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var w := pr.size.x - ar.size.x - 48.0
		l.size = Vector2(w, PANEL_H - 24.0)
		l.position = Vector2(ar.end.x + 18.0 if i % 2 == 0 else pr.position.x + 18.0, pr.position.y + 12.0)
		l.add_theme_font_override("font", Ink.FONT)
		l.add_theme_font_size_override("font_size", 23)
		l.add_theme_color_override("font_color", Ink.DARK_INK)
		l.visible = false
		add_child(l)
		_labels.append(l)
	_footer_label = Label.new()
	_footer_label.text = String(_page.get("footer", ""))
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_label.position = Vector2(20, view.y - 150)
	_footer_label.size = Vector2(view.x - 40, 36)
	_footer_label.add_theme_font_override("font", Ink.FONT)
	_footer_label.add_theme_font_size_override("font_size", 25)
	_footer_label.add_theme_color_override("font_color", Ink.HIT)
	_footer_label.modulate.a = 0.0
	add_child(_footer_label)
	_button = Button.new()
	_button.text = String(_page.get("button", "Carry on"))
	_button.add_theme_font_override("font", Ink.FONT)
	_button.add_theme_font_size_override("font_size", 30)
	_button.position = Vector2(view.x * 0.5 - 220, view.y - 104)
	_button.size = Vector2(440, 76)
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


## A tap brings the next panel in now.
func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap and visible and _next_panel() >= 0:
		_arrive(_next_panel())
		accept_event()


func _next_panel() -> int:
	return _arrived.find(-1.0)


func _arrive(i: int) -> void:
	_arrived[i] = _t
	Audio.play("page", 0.0)


func _all_in_time() -> float:
	var last := -1.0
	for a in _arrived:
		if a < 0.0:
			return INF
		last = maxf(last, a)
	return last + SLIDE + 0.8


## How far panel `i` still is from its place (0 = home): it comes from its own side with a
## little overshoot.
func _slide_offset(i: int) -> float:
	var a := _arrived[i]
	if a < 0.0:
		return INF
	var k := clampf((_t - a) / SLIDE, 0.0, 1.0)
	var c1 := 1.6
	var ease := 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0) # ease-out-back
	var view_w := get_viewport_rect().size.x
	var from := -view_w if i % 2 == 0 else view_w
	return from * (1.0 - ease)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var nxt := _next_panel()
	if nxt >= 0 and _t >= 0.8 + PANEL_TIME * nxt and (nxt == 0 or _t - _arrived[nxt - 1] >= PANEL_TIME * 0.6):
		_arrive(nxt)
	for i in _labels.size():
		var off := _slide_offset(i)
		_labels[i].visible = off != INF
		if off != INF:
			var ar := _art_rect(i)
			var pr := _panel_rect(i)
			_labels[i].position.x = (ar.end.x + 18.0 if i % 2 == 0 else pr.position.x + 18.0) + off
			_labels[i].modulate.a = clampf((_t - _arrived[i] - SLIDE * 0.6) / 0.5, 0.0, 1.0)
	var done := _all_in_time()
	_footer_label.modulate.a = clampf((_t - done - 0.6) / 0.5, 0.0, 1.0)
	_button.visible = _t >= done + 1.0
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var a := clampf(_t / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(Ink.PAPER, a))
	# Halftone dots in the gutters, like printed comics.
	for y in range(0, int(view.y), 22):
		for x in range(0, int(view.x), 22):
			draw_circle(Vector2(x + (11 if (y / 22) % 2 == 1 else 0), y), 1.6, Color(Ink.DARK_INK, 0.06 * a))
	var seed_v := Ink.boil_seed(57)
	var font := Ink.FONT
	var title := String(_page.get("title", ""))
	var tsize := 52
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	draw_string_outline(font, Vector2(view.x * 0.5 - tw * 0.5, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, 8, Color(Ink.PAPER, a))
	draw_string(font, Vector2(view.x * 0.5 - tw * 0.5, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(Ink.DARK_INK, a))
	var under := clampf((_t - 0.2) / 0.5, 0.0, 1.0)
	if under > 0.0:
		Ink.stroke(self, PackedVector2Array([Vector2(view.x * 0.5 - tw * 0.5, 118), Vector2(view.x * 0.5 - tw * 0.5 + tw * under, 122)]), Ink.HIT, 4.0, seed_v, 0.6)
	for i in _panels().size():
		var off := _slide_offset(i)
		if off == INF:
			continue
		var pr := _panel_rect(i)
		pr.position.x += off
		var ar := _art_rect(i)
		ar.position.x += off
		# The panel: a white box with a thick pencil border and a drop shadow.
		draw_rect(Rect2(pr.position + Vector2(6, 7), pr.size), Color(0, 0, 0, 0.18))
		draw_rect(pr, Color(1.0, 0.99, 0.95))
		var box := PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y), pr.position])
		Ink.stroke(self, box, Ink.DARK_INK, 4.5, seed_v + i * 7, 0.6)
		# The drawing, clipped to its square.
		var local_t := _t - _arrived[i]
		ComicArt.draw(self, String(_panels()[i].get("art", "")), ar, local_t, seed_v + 100 + i * 13)
		var frame := PackedVector2Array([ar.position, Vector2(ar.end.x, ar.position.y), ar.end, Vector2(ar.position.x, ar.end.y), ar.position])
		Ink.stroke(self, frame, Ink.DARK_INK, 3.0, seed_v + 50 + i, 0.5)
		# A yellow caption tab with the panel's number, comic style.
		var tab := Rect2(ar.position + Vector2(-6, -10), Vector2(34, 30))
		draw_rect(tab, Color(1.0, 0.88, 0.35))
		Ink.stroke(self, PackedVector2Array([tab.position, Vector2(tab.end.x, tab.position.y), tab.end, Vector2(tab.position.x, tab.end.y), tab.position]), Ink.DARK_INK, 2.5, seed_v + 70 + i, 0.4)
		draw_string(font, tab.position + Vector2(10, 23), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ink.DARK_INK)
	# THE END, stamped across the last panel once everything is in.
	var stamp := clampf((_t - _all_in_time() + 0.2) / 0.25, 0.0, 1.0)
	if stamp > 0.0 and not _panels().is_empty():
		var last := _panel_rect(_panels().size() - 1)
		var c := Vector2(view.x * 0.5, last.end.y - 8.0)
		var sc := lerpf(2.2, 1.0, stamp)
		draw_set_transform(c, -0.12, Vector2.ONE * sc)
		var text := "THE END"
		var sz := 64
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_rect(Rect2(Vector2(-w * 0.5 - 18, -58), Vector2(w + 36, 76)), Color(Ink.HIT, 0.9 * stamp))
		draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(1, 1, 1, stamp))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
