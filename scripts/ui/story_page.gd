class_name StoryPage
extends Control
## A comic-book page of story, shown at the big moments (the end of a Volume): the fight
## pauses, a clean page covers the screen, and the panels slide in one at a time, from the
## left and the right in turn. Each panel is a little live scene made of the game's own art
## (ComicScene) that tells its part of the story in pictures, with sound effects for words.
## Then a "THE END" stamp, a teaser line and a button to carry on. A tap brings the next panel
## in straight away. Shown by `GameState.story_page_requested`.
##
## Page: {"title", "panels": [{"art", "text" (optional, a few words)}], "footer", "button"}.
## With "choice": true there is no button: once THE END lands, the two books of the Volume
## choice (VolumeChoice) come up instead, and tapping one picks the track and closes the page.

const PANEL_TIME := 3.2 ## Seconds between panels.
const SLIDE := 0.5 ## Seconds a panel takes to slide in.
const TOP := 150.0
const GAP := 16.0
const MARGIN := 26.0
const COMIC_PAPER := Color("fbf8ef") ## The page itself, the same whatever the Book's colors.
## Panel layout, as shares of the page width and heights in pixels: [column, columns wide, row y, height].
const LAYOUT := [[0, 2, 0.0, 280.0], [0, 2, 296.0, 280.0], [0, 1, 592.0, 360.0], [1, 1, 592.0, 360.0]]

var _page: Dictionary = {}
var _t := 0.0
var _arrived: Array[float] = [] ## When each panel started sliding in (-1 = not yet).
var _scenes: Array[ComicScene] = []
var _overlay: Control
var _button: Button
var _footer_label: Label
var _choice: VolumeChoice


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
	var full := view.x - MARGIN * 2.0
	var col_w := (full - GAP) * 0.5
	var l: Array = LAYOUT[mini(i, LAYOUT.size() - 1)]
	var w := full if int(l[1]) == 2 else col_w
	var y := TOP + float(l[2]) + (0.0 if i < LAYOUT.size() else (i - LAYOUT.size() + 1) * 376.0)
	return Rect2(MARGIN + int(l[0]) * (col_w + GAP), y, w, float(l[3]))


## Which side panel `i` slides in from: -1 left, 1 right.
func _side(i: int) -> float:
	return -1.0 if i % 2 == 0 else 1.0


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_scenes.clear()
	var view := get_viewport_rect().size
	for i in _panels().size():
		var sc := ComicScene.new(String(_panels()[i].get("art", "")), _panel_rect(i).size)
		sc.visible = false
		add_child(sc)
		_scenes.append(sc)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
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
	_choice = null
	if bool(_page.get("choice", false)):
		_choice = VolumeChoice.new()
		_choice.name = "VolumeChoice"
		_choice.visible = false
		_choice.picked.connect(func(track: String) -> void:
			_close()
			GameState.choose_track(track))
		add_child(_choice)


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
	# Mouse only: on phones a touch also arrives as a mouse click, so counting both fires twice.
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if tap and visible and _next_panel() >= 0:
		_arrive(_next_panel())
		accept_event()


func _next_panel() -> int:
	return _arrived.find(-1.0)


func _arrive(i: int) -> void:
	_arrived[i] = _t
	Audio.play("panel")


