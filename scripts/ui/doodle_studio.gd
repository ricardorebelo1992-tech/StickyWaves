class_name DoodleStudio
extends Control
## The Doodle Studio (premium): draw your Doodle's own head with pens and colours, pick its body
## ink, and see it live, close up and at fight size. The fight waits while the Studio is open.

signal closed

var _strokes: Array = [] ## The drawing being edited (same format as DoodleSkin's "head").
var _body := ""
var _undo: Array = []
var _color := "ink"
var _width: float = DoodleSkin.WIDTHS[1]
var _eraser := false
var _mirror := false
var _canvas: StudioCanvas
var _big: StickFigure
var _small: StickFigure
var _note: Label
var _time := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var saved := DoodleSkin.sanitize(Sketchbook.skin)
	_strokes = saved.get("head", []).duplicate(true)
	_body = String(saved.get("body", ""))


func _ready() -> void:
	_set_paused(true)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_left", 70)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var title := Label.new()
	title.text = "Doodle Studio"
	title.add_theme_font_size_override("font_size", 46)
	col.add_child(title)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_font_size_override("font_size", 21)
	_note.modulate.a = 0.75
	_note.text = "Draw your Doodle's head. The dashed circle is its usual size; go as big as the box. Premium: free while the game is being made."
	col.add_child(_note)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_canvas = StudioCanvas.new()
	_canvas.studio = self
	_canvas.custom_minimum_size = Vector2(430, 430)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_canvas)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(150, 0)
	row.add_child(side)
	_big = _preview(side, "Close up", 150.0, 5.0, Vector2(150, 260))
	_small = _preview(side, "In a fight", 76.0, 4.0, Vector2(150, 140))

	col.add_child(_label("Pen colour"))
	col.add_child(_swatches(DoodleSkin.COLORS, func(c: String) -> void: _color = c; _eraser = false; _refresh_tools(), "ink"))
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 8)
	tools.add_theme_constant_override("v_separation", 8)
	col.add_child(tools)
	var names := ["Fine", "Medium", "Bold"]
	for k in 3:
		var b := _tool_button(names[k], func() -> void: _width = DoodleSkin.WIDTHS[k]; _eraser = false; _refresh_tools())
		b.set_meta("width", DoodleSkin.WIDTHS[k])
		tools.add_child(b)
	tools.add_child(_tool_button("Eraser", func() -> void: _eraser = not _eraser; _refresh_tools(), "eraser"))
	tools.add_child(_tool_button("Mirror", func() -> void: _mirror = not _mirror; _refresh_tools(), "mirror"))
	tools.add_child(_tool_button("Undo", _on_undo))
	tools.add_child(_tool_button("Clear", _on_clear))
	col.add_child(_label("Body ink"))
	col.add_child(_swatches(DoodleSkin.BODY_COLORS, func(c: String) -> void: _body = c; _sync_previews(), "body"))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	var classic := _wide_button("Use the classic Doodle", _on_classic)
	bottom.add_child(classic)
	var save := _wide_button("Save my Doodle", _on_save)
	save.add_theme_color_override("font_color", Color("1d2340"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffe066")
	sb.border_color = Ink.PLAYER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	save.add_theme_stylebox_override("normal", sb)
	bottom.add_child(save)

	var closer := PageCloser.new()
	closer.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	closer.offset_left = -PageCloser.SIZE
	closer.offset_bottom = PageCloser.SIZE
	closer.tapped.connect(close)
	add_child(closer)
	_refresh_tools()
	_sync_previews()


func _process(delta: float) -> void:
	_time += delta
	for f in [_big, _small]:
		f.animate(delta)
	if fmod(_time, 4.0) < delta:
		_big.cheer = 1.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ink.PAPER)
	var y := 40.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Ink.RULE, 1.0)
		y += 40.0
	draw_line(Vector2(56, 0), Vector2(56, size.y), Ink.MARGIN, 2.0)


# --- building blocks ---------------------------------------------------------

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	return l