func _all_in_time() -> float:
	if _panels().is_empty():
		return 0.0
	var last := -1.0
	for a in _arrived:
		if a < 0.0:
			return INF
		last = maxf(last, a)
	return last + SLIDE + 4.0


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
	return _side(i) * view_w * (1.0 - ease)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var nxt := _next_panel()
	if nxt >= 0 and _t >= 0.8 + PANEL_TIME * nxt and (nxt == 0 or _t - _arrived[nxt - 1] >= PANEL_TIME * 0.6):
		_arrive(nxt)
	for i in _scenes.size():
		var off := _slide_offset(i)
		_scenes[i].visible = off != INF
		if off != INF:
			_scenes[i].position = _panel_rect(i).position + Vector2(off, 0)
			_scenes[i].play(_t - _arrived[i])
	var done := _all_in_time()
	if _t - delta < done + 0.05 and _t >= done + 0.05: Audio.play("stamp", 0.03) # THE END lands
	_footer_label.modulate.a = clampf((_t - done - 0.6) / 0.5, 0.0, 1.0)
	_button.visible = _t >= done + 1.0 and _choice == null
	if _choice != null:
		_choice.visible = _panels().is_empty() or _t >= done + 1.6
	queue_redraw()
	_overlay.queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	var a := clampf(_t / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(COMIC_PAPER, a))
	# Halftone dots in the gutters, like printed comics.
	for y in range(0, int(view.y), 22):
		for x in range(0, int(view.x), 22):
			draw_circle(Vector2(x + (11 if (y / 22) % 2 == 1 else 0), y), 1.6, Color(Ink.DARK_INK, 0.06 * a))
	var seed_v := Ink.boil_seed(57)
	var font := Ink.FONT
	var title := String(_page.get("title", ""))
	var tsize := 52
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	draw_string_outline(font, Vector2(view.x * 0.5 - tw * 0.5, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, 8, Color(COMIC_PAPER, a))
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
		# Speed lines trailing a panel while it slides in.
		if absf(off) > 2.0:
			for q in 5:
				var y := pr.position.y + pr.size.y * (0.15 + 0.17 * q)
				var x := pr.position.x if off < 0.0 else pr.end.x
				var dir := -1.0 if off < 0.0 else 1.0
				draw_line(Vector2(x + dir * 20.0, y), Vector2(x + dir * (90.0 + 40.0 * (q % 2)), y), Color(Ink.DARK_INK, 0.35), 3.0)
		draw_rect(Rect2(pr.position + Vector2(6, 7), pr.size), Color(0, 0, 0, 0.18))


## Drawn over the panels' scenes: their pencil borders and number tabs, captions, THE END.
func _draw_overlay() -> void:
	var ci := _overlay
	var view := get_viewport_rect().size
	var seed_v := Ink.boil_seed(57)
	var font := Ink.FONT
	for i in _panels().size():
		var off := _slide_offset(i)
		if off == INF:
			continue
		var pr := _panel_rect(i)
		pr.position.x += off
		var box := PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y), pr.position])
		Ink.stroke(ci, box, Ink.DARK_INK, 5.0, seed_v + i * 7, 0.6)
		# A yellow tab with the panel's number, comic style.
		var tab := Rect2(pr.position + Vector2(-6, -10), Vector2(34, 30))
		ci.draw_rect(tab, Color(1.0, 0.88, 0.35))
		Ink.stroke(ci, PackedVector2Array([tab.position, Vector2(tab.end.x, tab.position.y), tab.end, Vector2(tab.position.x, tab.end.y), tab.position]), Ink.DARK_INK, 2.5, seed_v + 70 + i, 0.4)
		ci.draw_string(font, tab.position + Vector2(10, 23), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ink.DARK_INK)
		# An optional caption of a few words, in a box along the top.
		var cap := String(_panels()[i].get("text", ""))
		if cap != "":
			var cw := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 20.0
			var cr := Rect2(pr.position + Vector2(36, 4), Vector2(cw, 30))
			ci.draw_rect(cr, Color(1.0, 0.95, 0.75))
			ci.draw_rect(cr, Ink.DARK_INK, false, 2.0)
			ci.draw_string(font, cr.position + Vector2(10, 22), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ink.DARK_INK)
	# THE END, stamped across the last panel once everything is in.
	var stamp := clampf((_t - _all_in_time() + 0.2) / 0.25, 0.0, 1.0)
	if stamp > 0.0 and not _panels().is_empty():
		var last := _panel_rect(_panels().size() - 1)
		var c := Vector2(view.x * 0.27, last.end.y - 14.0)
		var sc := lerpf(2.2, 0.85, stamp)
		ci.draw_set_transform(c, -0.12, Vector2.ONE * sc)
		var text := "THE END"
		var sz := 64
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		ci.draw_rect(Rect2(Vector2(-w * 0.5 - 18, -58), Vector2(w + 36, 76)), Color(Ink.HIT, 0.9 * stamp))
		ci.draw_rect(Rect2(Vector2(-w * 0.5 - 12, -52), Vector2(w + 24, 64)), Color(1, 1, 1, 0.8 * stamp), false, 3.0)
		ci.draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(1, 1, 1, stamp))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