func _preview(parent: Control, caption: String, h: float, lw: float, box: Vector2) -> StickFigure:
	parent.add_child(_label(caption))
	var holder := Control.new()
	holder.custom_minimum_size = box
	parent.add_child(holder)
	var f := StickFigure.new()
	f.height = h
	f.line_width = lw
	f.position = Vector2(box.x * 0.5, box.y - 12)
	holder.add_child(f)
	return f


func _tool_button(text: String, on_press: Callable, tag := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	if tag != "":
		b.set_meta("tag", tag)
	return b


func _wide_button(text: String, on_press: Callable) -> Button:
	var b := _tool_button(text, on_press)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 64)
	return b


## A row of round colour swatches. "" or "ink" means the page's own ink.
func _swatches(colors: Array, on_pick: Callable, group: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	for c: String in colors:
		var sw := Swatch.new()
		sw.hex = c
		sw.group = group
		sw.studio = self
		sw.tapped.connect(func() -> void: on_pick.call(c); _refresh_tools())
		flow.add_child(sw)
	return flow


func selected(group: String, hex: String) -> bool:
	return hex == (_body if group == "body" else _color) and (group == "body" or not _eraser)


func _refresh_tools() -> void:
	for b in find_children("*", "Button", true, false):
		var on := false
		if b.has_meta("width"):
			on = not _eraser and is_equal_approx(float(b.get_meta("width")), _width)
		elif String(b.get_meta("tag", "")) == "eraser":
			on = _eraser
		elif String(b.get_meta("tag", "")) == "mirror":
			on = _mirror
		(b as Button).modulate = Color(1, 1, 1) if not (b.has_meta("width") or b.has_meta("tag")) or on else Color(1, 1, 1, 0.45)
	for sw in find_children("*", "Swatch", true, false):
		(sw as Control).queue_redraw()


# --- editing -----------------------------------------------------------------

func push_undo() -> void:
	_undo.append(_strokes.duplicate(true))
	if _undo.size() > 40:
		_undo.pop_front()


func begin_stroke(u: Vector2) -> Dictionary:
	if _strokes.size() >= DoodleSkin.MAX_STROKES or _point_count() >= DoodleSkin.MAX_POINTS:
		_note.text = "That's a full page! Erase or undo something to keep drawing."
		return {}
	push_undo()
	var st := {"c": _color, "w": _width, "p": [snappedf(u.x, 0.001), snappedf(u.y, 0.001)]}
	_strokes.append(st)
	return st


func end_stroke(st: Dictionary) -> void:
	if _mirror and not st.is_empty():
		var flat: Array = st["p"]
		var m: Array = []
		for i in range(0, flat.size() - 1, 2):
			m.append(-float(flat[i]))
			m.append(flat[i + 1])
		_strokes.append({"c": st["c"], "w": st["w"], "p": m})
	_sync_previews()


func erase_at(u: Vector2) -> void:
	var r := 0.07
	var kept: Array = []
	for st: Dictionary in _strokes:
		var hit := false
		var flat: Array = st["p"]
		for i in range(0, flat.size() - 1, 2):
			if Vector2(flat[i], flat[i + 1]).distance_to(u) < r + float(st["w"]) / DoodleSkin.SPAN * 0.5:
				hit = true
				break
		if not hit:
			kept.append(st)
	if kept.size() != _strokes.size():
		_strokes = kept
		_sync_previews()


func strokes() -> Array:
	return _strokes


func eraser_on() -> bool:
	return _eraser


func _point_count() -> int:
	var n := 0
	for st: Dictionary in _strokes:
		n += (st["p"] as Array).size() / 2
	return n


func _on_undo() -> void:
	if _undo.is_empty():
		return
	_strokes = _undo.pop_back()
	_sync_previews()


func _on_clear() -> void:
	if _strokes.is_empty():
		return
	push_undo()
	_strokes = []
	_sync_previews()


func _sync_previews() -> void:
	for f: StickFigure in [_big, _small]:
		if f == null:
			continue
		f.head_style = "custom" if not _strokes.is_empty() else "face"
		f.custom_head = _strokes
		f.ink_color = Ink.PLAYER if _body == "" else Color(_body)
	if _canvas:
		_canvas.queue_redraw()


func _on_save() -> void:
	Sketchbook.skin = DoodleSkin.sanitize({"on": not _strokes.is_empty(), "body": _body, "head": _strokes})
	Sketchbook.skin_changed.emit()
	Audio.play("upgrade")
	GameState.announce("Your Doodle is redrawn!" if DoodleSkin.active() else "Back to the classic Doodle.")
	close()


func _on_classic() -> void:
	# Keeps the drawing for later; just switches back to the classic look.
	var keep := DoodleSkin.sanitize({"on": false, "body": _body, "head": _strokes})
	Sketchbook.skin = keep
	Sketchbook.skin_changed.emit()
	Audio.play("page")
	close()


func close() -> void:
	_set_paused(false)
	closed.emit()
	queue_free()


func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	get_tree().paused = on


# --- the drawing board -------------------------------------------------------

class StudioCanvas extends Control:
	var studio: DoodleStudio
	var _drawing: Dictionary = {}
	var _down := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _side() -> float:
		return minf(size.x, size.y)

	func _center() -> Vector2:
		return Vector2(size.x * 0.5, _side() * 0.5)

	func _to_unit(p: Vector2) -> Vector2:
		var half := _side() * 0.5
		return ((p - _center()) / half).clamp(Vector2(-1, -1), Vector2(1, 1))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_down = event.pressed
			if event.pressed:
				var u := _to_unit(event.position)
				if studio.eraser_on():
					studio.push_undo()
					studio.erase_at(u)
				else:
					_drawing = studio.begin_stroke(u)
			else:
				if not _drawing.is_empty():
					studio.end_stroke(_drawing)
				_drawing = {}
			queue_redraw()
			accept_event()
		elif event is InputEventMouseMotion and _down:
			var u := _to_unit(event.position)
			if studio.eraser_on():
				studio.erase_at(u)
			elif not _drawing.is_empty():
				var flat: Array = _drawing["p"]
				var last := Vector2(flat[flat.size() - 2], flat[flat.size() - 1])
				if last.distance_to(u) >= 0.012:
					flat.append(snappedf(u.x, 0.001))
					flat.append(snappedf(u.y, 0.001))
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var side := _side()
		var c := _center()
		var box := Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
		draw_rect(box, Color(1, 1, 1, 0.55) if not Ink.night else Color(1, 1, 1, 0.06))
		var head_r := side * 0.5 / DoodleSkin.SPAN
		# The template: the usual head size (dashed) and where the neck goes.
		for k in 24:
			if k % 2 == 0:
				draw_arc(c, head_r, TAU * k / 24.0, TAU * (k + 1) / 24.0, 4, Color(Ink.PLAYER, 0.3), 2.0, true)
		draw_line(c + Vector2(0, head_r), Vector2(c.x, box.end.y), Color(Ink.PLAYER, 0.18), 3.0)
		if studio.strokes().is_empty():
			Ink.text(self, c + Vector2(0, head_r + 60), "draw here", 30, Color(Ink.PLAYER, 0.35))
		DoodleSkin.draw_head(self, c, head_r, studio.strokes(), Ink.PLAYER, 0.0, 77, 1.0, 0.0)
		draw_rect(box, Ink.PLAYER, false, 3.0)


# --- colour swatch -----------------------------------------------------------

class Swatch extends Control:
	signal tapped
	var hex := ""
	var group := ""
	var studio: DoodleStudio

	func _init() -> void:
		custom_minimum_size = Vector2(52, 52)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			Audio.play("tap")
			tapped.emit()
			accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var col := Ink.PLAYER if hex == "" or hex == "ink" else Color(hex)
		if studio and studio.selected(group, hex):
			draw_circle(c, 25.0, Ink.HIGHLIGHT)
		draw_circle(c, 18.0, col)
		draw_arc(c, 18.0, 0.0, TAU, 24, Ink.PLAYER, 2.0, true)
